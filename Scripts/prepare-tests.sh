#!/bin/zsh
# Puts the Fisheye shader where the tests can load it. Run after `swift build --build-tests`.
# Only Fisheye goes in: the offscreen renderer draws the other shader styles without their shaders,
# and the tests are written against that.
set -euo pipefail
project_root="$(cd "$(dirname "$0")/.." && pwd)"
bundle="$(swift build --package-path "$project_root" --show-bin-path)/LyriclyPackageTests.xctest"
test -d "$bundle" || { echo "Build the tests first: swift build --build-tests" >&2; exit 1; }
work="$project_root/.build/test-shaders"
mkdir -p "$work" "$bundle/Contents/Resources"
xcrun -sdk macosx metal -c "$project_root/Sources/Lyricly/Shaders/Fisheye.metal" -o "$work/Fisheye.air"
xcrun -sdk macosx metallib "$work/Fisheye.air" -o "$bundle/Contents/Resources/default.metallib"
echo "Fisheye shader installed in $bundle"
