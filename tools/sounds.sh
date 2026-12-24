#!/usr/bin/env bash
# Refreshes godot/sounds from EmpireAssets: exports the two kits with the library's own tool and copies,
# unedited, only the files the tables play (the kits are 2 MB; the .pck budget is 2 MiB).
set -euo pipefail

library="${1:?usage: tools/sounds.sh <EmpireAssets checkout>}"
dest="$(cd "$(dirname "$0")/.." && pwd)/godot/sounds"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

python3 -B "$library/tools/export.py" "$tmp" --formats ogg \
  --include audio/sfx/kenney/casino-audio --include audio/sfx/kenney/impact-sounds

mkdir -p "$dest"
kits="$tmp/audio/sfx/kenney"
for file in \
  casino-audio/audio/card-slide-1.ogg \
  casino-audio/audio/chips-collide-{1,2,3}.ogg \
  casino-audio/audio/chips-stack-1.ogg \
  casino-audio/audio/die-throw-{1,2}.ogg \
  impact-sounds/audio/impactSoft_medium_000.ogg \
  impact-sounds/audio/impactWood_light_00{0,1}.ogg \
  impact-sounds/audio/impactWood_medium_000.ogg; do
  cp "$kits/$file" "$dest/"
done
cp "$kits/casino-audio/License.txt" "$dest/License-casino-audio.txt"
cp "$kits/impact-sounds/License.txt" "$dest/License-impact-sounds.txt"
cp "$tmp/CREDITS.md" "$tmp/assets.lock.json" "$dest/"
