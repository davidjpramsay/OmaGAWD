#!/usr/bin/env bash
set -euo pipefail
preview_edge=top
if [[ ${1:-} == --edge ]]; then
    case ${2:-} in
        top|bottom|left|right) preview_edge=$2 ;;
        *) printf 'Usage: %s [--edge top|bottom|left|right] [quickshell options]\n' "$0" >&2; exit 2 ;;
    esac
    shift 2
fi
export OMAGAWD_PREVIEW_EDGE=$preview_edge
project_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
preview_dir=$(mktemp -d /tmp/omaamp-preview.XXXXXX)
trap 'rm -rf -- "$preview_dir"' EXIT
ln -s /usr/share/omarchy/shell/Commons "$preview_dir/Commons"
ln -s /usr/share/omarchy/shell/Ui "$preview_dir/Ui"
ln -s "$project_dir" "$preview_dir/Amp"
cat > "$preview_dir/shell.qml" <<'QML'
import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Theme
import qs.Ui as UI
import "Amp" as Amp
ShellRoot {
    UI.PluginBarApi {
        id: previewBar
        pluginId: "david.omaamp"
        moduleName: "david.omaamp"
        position: Quickshell.env("OMAGAWD_PREVIEW_EDGE")
        vertical: position === "left" || position === "right"
        foreground: Theme.Color.foreground
        barForeground: Theme.Color.foreground
        background: Theme.Color.background
        fontFamily: Style.font.family
        barSize: vertical ? Style.bar.sizeVertical : Style.bar.sizeHorizontal
    }
    PanelWindow {
        anchors {
            top: previewBar.vertical || previewBar.position === "top"
            bottom: previewBar.vertical || previewBar.position === "bottom"
            left: !previewBar.vertical || previewBar.position === "left"
            right: !previewBar.vertical || previewBar.position === "right"
        }
        implicitWidth: previewBar.vertical ? previewBar.barSize : 0
        implicitHeight: previewBar.vertical ? 0 : previewBar.barSize
        exclusionMode: ExclusionMode.Ignore
        color: Theme.Color.background
        Amp.BarWidget {
            x: previewBar.vertical ? 0 : parent.width - width - Style.gapsOut
            y: previewBar.vertical ? Style.gapsOut : 0
            bar: previewBar
            Component.onCompleted: Qt.callLater(open)
        }
    }
}
QML
quickshell -p "$preview_dir/shell.qml" "$@"
