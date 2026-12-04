#!/bin/zsh
set -euo pipefail

project_root="$(cd "$(dirname "$0")/.." && pwd)"
export CLANG_MODULE_CACHE_PATH="$project_root/.build/module-cache"
export SWIFTPM_MODULECACHE_OVERRIDE="$project_root/.build/module-cache"
shader_directory="$project_root/Sources/Lyricly/Shaders"
shader_build="$project_root/.build/shaders"
app_bundle="$project_root/dist/Lyricly.app"
saver_bundle="$project_root/dist/Lyricly Screen Saver.saver"
build_number="$(date +%s)"
signing_identity="${LYRICLY_SIGNING_IDENTITY:--}"

# Built for Apple silicon and Intel together, so one download opens on either. LYRICLY_ARCHS="arm64"
# builds for one alone, which is quicker.
archs=(${=LYRICLY_ARCHS:-arm64 x86_64})
arch_flags=()
for arch in $archs; do arch_flags+=(--arch "$arch"); done
swift build --package-path "$project_root" -c release $arch_flags
release_bin="$(swift build --package-path "$project_root" -c release $arch_flags --show-bin-path)"
build_product="$release_bin/Lyricly"
test -x "$build_product"
plutil -lint "$project_root/Config/Info.plist" "$project_root/Config/ScreenSaver-Info.plist" "$project_root/Config/Lyricly.entitlements"
rm -rf "$app_bundle"
mkdir -p "$app_bundle/Contents/MacOS" "$app_bundle/Contents/Resources"
cp "$build_product" "$app_bundle/Contents/MacOS/Lyricly"
cp -R "$release_bin/Lyricly_Lyricly.bundle" "$app_bundle/Contents/Resources/"
cp "$project_root/Config/Info.plist" "$app_bundle/Contents/Info.plist"
zsh "$project_root/Scripts/build-app-icon.sh"
cp "$project_root/Assets/Brand/Lyricly.icns" "$app_bundle/Contents/Resources/Lyricly.icns"
plutil -replace CFBundleVersion -string "$build_number" "$app_bundle/Contents/Info.plist"
if [[ -n "${LYRICLY_PREBUILT_METALLIB:-}" ]]; then
  # Explicit reuse is useful when the shader is unchanged and Xcode's optional
  # Metal compiler is unavailable. Never silently choose a stale library.
  test -s "$LYRICLY_PREBUILT_METALLIB"
  cp "$LYRICLY_PREBUILT_METALLIB" "$app_bundle/Contents/Resources/default.metallib"
else
  # Every shader file goes into the one library the app and the screen saver load.
  mkdir -p "$shader_build"
  shader_objects=()
  for shader_source in "$shader_directory"/*.metal; do
    shader_air="$shader_build/$(basename "$shader_source" .metal).air"
    xcrun -sdk macosx metal -c "$shader_source" -o "$shader_air"
    shader_objects+=("$shader_air")
  done
  xcrun -sdk macosx metallib "${shader_objects[@]}" -o "$app_bundle/Contents/Resources/default.metallib"
fi
rm -rf "$saver_bundle"
mkdir -p "$saver_bundle/Contents/MacOS" "$saver_bundle/Contents/Resources"
mkdir -p "$shader_build"
saver_slices=()
for arch in $archs; do
saver_slices+=("$shader_build/LyriclyScreenSaver-$arch")
swiftc -target "$arch-apple-macos14.0" -O -whole-module-optimization -emit-library -module-name LyriclyScreenSaver -framework AppKit -framework ScreenSaver -framework SwiftUI -Xlinker -bundle \
  "$project_root/Sources/Lyricly/BrandIdentity.swift" \
  "$project_root/Sources/Lyricly/LyricSnapshot.swift" \
  "$project_root/Sources/Lyricly/SceneStyle.swift" \
  "$project_root/Sources/Lyricly/AfterglowScore.swift" \
  "$project_root/Sources/Lyricly/AfterglowScene.swift" \
  "$project_root/Sources/Lyricly/VisualDirector.swift" \
  "$project_root/Sources/Lyricly/VisualLibrary.swift" \
  "$project_root/Sources/Lyricly/VisualLibraryArtwork.swift" \
  "$project_root/Sources/Lyricly/VisualExpandedCatalog.swift" \
  "$project_root/Sources/Lyricly/VisualExpandedArtwork.swift" \
  "$project_root/Sources/Lyricly/VisualAction.swift" \
  "$project_root/Sources/Lyricly/VisualPhraseGrammar.swift" \
  "$project_root/Sources/Lyricly/VisualCueScore.swift" \
  "$project_root/Sources/Lyricly/VisualWordArt.swift" \
  "$project_root/Sources/Lyricly/SculptureScene.swift" \
  "$project_root/Sources/Lyricly/ComposedScene.swift" \
  "$project_root/Sources/Lyricly/NeonScene.swift" \
  "$project_root/Sources/Lyricly/FlapBoardScene.swift" \
  "$project_root/Sources/Lyricly/StyleSupport.swift" \
  "$project_root/Sources/Lyricly/KaraokeScene.swift" \
  "$project_root/Sources/Lyricly/SpotlightScene.swift" \
  "$project_root/Sources/Lyricly/TypewriterScene.swift" \
  "$project_root/Sources/Lyricly/MarqueeScene.swift" \
  "$project_root/Sources/Lyricly/ArtworkAtmosphere.swift" \
  "$project_root/Sources/Lyricly/VisualLyricScene.swift" \
  "$project_root/Sources/Lyricly/VisualSymbolBook.swift" \
  "$project_root/Sources/Lyricly/LyricSheetKit.swift" \
  "$project_root/Sources/Lyricly/SleeveScene.swift" \
  "$project_root/Sources/Lyricly/ImmersiveScenes.swift" \
  "$project_root/Sources/Lyricly/CodeScene.swift" \
  "$project_root/Sources/Lyricly/CollageScene.swift" \
  "$project_root/Sources/Lyricly/PosterScene.swift" \
  "$project_root/Sources/Lyricly/RefrainScene.swift" \
  "$project_root/Sources/Lyricly/InterfaceScene.swift" \
  "$project_root/Sources/Lyricly/GrooveScene.swift" \
  "$project_root/Sources/Lyricly/GatherScene.swift" \
  "$project_root/Sources/Lyricly/ScrawlScene.swift" \
  "$project_root/Sources/Lyricly/WarpScene.swift" \
  "$project_root/Sources/Lyricly/FocusScene.swift" \
  "$project_root/Sources/Lyricly/ProceduralVisualScene.swift" \
  "$project_root/Sources/Lyricly/LyricEffectCanvas.swift" \
  "$project_root/Sources/Lyricly/LyricSceneRenderer.swift" \
  "$project_root/Sources/LyriclyScreenSaver/LyriclyScreenSaverView.swift" \
  -o "$shader_build/LyriclyScreenSaver-$arch"
done
lipo -create $saver_slices -output "$saver_bundle/Contents/MacOS/LyriclyScreenSaver"
cp "$project_root/Config/ScreenSaver-Info.plist" "$saver_bundle/Contents/Info.plist"
plutil -replace CFBundleVersion -string "$build_number" "$saver_bundle/Contents/Info.plist"
cp "$app_bundle/Contents/Resources/default.metallib" "$saver_bundle/Contents/Resources/default.metallib"
cp "$project_root/Sources/Lyricly/Resources/LyriclyBrand.png" "$saver_bundle/Contents/Resources/LyriclyBrand.png"
codesign --force --sign "$signing_identity" --options runtime "$saver_bundle"
# The screen saver travels inside the app, which installs it when the listener asks. It is signed first
# and the app is signed around it.
rm -rf "$app_bundle/Contents/Resources/Lyricly Screen Saver.saver"
cp -R "$saver_bundle" "$app_bundle/Contents/Resources/Lyricly Screen Saver.saver"
codesign --force --sign "$signing_identity" --options runtime --entitlements "$project_root/Config/Lyricly.entitlements" "$app_bundle"
codesign --verify --deep --strict --verbose=2 "$app_bundle"
codesign --verify --deep --strict --verbose=2 "$saver_bundle"
echo "Created $app_bundle"
echo "Created $saver_bundle"
if [[ "${LYRICLY_UPDATE_INSTALLED_SAVER:-1}" == "1" ]]; then
  zsh "$project_root/Scripts/update-installed-saver.sh"
fi
