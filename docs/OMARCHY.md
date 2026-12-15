# OmaGAWD for Omarchy

[Install OmaGAWD](../README.md#install-on-omarchy) · [Keyboard shortcuts](#keyboard-shortcuts) · [Updates and removal](#updates-and-removal) · [macOS guide](../macOS/README.md)

Click the llama in the bar to open the player. On a left or right bar, the player opens towards the middle of the screen. **PL** expands or collapses the lower pane. The cog opens **Settings** and returns you to your previous view when you click it again.

## Music sources

The menu at the top right of the lower pane switches sources. Its label shows the current source, or **Sources** on first use. The small dot marks a connected Jellyfin library. Set up local music and your Jellyfin account under **Settings → Sources**.

### Radio

Choose **Radio → Saved** to start with 14 [Cliamp](https://github.com/bjarneo/cliamp) stations, including Omarchy, Lofi and Synthwave. You can listen without a Cliamp installation or account.

In **Discover**, search [Radio Browser](https://www.radio-browser.info/) by name, genre, country or language. Select a result and choose **+ SAVE**. **− FORGET** removes a saved station while leaving your queue intact.

**LIVE** shows the current broadcast and any song title the station sends. Resuming reconnects to the live stream. If a station drops out, choose **Retry**. Stations need direct public HTTP or HTTPS audio streams. Each connection and redirect must resolve to public addresses. HLS and playlist files are unsupported.

### Local music

Choose **+ Files** or **+ Folder** in **Settings → Sources**. The system file picker returns you to Settings. The player scans the files and folders you choose, including subfolders. **Local Music** appears in the source menu once you add a source.

**Remove** forgets a source and leaves your files and queue intact. Supported formats include MP3, FLAC, AAC, M4A, M4B, ALAC, Ogg, Opus, WAV, AIFF, WMA, APE and WavPack. The player accepts music containers only and rejects scripts and playlist files.

### Jellyfin

Open **Settings → Sources → Connect…**. Use the server’s direct HTTPS address, such as `https://music.example.com`. Include your base path if you use one, for example `https://music.example.com/jellyfin`. Leave out browser paths such as `/web`. The player rejects redirects and requires a certificate trusted by your system.

**If your server only supports HTTP**, set up HTTPS on Jellyfin or a [reverse proxy](https://jellyfin.org/docs/general/post-install/networking/reverse-proxy/) before signing in. Simply changing the letters in the URL won’t enable HTTPS. See [Jellyfin’s networking guide](https://jellyfin.org/docs/general/post-install/networking/) for certificate and base URL settings.

The desktop keyring stores the reconnect token. OmaGAWD never saves your password. A session-only sign-in means you’ll need to sign in again after restarting. If you previously used HTTP, sign in again with the HTTPS address. Saved queues containing Jellyfin music are tied to the original server address and account, so you may need to recreate those queues.

OmaGAWD remembers your last available Jellyfin library. While you browse, the library refreshes every minute. The player buffers audio in memory and shows **BUFFERING** during interruptions. It retries temporary failures a limited number of times and keeps your position. Pause, Stop, Seek and Next take priority. No audio cache is saved to disk.

## Library and playlists

Browse **Artist → Album → Song**. **All artists...** clears both filters. **All albums...** keeps the artist. Search still applies to both rows. Selecting an artist, album or songs enables **+ ADD**. Use **×** in the search box to clear the search and filters.

| Playlist section | What you can do |
| --- | --- |
| **Queue** | Reorder or remove tracks. The queue and position are restored paused when you restart. |
| **Saved → On device** | Save a named queue. Load it paused, play it, append it with **+ ADD**, rename it or delete the saved copy. |
| **Saved → Jellyfin** | Browse playlists and songs on the server. **Load** replaces the queue paused. **Play** starts playback. |
| **Recent** | Revisit the last 30 albums and stations. Clear the list here or turn off history in **Settings → Playback**. |

**Create** saves a Jellyfin-only queue as a private playlist on Jellyfin 10.9 or newer. **Delete** in the Jellyfin tab asks for confirmation and requires permission on the server. It preserves your songs and current queue. Editing an existing server playlist and importing or exporting playlist files are unsupported.

## Keyboard shortcuts

| Key or gesture | Action |
| --- | --- |
| P / L | Toggle Playlist or Library outside text fields |
| Ctrl+F / ⌘F | Clear filters and focus search |
| Tab / Shift+Tab | Cycle through artists, albums and songs, focus radio stations or switch between Jellyfin playlists and their tracks |
| Arrows / Home / End | Browse without playing |
| Click / Space | Select a row or toggle an artist or album filter |
| Return / double-click | Play a library selection, tune in to a station or play a queue entry |
| Alt+Return / Alt-click | Append a library selection, station or saved device playlist without interrupting playback |
| Shift+arrows / Shift-click | Select a range of songs or queue entries |
| Ctrl-click | Toggle individual songs or queue entries |
| Ctrl+A / ⌘A | Select all queue entries |
| Delete / Backspace | Remove selected queue entries |
| Alt+↑ / Alt+↓ | Move the current queue entry |
| Escape | Hide the player and keep listening |

On Mac keyboards, Option is Alt. Command shortcuts accept Meta or translated Control. Media keys work while the player is hidden. To open the player globally, bind a free shortcut such as **Super+Alt+O** to this command in Omarchy.

```sh
omarchy-shell shell summon david.omaamp '{}'
```

Text fields support typing, selection, undo and explicit paste with **Ctrl+V**, **⌘V**, **Shift+Insert**, middle-click or the context menu. Paste runs outside the shell with a 64 KiB limit and a two-second timeout. For input methods that need composition, compose elsewhere and paste.

## Playback

- **Gapless albums** preloads the next music track. Matching formats can play through continuously. Network buffering may still cause a pause.
- **Volume normalization** balances loudness during playback, including radio. It uses EBU R128 at −18 LUFS with a −1.5 dB true peak target. It can soften volume contrasts and add buffering. It needs no tags, scans or changes to your music files.
- **Reduce motion** keeps the player llama still. Spectrum analysis stops while the player is hidden or paused.
- **Shuffle and repeat** use the theme accent and a small marker when enabled. Repeat-one shows **1**. Hover for the current mode. Your volume, shuffle and repeat settings survive restarts.

## Updates and removal

OmaGAWD checks GitHub for stable Omarchy releases when you open it, at most once every six hours per shell session. The **↑** button opens available release notes. **Settings → Updates → Check** retries a check manually. The release notes show which version they describe.

**Update** saves your queue and position, pauses playback and opens the native updater for review and confirmation. The updater follows the repository’s default branch, which can be ahead of the latest release tag. In-app installation is available for the official Git-managed checkout. You can also run the updater in a terminal.

```sh
omarchy plugin update david.omaamp
```

To forget your saved Jellyfin sign-in, sign out under **Settings → Sources → Account…** before removing the plugin. Removal leaves your music and personal data, including saved sources, queues and preferences, in place.

```sh
omarchy plugin remove david.omaamp
```

The optional `scripts/install.sh` installer copies files, adds the widget to the bar and creates a launcher and icon. It refuses to overwrite an existing installation. Copies installed this way cannot use Git updates. If you used that script, remove its launcher at `~/.local/share/applications/omaamp.desktop` and icon at `~/.local/share/icons/hicolor/scalable/apps/omaamp.svg` separately if you no longer want them.

## Resource limits

| Area | Limit |
| --- | --- |
| Jellyfin API | 8 MiB per response, 30-second body read deadline |
| Library or queue | 100,000 tracks and 64 MiB |
| Playlists | 1,000 hosted playlists and 128 on-device playlists |
| Local scan | 1,000,000 directory entries and 100,000 folders |
| Local file probe | 2 MiB of output, 512 MiB address space and 10 seconds per file |
| Local sources | 1 MiB and 1,000 paths |
| Music labels | 512 characters each |
| Radio | 2 MiB per directory response, 1,000 search results and 1,000 saved stations |

## Development previews

From a checkout, run `scripts/preview.sh --edge left` or `scripts/preview.sh --edge right` to test a vertical bar. Top and bottom are also supported. This preview uses your real backend, settings and keyring.

For screenshots with fictional music and stations, run `/usr/bin/python3 script/render_marketplace_preview.py --library` or use `--radio`. These previews use PySide6 and run without a backend or account. See the [platform notes](PRODUCT.md) for implementation details.
