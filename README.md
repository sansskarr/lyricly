# Lyricly

Lyricly is a native Mac app that performs the lyrics of whatever you are playing, word by word, as it is sung. Play a song in Spotify or Apple Music, pick a style, and the lyric becomes the picture: a neon sign, a typewriter, a poster, a wall of words gliding past. It also runs as a screen saver and can appear over the lock screen.

**Status:** private beta. The app works day to day on the Mac it is built on and is now going to a few testers. It is not signed with an Apple Developer ID yet, so macOS asks for an extra step the first time it is opened (see [docs/TESTING.md](docs/TESTING.md)).

## What it does

- **Follows your music.** Spotify or Apple Music, one at a time, read from the desktop app through macOS Automation. No account, no login, no web API for playback.
- **Finds the lyrics.** Timed lyrics are looked up from [LRCLIB](https://lrclib.net). Where a song has word timings, every word lands as it is sung; otherwise each line is paced across its length. Your own `.lrc` files can be dropped into the Lyrics folder.
- **Performs them in 24 styles.** Ship, Fisheye, Marquee, Visual, Neon, Departures, Karaoke, Spotlight, Typewriter, Sleeve, Source, Collage, Poster, Refrain, Interface, Groove, Gather, Scrawl, Warp, Focus, and four immersive ones: Kaleidoscope, Liquid, Tunnel and Bloom. Each has its own colours and lettering, saved per style.
- **Goes beyond the window.** Full screen, a screen saver that performs whatever the app is playing, a lock screen view, and a Now Playing card with play, pause and skip.
- **Shows new listeners around.** A first-run tour, made as a short film in the app's own styles (Help ▸ Welcome Tour to see it again).
- **Reads English and Hindi.** Devanagari is shaped as whole words and never split or tracked letter by letter.

## Requirements

- macOS 14 or later, on Apple silicon or Intel. The packaged build carries both; it has been used daily on Apple silicon and only launched in translation on the Intel side.
- Spotify or the Music app, to follow real songs. A demo song plays otherwise.
- To build: Xcode with the Metal toolchain (the shaders are compiled by `xcrun metal`), and Swift 6.

## Build and run

Run from source, with the demo song or your own music:

```sh
swift run
```

Build the double-clickable app and the screen saver into `dist/`:

```sh
LYRICLY_UPDATE_INSTALLED_SAVER=0 zsh Scripts/package-app.sh
open dist/Lyricly.app
```

`LYRICLY_UPDATE_INSTALLED_SAVER=0` builds without touching a screen saver that is already installed. Leave it off to update the installed one as part of packaging, or install it from inside the app (sidebar ▸ Screen saver ▸ Install).

The package is built for Apple silicon and Intel together (`LYRICLY_ARCHS="arm64"` builds one alone, which is quicker) and is signed ad hoc unless `LYRICLY_SIGNING_IDENTITY` names a certificate.

## Tests

```sh
swift build --build-tests
zsh Scripts/prepare-tests.sh
swift test
```

`prepare-tests.sh` compiles the Fisheye shader into the test bundle. Without it the Fisheye tests draw nothing and fail. The suite covers lyric matching and timing, every playback state, every style against hard English and Hindi lines in every font, Ship's motion frame by frame, the tour, the screen saver installer, and reading both music apps.

Some tests are review aids that only run when asked, and write pictures to a folder:

| Variable | What it draws |
| --- | --- |
| `LYRICLY_QA=<folder>` | Every style and font with hard lyrics, and a table of lyric ink at the frame edge |
| `LYRICLY_SHIP_SHEET=<folder>` | Ship, frame by frame |
| `LYRICLY_TOUR_PROBE=<folder>` | Every scene of the tour |
| `LYRICLY_LOCK_PROBE=<folder>` | The lock screen view |

## How it is put together

| Where | What |
| --- | --- |
| `Sources/Lyricly/LyriclyApp.swift` | The app, its menus, and `LyricPlayer`: the song clock, the music source, lyrics lookup, and the state handed to the screen saver |
| `Sources/Lyricly/SpotifyPlaybackProvider.swift` | Reading Spotify and Apple Music, and covers for Apple Music songs |
| `Sources/Lyricly/SyncedLyricsProvider.swift`, `LyricsDocumentDecoder.swift` | Finding, ranking and decoding timed lyrics |
| `Sources/Lyricly/PlaybackPresentation.swift` | What a style is given to perform at each moment: a line, its word times, and something for every break in the song |
| `Sources/Lyricly/SceneStyle.swift` | The styles, and the options each one offers |
| `Sources/Lyricly/*Scene.swift`, `LyricEffectCanvas.swift` | The styles themselves. Each is a pure function of the song clock, so the app, the full-screen view and the screen saver draw the same thing |
| `Sources/Lyricly/Shaders/` | Metal shaders for Fisheye, the edits and the immersive styles |
| `Sources/Lyricly/StudioWindow.swift`, `NowPlayingStage.swift`, `Onboarding.swift`, `LockScreenStage.swift` | The window, Now Playing, the tour, and the lock screen view |
| `Sources/LyriclyScreenSaver/` | The screen saver. It compiles the same scene files and reads the app's state from a shared file |
| `Scripts/` | Packaging, measurement and render tools |

## Privacy

- Lyricly asks macOS for permission to read your music app, once. It reads what is playing, and only plays, pauses or skips when you press those buttons in Lyricly. It does not read your library.
- To find lyrics it sends the song's title, artist, album and length to LRCLIB.
- It downloads the cover. For Apple Music, a song with no cover in the Music app is looked up in Apple's catalogue by artist and title.
- Nothing else leaves the Mac. There are no accounts and no analytics.
- On the Mac itself, what is playing is handed to the screen saver through a named pasteboard and a file in `/Users/Shared`. Other apps you run could read the song and lyric line from the pasteboard.

## Known limits

- **Not notarised.** macOS blocks the first launch on another Mac until it is allowed in System Settings. The screen saver may not load on another Mac for the same reason; when macOS has marked it that way, Lyricly says so instead of reporting it as simply installed.
- **The screen saver needs the app open.** It performs what the app is playing.
- **The lock screen view uses a private macOS interface.** It is off by default, has a Preview button, and may stop working in a future macOS. With more than one display it covers only the main one.
- **Full screen uses your second display** if you have one, and the display the window is on otherwise.
- **Lyrics depend on what exists.** Many songs have line timings only, and some have none. Word timings that turn out to be junk are refused.
- **Apple Music is new.** Songs, covers, timing and lyrics have been seen working; radio streams and play, pause and skip have not been exercised yet.
- **Only English and Hindi have been checked** for overflow and crowding across the styles.

## What is next

1. A round with a few testers on their own Macs and their own music, and fixes from what they find.
2. An Apple Developer ID, so the app and the screen saver are signed and notarised and open without a warning.
3. Apple Music hardening: radio streams, transport controls, songs with no artwork.
4. The lock screen view tried on more Macs and macOS versions.
5. Lower processor use while a picture is moving.
6. More scripts checked beyond English and Hindi.

## Third-party

Lyricly uses [Yams](https://github.com/jpsim/Yams) (MIT) to read lyric files; its notice ships inside the app. Lyrics come from LRCLIB and belong to their owners. Spotify and Apple Music are trademarks of their owners; Lyricly is not affiliated with either.
