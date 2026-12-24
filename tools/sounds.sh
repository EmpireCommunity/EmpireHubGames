#!/usr/bin/env bash
# Refreshes godot/sounds from EmpireAssets: exports the four kits with the library's own tool and copies,
# unedited, only the files the tables play (all the sounds stay under 700 KB; the .pck budget is 2 MiB).
set -euo pipefail

library="${1:?usage: tools/sounds.sh <EmpireAssets checkout>}"
dest="$(cd "$(dirname "$0")/.." && pwd)/godot/sounds"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

python3 -B "$library/tools/export.py" "$tmp" --formats ogg \
  --include audio/sfx/kenney/casino-audio --include audio/sfx/kenney/impact-sounds \
  --include audio/ui/kenney/interface-sounds --include audio/music/kenney/music-jingles

mkdir -p "$dest"
kits="$tmp/audio"
for file in \
  music/kenney/music-jingles/audio-pizzicato/jingles-pizzicato_00.ogg \
  music/kenney/music-jingles/audio-pizzicato/jingles-pizzicato_06.ogg \
  music/kenney/music-jingles/audio-pizzicato/jingles-pizzicato_07.ogg \
  music/kenney/music-jingles/audio-pizzicato/jingles-pizzicato_08.ogg \
  music/kenney/music-jingles/audio-pizzicato/jingles-pizzicato_09.ogg \
  music/kenney/music-jingles/audio-pizzicato/jingles-pizzicato_11.ogg \
  music/kenney/music-jingles/audio-pizzicato/jingles-pizzicato_12.ogg \
  music/kenney/music-jingles/audio-pizzicato/jingles-pizzicato_14.ogg \
  sfx/kenney/casino-audio/audio/card-place-1.ogg \
  sfx/kenney/casino-audio/audio/card-place-4.ogg \
  sfx/kenney/casino-audio/audio/card-slide-1.ogg \
  sfx/kenney/casino-audio/audio/card-slide-5.ogg \
  sfx/kenney/casino-audio/audio/card-slide-6.ogg \
  sfx/kenney/casino-audio/audio/card-slide-8.ogg \
  sfx/kenney/casino-audio/audio/chips-collide-1.ogg \
  sfx/kenney/casino-audio/audio/chips-collide-2.ogg \
  sfx/kenney/casino-audio/audio/chips-collide-3.ogg \
  sfx/kenney/casino-audio/audio/die-throw-1.ogg \
  sfx/kenney/casino-audio/audio/die-throw-2.ogg \
  sfx/kenney/impact-sounds/audio/impactGeneric_light_000.ogg \
  sfx/kenney/impact-sounds/audio/impactGeneric_light_001.ogg \
  sfx/kenney/impact-sounds/audio/impactSoft_medium_000.ogg \
  sfx/kenney/impact-sounds/audio/impactWood_heavy_000.ogg \
  sfx/kenney/impact-sounds/audio/impactWood_heavy_001.ogg \
  sfx/kenney/impact-sounds/audio/impactWood_light_000.ogg \
  sfx/kenney/impact-sounds/audio/impactWood_light_001.ogg \
  sfx/kenney/impact-sounds/audio/impactWood_medium_000.ogg \
  sfx/kenney/impact-sounds/audio/impactWood_medium_001.ogg \
  ui/kenney/interface-sounds/audio/click_001.ogg \
  ui/kenney/interface-sounds/audio/confirmation_001.ogg \
  ui/kenney/interface-sounds/audio/error_004.ogg \
  ui/kenney/interface-sounds/audio/tick_004.ogg; do
  cp "$kits/$file" "$dest/"
done
cp "$kits/sfx/kenney/casino-audio/License.txt" "$dest/License-casino-audio.txt"
cp "$kits/sfx/kenney/impact-sounds/License.txt" "$dest/License-impact-sounds.txt"
cp "$kits/ui/kenney/interface-sounds/License.txt" "$dest/License-interface-sounds.txt"
cp "$kits/music/kenney/music-jingles/License.txt" "$dest/License-music-jingles.txt"
cp "$tmp/CREDITS.md" "$tmp/assets.lock.json" "$dest/"
