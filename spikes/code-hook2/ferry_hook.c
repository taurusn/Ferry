// Prototype of Ferry's hook helper (PRD-code CODE-SET-3, 7, 9), for spikes S2, S3 and S7.
// Usage, as an exec-form command hook:  ferry-hook <socket-path> block|async
// Reads the hook's JSON from stdin (capped at 1 MB), connects to Ferry Host's Unix socket, sends it,
// and in block mode prints the host's reply to stdout. When there is no socket, or anything fails,
// it prints nothing and exits 0, so Claude Code carries on as if Ferry were not there. It never
// exits 2. In async mode it gives up after 200 ms and never waits for a reply.
// (The real helper also checks the host's code signature; the spike does not.)
// Build: clang -O2 -o build/ferry-hook ferry_hook.c
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <sys/un.h>
#include <unistd.h>

#define CAP (1 << 20)

int main(int argc, char **argv) {
    if (argc < 3) return 0;
    int async = strcmp(argv[2], "async") == 0;
    static char buf[CAP];
    size_t n = 0;
    ssize_t r;
    while (n < CAP && (r = read(0, buf + n, CAP - n)) > 0) n += (size_t)r;

    int fd = socket(AF_UNIX, SOCK_STREAM, 0);
    if (fd < 0) return 0;
    struct sockaddr_un addr = {0};
    addr.sun_family = AF_UNIX;
    strncpy(addr.sun_path, argv[1], sizeof(addr.sun_path) - 1);
    if (async) {
        struct timeval tv = {0, 200000};
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof tv);
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof tv);
    }
    if (connect(fd, (struct sockaddr *)&addr, sizeof addr) != 0) return 0;
    size_t sent = 0;
    while (sent < n) {
        ssize_t w = write(fd, buf + sent, n - sent);
        if (w <= 0) return 0;
        sent += (size_t)w;
    }
    shutdown(fd, SHUT_WR);
    if (async) return 0;
    n = 0;
    while (n < CAP && (r = read(fd, buf + n, CAP - n)) > 0) n += (size_t)r;
    if (n > 0) fwrite(buf, 1, n, stdout);
    return 0;
}
