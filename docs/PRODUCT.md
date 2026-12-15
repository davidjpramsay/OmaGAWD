# OmaGAWD across Omarchy and macOS

For installation and everyday use, see the [Omarchy guide](OMARCHY.md) or
the [macOS guide](../macOS/README.md). The dated notes below cover development
builds, including changes that may be ahead of the [published releases](https://github.com/davidjpramsay/OmaGAWD/releases).

## Shared design goals

Keep the music workflow consistent across both platforms. Use each platform's
own UI, audio engine, credential store and updater.

- Compact player with an expanding music desk; the Settings cog opens settings
  inside the player and returns to the previous section and compact/expanded state.
- Settings contains Playback, Sources, Updates and Keys/Shortcuts. Jellyfin
  account editing stays inside Sources; keep source setup out of the source menu.
- Jellyfin, explicitly selected local music and saved/discovered radio stations.
- Artist → Album → Song selection updates children without playing. Return or
  double-click replaces the queue and plays; Option/Alt appends without interruption.
- Playlist contains Queue, Saved and Recent. Queue/position restore paused.
  Hosted playlists belong to Jellyfin; device snapshots remain private.
- A static toolbar llama; themed playing colour and dancing player llama.
- Gapless, global normalization, motion and history options. Never rewrite music.
- Keep credentials out of logs, URLs, arguments, snapshots and published assets.
  Bound untrusted input, network responses, metadata, queues and background work.

## Intentional platform differences

| Area | Omarchy | macOS |
|---|---|---|
| UI / audio | Quickshell / mpv | AppKit / AVFoundation |
| Credentials | Secret Service | Keychain |
| Local import | System portal file/folder picker; no drag-and-drop | Native picker and Finder drops |
| Normalization | FFmpeg EBU R128 live loudnorm, true-peak limiting | Native K-weighted live leveler, sample-peak limiting; radio PCM depends on OS support |
| Updates | Explicit native plugin update from stable main | Signed Sparkle release feed |

Do not copy a platform's helpers or restrictions into the other platform merely
to make their implementations identical. Document a deliberate difference here.

## Working on two machines/accounts

Use GitHub as the shared record; neither agent needs the other account's chat.
At the start of work, fetch branches and read this file plus the relevant platform
notes and recent commits. A local, ignored AGENTS.md can point here; do not publish
machine-specific agent instructions or personal configuration.

For each change, record the behaviour, affected platforms, commit/branch and
verification in a shared issue or pull request. Mark each platform as implemented,
verified, intentionally different or pending. Ask the other machine to port the
same change by that link/commit, rather than relying on a remembered conversation.

Use short `codex/` feature branches. A shared development integration branch can
collect both ports after review; `main` stays stable because Omarchy users update
from it. This is a suggested workflow, not an automatically created branch or
publication policy change. Test each implementation on its own OS before stable
publication. Pushes, releases and marketplace submissions are separate actions;
publish a release or marketplace update only when explicitly requested.

## Platform comparison — 15 October 2026

- macOS source: `codex/macos-parity-0.9.2`, `5899ada`. Development 0.3.0;
  the downloadable signed release remains 0.2.2 beta.
- That branch starts from Omarchy development `8f49e9e`. Most of its changes
  port existing Omarchy work; the shared llama shoulder fix already matches.
- This Omarchy follow-up restores compact mode when closing Settings and nests
  Jellyfin account editing under Sources. Signing in opens Library; background
  reconnects preserve the active settings/music section. Signing out from the
  account editor leaves the editor available for another account.
- Native Mac device-playlist preview/append is a remaining parity candidate;
  Omarchy currently offers device save/load/play/rename/forget. Do not describe
  planned functionality as available.
- Mac's reported tests are recorded in `macOS/PORTING-0.3.0.md` on that branch.
  They are not a substitute for running Omarchy tests or for Mac hardware checks.
- This Omarchy follow-up passed 173 isolated backend tests, 39 QML checks and
  native 460-pixel account/Sources rendering and navigation checks, including
  compact return, popup reopen, background reconnect and explicit sign-in/out.

## Omarchy playback controls — 20 October 2026

Shuffle and repeat now use native font icons. Enabled modes show the theme
accent, accent border and a small marker; repeat-one has a distinct “1” icon.
Tooltips and accessible names state off/on/all songs/one song. Keyboard activation
and backend mode cycling are unchanged. Theme palette references are qualified
to avoid the newer Qt Color name collision. Verified with 173 backend tests,
40 QML checks and native themed renders of off/all/one, Library and Settings.
This is local development work; no release or marketplace update is implied.

## Omarchy library — 20 October 2026

Artist and Album panes start with All artists... / All albums... when results exist.
All artists clears both filters; All albums keeps the artist. Search remains in
effect. Click/Space and keyboard browsing update children without playing;
Return/double-click plays the group and Option/Alt appends. The All rows show
song totals and do not inflate artist/album heading counts. Explicitly selecting
an All row enables + ADD; initial/reset browsing keeps + ADD inactive. Empty
results keep their existing message. Revisiting a pane preserves child choices.

Omarchy passed 173 backend tests, 43 QML checks and native 460-pixel renders.
The macOS port is recorded below; no stable publication accompanies this update.

## macOS parity — 21 October 2026

Ported Omarchy development through `e3b6beb` to `codex/macos-parity-0.9.2`
([PR #6](https://github.com/davidjpramsay/OmaGAWD/pull/6)). Native SF Symbols
replace SHF/RPT, including repeat-one. Enabled icons, borders and small markers
use the macOS accent color; tooltips and accessible labels describe the mode.
All artists... / All albums... show song totals, preserve search, clear the
appropriate filters, support group play/append and enable + ADD only after a
selection. Repeated click/Space on All clears child selections; returning focus
to a pane preserves them. Empty searches have no summary rows.

Verified with 74 Swift tests, the full muted native local/Jellyfin/radio playback
fixture, and rendered native controls/library rows. The Mac remains development
0.3.0, build 8; its downloadable signed release and Sparkle feed remain 0.2.2.
No stable release or marketplace submission is part of this port.

## Local Mac installation — 22 October 2026

macOS 0.3.0 build 8 (runtime source `b2e14f4`) was built universal, Developer ID
signed, Apple notarized and installed on the development Mac at the user's
request. Gatekeeper and the exact-bundle playback fixture passed, together with
74 Swift tests. The previous app/state were kept for rollback; live launch,
Jellyfin retrieval and paused queue/position restoration were verified.
Published Mac downloads and the Sparkle feed remain at 0.2.2. No public release,
stable-main merge or Omarchy marketplace submission accompanies this install.

## macOS remote playback — 26 October 2026

Development 0.3.0 build 9 adds background authenticated range loading, bounded
in-memory read-ahead and approximately 30 seconds of preparation/native forward
buffering. Temporary audio GET failures retry the exact remaining range up to
twice; interrupted current tracks can reconnect at their held position twice.
BUFFERING distinguishes network waiting from Pause. Pause/Stop/Seek/Next and
account changes invalidate delayed recovery. Invalid ranges, changed files,
redirects, authentication/certificate errors and playlist mutations do not get
automatic retries. Local files and native live-radio behaviour are unchanged.
The cache is at most 8 MiB per item, with at most 16 pending 1 MiB reads per
item and only the current/next items retained. No audio is cached to disk.

Omarchy is a parity candidate for these remote resilience behaviours; its native
mpv transport should be assessed independently rather than copying AVFoundation
workarounds. This is source/local-install work, not a stable release or store
submission. Validation and installation evidence live in the Mac port notes.

Build 9 was subsequently signed/notarized, passed 84 Swift tests and the full
exact-bundle native playback fixture, and was installed locally on 26 October.
Live queue/account/state restoration was verified; the previous app/data were
retained privately for rollback. Public downloads and the updater feed remain
at Mac 0.2.2, independently of this local installation.

## Omarchy remote playback — 28 October 2026

Ported the user-facing resilience of Mac `d6c16d3` / `f37ec1e`, using mpv rather
than AVFoundation. Jellyfin-only per-file options target 30 seconds of read-ahead,
2 seconds of startup/rebuffer preparation, and RAM-only packet caches capped at
16 MiB forward / 4 MiB backward per demuxer. Prepared gapless successors use the
same policy. Local files and live radio keep their native buffering behaviour.

The authenticated relay retries temporary audio GET failures twice with bounded
backoff. It resumes partial transfers at the exact remaining byte only with a
known response extent and stable ETag/Last-Modified validator; range, length and
entity validation occurs before forwarding resumed bytes. Missing validators on
partial failures stop safely. HTTP 408/429/500/502/503/504 and transient connection
failures qualify; redirects, authentication/certificate errors, changed entities,
malformed ranges and playlist mutations never receive automatic retries. Existing
eight-connection/idle-client limits and current/next-only routes remain.

An interrupted current Jellyfin track can rebuild its engine twice at the held
position, carrying its known entity identity into the new relay. Queue keys,
account identity and retry tokens reject stale callbacks. Failed engines retire
immediately, preventing a prepared successor from starting during backoff.
Pause/Stop/Seek/Next, replacing/removing the current queue, account changes,
updater preparation and shutdown take priority. Append/reorder preserve the
current retry. Exhaustion leaves the queue paused at its position for explicit
Play, including a paused restart. BUFFERING is separate from user Pause, and the
llama/spectrum remain still during buffering. No audio is cached to disk.

Explicit track loads get fresh engine tokens; prepared matching-format gapless
transitions retain their engine. Engine creation belongs to one persistent worker:
Linux parent-death protection follows the spawning thread, so transient retry/IPC
threads must not own a new mpv process. Initial engine idle/pause observations must
not overwrite a requested position or paused load before file-loaded.

Verified with 187 isolated backend tests, 44 QML checks and native bridge/render
checks. Real muted mpv fixtures cover a 12-second initial network delay, pausing
during preparation, truncated-transfer continuation and engine recovery from a
nonzero saved position. Security/control cases cover entity changes, permanent
errors/certificates, retry budgets, cancelled callbacks, account changes and
gapless regressions. Tests use disposable servers; no real playlists are mutated.
Development/local installation only; no stable release or marketplace update.

## Omarchy parity check — 29 October 2026

Compared Mac development through `e79f52c` with Omarchy `ce6d9c6`. The Mac
receiver changes port the existing Omarchy layout; the platforms keep their
native rendering and audio engines. Omarchy already implements the Mac remote
resilience behaviour with its own bounded mpv/relay design.

On-device saved playlists can now be appended with + ADD or Option/Alt row
activation, preserving the current playback and enforcing the saved account
identity and queue limits. Mac's individual saved-playlist track preview and
track-level activation remain a parity candidate. No release is implied.
