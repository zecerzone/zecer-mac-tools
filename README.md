# Zecer Mac tools

Handy macOS tools for social media – for easily downloading videos from X, or protecting your privacy by stripping metadata from photos and videos before posting. Each one is an AppleScript app with its code in plain sight, so you can read exactly what it does before you open it.

| Tool | What it does | Needs |
| --- | --- | --- |
| [MOV to MP4](mov-to-mp4/) | Converts iPhone `.mov` videos to H.264 + AAC `.mp4` and saves each MP4 to `~/Documents/Zecer Tools` | Nothing; [`ffmpeg`](https://ffmpeg.org/) and [ExifTool](https://exiftool.org/) are optional extras |
| [Photo Cleaner](photo-cleaner/) | Saves copies of photos and videos with the hidden metadata removed (location, camera details, dates) to `~/Documents/Zecer Tools` | `brew install exiftool ffmpeg` |
| [X Downloader](x-downloader/) | Saves the videos or GIFs from an X post to `~/Downloads/X` (GIFs are saved as MP4) | `brew install yt-dlp ffmpeg` |

[Homebrew](https://brew.sh/) installs `ffmpeg`, `exiftool` and `yt-dlp` with the commands above.

## Download

- [MOV to MP4](https://github.com/zecerzone/zecer-mac-tools/raw/main/downloads/MOV-to-MP4.zip)
- [Photo Cleaner](https://github.com/zecerzone/zecer-mac-tools/raw/main/downloads/Photo-Cleaner.zip)
- [X Downloader](https://github.com/zecerzone/zecer-mac-tools/raw/main/downloads/X-Downloader.zip)

Unzip the download and drag the app into your Applications folder, or keep it anywhere you like.

## First launch

The apps are not signed with an Apple developer certificate, so macOS blocks them the first time:

1. Double-click the app and close the warning.
2. Open **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to the app’s name.

You only need to do this once for each app. If you prefer the Terminal, this removes the download flag instead:

```sh
xattr -dr com.apple.quarantine "/Applications/Photo Cleaner.app"
```

## Using them

- **MOV to MP4** and **Photo Cleaner** are drop apps: drag files or folders onto the icon. If you open one instead, it asks whether to choose files or folders. Neither ever changes your originals.
- **X Downloader** opens with a box for the link. If you copied an `x.com` or `twitter.com` link first, it is already filled in.

## Source

Each folder holds the readable source: the AppleScript (`.applescript`) and, for the drop apps, the shell script inside the app bundle. To rebuild an app from its source:

```sh
osacompile -o "Photo Cleaner.app" "photo-cleaner/Photo Cleaner.applescript"
cp photo-cleaner/photo-cleaner.sh "Photo Cleaner.app/Contents/Resources/"
```

## Licence

[MIT + NO CLAUDE (MITNC-1.0)](LICENSE) © 2026 Zecer
