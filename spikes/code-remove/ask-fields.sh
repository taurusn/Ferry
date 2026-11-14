#!/bin/bash
# Spike: which fields `claude agents --json` gives a background session that ends its turn on a question (Claude
# Code's "blocked"), so Ferry's row can say what it asks. HUMAIN, Haiku, test folder, owner's settings kept out.
set -u
export CLAUDE_CONFIG_DIR="$HOME/.claude-humain"
unset CLAUDECODE CLAUDE_CODE_ENTRYPOINT
DIR="$HOME/Desktop/.ferry-ask"
mkdir -p "$DIR" && cd "$DIR" || exit 1
claude --bg --setting-sources local --model haiku -n askfields "Reply with exactly this question and nothing else: Which file should I open first?" 2>&1 | tail -1
for i in $(seq 40); do
    out=$(claude agents --json 2>/dev/null)
    st=$(echo "$out" | python3 -I -c "
import sys,json
d=json.load(sys.stdin); d=d if isinstance(d,list) else d.get('agents') or []
for a in d:
    if a.get('name')=='askfields': print(a.get('state') or a.get('status'))")
    case "$st" in blocked|done|failed) break;; esac
    sleep 1
done
echo "$out" | python3 -I -c "
import sys,json
d=json.load(sys.stdin); d=d if isinstance(d,list) else d.get('agents') or []
for a in d:
    if a.get('name')=='askfields':
        print(json.dumps(a, indent=1)[:1500])
        print('ID', a.get('id'))"
id=$(echo "$out" | python3 -I -c "
import sys,json
d=json.load(sys.stdin); d=d if isinstance(d,list) else d.get('agents') or []
print(next((a.get('id') for a in d if a.get('name')=='askfields'), ''))")
[ -n "$id" ] && claude rm "$id" 2>&1 | tail -1
cd "$HOME" && rm -r "$DIR" && echo "test folder removed"
