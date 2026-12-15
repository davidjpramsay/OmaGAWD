// Render the real controls with fictional music. No backend, keyring or network.
import QtQuick
import ".."

Column {
    id: preview
    property bool radio: false
    property bool compact: false
    width: 460
    spacing: 12
    QtObject {
        id: demo
        property bool opened: true
        property bool playlistOpen: !preview.compact
        property bool connected: !preview.radio
        property bool hasLocalSources: true
        property bool busy: false
        property bool ready: true
        property bool remembered: connected
        property bool optionHeld: false
        property bool updateTerminalOpened: false
        property string selectedLibrary: preview.radio ? "radio" : "music"
        property string tab: "library"
        property string settingsSection: "playback"
        property var savedPlaylists: []
        property var recentItems: []
        property string username: ""
        property string savedUsername: ""
        property string serverUrl: ""
        property string error: ""
        property var localSources: []
        property var libraries: [{id: "local", name: "Local Music"}, {id: "music", name: "Music"}]
        property var songs: preview.radio ? [radioResults[1]] : [
            {id: "1", artist: "Neon Arcade", albumId: "nightdrive", album: "Nightdrive", title: "After Hours", duration: 321, track: 1},
            {id: "2", artist: "Neon Arcade", albumId: "nightdrive", album: "Nightdrive", title: "City Lights", duration: 246, track: 2},
            {id: "3", artist: "Neon Arcade", albumId: "nightdrive", album: "Nightdrive", title: "Midnight Signal", duration: 284, track: 3},
            {id: "4", artist: "Neon Arcade", albumId: "nightdrive", album: "Nightdrive", title: "Last Train Home", duration: 305, track: 4},
            {id: "5", artist: "Neon Arcade", albumId: "electric", album: "Electric Dreams", title: "Parallel Lines", duration: 262, track: 1},
            {id: "6", artist: "Static Bloom", albumId: "softfocus", album: "Soft Focus", title: "Warm Static", duration: 208, track: 1},
            {id: "7", artist: "Neon Arcade", albumId: "nightdrive", album: "Nightdrive", title: "First Light", duration: 226, track: 5}
        ]
        property var radioResults: [
            {id: "sample:1", title: "Nightdrive FM", artist: "electronic,house,synthwave,retrowave,dance,ambient", country: "United States", source: "radio", duration: 0},
            {id: "sample:2", title: "Warm Static", artist: "lofi,chillhop,jazz,downtempo", country: "United Kingdom", source: "radio", duration: 0},
            {id: "sample:3", title: "Neon Afterhours", artist: "synthwave,retrowave,electronic", country: "Germany", source: "radio", duration: 0},
            {id: "sample:4", title: "Midnight Circuit", artist: "drum and bass,breaks,electronic", country: "Australia", source: "radio", duration: 0},
            {id: "sample:5", title: "Deep Space Radio", artist: "ambient,space music,drone", country: "France", source: "radio", duration: 0},
            {id: "sample:6", title: "Pocket Arcade", artist: "chiptune,8-bit,game music", country: "Japan", source: "radio", duration: 0},
            {id: "sample:7", title: "Low Light Sessions", artist: "jazz,soul,lofi,chill", country: "Canada", source: "radio", duration: 0},
            {id: "sample:8", title: "Electric Boulevard", artist: "house,electronic,disco", country: "Netherlands", source: "radio", duration: 0}
        ].map(row => Object.assign({}, row, {album: "Radio", albumId: "radio"}))
        property bool radioBusy: false
        property string radioError: ""
        property bool radioMore: true
        property int radioOffset: 100
        readonly property var current: Object.assign({key: "sample-queue"}, preview.radio
            ? Object.assign({}, radioResults[0], {artist: "Electronic / house"}) : songs[0])
        property var state: ({queue: [current], index: 0, position: preview.radio ? 0 : 84, duration: current.duration,
            paused: false, idle: false, shuffle: false, repeat: preview.radio ? "off" : "all", volume: 72,
            bitrate: preview.radio ? 128000 : 1077000, radioTitle: "Static Bloom — Warm Static"})
        readonly property bool playing: true
        property var levels: [.58,.64,.82,.72,.53,.65,.85,.60,.44,.58,.71,.52,.40,.55,.37,.28]
        function time(seconds) {
            return Math.floor(seconds / 60).toString().padStart(2, "0") + ":" + (seconds % 60).toString().padStart(2, "0")
        }
        function send(command) {}
        function close() {}
        function showLibrary() {}
        function showSettings() { tab = "settings" }
        function searchRadio(fields, offset) {}
        function cancelRadioSearch() {}
    }
    Receiver { id: receiver; width: parent.width; height: implicitHeight; app: demo }
    Library {
        width: parent.width; height: 692 - receiver.height - preview.spacing
        visible: !preview.compact
        app: demo
        Component.onCompleted: {
            if (preview.radio) { radioTab = "discover"; station = "sample:1" }
            else { artist = "Neon Arcade"; album = "nightdrive"; selectedSongs = ["1"] }
        }
    }
}
