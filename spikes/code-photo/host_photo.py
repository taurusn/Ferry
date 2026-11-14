"""Lane threads, T1 exit test on the Mac side: photos into a real Haiku session through the Debug Ferry Host.

Drives the test hooks (`code-photo:` keeps a JPEG as a phone's `codePhoto` would; `code-say:` is the phone's reply),
which call the same code a phone's commands reach. Witnesses are independent of Ferry: the session's transcript (an
image block per photo, the words without placeholders) and Claude's own answer naming a phrase only the picture holds.
Also: the photo folder is owner-only, a missing photo is refused, a non-JPEG is refused.

Haiku only, HUMAIN, ~/Desktop/.ferry-photo with only its local settings (FERRY_TEST_CLAUDE_ARGS from
spikes/code-c2/host.sh). The session is stopped and removed at the end.
Run (Debug host with test hooks running): python3 -I spikes/code-photo/host_photo.py
"""
import json
import os
import pathlib
import stat
import subprocess
import sys
import time
import uuid

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "code-c2"))
import c2  # noqa: E402

OUT = HERE / "out" / "host"
OUT.mkdir(parents=True, exist_ok=True)
WS = c2.HOME / "Desktop/.ferry-photo"
PICS = OUT / "pics"
PHOTOS = c2.SUPPORT / "photos"


def render(phrase, name, w=1600, h=1200):
    PICS.mkdir(exist_ok=True)
    p = PICS / f"{name}.jpg"
    subprocess.run(["swift", str(HERE / "render.swift"), phrase, str(p), str(w), str(h)], capture_output=True, timeout=180)
    return p


def user_lines_after(tp, start):
    out = []
    with open(tp, "rb") as f:
        f.seek(start)
        for line in f.read().splitlines():
            try:
                d = json.loads(line)
            except Exception:  # noqa: BLE001
                continue
            if d.get("type") == "user" and not d.get("isMeta"):
                c = (d.get("message") or {}).get("content")
                if isinstance(c, list):
                    out.append({"text": " ".join(x.get("text", "") for x in c if x.get("type") == "text"),
                                "images": sum(1 for x in c if x.get("type") == "image")})
                elif isinstance(c, str):
                    out.append({"text": c, "images": 0})
    return out


def said_after(tp, start):
    out = []
    with open(tp, "rb") as f:
        f.seek(start)
        for line in f.read().splitlines():
            try:
                d = json.loads(line)
            except Exception:  # noqa: BLE001
                continue
            if d.get("type") == "assistant":
                out += [c["text"] for c in (d.get("message") or {}).get("content") or [] if c.get("type") == "text"]
    return out


def main():
    WS.mkdir(exist_ok=True)
    log = c2.Log(OUT / "events.log")
    checks = {}

    def check(name, ok, detail=""):
        checks[name] = {"ok": bool(ok), "detail": str(detail)[:600]}
        log(f"CHECK {name}: {'PASS' if ok else 'FAIL'} {str(detail)[:300]}")

    if not c2.wait_host(log):
        log("the test host does not answer hooks")
        return
    r = c2.hook(log, "code-new", {"account": c2.HUMAIN, "folder": str(WS), "prompt": "Reply with the single word ready. Use no tools in this session.",
                                 "name": "ferry-photo-host", "model": "haiku", "care": "askFirst"}, timeout=70)
    st = (r or {}).get("value", {}).get("codeStarted", {}).get("_0") or {}
    sid = (st.get("session") or {}).get("sessionID")
    bg = st.get("backgroundID")
    check("a Haiku session started", sid and bg, json.dumps(r)[:200])
    if not sid:
        return
    ref = c2.ref(c2.HUMAIN, sid)
    try:
        c2.wait_until(lambda: (c2.agent(c2.HUMAIN, sid) or {}).get("status") == "idle", 60, 1.5)
        tp = c2.transcript(c2.HUMAIN, sid)

        # (a) one photo and words
        pa = render("PLUM HERON 731", "a")
        ida = str(uuid.uuid4()).upper()
        r = c2.hook(log, "code-photo", {"id": ida, "file": str(pa)}, timeout=20)
        check("a: the Mac keeps the photo", (r or {}).get("value") is not None and "done" in json.dumps(r), json.dumps(r))
        kept = PHOTOS / f"{ida.lower()}.jpg"
        mode_dir = stat.S_IMODE(os.stat(PHOTOS).st_mode) if PHOTOS.exists() else None
        mode_file = stat.S_IMODE(os.stat(kept).st_mode) if kept.exists() else None
        check("a: folder 700 and file 600, outside any project", mode_dir == 0o700 and mode_file == 0o600, f"{oct(mode_dir or 0)} {oct(mode_file or 0)} {kept}")
        mark = tp.stat().st_size
        t0 = time.monotonic()
        r = c2.hook(log, "code-say", {"session": ref, "text": "What words are written large in this picture? Answer with just those words. Use no tools.", "photos": [ida]}, timeout=60)
        check("a: the reply is delivered", json.dumps(r).find("delivered") >= 0, f"{json.dumps(r)} in {time.monotonic() - t0:.1f} s")
        c2.wait_until(lambda: (c2.agent(c2.HUMAIN, sid) or {}).get("status") == "idle" and said_after(tp, mark), 60, 1.5)
        u = user_lines_after(tp, mark)
        check("a: the transcript's prompt holds one image and the words", any(x["images"] == 1 and "What words are written large" in x["text"] for x in u), u)
        said = said_after(tp, mark)
        check("a: Claude names the phrase only the picture holds", any("plum heron 731" in s.lower() for s in said), said)

        # (b) a photo alone, no words
        pb = render("SAGE BISON 52", "b")
        idb = str(uuid.uuid4()).upper()
        c2.hook(log, "code-photo", {"id": idb, "file": str(pb)}, timeout=20)
        mark = tp.stat().st_size
        r = c2.hook(log, "code-say", {"session": ref, "text": "", "photos": [idb]}, timeout=60)
        check("b: a photo with no words is delivered", json.dumps(r).find("delivered") >= 0, json.dumps(r))
        c2.wait_until(lambda: (c2.agent(c2.HUMAIN, sid) or {}).get("status") == "idle" and said_after(tp, mark), 60, 1.5)
        u = user_lines_after(tp, mark)
        check("b: the prompt holds the image", any(x["images"] == 1 for x in u), u)
        said = said_after(tp, mark)
        check("b: Claude saw it (names the phrase)", any("sage bison" in s.lower() for s in said), said)

        # (c) two photos
        pc1, pc2 = render("LIME OTTER 19", "c1"), render("ROSE FINCH 846", "c2")
        idc1, idc2 = str(uuid.uuid4()).upper(), str(uuid.uuid4()).upper()
        c2.hook(log, "code-photo", {"id": idc1, "file": str(pc1)}, timeout=20)
        c2.hook(log, "code-photo", {"id": idc2, "file": str(pc2)}, timeout=20)
        mark = tp.stat().st_size
        r = c2.hook(log, "code-say", {"session": ref, "text": "What words are written large in each picture, in order? One line each. Use no tools.", "photos": [idc1, idc2]}, timeout=60)
        check("c: two photos are delivered", json.dumps(r).find("delivered") >= 0, json.dumps(r))
        c2.wait_until(lambda: (c2.agent(c2.HUMAIN, sid) or {}).get("status") == "idle" and said_after(tp, mark), 60, 1.5)
        u = user_lines_after(tp, mark)
        check("c: the prompt holds two images", any(x["images"] == 2 for x in u), u)
        said = " ".join(said_after(tp, mark)).lower()
        check("c: Claude names both, in order", "lime otter 19" in said and "rose finch 846" in said and said.index("lime otter") < said.index("rose finch"), said)

        # (d) a photo the Mac does not have
        r = c2.hook(log, "code-say", {"session": ref, "text": "hello", "photos": [str(uuid.uuid4()).upper()]}, timeout=30)
        check("d: a photo the Mac does not hold is refused", "did not reach the Mac" in json.dumps(r), json.dumps(r))

        # (e) not a JPEG, and a bad name
        png = OUT / "not.png"
        png.write_bytes(b"\x89PNG\r\n\x1a\n" + b"\x00" * 100)
        r = c2.hook(log, "code-photo", {"id": str(uuid.uuid4()), "file": str(png)}, timeout=20)
        check("e: a non-JPEG is refused", "could not be read as a picture" in json.dumps(r), json.dumps(r))
        r = c2.hook(log, "code-photo", {"id": "../../escape", "file": str(pa)}, timeout=20)
        check("e: a name that is not a UUID is refused", "no valid name" in json.dumps(r), json.dumps(r))
        check("e: nothing escaped the folder", not (c2.SUPPORT.parent / "escape.jpg").exists() and not (c2.SUPPORT / "escape.jpg").exists())

        # (f) the conversation the phone reads: the prompt carries the picture count, no placeholders
        r = c2.hook(log, "code-read", ref, timeout=40)
        ents = ((r or {}).get("value", {}).get("codeConversation", {}).get("_0") or {}).get("entries") or []
        prompts = [e for e in ents if e.get("kind") == "prompt"]
        check("f: the phone reads prompts with picture counts and no [Image #n]",
              any(e.get("images") == 1 and e.get("text", "").startswith("What words") for e in prompts)
              and any(e.get("images") == 1 and e.get("text") == "" for e in prompts)
              and any(e.get("images") == 2 for e in prompts)
              and not any("[Image #" in e.get("text", "") for e in prompts), [(e.get("text", "")[:40], e.get("images")) for e in prompts])
    finally:
        env = c2.clean_env(c2.CONFIG[c2.HUMAIN])
        subprocess.run(["claude", "stop", bg], env=env, capture_output=True, timeout=30)
        rm = subprocess.run(["claude", "rm", bg], env=env, capture_output=True, text=True, timeout=30)
        log(f"CLEANUP stop+rm {bg} rm={rm.returncode}")
        passed = all(c["ok"] for c in checks.values())
        (OUT / "result.json").write_text(json.dumps({"session": sid, "checks": checks, "passed": passed}, indent=2))
        log(f"RESULT {'PASS' if passed else 'FAIL'} {sum(c['ok'] for c in checks.values())}/{len(checks)}")


if __name__ == "__main__":
    main()
