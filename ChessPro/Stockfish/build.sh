#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TAG=sf_16.1
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
CC="$(xcrun --sdk iphoneos -f clang)"
CXX="$(xcrun --sdk iphoneos -f clang++)"
TMP="$(mktemp -d)"

curl -L -o "$TMP/sf.tgz" "https://github.com/official-stockfish/Stockfish/archive/refs/tags/$TAG.tar.gz"
tar xzf "$TMP/sf.tgz" -C "$TMP"
SRC="$(find "$TMP" -maxdepth 2 -type d -name src | head -1)"
cd "$SRC"

make -j"$(sysctl -n hw.ncpu)" net || true
make -j"$(sysctl -n hw.ncpu)" build ARCH=armv8 COMP=clang \
  CC="$CC -target arm64-apple-ios15.0 -isysroot $SDK" \
  CXX="$CXX -target arm64-apple-ios15.0 -isysroot $SDK" \
  EXTRACXXFLAGS="-Dmain=stockfish_main -fno-exceptions -fno-rtti"

mkdir -p "$ROOT/Stockfish/lib" "$ROOT/Stockfish/include" "$ROOT/Resources"
ar rcs "$ROOT/Stockfish/lib/libstockfish.a" *.o
cp *.h "$ROOT/Stockfish/include/" 2>/dev/null || true
cp ./*.nnue "$ROOT/Resources/" 2>/dev/null || true
echo "lib: $ROOT/Stockfish/lib/libstockfish.a"
