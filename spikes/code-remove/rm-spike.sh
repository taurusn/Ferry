#!/bin/bash
# Spike for "remove a session from the list": what `claude rm` does to a finished and to a busy background session,
# and whether the conversation (transcript) survives it. HUMAIN account, Haiku, a test folder on the Desktop
# (HUMAIN trusts Desktop folders), the owner's own settings and hooks kept out (--setting-sources local).
set -u
export CLAUDE_CONFIG_DIR="$HOME/.claude-humain"
unset CLAUDECODE CLAUDE_CODE_ENTRYPOINT
DIR="$HOME/Desktop/.ferry-rm"
mkdir -p "$DIR"
cd "$DIR" || exit 1
agents() { claude agents --json 2>/dev/null; }
field() { python3 -I -c "
import sys, json
d = json.load(sys.stdin)
items = d if isinstance(d, list) else d.get('agents') or []
for a in items:
    if a.get('cwd') == '$DIR' and (a.get('name') or '').startswith('$1'):
        print(a.get('$2') or '')
        break
"; }
start() {
    claude --bg --setting-sources local --model haiku --permission-mode default --allowedTools "Bash(sleep:*)" -n "$1" "$2" 2>&1 | tail -2
}
echo "== start done-case $(date +%H:%M:%S)"
start rmspike-done "Reply with one word: hi"
echo "== start busy-case $(date +%H:%M:%S)"
start rmspike-busy "Use the Bash tool to run: sleep 40. Then reply with one word: slept"
for i in $(seq 30); do
    s=$(agents | field rmspike-done state)
    [ "$s" = "done" ] && break
    sleep 1
done
for c in rmspike-done rmspike-busy; do
    id=$(agents | field $c id); sid=$(agents | field $c sessionId)
    st=$(agents | field $c state); stat=$(agents | field $c status)
    t=$(find "$CLAUDE_CONFIG_DIR/projects/" -name "$sid.jsonl" 2>/dev/null | head -1)
    echo "== $c id=$id session=$sid state=$st status=$stat transcript=${t:-none}"
    echo "$id $sid $t" > "/tmp/rmspike-$c" 2>/dev/null || true
    eval "ID_$(echo $c | tr - _)=$id; SID_$(echo $c | tr - _)=$sid; T_$(echo $c | tr - _)=$t"
done
for c in rmspike_done rmspike_busy; do
    id=$(eval echo \$ID_$c); t=$(eval echo \$T_$c)
    echo "== claude rm $id ($c) $(date +%H:%M:%S)"
    claude rm "$id" 2>&1 | tail -3; echo "exit=$?"
    sleep 1
    still=$(agents | python3 -I -c "import sys,json; d=json.load(sys.stdin); d=d if isinstance(d,list) else d.get('agents') or []; print(any(a.get('id')=='$id' for a in d))")
    echo "   listed after rm: $still; transcript kept: $( [ -n "$t" ] && [ -f "$t" ] && echo yes || echo no )"
    pgrep -f "$id" >/dev/null && echo "   a process with that id still runs" || echo "   no process with that id"
done
echo "== end $(date +%H:%M:%S)"
