#!/bin/bash
# Lane threads-ferry: the shared simulator lock, taken by hand for one run (docs/lanes/threads/BRIEF.md).
# take: succeeds only when the lock was free (prints who holds it otherwise); drop: removes it only if it is ours.
# Use: scripts/lanes/threads/sim.sh take && { simulator commands; }; scripts/lanes/threads/sim.sh drop
LOCK="$HOME/.lanes/sim.lock"
case "$1" in
    take)
        if (set -o noclobber; echo threads-ferry > "$LOCK") 2>/dev/null; then echo "sim lock taken"; exit 0; fi
        echo "sim lock held by $(cat "$LOCK" 2>/dev/null)" >&2
        exit 1 ;;
    drop)
        if [ "$(cat "$LOCK" 2>/dev/null)" = "threads-ferry" ]; then rm "$LOCK"; echo "sim lock dropped"; fi ;;
    *) echo "usage: sim.sh take|drop" >&2; exit 2 ;;
esac
