#!/bin/bash
# Lane rest (copied from lane c4): export or import the Arabic strings under the same lock as scripts/lanes/xb.sh.
# Usage: loc.sh export   -> build/loc-rest/ar.xcloc (every string the phone's code uses, with what the catalog has)
#        loc.sh import   -> writes build/loc-rest/ar.xcloc back into the String Catalogs
set -u
ROOT=/Users/hatim/Desktop/ferry
LOCK="$ROOT/build/.xb.lock"
waited=0
until mkdir "$LOCK" 2>/dev/null; do
    if [ "$waited" -ge 1200 ]; then echo "loc.sh: lock busy" >&2; exit 75; fi
    sleep 2; waited=$((waited + 2))
done
echo "$$ $(date +%H:%M:%S) loc $1 (rest)" > "$LOCK/owner"
trap 'rm -rf "$LOCK"' EXIT INT TERM
cd "$ROOT" || exit 1
case "$1" in
    export)
        rm -rf build/loc-rest
        xcodebuild -exportLocalizations -project Ferry.xcodeproj -localizationPath build/loc-rest -exportLanguage ar
        ;;
    import)
        xcodebuild -importLocalizations -project Ferry.xcodeproj -localizationPath build/loc-rest/ar.xcloc
        ;;
esac
