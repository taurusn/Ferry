"""Prints the phone terminal's text (its accessibility value, which is the emulator's screen) from idb describe-all JSON on stdin."""
import json
import sys

for e in json.load(sys.stdin):
    f = e.get("frame") or {}
    if e.get("AXLabel") == "Terminal" and f.get("height", 0) > 100:
        print(e.get("AXValue") or "")
