import QtQuick
import QtQuick.Effects
import Quickshell
import qs.Commons
import qs.Commons as Theme
import qs.Ui as UI

UI.BarWidget {
    id: root
    moduleName: "david.omaamp"
    implicitWidth: button.implicitWidth
    implicitHeight: button.implicitHeight

    readonly property bool opened: player.opened
    function open(payload) {
        player.open()
        if (payload && payload.view === "library") player.showLibrary()
        else if (payload && payload.view === "settings") player.showSettings(true)
    }
    function close() { player.close() }
    function toggle() { player.toggle() }
    function closeForPopoutSwitch() { close() }

    OmaAmp {
        id: player
        bar: root.bar
        anchorItem: button
        // The player owns its popup. The bar marks only popups owned by the
        // outer widget, so this keeps the llama free of an open-panel underline.
    }

    TextMetrics {
        id: statusGlyphMetrics
        text: "󰕾"
        font.family: button.fontFamily
        font.pixelSize: Math.max(1, Math.round(button.fontSize))
    }

    UI.WidgetButton {
        id: button
        anchors.fill: parent
        bar: root.bar
        labelVisible: false
        hasVisualContent: true
        fontSize: Style.bar.iconFont
        tooltipText: "OmaGAWD · Music"
        fixedWidth: root.vertical ? -1 : Style.bar.statusSlot
        fixedHeight: root.vertical ? Style.bar.statusSlot : -1
        pressFeedbackButtons: Qt.LeftButton

        Item {
            anchors.centerIn: parent
            // Keep the SVG upright and preserve its optical size. BarIconButton
            // normalizes custom artwork to the stock icon size on Omarchy 4.5.
            width: Math.min(button.width, button.height, Style.bar.iconCanvas,
                            Math.max(1, Math.round(statusGlyphMetrics.tightBoundingRect.height * 1.2)))
            height: width
            scale: button.pressScale

            Image {
                id: llama
                anchors.fill: parent
                source: Qt.resolvedUrl("assets/llama.svg")
                sourceSize: Qt.size(64, 64)
                fillMode: Image.PreserveAspectFit
                visible: false
            }
            MultiEffect {
                anchors.fill: parent
                source: llama
                colorization: 1
                colorizationColor: player.playing ? Theme.Color.accent : button.foreground
            }
        }
        onPressed: function(mouseButton) {
            if (mouseButton === Qt.LeftButton)
                root.toggle()
        }
    }
}
