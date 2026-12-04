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
cp "$project_dir"/*.qml "$project_dir/backend.py" "$project_dir/preferences.py" "$project_dir/playback_store.py" "$project_dir/stream_proxy.py" "$project_dir/process_guard.py" "$project_dir/session_store.py" "$project_dir/spectrum.py" "$project_dir/mpris.py" "$project_dir/local_library.py" "$project_dir/radio_library.py" "$project_dir/radio_store.py" "$project_dir/radio_browser.py" "$project_dir/radio_transport.py" "$project_dir/network_policy.py" "$project_dir/update_check.py" "$project_dir/bounded_process.py" "$project_dir/clipboard_io.py" "$project_dir/metadata.py" "$project_dir/media_policy.py" "$project_dir/collection_store.py" "$project_dir/jellyfin_playlists.py" "$project_dir/drop_receiver.py" "$project_dir/file_picker.py" "$project_dir/local_music_window.py" "$project_dir/manifest.json" "$project_dir/README.md" "$plugin_dir/"
cp "$project_dir"/*.js "$plugin_dir/"
cp -r "$project_dir/assets" "$plugin_dir/"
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
