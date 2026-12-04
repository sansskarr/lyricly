# Lyricly app icon

Approved 30 September 2026: optical warped lowercase L, cobalt tile, warm ivory contours, acid-lime inner contour. The app icon, studio lockup and saver waiting state share this identity. It does not recolour or redesign lyric scenes.

- `Lyricly-approved-concept.png`: user-approved colour concept, retained unchanged.
- `../../Sources/Lyricly/Resources/LyriclyBrand.png`: canonical transparent-exterior production master, prepared with the built-in image generator using the imagegen skill. Used for both in-app branding and native icon generation.
- `Lyricly.icns`: standard multi-resolution macOS app icon, rebuilt by `Scripts/build-app-icon.sh` whenever the app is packaged.

Only the exterior is transparent; the blue tile and its internal negative spaces remain opaque. Keep the original master rather than rebuilding from an already downscaled representation.

## Final preparation prompt

Use case: background-extraction. Image 1 is the EDIT TARGET: approved Lyricly macOS icon, electric cobalt rounded-square tile containing nested warm-ivory and acid-lime warped lowercase L. Remove ONLY the warm-grey exterior surrounding the blue rounded-square tile and replace that exterior with genuine alpha transparency. Keep the entire cobalt tile fully opaque, including all blue negative spaces between letter contours. Preserve the exact glyph geometry, contour widths, palette, flat style, tile rounding, scale, positions, margins and canvas proportions. No restyling or redrawing, no added shadow, text or outline. The transparent exterior and corners must be clean, with no grey halo or checkerboard baked into pixels. Output the same approved icon isolated on a genuinely transparent background.

The artwork is generated, not a trademark-clearance result. Signing and notarization for commercial distribution are separate release tasks.
