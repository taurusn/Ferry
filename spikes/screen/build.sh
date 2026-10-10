#!/bin/zsh
# Builds the throwaway screen spike. Output goes to build/ (gitignored via spikes/*/build/).
set -e -o pipefail
cd "${0:A:h}"
mkdir -p build/logs
xcrun swiftc -O -swift-version 6 -parse-as-library -target arm64-apple-macosx26.0 \
  -o build/screenspike Spike.swift 2>&1 | tee build/logs/compile.txt
echo "built build/screenspike"
