#!/usr/bin/env bash
# Refreshes godot/sounds from EmpireAssets: exports the five kits with the library's own tool and copies,
# unedited, only the files the tables play (the .pck budget is 2 MiB).
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
# tools/sounds.sh extra <file.ogg>...: copies takes to sounds-extra/, which the pack leaves out, under the name their
# content gives, and prints their lines for EXTRA in shared/sounds.gd.
if [ "${1:-}" = extra ]; then
  shift
  mkdir -p "$root/sounds-extra"
  for file in "$@"; do
    sum="$(sha256sum "$file" | cut -d' ' -f1)"
    name="$(basename "$file" .ogg | sed -E 's/-[0-9a-f]{16,64}$//')-${sum:0:16}.ogg"
    [[ $name =~ ^[a-z0-9_]+-[0-9a-f]{16}\.ogg$ ]] || { echo "bad name: $file" >&2; exit 1; }
    [ "$file" -ef "$root/sounds-extra/$name" ] || cp "$file" "$root/sounds-extra/$name"
    printf '\t\t["%s", "%s", %s, 0.0],\n' "$name" "$sum" "$(stat -Lc %s "$file")"
  done
  exit
fi

library="${1:?usage: tools/sounds.sh <EmpireAssets checkout>}"
dest="$root/godot/sounds"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

python3 -B "$library/tools/export.py" "$tmp" --formats ogg \
  --include audio/sfx/kenney/casino-audio --include audio/sfx/kenney/impact-sounds --include audio/sfx/kenney/rpg-audio \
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
  sfx/kenney/casino-audio/audio/card-slide-2.ogg \
  sfx/kenney/casino-audio/audio/card-slide-3.ogg \
  sfx/kenney/casino-audio/audio/dice-throw-1.ogg \
  sfx/kenney/casino-audio/audio/dice-throw-3.ogg \
  sfx/kenney/impact-sounds/audio/impactGeneric_light_000.ogg \
  sfx/kenney/impact-sounds/audio/impactGeneric_light_001.ogg \
  sfx/kenney/impact-sounds/audio/impactWood_heavy_000.ogg \
  sfx/kenney/impact-sounds/audio/impactWood_heavy_001.ogg \
  sfx/kenney/impact-sounds/audio/impactWood_medium_000.ogg \
  sfx/kenney/impact-sounds/audio/impactWood_medium_001.ogg \
  sfx/kenney/rpg-audio/audio/bookPlace1.ogg \
  sfx/kenney/rpg-audio/audio/bookPlace2.ogg \
  sfx/kenney/rpg-audio/audio/bookPlace3.ogg \
  ui/kenney/interface-sounds/audio/click_001.ogg \
  ui/kenney/interface-sounds/audio/error_004.ogg \
  ui/kenney/interface-sounds/audio/tick_004.ogg; do
  cp "$kits/$file" "$dest/"
done
cp "$kits/sfx/kenney/casino-audio/License.txt" "$dest/License-casino-audio.txt"
cp "$kits/sfx/kenney/rpg-audio/License.txt" "$dest/License-rpg-audio.txt"
cp "$kits/sfx/kenney/impact-sounds/License.txt" "$dest/License-impact-sounds.txt"
cp "$kits/ui/kenney/interface-sounds/License.txt" "$dest/License-interface-sounds.txt"
cp "$kits/music/kenney/music-jingles/License.txt" "$dest/License-music-jingles.txt"
cp "$tmp/CREDITS.md" "$tmp/assets.lock.json" "$dest/"
# Our own takes (own/) are not in the library: they stay, and keep their credit.
[ ! -f "$dest/own/CREDITS.md" ] || { echo; cat "$dest/own/CREDITS.md"; } >>"$dest/CREDITS.md"
