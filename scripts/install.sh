#!/usr/bin/env bash
# Install a copy; no shell config is overwritten and no package files are edited.
set -euo pipefail
project_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
plugin_dir="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins/david.omaamp"
for executable in python3 mpv quickshell omarchy secret-tool ffprobe wl-paste; do
  command -v "$executable" >/dev/null || { echo "Missing dependency: $executable" >&2; exit 1; }
done
/usr/bin/python3 -c "import gi; gi.require_version('Gtk', '4.0'); from gi.repository import Gio, GLib, Gtk" || { echo "Missing dependency: python-gobject / GTK 4" >&2; exit 1; }
if [[ -e "$plugin_dir" ]]; then
  echo "Plugin already exists at $plugin_dir; update its files deliberately." >&2
  exit 1
fi
mkdir -p "$plugin_dir"
cp "$project_dir"/*.qml "$project_dir"/*.js "$project_dir"/{manifest.json,README.md,LICENSE} "$plugin_dir/"
cp "$project_dir"/{app_version,backend,bounded_process,clipboard_io,collection_store}.py \
   "$project_dir"/{drop_receiver,file_picker,jellyfin_playlists,local_library,local_music_window}.py \
   "$project_dir"/{media_policy,metadata,mpris,network_policy,playback_store,preferences,process_guard}.py \
   "$project_dir"/{radio_browser,radio_library,radio_store,radio_transport,session_store,spectrum,stream_proxy,update_check}.py \
   "$plugin_dir/"
cp -r "$project_dir/assets" "$plugin_dir/"
mkdir -p "$plugin_dir/docs" "$plugin_dir/macOS"
cp "$project_dir"/docs/{OMARCHY,PRODUCT}.md "$plugin_dir/docs/"
cp "$project_dir/macOS/README.md" "$plugin_dir/macOS/"
icon_dir="${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/scalable/apps"
mkdir -p "$icon_dir"
cp "$project_dir/assets/omagawd-icon.svg" "$icon_dir/omaamp.svg"
omarchy-shell shell rescanPlugins
# Registry rescanning is asynchronous; wait for discovery before enabling.
for attempt in {1..50}; do
  if omarchy-shell shell listPlugins | python3 -c 'import json,sys; sys.exit(not any(p["id"] == "david.omaamp" for p in json.load(sys.stdin)))'; then
    break
  fi
  sleep 0.1
done
omarchy plugin enable david.omaamp
omarchy bar put david.omaamp --section right --before omarchy.audio
mkdir -p "${XDG_DATA_HOME:-$HOME/.local/share}/applications"
cat > "${XDG_DATA_HOME:-$HOME/.local/share}/applications/omaamp.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=OmaGAWD
Comment=Jellyfin, local music and radio player
Exec=omarchy-shell shell summon david.omaamp {}
Icon=omaamp
Terminal=false
Categories=AudioVideo;Audio;Player;
Keywords=Music;Jellyfin;Radio;Winamp;
DESKTOP
omarchy-shell shell summon david.omaamp '{}'
