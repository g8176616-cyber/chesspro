#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

xcodegen generate

xcodebuild -project ChessAssist.xcodeproj -scheme ChessAssist -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath build/ChessAssist.xcarchive archive \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO

rm -rf build/Payload build/ChessAssist.ipa
mkdir -p build/Payload
cp -R build/ChessAssist.xcarchive/Products/Applications/ChessAssist.app build/Payload/
cd build && zip -qry ChessAssist.ipa Payload
echo "ok: $ROOT/build/ChessAssist.ipa"
