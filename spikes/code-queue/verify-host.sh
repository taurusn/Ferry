#!/bin/bash
# From the root after make test. Use the debug host matching the current source.
set -eu
bin="${FERRY_BIN:-/Applications/Ferry Host.app/Contents/MacOS}"
kit="FerryKit/.build/arm64-apple-macosx/debug/Modules"
mkdir -p "$PWD/build/queue"
temp="$(mktemp -d "$PWD/build/queue/verify.XXXXXX")"
echo "$temp" > build/queue/verify-path
swiftc -swift-version 6 -target arm64-apple-macos15.0 -D DEBUG -parse-as-library -emit-module -module-name Ferry_Host -enable-testing \
  -emit-module-path "$temp/Ferry_Host.swiftmodule" -I "$kit" $(find FerryHost -name '*.swift') >"$temp/compile.log" 2>&1 || { grep 'error:' "$temp/compile.log" | head -6; exit 1; }
swiftc -swift-version 6 -target arm64-apple-macos15.0 -parse-as-library -I "$kit" -I "$temp" -Xlinker -rpath -Xlinker "$bin" \
  "$bin/Ferry Host.debug.dylib" spikes/code-queue/VerifyHost.swift -o "$temp/check"
mkdir -p "$temp/support" "$temp/projects/test"
FERRY_TEST_HOOKS=1 FERRY_LANE_DIR="$temp" "$temp/check" "$temp" "$PWD/spikes/code-queue/fake-session.py"
