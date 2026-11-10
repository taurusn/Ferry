#!/bin/bash
# Regenerates Ferry.xcodeproj under the same lock as scripts/lanes/xb.sh, so it never runs during a build.
set -u
ROOT=/Users/hatim/Desktop/ferry
LOCK="$ROOT/build/.xb.lock"
waited=0
until mkdir "$LOCK" 2>/dev/null; do
    if [ "$waited" -ge 1200 ]; then echo "gen.sh: lock busy" >&2; exit 75; fi
    sleep 2; waited=$((waited + 2))
done
echo "$$ $(date +%H:%M:%S) xcodegen (code-phone)" > "$LOCK/owner"
trap 'rm -rf "$LOCK"' EXIT INT TERM
xcodegen generate --spec "$ROOT/project.yml" --project "$ROOT"
