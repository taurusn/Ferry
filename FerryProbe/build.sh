#!/bin/bash
# Builds Ferry Probe with swiftc into build/FerryProbe.app and prints the app path.
# Usage: FerryProbe/build.sh            (debug build, -Onone)
#        CONFIG=release FerryProbe/build.sh
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(dirname "$HERE")"
OUT="$ROOT/build"
APP="$OUT/FerryProbe.app"
EXE="$APP/Contents/MacOS/FerryProbe"
OBJ="$OUT/FerryProbe.obj"   # module cache
MIN_OS="26.0"

SDK="$(xcrun --sdk macosx --show-sdk-path)"
ARCH="$(uname -m)"
OPT="-Onone"
if [ "${CONFIG:-debug}" = "release" ]; then OPT="-O"; fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$OUT/logs" "$OBJ"

SOURCES=("$HERE"/Sources/*.swift)

# Swift 6 language mode implies complete concurrency checking; the flag makes it explicit.
set +e
xcrun swiftc \
  -swift-version 6 \
  -strict-concurrency=complete \
  -sdk "$SDK" \
  -target "$ARCH-apple-macos$MIN_OS" \
  $OPT -g \
  -module-name FerryProbe \
  -module-cache-path "$OBJ/ModuleCache" \
  -framework AppKit -framework WebKit -framework GameController -framework QuartzCore \
  -o "$EXE" \
  "${SOURCES[@]}" 2>&1 | tee "$OUT/logs/build.log"
STATUS=${PIPESTATUS[0]}
set -e
if [ "$STATUS" -ne 0 ]; then
  echo "build failed (swiftc exit $STATUS)" >&2
  exit "$STATUS"
fi
WARNINGS=$(grep -c ' warning: ' "$OUT/logs/build.log" || true)

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>com.hatim.ferry.probe</string>
  <key>CFBundleName</key><string>Ferry Probe</string>
  <key>CFBundleDisplayName</key><string>Ferry Probe</string>
  <key>CFBundleExecutable</key><string>FerryProbe</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleShortVersionString</key><string>0.1</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>LSMinimumSystemVersion</key><string>$MIN_OS</string>
  <key>LSUIElement</key><false/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>NSSupportsAutomaticTermination</key><false/>
  <key>NSSupportsSuddenTermination</key><false/>
</dict>
</plist>
PLIST
printf 'APPL????' > "$APP/Contents/PkgInfo"

# Ad-hoc signature. Probe receives input and needs no privacy grants.
# (the linker already ad-hoc signs the executable; this signs the whole bundle)
codesign --force --sign - --timestamp=none "$APP" 2>&1 | grep -v 'replacing existing signature' >&2 || true
codesign --verify --strict "$APP"

echo "swiftc warnings: $WARNINGS" >&2
echo "$APP"
