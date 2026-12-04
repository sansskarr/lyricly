# Testing Lyricly

Thank you for trying this. It is an early build, so expect rough edges, and please say what you find.

## Opening it the first time

Lyricly is not yet signed with an Apple Developer ID, so macOS will refuse to open it at first. This is expected.

1. Unzip `Lyricly-beta.zip` and drag **Lyricly** into your Applications folder.
2. Double-click it. macOS says it could not verify the app. Click **Done**.
3. Open **System Settings ▸ Privacy & Security**, scroll down to the message about Lyricly, and click **Open Anyway**. Confirm with your password or Touch ID.
4. Lyricly opens. From now on it opens normally.

You need macOS 14 or later. The build runs on Apple silicon and Intel Macs; it has had far more use on Apple silicon, so if you are on Intel, say so in your report.

## Connecting your music

Open Spotify or Apple Music and play a song. In the tour, choose **Connect Spotify** or **Connect Apple Music**. macOS asks once whether Lyricly may control that app: click **Allow**. Lyricly reads what is playing, and only plays, pauses or skips when you press those buttons in Lyricly.

If you clicked Don't Allow by mistake: System Settings ▸ Privacy & Security ▸ Automation ▸ Lyricly, and switch your music app on.

## Things worth trying

- The tour, start to finish. Was anything unclear, slow or broken?
- Five or six styles with your own music. Which do you like? Does anything overflow, overlap or become hard to read?
- Songs in different languages, long lines, fast songs, songs with long instrumental breaks.
- Are the words in time with the singing? If not, click the song's name (bottom left) and nudge the timing.
- Full screen (Shift-Command-F), and the Now Playing card (click the cover, bottom left).
- The screen saver: sidebar ▸ Screen saver ▸ Install, then choose Lyricly in System Settings. Keep Lyricly open. macOS may refuse to load it from this test build; Lyricly will say "macOS may block this test build" if so. Whether it loads for you or not is worth telling us.
- The lock screen view: sidebar ▸ Lock screen ▸ Preview, then switch it on and lock your Mac with a song playing.

## Telling us what happened

For anything wrong, the most useful report is:

- what you did, and what you expected,
- the song and artist, and whether it was Spotify or Apple Music,
- the style you were in,
- a screenshot or a short screen recording,
- your Mac model and macOS version ( ▸ About This Mac).

## What Lyricly sends

The song's title, artist, album and length go to LRCLIB to find lyrics. The cover is downloaded; for Apple Music it may be looked up from Apple by artist and title. Nothing else leaves your Mac.

## Removing it

Quit Lyricly and drag it from Applications to the Bin. If you installed the screen saver, delete `Lyricly Screen Saver.saver` from the `Library/Screen Savers` folder in your home folder.
