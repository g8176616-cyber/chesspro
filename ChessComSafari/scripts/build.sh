#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

xcodegen generate

rm -rf build
set +e
xcodebuild -project ChessAssist.xcodeproj -scheme ChessAssist -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' \
  -derivedDataPath build/dd build \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  > build.log 2>&1
RC=$?
set -e

APP="build/dd/Build/Products/Release-iphoneos/ChessAssist.app"
echo "xcodebuild rc=$RC"
echo "--- generated Extension/Info.plist"
ls -la Extension/Info.plist && plutil -p Extension/Info.plist || true
echo "--- products"
find build/dd/Build/Products/Release-iphoneos -maxdepth 4 | head -40
if [ -d "$APP/PlugIns" ]; then
  echo "--- appex inside app"
  ls -la "$APP/PlugIns/"*/ || true
  plutil -p "$APP/PlugIns/"*/Info.plist || true
fi
if [ "$RC" -ne 0 ]; then
  echo "--- xcodebuild errors"
  grep -nE "error:|warning: .*Info|NSExtension|Embedded" build.log | tail -20 || true
  exit "$RC"
fi

rm -rf build/Payload build/ChessAssist.ipa
mkdir -p build/Payload
cp -R "$APP" build/Payload/
cd build && zip -qry ChessAssist.ipa Payload
echo "ok: $ROOT/build/ChessAssist.ipa"
