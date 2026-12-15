# OmaGAWD

**A Winamp-inspired music player for the Omarchy bar and the macOS menu bar.**

Play your own files, stream from Jellyfin or tune in to live radio. The 16-band spectrum follows the music. The llama knows four dances.

[Omarchy marketplace](https://omarchyplugins.com/plugin.html?id=david.omaamp) · [Download for macOS](https://github.com/davidjpramsay/OmaGAWD/releases/tag/macos-v0.2.2-beta.1) · [Omarchy guide](docs/OMARCHY.md) · [macOS guide](macOS/README.md)

## Install on Omarchy

**Manual setup is required for playback.** OmaGAWD uses `mpv` for local files, Jellyfin and radio. Standard Omarchy installations don’t include it. Run this command in a terminal to install it if needed.

```sh
omarchy pkg add mpv
```

Then install and enable OmaGAWD.

```sh
omarchy plugin add https://github.com/davidjpramsay/OmaGAWD.git --enable
```

Click the llama in your bar. **Radio and local music work without a Jellyfin account.**

<p align="center">
  <img src="assets/library-preview.png" width="48%" alt="OmaGAWD playing After Hours with the artist, album and song lists open">
  <img src="assets/radio-preview.png" width="48%" alt="OmaGAWD tuned to Nightdrive FM with the radio discovery filters and stations open">
</p>

### Play something

| Source | Getting started |
| --- | --- |
| Radio | Choose **Radio** from the menu at the top right of the library. Double-click a station or press **Return**. |
| Files | Open **Settings → Sources**, then choose **+ Files** or **+ Folder**. |
| Jellyfin | Open **Settings → Sources → Connect…** and sign in with your server’s [direct HTTPS address](docs/OMARCHY.md#jellyfin). |

### Listen from the keyboard

Press **Ctrl+F** to search. Use **Tab** and the **arrow keys** to browse artists, albums and songs. **Return** plays your selection. **Alt+Return** adds it to the queue without interrupting the current track.

**P** toggles the playlist, **L** toggles the library and **Escape** hides the player. Media keys still work while it’s hidden. [All shortcuts](docs/OMARCHY.md#keyboard-shortcuts)

### Make it yours

- The player follows your Omarchy theme and opens from any edge of the screen.
- **Playlist → Saved** keeps named queues on your device and opens playlists hosted on Jellyfin. **Recent** brings back albums and stations.
- **Settings → Playback** lets you choose gapless playback, volume normalization, listening history and reduced motion. Your queue and position return paused when you restart.

<details>
<summary>See the llama’s four moves</summary>

<img src="assets/llama-dances.gif" width="480" alt="The llama does the running man, side shuffle, head bang and twerk">

</details>

### Requirements, updates and removal

The plugin uses Quickshell, mpv, Python 3 with `python-gobject`, `libsecret` (`secret-tool`), FFmpeg (`ffprobe`), GTK 4, the desktop file picker portal and `wl-clipboard` (`wl-paste`). No pip or npm packages are needed.

Use **Settings → Updates** to check for a release, or run `omarchy plugin update david.omaamp`. Updating pauses playback. To remove the plugin, run `omarchy plugin remove david.omaamp`. Your music, settings and saved sign-in remain. [Installation details and cleanup](docs/OMARCHY.md#updates-and-removal)

## macOS

[Download the signed macOS 0.2.2 beta](https://github.com/davidjpramsay/OmaGAWD/releases/tag/macos-v0.2.2-beta.1) for Apple silicon or Intel on macOS 14 or later. Drag OmaGAWD to Applications, launch it and press **Command+Option+O**. The [macOS guide](macOS/README.md) covers its controls, supported formats and built-in updater.

## Project

To [report a problem](https://github.com/davidjpramsay/OmaGAWD/issues), include your platform, OmaGAWD version, music source and the steps that trigger it. Leave out passwords, tokens and private server addresses.

[Releases](https://github.com/davidjpramsay/OmaGAWD/releases) · [Development notes](docs/PRODUCT.md) · [MIT licence](LICENSE)
