#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
"${CXX:-clang++}" --target=wasm32 -std=c++17 -Os -fno-exceptions -fno-rtti -nostdlib \
  -Wl,--no-entry -Wl,--export=sample -Wl,--export-memory -Wl,--strip-all \
  tools/scene3d/motion.cpp -o web/scene3d/motion.wasm
