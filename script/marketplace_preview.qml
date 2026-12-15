// A landscape marketplace card or a native-width sample player for the README.
import QtQuick
import qs.Commons as Theme
import ".."

Window {
    id: window
    property url playerScreenshot: ""
    property string scene: "marketplace"
    readonly property bool poster: scene === "marketplace"
    width: poster ? 1440 : 492
    height: poster ? 960 : 724
    visible: true
    color: Theme.Color.background

    component Label: Text {
        color: Theme.Color.foreground
        font.family: "monospace"
        textFormat: Text.PlainText
        renderType: Text.NativeRendering
    }

    Loader {
        anchors.fill: parent
        active: !window.poster
        sourceComponent: Component {
            Item {
                PreviewPlayer { x: 16; y: 16; radio: window.scene === "radio" }
            }
        }
    }

    Loader {
        anchors.fill: parent
        active: window.poster
        sourceComponent: Component {
            Item {
                Column {
                    x: 66
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 24
                    Label {
                        text: "MUSIC FOR OMARCHY"
                        font.pixelSize: 25; font.letterSpacing: 6; font.bold: true
                        color: Theme.Color.accent
                    }
                    Label {
                        text: "OmaGAWD"
                        font.pixelSize: 142; font.bold: true; font.letterSpacing: 1
                    }
                    Label {
                        text: "Local files   /   Jellyfin   /   Live radio"
                        font.pixelSize: 29
                    }
                    Item { width: 1; height: 4 }
                    Item {
                        width: 874; height: Math.round(head.implicitHeight * head.scale)
                        PreviewPlayer {
                            id: head
                            transformOrigin: Item.TopLeft
                            radio: true; compact: true
                            scale: 1.9
                        }
                    }
                    Row {
                        spacing: 16
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Winamp soul."
                            font.pixelSize: 33; font.bold: true; color: Theme.Color.accent
                        }
                        Rectangle { width: 142; height: 2; color: "#414868"; anchors.verticalCenter: parent.verticalCenter }
                        Repeater {
                            model: [0.6, 10.6, 20.1, 30.1]
                            DancingLlama {
                                required property real modelData
                                width: 104; height: 88
                                stopped: false; playing: true
                                Component.onCompleted: clock = {elapsed: modelData, playingSince: null}
                            }
                        }
                    }
                }

                // Preserve the complete approved capture and its original spectrum.
                Image {
                    anchors.right: parent.right; anchors.rightMargin: 48
                    anchors.verticalCenter: parent.verticalCenter
                    width: 390; height: parent.height - 72
                    source: window.playerScreenshot
                    visible: source.toString() !== ""
                    fillMode: Image.PreserveAspectFit
                    mipmap: true
                }
                PreviewPlayer {
                    x: 982; y: 144
                    visible: window.playerScreenshot.toString() === ""
                    transformOrigin: Item.TopLeft
                    scale: 0.90
                }
            }
        }
    }
}
