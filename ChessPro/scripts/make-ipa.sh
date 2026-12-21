#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

command -v xcodegen >/dev/null || { echo "xcodegen missing"; exit 1; }
xcodegen generate

xcodebuild -project ChessPro.xcodeproj -scheme ChessPro -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath build/ChessPro.xcarchive archive \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO

rm -rf build/Payload build/ChessPro.ipa
mkdir -p build/Payload
cp -R build/ChessPro.xcarchive/Products/Applications/ChessPro.app build/Payload/
cd build && zip -qry ChessPro.ipa Payload
echo "ok: $ROOT/build/ChessPro.ipa"
