#!/bin/zsh
set -euo pipefail
project_root="${0:A:h:h}"
app_bundle="$project_root/dist/Lyricly.app"
saver_bundle="$project_root/dist/Lyricly Screen Saver.saver"
for bundle in "$app_bundle" "$saver_bundle"; do
    test -d "$bundle"
    codesign --verify --deep --strict "$bundle"
    signature="$(codesign -dv --verbose=2 "$bundle" 2>&1)"
    if [[ "$signature" != *"Authority=Developer ID Application:"* ]]; then
        print -u2 "BLOCKED: $bundle is not Developer ID signed. Local QA only."
        exit 1
    fi
done
spctl --assess --type execute --verbose=2 "$app_bundle"
xcrun stapler validate "$app_bundle"
print "Signing and app notarization checks passed. This does not certify licensing, billing, or device QA."
