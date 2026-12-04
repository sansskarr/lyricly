# Afterglow motion study

Isolated 1280 × 720, 60 fps silent prototypes: the original 16-second study and a revised 20-second study. Neither replaces Y2K, modifies Lyricly, connects to Spotify, reads preferences, or writes playback snapshots. Sample lyrics are original fixtures, not a live-song synchronization claim.

Current words remain sharp vector outlines. At phrase handoff, a finite history of the outgoing glyphs stretches and curls into rose-coloured afterimages, then expires after 2.15 seconds. No arbitrary particles, stock assets or remote generation. Intro and outro leave breathing room. The same timestamp deterministically reproduces the same frame after a backwards seek. The layout uses an aspect-fit 1280 × 720 stage.

This is a motion-direction test, not a finished renderer or proof of sustained live GPU performance. A successful appearance here still needs real song timing, full-script shaping, adaptive long-lyric layout, native live playback testing and preview/saver integration before replacing Y2K. The Reduced Motion test suppresses all trails and translation while retaining timing and fades.

## Study 02

The same four phrases now resolve together, with word-by-word highlighting. Outgoing text briefly leaves a luminous contour before dissolving. Drift, Sweep and Unfurl vary the departure direction and pace; connected light carries into the next phrase. A narrow leading edge and softer tail give the afterimages depth. The last word gets one broader, slower release. All trails expire within 2.55 seconds, leaving an empty final state. Active text stays sharp and unwarped; there are no flashes, generated assets or random particles.

## Reproduce

From the Lyricly workspace:

```sh
swiftc -O -parse-as-library -module-cache-path .build/module-cache Prototypes/Afterglow/AfterglowPrototype.swift -o .build/AfterglowPrototype
.build/AfterglowPrototype artifacts/afterglow-prototype
.build/AfterglowPrototype artifacts/afterglow-prototype-v2 --v2
```

Pass `--stills` to render only design-review PNGs. Video exports receive timestamped names and never overwrite existing clips. macOS video encoding may require execution outside the restricted sandbox.

```sh
swiftc -O -parse-as-library -module-cache-path .build/module-cache Prototypes/Afterglow/InspectExport.swift -o .build/InspectAfterglowExport
.build/InspectAfterglowExport /absolute/path/to/export.mp4
.build/InspectAfterglowExport /absolute/path/to/study-02.mp4 --v2
```

Validation: phrase bounds and clock ordering; no early phrase reveal; finite expiry; pixel-identical deterministic backward seek; compact, ultrawide and reduced-motion snapshots; exported duration, dimensions and frame rate; six decoded video frames for visual review. Production files were not changed.
