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

OUT="build/dd/Build/Products/Release-iphoneos"
APP="$OUT/ChessAssist.app"
EXT="$OUT/ChessAssistExt.appex"

ls -la "$APP" "$EXT"
mkdir -p "$APP/PlugIns"
rm -rf "$APP/PlugIns/ChessAssistExt.appex"
cp -R "$EXT" "$APP/PlugIns/ChessAssistExt.appex"
plutil -p "$APP/PlugIns/ChessAssistExt.appex/Info.plist"

rm -rf build/Payload build/ChessAssist.ipa
mkdir -p build/Payload
cp -R "$APP" build/Payload/
cd build && zip -qry ChessAssist.ipa Payload
echo "ok: $ROOT/build/ChessAssist.ipa"
