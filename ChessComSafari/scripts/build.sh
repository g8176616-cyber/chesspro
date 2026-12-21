#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

xcodegen generate

rm -rf build
xcodebuild -project ChessAssist.xcodeproj -scheme ChessAssist -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' \
  -derivedDataPath build/dd build \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO

APP="build/dd/Build/Products/Release-iphoneos/ChessAssist.app"
ls -la "$APP" "$APP/PlugIns" || true

rm -rf build/Payload build/ChessAssist.ipa
mkdir -p build/Payload
cp -R "$APP" build/Payload/
cd build && zip -qry ChessAssist.ipa Payload
echo "ok: $ROOT/build/ChessAssist.ipa"
