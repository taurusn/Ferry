#!/bin/bash
# Builds S15-full's tool from Ferry Host's own channel and FerryKit's typing rules (lane tty).
set -e
ROOT=/Users/hatim/Desktop/ferry
mkdir -p "$ROOT/build/tty"
swiftc -O -enable-bare-slash-regex "$ROOT/FerryHost/Code/ITermChannel.swift" "$ROOT/FerryKit/Sources/FerryKit/Code/TerminalTyping.swift" \
  "$ROOT/spikes/code-term/s15full/serve.swift" "$ROOT/spikes/code-term/s15full/main.swift" -o "$ROOT/build/tty/s15tool"
echo "built $ROOT/build/tty/s15tool"
