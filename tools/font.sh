#!/usr/bin/env bash
# Rebuilds godot/fonts from EmpireAssets: exports Inter with the library's own tool, pins it at the weight the
# tables write in (700, DESIGN.md) and keeps Latin and Latin Extended. The licence goes beside it.
set -euo pipefail

library="${1:?usage: tools/font.sh <EmpireAssets checkout>}"
dest="$(cd "$(dirname "$0")/.." && pwd)/godot/fonts"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

python3 -B "$library/tools/export.py" "$tmp" --include fonts/thirdparty/inter
kit="$tmp/fonts/thirdparty/inter"

mkdir -p "$dest"
tool=(uv run --no-project --with 'fonttools[woff]==4.69.1' python3 -m)
"${tool[@]}" fontTools.varLib.instancer "$kit/Inter-opsz-wght.ttf" wght=700 opsz=14 -o "$tmp/inter-700.ttf"
# The Latin and Latin Extended ranges of Google Fonts; tnum keeps the clocks from shifting as they count.
"${tool[@]}" fontTools.subset "$tmp/inter-700.ttf" --flavor=woff2 --output-file="$dest/inter-700-latin.woff2" \
  --layout-features+=tnum \
  --unicodes='U+0000-02FF,U+0304,U+0308,U+0329,U+1D00-1DBF,U+1E00-1E9F,U+1EF2-1EFF,U+2000-206F,U+20A0-20C0,U+2113,U+2122,U+2191,U+2193,U+2212,U+2215,U+2C60-2C7F,U+A720-A7FF,U+FEFF,U+FFFD'
cp "$kit/License.txt" "$dest/License-inter.txt"
cp "$tmp/CREDITS.md" "$tmp/assets.lock.json" "$dest/"
