#!/bin/bash
# Builds Ferry Host's transcript watch with the review check and runs it (finding R1).
set -e
here="$(dirname "$0")"
root="$here/../../.."
out="${TMPDIR:-/tmp}/ferry-watch-check"
swiftc -O -o "$out" "$root/FerryHost/Code/Transcript.swift" "$here/stub.swift" "$here/main.swift"
"$out"
