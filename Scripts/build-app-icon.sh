#!/bin/zsh
set -euo pipefail

project_root="${0:A:h:h}"
source_png="$project_root/Sources/Lyricly/Resources/LyriclyBrand.png"
output_icns="$project_root/Assets/Brand/Lyricly.icns"
test -f "$source_png"
mkdir -p "$project_root/.build"
icon_work="$(mktemp -d "$project_root/.build/app-icon-XXXXXX")"
iconset="$icon_work/Lyricly.iconset"
mkdir -p "$iconset"

# Produce all standard macOS representations from the approved alpha master.
# The optical glyph is never redrawn or colour-adjusted during packaging.
for points in 16 32 128 256 512; do
  sips -z "$points" "$points" "$source_png" --out "$iconset/icon_${points}x${points}.png" >/dev/null
  pixels=$((points * 2))
  sips -z "$pixels" "$pixels" "$source_png" --out "$iconset/icon_${points}x${points}@2x.png" >/dev/null
done
iconutil --convert icns "$iconset" --output "$output_icns"
test -s "$output_icns"
print "Built $output_icns"
