"""Prints the shape of a Claude Code transcript: each line's type, subtype and content block kinds, cut short.
Usage: python3 -I spikes/code-c2/inspect.py <transcript.jsonl> [max lines]"""
import json
import sys

path = sys.argv[1]
limit = int(sys.argv[2]) if len(sys.argv) > 2 else 400
for i, line in enumerate(open(path)):
    if i >= limit:
        break
    try:
        d = json.loads(line)
    except Exception:  # noqa: BLE001
        print(i, "BAD")
        continue
    t = d.get("type")
    keys = sorted(k for k in d.keys() if k not in ("message", "uuid", "parentUuid", "sessionId", "timestamp", "cwd", "version", "gitBranch", "userType", "entrypoint"))
    msg = d.get("message") or {}
    c = msg.get("content") if isinstance(msg, dict) else None
    if isinstance(c, str):
        desc = "str:" + repr(c[:90])
    elif isinstance(c, list):
        parts = []
        for b in c:
            if not isinstance(b, dict):
                continue
            bt = b.get("type")
            if bt == "text":
                parts.append("text:" + repr(b.get("text", "")[:60]))
            elif bt == "tool_use":
                parts.append(f"tool_use:{b.get('name')}:{b.get('id')}")
            elif bt == "tool_result":
                parts.append(f"tool_result:{b.get('tool_use_id')}:err={b.get('is_error')}")
            else:
                parts.append(bt)
        desc = " ".join(parts)
    else:
        desc = ""
    extra = ""
    if t == "system":
        extra = f" subtype={d.get('subtype')} content={str(d.get('content'))[:80]!r}"
    if t == "attachment":
        a = d.get("attachment") or {}
        extra = f" att={a.get('type')}"
    print(i, t, "uuid=" + str(d.get("uuid"))[:8], "meta" if d.get("isMeta") else "", "side" if d.get("isSidechain") else "", "pd" if d.get("permissionDecision") else "", desc, extra, [k for k in keys if k not in ("type", "isMeta", "isSidechain", "permissionDecision")][:8])
