"""Spike S12, part 2: a stand-in for Ferry Host's MCP server with one tool, report_progress
(PRD-code CODE-PROG-6). Stdio, newline-delimited JSON-RPC 2.0, standard library only. Every call
is appended with its time to the file named by FERRY_PROGRESS_LOG, standing in for Ferry Host.

Used by run_s12.py through --mcp-config.
"""
import json
import os
import sys
import time

LOG = os.environ.get("FERRY_PROGRESS_LOG", "progress.jsonl")
TOOL = {
    "name": "report_progress",
    "description": ("Tell Hatim's phone where this work stands, so he does not have to ask. Call it when a step "
                    "finishes or the plan changes, not more than once a minute. Ferry shows it as your own count, "
                    "apart from anything it counts itself."),
    "inputSchema": {
        "type": "object",
        "properties": {
            "step": {"type": "string", "description": "The step in progress, in a few words"},
            "done": {"type": "integer", "description": "Steps finished so far"},
            "total": {"type": "integer", "description": "Steps planned in all, as you see them now"},
            "next_visible": {"type": "string", "description": "The next thing Hatim will be able to see or try"},
            "estimate": {"type": "string", "description": "Your estimate of the time left, if you have one"},
        },
        "required": ["step", "done", "total"],
    },
}


def reply(mid, result=None, error=None):
    msg = {"jsonrpc": "2.0", "id": mid}
    if error:
        msg["error"] = error
    else:
        msg["result"] = result
    sys.stdout.write(json.dumps(msg) + "\n")
    sys.stdout.flush()


for line in sys.stdin:
    try:
        req = json.loads(line)
    except Exception:  # noqa: BLE001
        continue
    method, mid = req.get("method"), req.get("id")
    if method == "initialize":
        reply(mid, {"protocolVersion": (req.get("params") or {}).get("protocolVersion", "2025-06-18"),
                    "capabilities": {"tools": {}}, "serverInfo": {"name": "ferry", "version": "0.0.1-spike"}})
    elif method == "tools/list":
        reply(mid, {"tools": [TOOL]})
    elif method == "tools/call":
        args = (req.get("params") or {}).get("arguments") or {}
        with open(LOG, "a") as f:
            f.write(json.dumps({"t": time.time(), "args": args}) + "\n")
        reply(mid, {"content": [{"type": "text", "text": "Noted. Hatim's phone shows it now."}]})
    elif method == "ping":
        reply(mid, {})
    elif mid is not None:
        reply(mid, error={"code": -32601, "message": f"no method {method}"})
