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
mkdir -p .build/VisualQA.app/Contents/MacOS
swiftc -O -parse-as-library \
  Sources/Lyricly/SceneStyle.swift \
  Sources/Lyricly/VisualDirector.swift \
  Sources/Lyricly/VisualLibrary.swift Sources/Lyricly/VisualLibraryArtwork.swift \
  Sources/Lyricly/VisualExpandedCatalog.swift Sources/Lyricly/VisualExpandedArtwork.swift Sources/Lyricly/VisualAction.swift Sources/Lyricly/VisualPhraseGrammar.swift \
  Sources/Lyricly/VisualCueScore.swift \
  Sources/Lyricly/VisualWordArt.swift \
  Sources/Lyricly/SculptureScene.swift \
  Sources/Lyricly/ComposedScene.swift \
  Sources/Lyricly/ProceduralVisualScene.swift \
  Scripts/VisualCoverageProbe.swift Scripts/RenderCueQA.swift \
  -o .build/VisualQA.app/Contents/MacOS/CueQA
qa_directory="${LYRICLY_VISUAL_QA_DIR:-.build/visual-release-qa}"
.build/VisualQA.app/Contents/MacOS/CueQA "$qa_directory" --scenes-only --motion --word-library
echo "Visual regression evidence: $qa_directory"
echo "Public distribution is a separate gate: zsh Scripts/check-release.sh"
