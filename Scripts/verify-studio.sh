#!/bin/zsh
set -euo pipefail
project_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$project_root"
export CLANG_MODULE_CACHE_PATH="$project_root/.build/module-cache"
export SWIFTPM_MODULECACHE_OVERRIDE="$project_root/.build/module-cache"
# Native Fisheye renders require the selected shader in the XCTest bundle.
# Explicit reuse mirrors package-app.sh; no stale library is selected silently.
if [[ -n "${LYRICLY_PREBUILT_METALLIB:-}" ]]; then
  test -s "$LYRICLY_PREBUILT_METALLIB"
  swift build --build-tests --disable-sandbox
  test_bin="$(swift build --show-bin-path)"
  mkdir -p "$test_bin/LyriclyPackageTests.xctest/Contents/Resources"
  cp "$LYRICLY_PREBUILT_METALLIB" "$test_bin/LyriclyPackageTests.xctest/Contents/Resources/default.metallib"
fi
swift test --disable-sandbox
qa_bundle="$project_root/.build/StudioQA.app"
mkdir -p "$qa_bundle/Contents/MacOS" "$qa_bundle/Contents/Resources"
if [[ -f "$project_root/dist/Lyricly.app/Contents/Resources/default.metallib" ]]; then
  cp "$project_root/dist/Lyricly.app/Contents/Resources/default.metallib" "$qa_bundle/Contents/Resources/default.metallib"
fi
swiftc -O -parse-as-library \
  Sources/Lyricly/SceneStyle.swift Sources/Lyricly/VisualDirector.swift \
  Sources/Lyricly/AfterglowScore.swift Sources/Lyricly/AfterglowScene.swift \
  Sources/Lyricly/VisualLibrary.swift Sources/Lyricly/VisualLibraryArtwork.swift \
  Sources/Lyricly/VisualExpandedCatalog.swift Sources/Lyricly/VisualExpandedArtwork.swift Sources/Lyricly/VisualAction.swift Sources/Lyricly/VisualPhraseGrammar.swift \
  Sources/Lyricly/VisualWordArt.swift \
  Sources/Lyricly/VisualCueScore.swift Sources/Lyricly/SculptureScene.swift \
  Sources/Lyricly/ComposedScene.swift \
  Sources/Lyricly/NeonScene.swift \
  Sources/Lyricly/FlapBoardScene.swift \
  Sources/Lyricly/StyleSupport.swift \
  Sources/Lyricly/KaraokeScene.swift \
  Sources/Lyricly/SpotlightScene.swift \
  Sources/Lyricly/TypewriterScene.swift \
  Sources/Lyricly/MarqueeScene.swift \
  Sources/Lyricly/ArtworkAtmosphere.swift \
  Sources/Lyricly/VisualLyricScene.swift \
  Sources/Lyricly/VisualSymbolBook.swift \
  Sources/Lyricly/LyricSheetKit.swift \
  Sources/Lyricly/SleeveScene.swift \
  Sources/Lyricly/ImmersiveScenes.swift \
  Sources/Lyricly/ProceduralVisualScene.swift Sources/Lyricly/LyricEffectCanvas.swift \
  Sources/Lyricly/RetroPlayerScene.swift Sources/Lyricly/LyricSceneRenderer.swift \
  Scripts/RenderStudioQA.swift -o "$qa_bundle/Contents/MacOS/StudioQA"
"$qa_bundle/Contents/MacOS/StudioQA" "$project_root/.build/studio-qa"
swiftc -parse-as-library Sources/Lyricly/SceneStyle.swift Sources/Lyricly/AfterglowScore.swift Sources/Lyricly/LyricSnapshot.swift \
  Scripts/ScreenSaverSyncProbe.swift -o .build/ScreenSaverSyncProbe
echo "For live/paused handoff verification with Lyricly running: .build/ScreenSaverSyncProbe --studio"
