// ferry-hook: Ferry's Claude Code hook helper (PRD-code CODE-SET-3, 7, 9).
//
// Claude Code runs it as an exec-form command hook:  ferry-hook <socket-path> block|async
// It reads the hook's JSON from stdin (capped at 1 MB), connects to Ferry Host's Unix socket, checks that the
// process on the other end is Ferry Host signed by the same team, sends one header line and the JSON, and in
// block mode prints Ferry Host's reply to stdout.
//
// Fail open, always: no socket, a peer that fails the signature check, a read or write error, a timeout. In every
// such case it prints nothing and exits 0, which Claude Code treats as a hook with nothing to say, so the session
// carries on exactly as without Ferry. It never exits 2 (a blocking error). In async mode it gives up after 200 ms
// and never waits for a reply.
#include <CoreFoundation/CoreFoundation.h>
#include <Security/Security.h>
#include <errno.h>
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <sys/types.h>
#include <sys/un.h>
#include <unistd.h>

#define CAP (1 << 20)
#define TEAM "2U8YZJV343"

static char buf[CAP];

// The process on the other end of the socket must be Ferry Host, signed by this team (CODE-SET-7).
static int peer_is_ferry_host(int fd) {
#ifdef FERRY_HOOK_NO_PEER_CHECK
    (void)fd;
    return 1;
#else
    audit_token_t token;
    socklen_t len = sizeof token;
    if (getsockopt(fd, SOL_LOCAL, LOCAL_PEERTOKEN, &token, &len) != 0) return 0;
    CFDataRef tokenData = CFDataCreate(NULL, (const UInt8 *)&token, sizeof token);
    if (!tokenData) return 0;
    const void *keys[] = {kSecGuestAttributeAudit};
    const void *values[] = {tokenData};
    CFDictionaryRef attrs = CFDictionaryCreate(NULL, keys, values, 1, &kCFTypeDictionaryKeyCallBacks,
                                               &kCFTypeDictionaryValueCallBacks);
    CFRelease(tokenData);
    if (!attrs) return 0;
    SecCodeRef code = NULL;
    OSStatus st = SecCodeCopyGuestWithAttributes(NULL, attrs, kSecCSDefaultFlags, &code);
    CFRelease(attrs);
    if (st != errSecSuccess || !code) return 0;
    SecRequirementRef req = NULL;
    st = SecRequirementCreateWithString(
        CFSTR("identifier \"com.hatim.ferry.host\" and anchor apple generic and certificate leaf[subject.OU] = \"" TEAM "\""),
        kSecCSDefaultFlags, &req);
    int ok = 0;
    if (st == errSecSuccess && req) {
        ok = SecCodeCheckValidity(code, kSecCSDefaultFlags, req) == errSecSuccess;
        CFRelease(req);
    }
    CFRelease(code);
    return ok;
#endif
}

// Writes s into out as a JSON string body (no quotes), escaping what JSON needs. Returns the length written.
static size_t json_escape(const char *s, char *out, size_t cap) {
    size_t n = 0;
    for (; s && *s && n + 7 < cap; s++) {
        unsigned char c = (unsigned char)*s;
        if (c == '"' || c == '\\') { out[n++] = '\\'; out[n++] = (char)c; }
        else if (c < 0x20) n += (size_t)snprintf(out + n, cap - n, "\\u%04x", c);
        else out[n++] = (char)c;
    }
    out[n] = 0;
    return n;
}

static int write_all(int fd, const char *p, size_t n) {
    while (n > 0) {
        ssize_t w = write(fd, p, n);
        if (w < 0 && errno == EINTR) continue;
        if (w <= 0) return 0;
        p += w;
        n -= (size_t)w;
    }
    return 1;
}

/* MCP mode (lane rest, CODE-PROG-6): `ferry-hook <socket> mcp` is the stdio command of Ferry's `report_progress` MCP
 * server. It checks the peer as for hooks, sends one header line, then relays stdin to Ferry Host and Ferry Host's
 * answers to stdout until either side ends; Ferry Host speaks the protocol. No Ferry Host: it exits at once and Claude
 * Code lists the server as failed, while the session carries on. */
static int relay(int fd) {
    char header[2300], config[2048];
    json_escape(getenv("CLAUDE_CONFIG_DIR"), config, sizeof config);
    int hn = snprintf(header, sizeof header, "{\"v\":1,\"mode\":\"mcp\",\"config\":\"%s\",\"ppid\":%d}\n", config, (int)getppid());
    if (hn <= 0 || (size_t)hn >= sizeof header || !write_all(fd, header, (size_t)hn)) return 0;
    struct pollfd p[2] = {{0, POLLIN, 0}, {fd, POLLIN, 0}};
    int inOpen = 1;
    for (;;) {
        p[0].fd = inOpen ? 0 : -1;
        p[0].revents = p[1].revents = 0;
        int r = poll(p, 2, -1);
        if (r < 0) { if (errno == EINTR) continue; return 0; }
        if (inOpen && (p[0].revents & (POLLIN | POLLHUP))) {
            ssize_t n = read(0, buf, sizeof buf);
            if (n < 0 && errno == EINTR) continue;
            if (n <= 0) { inOpen = 0; shutdown(fd, SHUT_WR); }
            else if (!write_all(fd, buf, (size_t)n)) return 0;
        }
        if (p[1].revents & (POLLIN | POLLHUP | POLLERR)) {
            ssize_t n = read(fd, buf, sizeof buf);
            if (n < 0 && errno == EINTR) continue;
            if (n <= 0) return 0;
            if (!write_all(1, buf, (size_t)n)) return 0;
        }
    }
}

int main(int argc, char **argv) {
    if (argc < 3) return 0;
    if (strcmp(argv[2], "mcp") == 0) {
        int fd = socket(AF_UNIX, SOCK_STREAM, 0);
        if (fd < 0) return 0;
        struct sockaddr_un addr;
        memset(&addr, 0, sizeof addr);
        addr.sun_family = AF_UNIX;
        if (strlen(argv[1]) >= sizeof addr.sun_path) return 0;
        strncpy(addr.sun_path, argv[1], sizeof addr.sun_path - 1);
        int one = 1;
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, sizeof one);
        if (connect(fd, (struct sockaddr *)&addr, sizeof addr) != 0) return 0;
        if (!peer_is_ferry_host(fd)) return 0;
        return relay(fd);
    }
    int async = strcmp(argv[2], "async") == 0;

    size_t n = 0;
    ssize_t r;
    while (n < CAP && (r = read(0, buf + n, CAP - n)) != 0) {
        if (r < 0) {
            if (errno == EINTR) continue;
            return 0;
        }
        n += (size_t)r;
    }

    int fd = socket(AF_UNIX, SOCK_STREAM, 0);
    if (fd < 0) return 0;
    struct sockaddr_un addr;
    memset(&addr, 0, sizeof addr);
    addr.sun_family = AF_UNIX;
    if (strlen(argv[1]) >= sizeof addr.sun_path) return 0;
    strncpy(addr.sun_path, argv[1], sizeof addr.sun_path - 1);
    if (async) {
        struct timeval tv = {0, 200000};
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof tv);
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof tv);
    }
    int one = 1;
    setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, sizeof one);
    if (connect(fd, (struct sockaddr *)&addr, sizeof addr) != 0) return 0;
    if (!peer_is_ferry_host(fd)) return 0;

    // One header line: which account (the session's CLAUDE_CONFIG_DIR, empty for the plain ~/.claude) and the
    // Claude Code process that ran this hook, then the hook's JSON as Claude Code sent it.
    char config[2048];
    json_escape(getenv("CLAUDE_CONFIG_DIR"), config, sizeof config);
    char header[2300];
    int hn = snprintf(header, sizeof header, "{\"v\":1,\"mode\":\"%s\",\"config\":\"%s\",\"ppid\":%d}\n",
                      async ? "async" : "block", config, (int)getppid());
    if (hn <= 0 || (size_t)hn >= sizeof header) return 0;
    if (!write_all(fd, header, (size_t)hn) || !write_all(fd, buf, n)) return 0;
    shutdown(fd, SHUT_WR);
    if (async) return 0;

    n = 0;
    while (n < CAP && (r = read(fd, buf + n, CAP - n)) != 0) {
        if (r < 0) {
            if (errno == EINTR) continue;
            return 0;
        }
        n += (size_t)r;
    }
    if (n > 0) fwrite(buf, 1, n, stdout);
    return 0;
}
