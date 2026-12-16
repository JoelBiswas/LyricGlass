# LyricGlass

**0.1.0 · macOS 13+ · Apple silicon**

LyricGlass turns the song playing in Apple Music, Spotify, or YouTube Music into an animated lyric video. Watch phrases land against moving backgrounds, or switch to a scrolling list to read ahead.

![LyricGlass’s built-in lyric preview with a purple parallax background and the next phrase below](docs/screenshots/preview.png)

## Run locally

Install the Xcode Command Line Tools, then run these commands from the project root.

```sh
./Source/build.sh
open LyricGlass.app
```

The script signs and verifies the build before replacing the app in the project folder. If LyricGlass is already running, quit it and reopen it to load the new build.

Click the play icon in the header to try the built-in preview without starting a song.

## Connect a player

| Player | Setup |
| --- | --- |
| Apple Music or Spotify | Play a song in the desktop app and allow Automation access when prompted. |
| YouTube Music in Zen | Open `about:debugging#/runtime/this-firefox`, choose **Load Temporary Add-on**, select [manifest.json](Zen-Extension/manifest.json), and refresh the music tab. Reload the extension after restarting Zen. |
| YouTube Music in Chrome, Brave, or Edge | Enable **View → Developer → Allow JavaScript from Apple Events** and allow Automation access. |
| YouTube Music in Safari | Enable developer features in **Settings → Advanced**, then select **Develop → Allow JavaScript from Apple Events**. |

Browser playback detection is limited to [YouTube Music](https://music.youtube.com/).

## Customize the visuals

Start with a preset, match colors to album artwork, or save your own mix. Adjust phrase transitions, individual letter effects, parallax, and bass shake. Instrumental tracks can show a visualizer in place of lyrics.

![The Visual tab in Settings showing effect sliders and a directional RGB split preview](docs/screenshots/settings.png)

## Adjust synchronization

- Open the timer menu to shift the current recording or adjust the lead for all songs.
- In list view, double-click a line as the singer starts it. For estimated lyrics, mark several lines across the song to improve timing between them.
- Enable **Timing Diagnostics** to inspect playback samples and cue timing. Clock error measures prediction accuracy, not how closely the lyrics match the vocals.

## Privacy and permissions

LyricGlass sends the title, artist, available album, and duration to [LRCLIB](https://lrclib.net/) to find lyrics. The Zen extension sends playback information to a local listener at `127.0.0.1:39427`.

Optional bass detection and vocal learning require macOS 14.2 or later and system audio recording permission. Both hear the entire system mix. Vocal learning also requires speech permission and on-device US English recognition. Audio and transcripts are never saved or uploaded.

See [Read-Me.txt](Read-Me.txt) for the full feature guide, troubleshooting, and release history.
