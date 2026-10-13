#!/usr/bin/env python3
"""Connection bench: times the cases in docs/design/connection-1.1.md on the simulator against the real Ferry Host.

    python3 scripts/connbench.py [--trials 5] [--cases cold,freeze,cut,hostback,switch,blip]

Needs: a Debug Ferry Host running from `make host` (this script restarts it for `hostback`), the simulator app
installed and paired with it, and `scripts/faultproxy.py` running on its default ports. Reads the phone's
`connection.log` from the simulator container and `~/Library/Logs/Ferry Host.log`. Every time is wall clock on this
Mac, so both logs compare directly. Prints one line per trial and a summary per case.
"""
import argparse
import datetime as dt
import json
import os
import socket
import statistics
import subprocess
import time

SIM = "0D2AF19A-F817-4291-A412-58FBC04C1EA7"
APP = "com.hatim.ferry"
HOST_LOG = os.path.expanduser("~/Library/Logs/Ferry Host.log")
HOST_BIN = "build/DerivedData/Build/Products/Debug/Ferry Host.app/Contents/MacOS/Ferry Host"
RELAY = ["-FerryTestEndpoint", "127.0.0.1:47901"]
RELAY2 = ["-FerryTestEndpoint", "127.0.0.1:47901,127.0.0.1:47903"]
STALE = "198.51.100.7"  # TEST-NET-2: routed nowhere, so a connect hangs like a stale home address


def sh(*args: str, check: bool = True) -> str:
    return subprocess.run(args, check=check, capture_output=True, text=True).stdout.strip()


def container() -> str:
    return sh("xcrun", "simctl", "get_app_container", SIM, APP, "data")


def phone_log() -> str:
    return os.path.join(container(), "Library/Application Support/connection.log")


def macs_json() -> str:
    return os.path.join(container(), "Library/Application Support/macs.json")


def stamp(line: str) -> float:
    return dt.datetime.fromisoformat(line.split(" ", 1)[0]).timestamp()


def lines_after(path: str, t0: float) -> list[str]:
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            out = []
            for line in f:
                try:
                    if stamp(line) >= t0:
                        out.append(line.rstrip("\n"))
                except ValueError:
                    pass
            return out
    except FileNotFoundError:
        return []


def wait_for(path: str, t0: float, needle: str, timeout: float) -> float | None:
    end = time.time() + timeout
    while time.time() < end:
        for line in lines_after(path, t0):
            if needle in line:
                return stamp(line)
        time.sleep(0.02)
    return None


def relay(cmd: str) -> None:
    with socket.create_connection(("127.0.0.1", 47902), timeout=2) as s:
        s.sendall((cmd + "\n").encode())
        s.recv(100)


def launch(*args: str, terminate: bool = False) -> None:
    cmd = ["xcrun", "simctl", "launch"] + (["--terminate-running-process"] if terminate else []) + [SIM, APP, *args]
    sh(*cmd)


def terminate() -> None:
    sh("xcrun", "simctl", "terminate", SIM, APP, check=False)


def set_saved_addresses(addresses: list[str]) -> None:
    path = macs_json()
    with open(path) as f:
        macs = json.load(f)
    for m in macs:
        m["addresses"] = addresses
        # Saved routes (CONN-17) would bring back the real address; without them the app migrates `addresses`.
        m.pop("routes", None)
    with open(path, "w") as f:
        json.dump(macs, f)


def connected_fresh(timeout: float = 8, args: list[str] = RELAY) -> None:
    """Brings the app up through the relay and waits until it is connected."""
    relay("pass")
    t0 = time.time()
    launch(*args, terminate=True)
    if wait_for(phone_log(), t0, "welcome", timeout) is None:
        raise SystemExit("phone did not connect through the relay")
    time.sleep(1.5)


# Cases. Each returns seconds (or None for "never within the timeout") and a note.

def case_cold() -> tuple[float | None, str]:
    terminate()
    set_saved_addresses([STALE])
    t0 = time.time()
    launch(terminate=True)
    t = wait_for(phone_log(), t0, "welcome", 10)
    lines = lines_after(phone_log(), t0)
    opens = [l for l in lines if " open " in l]
    # The launch itself (simctl spawning the app) is not Ferry's; show the connector's own share too.
    inner = f" race->welcome={t - stamp(opens[0]):.3f}s" if (t and opens) else ""
    return (t - t0 if t else None), f"opens={len(opens)}{inner}"


def case_freeze() -> tuple[float | None, str]:
    """One route, frozen: the phone must say Reconnecting by itself, and pick the old link up again when it speaks."""
    connected_fresh()
    t0 = time.time()
    relay("freeze")
    # Noticed = the phone declares the link dead (the label says Reconnecting), or drops it.
    t = None
    end = time.time() + 12
    while time.time() < end and t is None:
        for line in lines_after(phone_log(), t0):
            if (" live " in line and " dead " in line) or " closed " in line:
                t = stamp(line)
                break
        time.sleep(0.02)
    time.sleep(0.5)
    t1 = time.time()
    relay("pass")
    back = wait_for(phone_log(), t1, " recovered ", 4) or wait_for(phone_log(), t1, " welcome ", 4)
    note = f"noticed; back {back - t1:.3f}s after the link spoke" if back else "noticed; did not come back"
    return (t - t0 if t else None), note


def case_blip() -> tuple[float | None, str]:
    """A 0.6 s freeze must not cause a reconnect."""
    connected_fresh()
    t0 = time.time()
    relay("freeze")
    time.sleep(0.6)
    relay("pass")
    time.sleep(2.5)
    reconnects = [l for l in lines_after(phone_log(), t0) if " open " in l]
    return (0.0 if not reconnects else 1.0), f"reopens={len(reconnects)} (0 is the goal)"


def case_swap() -> tuple[float | None, str]:
    """Two routes; the one in use freezes while the other works: the session must move to it by itself."""
    connected_fresh(args=RELAY2)
    used = [l for l in lines_after(phone_log(), time.time() - 10) if " secure " in l]
    port = "47903" if used and "via=test1" in used[-1] else "47901"
    t0 = time.time()
    relay(f"freeze {port}")
    t = wait_for(phone_log(), t0, " welcome ", 8)
    hellos = [l for l in lines_after(HOST_LOG, t0) if "session hello" in l]
    swaps = [l for l in lines_after(phone_log(), t0) if " swap " in l]
    relay("pass")
    return (t - t0 if t else None), f"freeze->welcome on the other route; swaps={len(swaps)} new host sessions={len(hellos)} (1 and 1)"


def case_cut() -> tuple[float | None, str]:
    connected_fresh()
    t0 = time.time()
    relay("cut")
    t = wait_for(phone_log(), t0, "welcome", 10)
    return (t - t0 if t else None), "cut->welcome"


def case_hostback() -> tuple[float | None, str]:
    terminate()
    set_saved_addresses([STALE])
    t0 = time.time()
    launch(terminate=True)
    if wait_for(phone_log(), t0, "welcome", 10) is None:
        return None, "no first connection"
    time.sleep(1)
    sh("pkill", "-f", "Ferry Host.app/Contents/MacOS/Ferry Host", check=False)
    time.sleep(5)
    t1 = time.time()
    env = dict(os.environ, FERRY_TEST_HOOKS="1")
    subprocess.Popen([HOST_BIN], stdout=open("build/logs/host-stdout.log", "a"), stderr=subprocess.STDOUT, env=env)
    adv = wait_for(HOST_LOG, t1, "advertising advertising", 10)
    t = wait_for(phone_log(), t1, "welcome", 12)
    if not (adv and t):
        return None, "host or phone did not come back"
    return t - adv, "advertising->welcome"


def case_switch() -> tuple[float | None, str]:
    connected_fresh()
    t0 = time.time()
    sh("xcrun", "simctl", "launch", SIM, "com.apple.Preferences")
    time.sleep(3)
    t1 = time.time()
    launch(*RELAY)
    time.sleep(2)
    hellos = [l for l in lines_after(HOST_LOG, t0) if "session hello" in l]
    active = wait_for(phone_log(), t1, "phase active", 3)
    welcome = wait_for(phone_log(), t1, "welcome", 3)
    resumed = [l for l in lines_after(phone_log(), t1) if " resumed " in l]
    if resumed and active:
        return max(0.0, stamp(resumed[0]) - active), f"new host sessions={len(hellos)} (1 by design: no background grace, CONN-18 cut)"
    return ((welcome - active) if (welcome and active) else None), f"new host sessions={len(hellos)} (1 by design: no background grace, CONN-18 cut)"


def case_oneshot() -> tuple[float | None, str]:
    """Siri's path with the app not connected and a stale first address: the one-shot races its own routes."""
    terminate()
    set_saved_addresses([STALE])
    t0 = time.time()
    # In this mode the app never connects by itself, so the one-shot starts cold: the stale route and its own browser.
    launch("-FerryTestOneShot", terminate=True)
    t = wait_for(phone_log(), t0, "oneshot result", 8)
    line = next((l for l in lines_after(phone_log(), t0) if "oneshot result" in l), "")
    ok = " ok " in line
    took = line.split("after=")[1].split("ms")[0] if "after=" in line else "?"
    return (float(took) / 1000 if ok and took != "?" else None), line.split(" ", 2)[-1] if line else "no result"


CASES = {"cold": case_cold, "freeze": case_freeze, "swap": case_swap, "blip": case_blip, "cut": case_cut,
         "hostback": case_hostback, "switch": case_switch, "oneshot": case_oneshot}


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--trials", type=int, default=5)
    ap.add_argument("--cases", default="cold,freeze,swap,blip,cut,hostback,switch,oneshot")
    a = ap.parse_args()
    os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    summary = []
    for name in a.cases.split(","):
        results = []
        for i in range(a.trials):
            v, note = CASES[name]()
            results.append(v)
            print(f"{name} #{i + 1}: {'never' if v is None else f'{v:.3f}s'} {note}", flush=True)
        got = [r for r in results if r is not None]
        med = f"{statistics.median(got):.3f}s" if got else "-"
        worst = "never" if None in results else (f"{max(got):.3f}s" if got else "-")
        summary.append(f"{name:9} median {med:>8}  worst {worst:>8}  ({len(got)}/{len(results)} finished)")
    terminate()
    print("\n" + "\n".join(summary))


if __name__ == "__main__":
    main()
