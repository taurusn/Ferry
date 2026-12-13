#!/usr/bin/env python3
"""Ferry relay v0 (docs/design/away-relay.md, CONN-31).

Joins a phone and its Mac when they are on different networks. The Mac keeps one control connection here
(`HOST <secret>`); a phone arrives with `DIAL <dial id>`; the relay asks the Mac for a fresh connection (`OPEN <cid>`),
the Mac answers on a new connection with `ACCEPT <cid>`, and from then on the relay copies bytes both ways. Ferry's
Noise IK runs end to end inside, so everything copied here is ciphertext. Only Macs whose dial ID is in the allowlist
file may register. No packages; Python 3.11 or later.

    FERRY_RELAY_PORT   (default 47900)
    FERRY_RELAY_ALLOW  (default /data/allow.txt): one dial ID per line, `#` comments
    python3 ferry_relay.py dial <secret>   prints the dial ID for a Mac's secret
"""
from __future__ import annotations

import asyncio
import base64
import hashlib
import os
import secrets
import socket
import sys
import time

MAGIC = b"FERRY-RELAY/1 "
MAX_LINE = 256
PREAMBLE_TIMEOUT = 5.0
OPEN_TIMEOUT = 6.0
PING_EVERY = 20.0
HOST_SILENCE = 50.0
MAX_PAIRS = 32
MAX_WAITING = 16
CHUNK = 64 * 1024


def b64u(raw: bytes) -> str:
    return base64.urlsafe_b64encode(raw).rstrip(b"=").decode()


def unb64u(text: str) -> bytes:
    return base64.urlsafe_b64decode(text + "=" * (-len(text) % 4))


def dial_id(secret: bytes) -> str:
    """What phones dial: never enough to register as the Mac."""
    return b64u(hashlib.sha256(b"ferry-relay-dial/1" + secret).digest()[:16])


def log(*parts: object) -> None:
    print(time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()), *parts, flush=True)


def tune(writer: asyncio.StreamWriter) -> None:
    sock = writer.get_extra_info("socket")
    if sock is None:
        return
    try:
        sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        sock.setsockopt(socket.SOL_SOCKET, socket.SO_KEEPALIVE, 1)
    except OSError:
        pass


async def close(writer: asyncio.StreamWriter) -> None:
    try:
        writer.close()
        await asyncio.wait_for(writer.wait_closed(), 2)
    except Exception:
        pass


class Host:
    """One registered Mac."""

    def __init__(self, dial: str, reader: asyncio.StreamReader, writer: asyncio.StreamWriter):
        self.dial = dial
        self.reader = reader
        self.writer = writer
        self.waiting: dict[str, asyncio.Future] = {}
        self.pairs = 0
        self.gone = asyncio.Event()

    @property
    def short(self) -> str:
        return self.dial[:6]

    def send(self, line: str) -> None:
        if not self.writer.is_closing():
            self.writer.write(line.encode() + b"\n")


class Relay:
    def __init__(self, allow_path: str):
        self.allow_path = allow_path
        self.hosts: dict[str, Host] = {}
        self.opens: dict[str, Host] = {}  # cid -> host waiting for ACCEPT

    def allowed(self, dial: str) -> bool:
        try:
            with open(self.allow_path, encoding="utf-8") as f:
                return any(line.split("#", 1)[0].strip() == dial for line in f)
        except OSError:
            return False

    async def handle(self, reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
        tune(writer)
        try:
            line = await asyncio.wait_for(reader.readuntil(b"\n"), PREAMBLE_TIMEOUT)
        except Exception:
            await close(writer)
            return
        if len(line) > MAX_LINE or not line.startswith(MAGIC):
            await close(writer)
            return
        parts = line[len(MAGIC):].strip().decode("ascii", "replace").split(" ")
        if len(parts) != 2:
            await close(writer)
            return
        verb, arg = parts
        if verb == "HOST":
            await self.host(arg, reader, writer)
        elif verb == "DIAL":
            await self.dial(arg, reader, writer)
        elif verb == "ACCEPT":
            await self.accept(arg, reader, writer)
        else:
            await close(writer)

    async def host(self, secret_text: str, reader, writer) -> None:
        try:
            secret = unb64u(secret_text)
        except Exception:
            secret = b""
        if len(secret) != 32:
            writer.write(b"NO bad-secret\n")
            await close(writer)
            return
        dial = dial_id(secret)
        if not self.allowed(dial):
            log("host refused", dial[:6])
            writer.write(f"NO not-allowed {dial}\n".encode())
            await close(writer)
            return
        old = self.hosts.get(dial)
        if old is not None:
            log("host replaced", old.short)
            await close(old.writer)
        me = Host(dial, reader, writer)
        self.hosts[dial] = me
        me.send(f"OK {dial}")
        log("host up", me.short)
        pinger = asyncio.create_task(self.ping(me))
        try:
            while True:
                line = await asyncio.wait_for(reader.readuntil(b"\n"), HOST_SILENCE)
                if len(line) > MAX_LINE:
                    break
                if line.strip() == b"PING":
                    me.send("PONG")
        except Exception:
            pass
        finally:
            pinger.cancel()
            if self.hosts.get(dial) is me:
                del self.hosts[dial]
            for cid, fut in list(me.waiting.items()):
                self.opens.pop(cid, None)
                if not fut.done():
                    fut.cancel()
            me.gone.set()
            await close(writer)
            log("host down", me.short, "pairs", me.pairs)

    async def ping(self, me: Host) -> None:
        while True:
            await asyncio.sleep(PING_EVERY)
            me.send("PING")

    async def dial(self, dial: str, reader, writer) -> None:
        me = self.hosts.get(dial)
        if me is None or me.pairs >= MAX_PAIRS or len(me.waiting) >= MAX_WAITING:
            await close(writer)
            return
        cid = secrets.token_urlsafe(12)
        fut: asyncio.Future = asyncio.get_running_loop().create_future()
        me.waiting[cid] = fut
        self.opens[cid] = me
        me.send(f"OPEN {cid}")
        try:
            mac_reader, mac_writer, done = await asyncio.wait_for(fut, OPEN_TIMEOUT)
        except Exception:
            me.waiting.pop(cid, None)
            self.opens.pop(cid, None)
            await close(writer)
            return
        me.pairs += 1
        started = time.monotonic()
        up = down = -1
        try:
            up, down = await splice(reader, writer, mac_reader, mac_writer)
        finally:
            me.pairs -= 1
            if not done.done():
                done.set_result(None)
        log("pair end", me.short, f"up={up}", f"down={down}", f"secs={time.monotonic() - started:.0f}")

    async def accept(self, cid: str, reader, writer) -> None:
        me = self.opens.pop(cid, None)
        fut = me.waiting.pop(cid, None) if me else None
        if fut is None or fut.done():
            await close(writer)
            return
        done: asyncio.Future = asyncio.get_running_loop().create_future()
        fut.set_result((reader, writer, done))
        # The phone's handler copies the bytes; this one only keeps the connection's task alive until it ends.
        await done


async def pipe(reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> int:
    total = 0
    while True:
        data = await reader.read(CHUNK)
        if not data:
            return total
        total += len(data)
        writer.write(data)
        await writer.drain()


async def splice(ra, wa, rb, wb) -> tuple[int, int]:
    """Copies a to b and b to a until either side ends, then closes both."""
    t1 = asyncio.create_task(pipe(ra, wb))
    t2 = asyncio.create_task(pipe(rb, wa))
    await asyncio.wait({t1, t2}, return_when=asyncio.FIRST_COMPLETED)
    for t in (t1, t2):
        t.cancel()
    await close(wa)
    await close(wb)
    counts = []
    for t in (t1, t2):
        try:
            counts.append(t.result())
        except BaseException:
            counts.append(-1)
    return counts[0], counts[1]


async def serve(port: int, allow_path: str, host: str = "0.0.0.0") -> asyncio.base_events.Server:
    relay = Relay(allow_path)
    server = await asyncio.start_server(relay.handle, host, port)
    server.relay = relay  # for tests
    return server


async def main() -> None:
    port = int(os.environ.get("FERRY_RELAY_PORT", "47900"))
    allow = os.environ.get("FERRY_RELAY_ALLOW", "/data/allow.txt")
    server = await serve(port, allow)
    log("listening", port, "allow", allow)
    async with server:
        await server.serve_forever()


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "dial":
        print(dial_id(unb64u(sys.argv[2])))
    else:
        asyncio.run(main())
