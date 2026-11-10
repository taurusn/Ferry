"""Lane c4: one safe tap on the simulator phone by accessibility label, with a screenshot before it.
Closes Ferry's Mac keyboard first if Follow focus opened it (keys there would go to the Mac's front app).
Usage: python3 -I docs/lanes/c4/tap.py <label> [contains] [nth]     (label "-" only closes the Mac keyboard)
       python3 -I docs/lanes/c4/tap.py --list [filter]              (prints labels and frames)"""
import json
import pathlib
import subprocess
import sys
import time

SIM = "0D2AF19A-F817-4291-A412-58FBC04C1EA7"
IDB = str(pathlib.Path.home() / ".local/bin/idb")
OUT = pathlib.Path("/Users/hatim/Desktop/ferry/build/code-c4/taps")
OUT.mkdir(parents=True, exist_ok=True)


def elements():
    q = subprocess.run([IDB, "ui", "describe-all", "--udid", SIM], capture_output=True, text=True, timeout=60)
    return json.loads(q.stdout or "[]")


def tap_frame(f):
    subprocess.run([IDB, "ui", "tap", "--udid", SIM, str(int(f["x"] + f["width"] / 2)), str(int(f["y"] + f["height"] / 2))], check=True)


def keyboard_open(els):
    return any((e.get("AXLabel") or "") == "Close the keyboard" or (e.get("AXLabel") or "").startswith("Typing into") for e in els)


def main():
    if sys.argv[1] == "--list":
        flt = sys.argv[2] if len(sys.argv) > 2 else ""
        for e in elements():
            l = e.get("AXLabel") or ""
            if flt in l:
                print(repr(l)[:140], e.get("frame"))
        return
    label = sys.argv[1]
    contains = len(sys.argv) > 2 and sys.argv[2] == "contains"
    nth = int(sys.argv[3]) if len(sys.argv) > 3 else 0
    stamp = time.strftime("%H%M%S")
    subprocess.run(["xcrun", "simctl", "io", SIM, "screenshot", str(OUT / f"{stamp}-before-{label[:30].replace('/', '_')}.png")], capture_output=True)
    els = elements()
    if keyboard_open(els):
        k = next((e for e in els if (e.get("AXLabel") or "") == "Close the keyboard"), None)
        if k:
            tap_frame(k["frame"])
            print("closed Ferry's Mac keyboard first")
            time.sleep(1.2)
            els = elements()
        if keyboard_open(els):
            raise SystemExit("Ferry's Mac keyboard is still open: no tap")
    if label == "-":
        return
    hits = [e for e in els if ((label in (e.get("AXLabel") or "")) if contains else (e.get("AXLabel") or "") == label)]
    if len(hits) <= nth:
        raise SystemExit(f"no element {label!r}")
    tap_frame(hits[nth]["frame"])
    print(f"tapped {hits[nth].get('AXLabel')!r}")


if __name__ == "__main__":
    main()
