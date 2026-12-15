import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Theme

Rectangle {
    id: root
    required property var app
    readonly property bool radio: !!app.current && app.current.source === "radio"
    readonly property bool localTrack: !!app.current && app.current.source === "local"
    implicitHeight: content.implicitHeight + Style.space(20)
    color: Theme.Color.background
    border.color: Style.normalBorderFor(Theme.Color.foreground, Theme.Color.accent)
    radius: Style.cornerRadius
    ColumnLayout {
        id: content
        anchors.fill: parent; anchors.margins: Style.space(10)
        spacing: Style.space(7)
        RowLayout {
            spacing: Style.space(10)
            DancingLlama {
                objectName: "receiverLlama"
                Layout.preferredWidth: Style.space(40)
                Layout.preferredHeight: Style.space(34)
                playing: app.playing
                stopped: app.state.idle
                reduceMotion: app.state.reduceMotion || false
                visible: app.opened
            }
            AmpText { text: "OMAGAWD"; font.bold: true; font.letterSpacing: 2 }
            Rectangle { Layout.fillWidth: true; height: 1; color: Style.normalBorderFor(Theme.Color.foreground, Theme.Color.accent) }
            AmpButton {
                objectName: "updateAvailableButton"
                visible: !!app.updateInfo && !!app.updateInfo.available
                text: "↑"; hint: "Update available: " + ((app.updateInfo || {}).latest || "")
                lit: true; implicitHeight: Style.space(22)
                onClicked: app.showUpdates()
            }
            AmpText { text: root.radio || (!app.current && app.selectedLibrary === "radio") ? "RADIO" : root.localTrack || (!app.current && app.selectedLibrary === "local") ? "LOCAL" : "JELLYFIN"; font.pixelSize: Style.font.caption; opacity: 0.55 }
            AmpButton { objectName: "settingsButton"; text: "󰒓"; iconOnly: true; hint: "Settings"; lit: app.tab === "settings" || app.tab === "connect" || app.tab === "sources"; implicitHeight: Style.space(22); onClicked: app.showSettings() }
        }
        Rectangle {
            objectName: "playbackDisplay"
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(Style.space(90), readout.implicitHeight + 2 * Style.space(8))
            color: Qt.darker(Theme.Color.background, 1.3)
            border.color: Style.normalBorderFor(Theme.Color.foreground, Theme.Color.accent)
            RowLayout {
                id: readout
                anchors.fill: parent; anchors.margins: Style.space(8); spacing: Style.space(8)
                ColumnLayout {
                    Layout.preferredWidth: Style.space(90)
                    spacing: Style.space(5)
                    AmpText { text: root.radio ? "LIVE" : app.time(app.state.position); font.pixelSize: Style.font.display; color: Theme.Color.accent; font.letterSpacing: 2 }
                    AmpText {
                        objectName: "playbackStatus"
                        text: {
                            if (root.radio && ["unavailable", "connecting", "buffering"].includes(app.state.radioStatus))
                                return app.state.radioStatus.toUpperCase()
                            if (app.state.idle) return "■  STOPPED"
                            if (app.state.paused) return "Ⅱ  PAUSED"
                            if (app.state.buffering) return "BUFFERING"
                            return root.localTrack ? "▶  PLAYING" : "▶  STREAMING"
                        }
                        color: root.radio && app.state.radioStatus === "unavailable" ? Theme.Color.urgent : Theme.Color.accent
                        font.pixelSize: Style.font.caption
                    }
                    Visualizer {
                        objectName: "spectrum"
                        Layout.fillWidth: true
                        Layout.preferredHeight: Style.space(22)
                        levels: app.levels
                        playing: app.opened && app.playing
                    }
                }
                Rectangle { width: 1; Layout.fillHeight: true; color: Style.normalBorderFor(Theme.Color.foreground, Theme.Color.accent) }
                ColumnLayout {
                    Layout.fillWidth: true; spacing: Style.space(5)
                    AmpText { visible: !!app.current; Layout.fillWidth: true; textFormat: Text.PlainText; text: app.current ? root.radio ? (app.state.radioTitle || app.current.title) : app.current.title : ""; font.pixelSize: Style.font.body; color: Theme.Color.accent }
                    AmpText { visible: !!app.current; Layout.fillWidth: true; textFormat: Text.PlainText; text: app.current ? root.radio ? app.current.title + " / " + app.current.artist : app.current.artist + " / " + app.current.album : ""; opacity: 0.8 }
                    RowLayout {
                        visible: !!app.current && (app.state.bitrate > 0 || root.radio)
                        Layout.fillWidth: true
                        spacing: Style.space(10)
                        opacity: 0.5
                        TextMetrics {
                            id: bitrateMetrics
                            font.family: Style.font.family
                            font.pixelSize: Style.font.caption
                            text: "88888 KBPS"
                        }
                        AmpText {
                            visible: app.state.bitrate > 0
                            Layout.minimumWidth: bitrateMetrics.advanceWidth
                            Layout.preferredWidth: bitrateMetrics.advanceWidth
                            Layout.maximumWidth: bitrateMetrics.advanceWidth
                            text: Math.round(app.state.bitrate / 1000) + " KBPS"
                            font.pixelSize: Style.font.caption
                        }
                        AmpText {
                            visible: root.radio
                            Layout.fillWidth: true
                            text: "LIVE RADIO"
                            font.pixelSize: Style.font.caption
                        }
                    }
                    AmpText {
                        objectName: "emptyPlayerHint"
                        visible: !app.current
                        Layout.fillWidth: true
                        text: app.selectedLibrary === "radio" ? "Choose a station in Library" : "Choose music in Library"
                        font.pixelSize: Style.font.caption; opacity: 0.7
                    }
                }
            }
        }
        RowLayout {
            objectName: "seekRow"
            visible: !root.radio
            spacing: Style.space(10)
            AmpText { text: root.radio ? "LIVE" : app.time(app.state.position); font.pixelSize: Style.font.caption; opacity: 0.6 }
            AmpSlider {
                Layout.fillWidth: true; from: 0; to: Math.max(1, app.state.duration); value: app.state.position
                enabled: !app.state.idle && app.state.duration > 0
                Accessible.name: "Track position"
                onMoved: app.send({cmd: "seek", seconds: value})
            }
            AmpText { text: app.time(app.state.duration); font.pixelSize: Style.font.caption; opacity: 0.6 }
        }
        RowLayout {
            spacing: Style.space(5)
            AmpButton { text: "|◀"; hint: "Previous track"; enabled: app.state.queue.length > 0; onClicked: app.send({cmd: "previous"}) }
            AmpButton { text: app.state.paused || app.state.idle ? "▶" : "Ⅱ"; hint: "Play / pause"; lit: !app.state.idle && !app.state.paused; enabled: app.state.queue.length > 0; onClicked: app.send({cmd: "pause"}) }
            AmpButton { text: "■"; hint: "Stop"; enabled: app.state.queue.length > 0; onClicked: app.send({cmd: "stop"}) }
            AmpButton { text: "▶|"; hint: "Next track"; enabled: app.state.queue.length > 0; onClicked: app.send({cmd: "next"}) }
            AmpButton { objectName: "retryRadio"; visible: root.radio && app.state.radioStatus === "unavailable"; text: "RETRY"; hint: "Reconnect to this radio station"; onClicked: app.send({cmd: "radio_retry"}) }
            Item { Layout.preferredWidth: Style.space(4) }
            AmpButton { objectName: "shuffleButton"; text: "󰒝"; iconOnly: true; stateIndicator: true; hint: app.state.shuffle ? "Shuffle: on" : "Shuffle: off"; lit: app.state.shuffle; onClicked: app.send({cmd: "shuffle"}) }
            AmpButton { objectName: "repeatButton"; text: app.state.repeat === "one" ? "󰑘" : "󰑖"; iconOnly: true; stateIndicator: true; hint: app.state.repeat === "one" ? "Repeat: one song" : app.state.repeat === "all" ? "Repeat: all songs" : "Repeat: off"; lit: app.state.repeat !== "off"; onClicked: app.send({cmd: "repeat"}) }
            AmpText { text: "VOL"; font.pixelSize: Style.font.caption; opacity: 0.6 }
            AmpSlider { Layout.fillWidth: true; Layout.minimumWidth: Style.space(60); from: 0; to: 100; value: app.state.volume; Accessible.name: "Volume"; onMoved: app.send({cmd: "volume", value: value}) }
            AmpButton { text: "PL"; hint: "Playlist (P) / Library (L)"; lit: app.playlistOpen; onClicked: { app.playlistOpen = !app.playlistOpen } }
        }
    }
}
