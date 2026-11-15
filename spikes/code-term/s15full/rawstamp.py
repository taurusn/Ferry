"""Runs inside the S15-full test window: puts its terminal in raw mode and stamps every read from it with
CLOCK_UPTIME_RAW (the same clock Ferry Host's channel reads), one line per read: "<ns> <hex>". A 'q' ends it.
Usage (typed into the test window only): python3 -I rawstamp.py <out-file>"""
import os, sys, termios, time, tty
out = open(sys.argv[1], "w", buffering=1)
fd = 0
old = termios.tcgetattr(fd)
tty.setraw(fd)
try:
    print("RAWSTAMP READY", end="\r\n", flush=True)
    while True:
        d = os.read(fd, 4096)
        t = time.clock_gettime_ns(time.CLOCK_UPTIME_RAW)
        out.write(f"{t} {d.hex()}\n")
        if b"q" in d or not d:
            break
finally:
    termios.tcsetattr(fd, termios.TCSADRAIN, old)
