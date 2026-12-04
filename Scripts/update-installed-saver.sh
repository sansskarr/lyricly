#!/bin/zsh
set -euo pipefail

project_root="$(cd "$(dirname "$0")/.." && pwd)"
source_saver="$project_root/dist/Lyricly Screen Saver.saver"
user_library="$(swift -e 'import Foundation; print(FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0].path)')"
installed_saver="$user_library/Screen Savers/Lyricly Screen Saver.saver"

# Updating an existing installation is part of rebuilding. A first installation
# remains the macOS installer workflow, with the user's normal choice of saver.
if [[ ! -d "$installed_saver" ]]; then
  echo "No installed Lyricly saver to update. Open the packaged saver to install it."
  exit 0
fi
for saver in "$source_saver" "$installed_saver"; do
  identifier="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$saver/Contents/Info.plist")"
  if [[ "$identifier" != "xyz.lyricly.screensaver" ]]; then
    echo "Refusing to replace a bundle that is not Lyricly: $saver" >&2
    exit 1
  fi
done
codesign --verify --deep --strict "$source_saver"
if cmp -s "$source_saver/Contents/MacOS/LyriclyScreenSaver" "$installed_saver/Contents/MacOS/LyriclyScreenSaver" \
  && cmp -s "$source_saver/Contents/Info.plist" "$installed_saver/Contents/Info.plist"; then
  echo "Installed Lyricly screen saver is current."
  exit 0
fi

backup_root="$project_root/.build/screen-saver-backups"
mkdir -p "$backup_root"
backup_directory="$(mktemp -d "$backup_root/update-XXXXXX")"
backup_saver="$backup_directory/Lyricly Screen Saver.saver"
mv "$installed_saver" "$backup_saver"
if ! ditto "$source_saver" "$installed_saver" \
  || ! codesign --verify --deep --strict "$installed_saver"; then
  # Preserve any partial copy for inspection and restore the working installation.
  if [[ -e "$installed_saver" ]]; then
    mv "$installed_saver" "$backup_directory/Incomplete Lyricly Screen Saver.saver"
  fi
  mv "$backup_saver" "$installed_saver"
  echo "Saver update failed; restored the previous installation." >&2
  exit 1
fi
cmp "$source_saver/Contents/MacOS/LyriclyScreenSaver" "$installed_saver/Contents/MacOS/LyriclyScreenSaver"
echo "Updated $installed_saver"
echo "Previous version retained at $backup_saver"
echo "A running macOS screen saver host must reopen to load the new bundle."
