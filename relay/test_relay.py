"""Run python3 -I relay/test_relay.py from the repository root.

The tests start a real relay on a loopback port and talk TCP to it.
"""
import asyncio
import os
import secrets
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ferry_relay as fr  # noqa: E402

MAGIC = b"FERRY-RELAY/1 "


class RelayTests(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        self.secret = secrets.token_bytes(32)
        self.dial = fr.dial_id(self.secret)
        self.allow = tempfile.NamedTemporaryFile("w", delete=False, suffix=".txt")
        self.allow.write("# test\n" + self.dial + "\n")
        self.allow.close()
        self.server = await fr.serve(0, self.allow.name, host="127.0.0.1")
        self.port = self.server.sockets[0].getsockname()[1]

    async def asyncTearDown(self):
        self.server.close()
        os.unlink(self.allow.name)

    async def open(self, line: bytes, extra: bytes = b""):
        r, w = await asyncio.open_connection("127.0.0.1", self.port)
        self.addAsyncCleanup(w.wait_closed)
        self.addCleanup(w.close)
        w.write(MAGIC + line + b"\n" + extra)
        await w.drain()
        return r, w

    async def register(self, secret=None):
        r, w = await self.open(b"HOST " + fr.b64u(secret or self.secret).encode())
        answer = await asyncio.wait_for(r.readline(), 2)
        return r, w, answer

    async def test_dial_id_is_not_the_secret(self):
        self.assertEqual(len(fr.unb64u(self.dial)), 16)
        self.assertNotIn(self.dial, fr.b64u(self.secret))

    async def test_host_registers(self):
        _, w, answer = await self.register()
        self.assertEqual(answer, f"OK {self.dial}\n".encode())
        w.close()

    async def test_unlisted_host_refused_with_its_dial(self):
        other = secrets.token_bytes(32)
        r, w, answer = await self.register(other)
        self.assertEqual(answer, f"NO not-allowed {fr.dial_id(other)}\n".encode())
        self.assertEqual(await asyncio.wait_for(r.read(), 2), b"")

    async def test_bad_secret_refused(self):
        r, w = await self.open(b"HOST abc")
        self.assertEqual(await asyncio.wait_for(r.readline(), 2), b"NO bad-secret\n")

    async def test_dial_unknown_closes(self):
        r, w = await self.open(b"DIAL " + fr.b64u(secrets.token_bytes(16)).encode(), b"noise1")
        self.assertEqual(await asyncio.wait_for(r.read(), 2), b"")

    async def test_garbage_closes(self):
        r, w = await self.open(b"HELLO there")
        self.assertEqual(await asyncio.wait_for(r.read(), 2), b"")

    async def test_full_join_carries_bytes_both_ways(self):
        hr, hw, _ = await self.register()
        # The phone sends its first Noise bytes right behind the DIAL line, before anyone answers.
        pr, pw = await self.open(b"DIAL " + self.dial.encode(), b"msg1-from-phone")
        open_line = await asyncio.wait_for(hr.readline(), 2)
        self.assertTrue(open_line.startswith(b"OPEN "))
        cid = open_line.split()[1]
        mr, mw = await self.open(b"ACCEPT " + cid)
        self.assertEqual(await asyncio.wait_for(mr.readexactly(15), 2), b"msg1-from-phone")
        mw.write(b"msg2-from-mac")
        await mw.drain()
        self.assertEqual(await asyncio.wait_for(pr.readexactly(13), 2), b"msg2-from-mac")
        big = secrets.token_bytes(3 * 1024 * 1024)
        pw.write(big)
        await pw.drain()
        self.assertEqual(await asyncio.wait_for(mr.readexactly(len(big)), 5), big)
        # The phone leaves: the Mac's side closes too.
        pw.close()
        self.assertEqual(await asyncio.wait_for(mr.read(), 2), b"")
        hw.close()

    async def test_accept_unknown_closes(self):
        await self.register()
        r, w = await self.open(b"ACCEPT nope")
        self.assertEqual(await asyncio.wait_for(r.read(), 2), b"")

    async def test_accept_is_single_use(self):
        hr, hw, _ = await self.register()
        await self.open(b"DIAL " + self.dial.encode())
        cid = (await asyncio.wait_for(hr.readline(), 2)).split()[1]
        await self.open(b"ACCEPT " + cid)
        r2, _ = await self.open(b"ACCEPT " + cid)
        self.assertEqual(await asyncio.wait_for(r2.read(), 2), b"")

    async def test_unanswered_open_closes_phone(self):
        old = fr.OPEN_TIMEOUT
        fr.OPEN_TIMEOUT = 0.3
        try:
            hr, hw, _ = await self.register()
            pr, pw = await self.open(b"DIAL " + self.dial.encode())
            self.assertEqual(await asyncio.wait_for(pr.read(), 2), b"")
        finally:
            fr.OPEN_TIMEOUT = old

    async def test_new_host_replaces_old(self):
        r1, w1, _ = await self.register()
        r2, w2, a2 = await self.register()
        self.assertTrue(a2.startswith(b"OK "))
        self.assertEqual(await asyncio.wait_for(r1.read(), 2), b"")
        # Dials go to the new one.
        await self.open(b"DIAL " + self.dial.encode())
        self.assertTrue((await asyncio.wait_for(r2.readline(), 2)).startswith(b"OPEN "))

    async def test_host_gone_drops_dials(self):
        hr, hw, _ = await self.register()
        hw.close()
        await asyncio.sleep(0.2)
        r, w = await self.open(b"DIAL " + self.dial.encode())
        self.assertEqual(await asyncio.wait_for(r.read(), 2), b"")

    async def test_ping_pong(self):
        hr, hw, _ = await self.register()
        hw.write(b"PING\n")
        await hw.drain()
        self.assertEqual(await asyncio.wait_for(hr.readline(), 2), b"PONG\n")

    async def test_long_preamble_closes(self):
        r, w = await self.open(b"DIAL " + b"x" * 400)
        self.assertEqual(await asyncio.wait_for(r.read(), 2), b"")


if __name__ == "__main__":
    unittest.main()
