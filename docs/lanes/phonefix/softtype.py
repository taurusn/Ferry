#!/usr/bin/env python3
"""Lane phonefix: types text on the simulator by tapping the iOS software keyboard's keys (idb taps only).

`idb ui text` sends hardware key events, which put iOS in hardware-keyboard mode and hide the software keyboard;
tapping the keys keeps it on screen, as a person's thumb does.
Usage: softtype.py "<text>"   letters and spaces only; iOS capitalises the first letter itself.
"""
import json
import subprocess
import sys
import time

UDID = "0D2AF19A-F817-4291-A412-58FBC04C1EA7"
IDB = "/Users/hatim/.local/bin/idb"


def keys():
    out = subprocess.run([IDB, "ui", "describe-all", "--udid", UDID], capture_output=True, text=True, check=True).stdout
    found = {}
    for e in json.loads(out):
        label = e.get("AXLabel")
        f = e.get("frame") or {}
        if e.get("type") == "Button" and label is not None and len(label) == 1 and f.get("height", 0) >= 40:
            found[label.lower()] = (f["x"] + f["width"] / 2, f["y"] + f["height"] / 2)
    return found


def main():
    k = keys()
    if " " not in k:
        sys.exit("softtype: the software keyboard is not on screen")
    for ch in sys.argv[1].lower():
        if ch not in k:
            sys.exit(f"softtype: no key for {ch!r}")
        x, y = k[ch]
        subprocess.run([IDB, "ui", "tap", "--udid", UDID, str(int(round(x))), str(int(round(y)))], check=True)
        time.sleep(0.08)


if __name__ == "__main__":
    main()
