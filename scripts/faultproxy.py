#!/usr/bin/env python3
"""Fault relay for connection tests: sits between the simulator and Ferry Host and breaks the link on command.

    python3 scripts/faultproxy.py [--listen 47901,47903] [--target 127.0.0.1:47800] [--control 47902]

Each listen port is a separate route with its own state, so one route can freeze while the other keeps passing.
Point the simulator at it with the Debug launch argument `-FerryTestEndpoint 127.0.0.1:47901,127.0.0.1:47903`, then
send one-line commands to the control port (`echo freeze 47901 | nc 127.0.0.1 47902`); without a port a command
applies to every route:

    pass [port]     forward everything (the start state)
    freeze [port]   stop moving bytes both ways on open and new connections, sockets stay open (a silent dead link)
    cut [port]      close every open connection at once with a reset (a hard drop)
    refuse [port]   stop listening, so new connections are refused (the Mac has gone)
    accept [port]   listen again
    status          the state of each route

Every event is printed with the kernel uptime (CLOCK_UPTIME_RAW), the clock the phone's connection log uses.
"""
import argparse
import asyncio
import socket
import struct
import time


def now() -> str:
    return f"{time.clock_gettime(time.CLOCK_UPTIME_RAW):.3f}"


def log(msg: str) -> None:
    print(f"{now()} {msg}", flush=True)


class Route:
    def __init__(self, port: int, target: tuple[str, int]):
        self.port = port
        self.target = target
        self.frozen = False
        self.links: set[tuple[asyncio.StreamWriter, asyncio.StreamWriter]] = set()
        self.server: asyncio.base_events.Server | None = None
        self.count = 0

    async def start_listening(self) -> None:
        if self.server is None:
            self.server = await asyncio.start_server(self.handle, "127.0.0.1", self.port)
            log(f"route {self.port} listening -> {self.target[0]}:{self.target[1]}")

    def stop_listening(self) -> None:
        if self.server is not None:
            # close() alone: wait_closed() would also wait for the open links, which `cut` ends.
            self.server.close()
            self.server = None
            log(f"route {self.port} refusing")

    async def pump(self, reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
        try:
            while True:
                data = await reader.read(65536)
                if not data:
                    break
                while self.frozen:
                    await asyncio.sleep(0.01)
                writer.write(data)
                await writer.drain()
        except (ConnectionError, OSError):
            pass
        finally:
            # A frozen route stays silent: the far end's close is held back too, like a link that carries nothing.
            while self.frozen:
                await asyncio.sleep(0.01)
            try:
                writer.close()
            except Exception:
                pass

    async def handle(self, creader: asyncio.StreamReader, cwriter: asyncio.StreamWriter) -> None:
        self.count += 1
        n = self.count
        log(f"route {self.port} conn {n} accepted")
        try:
            ureader, uwriter = await asyncio.open_connection(*self.target)
        except OSError as e:
            log(f"route {self.port} conn {n} upstream failed: {e}")
            cwriter.close()
            return
        pair = (cwriter, uwriter)
        self.links.add(pair)
        await asyncio.gather(self.pump(creader, uwriter), self.pump(ureader, cwriter))
        self.links.discard(pair)
        log(f"route {self.port} conn {n} closed")

    def cut(self) -> None:
        for a, b in list(self.links):
            for w in (a, b):
                sock = w.get_extra_info("socket")
                try:
                    sock.setsockopt(socket.SOL_SOCKET, socket.SO_LINGER, struct.pack("ii", 1, 0))
                except Exception:
                    pass
                w.close()
        log(f"route {self.port} cut {len(self.links)} links")


class Relay:
    def __init__(self, ports: list[int], target: tuple[str, int]):
        self.routes = {p: Route(p, target) for p in ports}

    async def control(self, reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
        line = (await reader.readline()).decode().strip()
        parts = line.split()
        cmd = parts[0] if parts else ""
        targets = [self.routes[int(parts[1])]] if len(parts) > 1 and int(parts[1]) in self.routes else list(self.routes.values())
        reply = "ok"
        for r in targets:
            if cmd == "pass":
                r.frozen = False
            elif cmd == "freeze":
                r.frozen = True
            elif cmd == "cut":
                r.cut()
            elif cmd == "refuse":
                r.stop_listening()
            elif cmd == "accept":
                await r.start_listening()
        if cmd == "status":
            reply = " ".join(f"{r.port}:frozen={r.frozen},listening={r.server is not None},links={len(r.links)}" for r in self.routes.values())
        elif cmd not in ("pass", "freeze", "cut", "refuse", "accept"):
            reply = f"unknown: {line}"
        log(f"control {line} -> {reply}")
        writer.write((reply + "\n").encode())
        await writer.drain()
        writer.close()


async def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--listen", default="47901,47903")
    ap.add_argument("--target", default="127.0.0.1:47800")
    ap.add_argument("--control", type=int, default=47902)
    a = ap.parse_args()
    host, port = a.target.rsplit(":", 1)
    relay = Relay([int(p) for p in a.listen.split(",")], (host, int(port)))
    for r in relay.routes.values():
        await r.start_listening()
    ctl = await asyncio.start_server(relay.control, "127.0.0.1", a.control)
    async with ctl:
        await ctl.serve_forever()


if __name__ == "__main__":
    asyncio.run(main())
