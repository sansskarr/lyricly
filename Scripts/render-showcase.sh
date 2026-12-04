#!/bin/zsh
# Renders deterministic stills of every scene. Usage: render-showcase.sh [output-dir] [filter]
set -euo pipefail
project_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$project_root"
export CLANG_MODULE_CACHE_PATH="$project_root/.build/module-cache"
bundle="$project_root/.build/Showcase.app"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"
if [[ -f dist/Lyricly.app/Contents/Resources/default.metallib ]]; then
  cp dist/Lyricly.app/Contents/Resources/default.metallib "$bundle/Contents/Resources/default.metallib"
fi
sources=(Sources/Lyricly/*.swift)
sources=(${sources:#*LyriclyApp.swift})
sources=(${sources:#*SpotifyPlaybackProvider.swift})
sources=(${sources:#*SyncedLyricsProvider.swift})
sources=(${sources:#*LyricsDocumentDecoder.swift})
sources=(${sources:#*VisualTagger.swift})
sources=(${sources:#*BrandIdentity.swift})
sources=(${sources:#*PlaybackPresentation.swift})
sources=(${sources:#*LyricSnapshot.swift})
swiftc -O -parse-as-library $sources Scripts/RenderShowcase.swift -o "$bundle/Contents/MacOS/Showcase"
"$bundle/Contents/MacOS/Showcase" "${1:-$project_root/.build/showcase}" "${2:-}"
