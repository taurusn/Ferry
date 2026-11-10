#!/bin/bash
# One xcodebuild at a time across lanes (disk and memory are tight on this Mac).
# Usage: scripts/lanes/xb.sh <xcodebuild arguments...>
# Waits up to 20 minutes for the lock (a directory, so taking it is atomic), runs xcodebuild with the
# project's derived data path, and always releases the lock.
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
LOCK="$ROOT/build/.xb.lock"
mkdir -p "$ROOT/build"
waited=0
until mkdir "$LOCK" 2>/dev/null; do
    if [ "$waited" -ge 1200 ]; then
        echo "xb.sh: lock held for 20 minutes by $(cat "$LOCK/owner" 2>/dev/null)" >&2
        exit 75
    fi
    sleep 2
    waited=$((waited + 2))
done
echo "$$ $(date +%H:%M:%S) $*" > "$LOCK/owner"
trap 'rm -rf "$LOCK"' EXIT INT TERM
cd "$ROOT" || exit 1
# `xb.sh gen` regenerates the Xcode project (needed after adding files) under the same lock.
if [ "${1:-}" = "gen" ]; then
    xcodegen generate
    exit $?
fi
xcodebuild -project Ferry.xcodeproj -derivedDataPath build/DerivedData -allowProvisioningUpdates "$@"
