#!/usr/bin/python3
"""A synthetic local agent list and PTY, used only by verify-host.sh."""
import json
import os
import sys
import tty
from pathlib import Path

root = Path(os.environ['FERRY_QUEUE_TEST'])
assert root.name.startswith('verify.') and root.parent.name == 'queue'
if sys.argv[1] == 'agents':
    if (root / 'fail').exists():
        sys.exit(1)
    print(json.dumps([
        dict(kind="background", sessionId=name, id=name, status="waiting" if (root / name).exists() else "idle")
        for name in ['held', 'other', 'during']
    ]))
    sys.exit()
assert sys.argv[1] == 'attach' and sys.argv[2] in ('held', 'other', 'during')
name = sys.argv[2]
tty.setraw(0)
os.write(1, b"ready\r\n")
data = b''
while True:
    buf = os.read(0, 8192)
    if not buf:
        break
    data += buf
    (root / (name + '.pasted')).touch()
    if b'\r' in data:
        assert data == b'\x1b[200~identical\x1b[201~\r'
        with (root / 'projects/test' / (name + '.jsonl')).open('a') as f:
            f.write(json.dumps({'type':'user', 'message':{'content':'identical'}}) + '\n')
        break
