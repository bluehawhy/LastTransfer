#!/bin/sh
set -eu

if [ "$#" -ne 3 ]; then
  echo "Usage: $0 <raw-osm-tile-directory> <ground-texture.webp> <output-tile-directory>" >&2
  exit 2
fi

raw_tiles=$1
ground_texture=$2
output_tiles=$3
tool_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
binary=${TMPDIR:-/tmp}/style-daegu-layers-$$
trap 'rm -f "$binary"' EXIT HUP INT TERM

swiftc "$tool_dir/style_daegu_layers.swift" -o "$binary"
for layer in ground water roads buildings; do
  mkdir -p "$output_tiles/$layer"
done

find "$raw_tiles" -type f -name '*.webp' -print0 |
  xargs -0 -P 8 -I '{}' sh -c '
    set -eu
    source_tile=$1
    texture=$2
    output_root=$3
    processor=$4
    name=${source_tile##*/}
    name=${name%.webp}
    x=${name%_*}
    y=${name#*_}
    "$processor" "$source_tile" "$texture" "$x" "$y" "$output_root"
    for layer in ground water roads buildings; do
      png="$output_root/$layer/$name.png"
      cwebp -q 84 -alpha_q 100 "$png" -o "$output_root/$layer/$name.webp" >/dev/null 2>&1
      rm "$png"
    done
  ' sh '{}' "$ground_texture" "$output_tiles" "$binary"
