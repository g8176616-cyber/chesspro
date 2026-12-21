#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TAG=sf_16.1
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
CXX="$(xcrun --sdk iphoneos -f clang++)"
TMP="$(mktemp -d)"

curl -L -o "$TMP/sf.tgz" "https://github.com/official-stockfish/Stockfish/archive/refs/tags/$TAG.tar.gz"
tar xzf "$TMP/sf.tgz" -C "$TMP"
SRC="$(find "$TMP" -maxdepth 3 -type d -name src | head -1)"
cd "$SRC"

make net

FLAGS=(-target arm64-apple-ios15.0 -isysroot "$SDK"
  -O3 -std=c++17 -fno-exceptions -fno-rtti -DNDEBUG
  -DUSE_PTHREADS -DIS_64BIT -DUSE_POPCNT -DUSE_NEON=8 -DARCH=armv8
  -Dmain=stockfish_main -I. -Wno-unused-result)

SRCS=(benchmark.cpp bitboard.cpp evaluate.cpp main.cpp misc.cpp movegen.cpp
  movepick.cpp position.cpp search.cpp thread.cpp timeman.cpp tt.cpp uci.cpp
  ucioption.cpp tune.cpp syzygy/tbprobe.cpp nnue/evaluate_nnue.cpp
  nnue/features/half_ka_v2_hm.cpp)

mkdir -p obj
PIDS=()
for s in "${SRCS[@]}"; do
  o="obj/$(echo "$s" | tr '/' '_').o"
  "$CXX" "${FLAGS[@]}" -c "$s" -o "$o" &
  PIDS+=($!)
done
FAIL=0
for p in "${PIDS[@]}"; do wait "$p" || FAIL=1; done
if [ "$FAIL" -ne 0 ]; then echo "stockfish compile failed"; exit 1; fi

mkdir -p "$ROOT/Stockfish/lib" "$ROOT/Stockfish/include" "$ROOT/Resources"
rm -f "$ROOT/Stockfish/lib/libstockfish.a"
ar rcs "$ROOT/Stockfish/lib/libstockfish.a" obj/*.o
cp *.h "$ROOT/Stockfish/include/" 2>/dev/null || true
cp *.nnue "$ROOT/Resources/" 2>/dev/null || true
lipo -info "$ROOT/Stockfish/lib/libstockfish.a"
echo "lib: $ROOT/Stockfish/lib/libstockfish.a"
