import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Theme
import qs.Ui as UI

Rectangle {
    id: root
    required property var app
    component SourceAction: Controls.MenuItem {
        id: action
        implicitHeight: Style.space(28)
        contentItem: AmpText { text: action.text; verticalAlignment: Text.AlignVCenter; opacity: action.enabled ? 1 : 0.4 }
        background: Rectangle { color: action.highlighted ? Style.hoverFill : "transparent"; radius: Style.cornerRadius }
    }
    readonly property bool editingText: server.activeFocus || username.activeFocus || password.activeFocus || search.activeFocus || playlistName.activeFocus || hostedName.activeFocus || radioGenre.activeFocus || radioCountry.activeFocus || radioLanguage.activeFocus
    property string savedPlaylistId: ""
    property string recentId: ""
    property string savedScope: app.connected && app.selectedLibrary !== "local" && app.selectedLibrary !== "radio" ? "jellyfin" : "device"
    readonly property bool playlistMode: app.tab === "queue" || app.tab === "saved" || app.tab === "recent"
    readonly property bool hostedMode: app.tab === "saved" && savedScope === "jellyfin"
    property string hostedPlaylistId: ""
    property string hostedSong: ""
    property string hostedDeleteId: ""
    property string hostedDeleteName: ""
    property bool hostedDeleteFocusPending: false
    readonly property var hostedSelected: (app.hostedPlaylists || []).find(r => r.id === root.hostedPlaylistId) || null
    onHostedPlaylistIdChanged: hostedDeleteId = ""
    property bool hostedFocusPending: false
    readonly property bool hostedQueue: app.connected && app.state.queue.length > 0 && app.state.queue.every(r => (!r.source || r.source === "jellyfin") && !r.path && !r.radioUrl)
    function openHosted() { if (hostedMode && app.refreshHosted) app.refreshHosted(false) }
    onHostedModeChanged: { hostedDeleteId = ""; hostedDeleteFocusPending = false; if (hostedMode) Qt.callLater(function() { root.openHosted(); root.focusSaved() }) }
    function chooseHosted(key) { if (hostedPlaylistId !== key) { hostedPlaylistId = key; hostedSong = ""; app.readHosted(key) } }
    function cycleHosted(backward) {
        if (hostedDeleteId) {
            if (cancelHostedDelete.activeFocus) confirmHostedDelete.forceActiveFocus()
            else cancelHostedDelete.forceActiveFocus()
            return
        }
        if (hostedList.listFocused) hostedTracks.focusList()
        else if (hostedTracks.listFocused || !backward) hostedList.focusList()
        else hostedTracks.focusList()
    }
    function refreshHostedSelection() { if (hostedMode && hostedPlaylistId && !app.hostedBusy && app.hostedItemsId === hostedPlaylistId) app.readHosted(hostedPlaylistId) }
    readonly property bool radioMode: app.selectedLibrary === "radio"
    property string radioTab: "saved"
    function radioCountryLabel(value) {
        if (/^(the )?united states( of america)?$/i.test(value || "")) return "United States"
        if (/^(the )?united kingdom( of great britain and northern ireland)?$/i.test(value || "")) return "United Kingdom"
        return value || ""
    }
    function radioFields() { return {name: search.text, genre: radioGenre.text, country: radioCountry.text, language: radioLanguage.text} }
    function discoverRadio() { if (app.ready && !app.radioBusy) app.searchRadio(radioFields(), 0) }
    function radioEdited() { if (radioMode && radioTab === "discover" && app.cancelRadioSearch) app.cancelRadioSearch() }
    readonly property var radioRows: radioTab === "discover" ? (app.radioResults || []) : app.songs
    readonly property string emptyStations: {
        if (radioTab === "saved")
            return app.songs.length ? "No saved stations match your search." : "Find stations in Discover and choose + SAVE."
        if (app.radioBusy) return "Searching stations…"
        if (app.radioError) return app.radioError
        if (app.radioMore) return "No matches on this page. Choose MORE to keep looking."
        return app.radioOffset > 0 ? "No stations found. Try fewer filters." : "Search stations worldwide"
    }
    property string station: ""
    property bool radioFocusPending: false
    function focusRadioWhenReady() {
        if (!radioFocusPending || !radioMode || !app.songs.length || !app.songs.every(s => s.source === "radio")) return
        radioFocusPending = false
        Qt.callLater(function() { if (root.radioMode && app.tab === "library") stationList.focusList() })
    }
    onRadioModeChanged: focusRadioWhenReady()
    property string artist: ""
    property string album: ""
    property bool allSelected: false
    property var selectedSongs: []
    property var selectedQueue: []
    property string folder: ""
    readonly property string currentFolder: app.selectedLibrary || folders.currentValue || ""
    readonly property string query: search.text.trim().toLowerCase()
    readonly property var filtered: {
        const rows = radioMode ? radioRows : app.songs
        if (!query) return rows
        return rows.filter(s => (s.artist + " " + s.album + " " + s.title).toLowerCase().includes(query))
    }
    onFilteredChanged: {
        // Never leave Save or Forget targeting a station hidden by a filter.
        if (radioMode && station && !filtered.some(row => row.id === station)) station = ""
    }
    readonly property var artistSongs: filtered.filter(s => !artist || s.artist === artist)
    readonly property var albumSongs: artistSongs.filter(s => !album || s.albumId === album)
    readonly property bool hasMusicSelection: allSelected || !!artist || !!album || selectedSongs.length > 0
    readonly property int selectedQueueIndex: app.state.queue.findIndex(s => s.key === root.selectedQueue[0])
    readonly property var chosenSongs: selectedSongs.length ? albumSongs.filter(s => selectedSongs.indexOf(s.id) >= 0) : albumSongs
    readonly property var artistRows: unique(filtered, "artist")
    readonly property var albumRows: unique(artistSongs, "albumId")
    readonly property var artistBrowserRows: artistRows.length ? [{key: "", label: "All artists...", detail: String(filtered.length), summary: true}].concat(artistRows) : []
    readonly property var albumBrowserRows: albumRows.length ? [{key: "", label: "All albums...", detail: String(artistSongs.length), summary: true}].concat(albumRows) : []
    readonly property var songRows: albumSongs.map(s => ({key: s.id, label: (s.track ? String(s.track).padStart(2, "0") + "  " : "") + s.title, detail: app.time(s.duration)}))
    readonly property var queueRows: app.state.queue.map((s, i) => ({key: s.key, label: String(i + 1).padStart(2, "0") + "  " + s.artist + " — " + s.title, detail: s.source === "radio" ? "LIVE" : app.time(s.duration)}))
    function focusPlaylist() { queueList.focusList() }
    function focusSaved() {
        if (hostedMode) {
            hostedFocusPending = !(app.hostedPlaylists || []).length
            if (!hostedFocusPending) hostedList.focusList()
        } else savedList.focusList()
    }
    function focusRecent() { recentList.focusList() }
    function focusLocalPicker(folder) { (folder ? addLocalFolder : addLocalFiles).forceActiveFocus() }
    function cycleLists(backward) {
        if (radioMode) {
            stationList.focusList()
            return
        }
        const lists = [artistList, albumList, songList]
        const current = lists.findIndex(item => item.listFocused)
        const next = current < 0 ? (backward ? 2 : 0) : (current + (backward ? 2 : 1)) % 3
        lists[next].focusList()
    }
    function focusSearch() {
        radioGenre.clear(); radioCountry.clear(); radioLanguage.clear()
        search.clear()
        root.artist = ""
        root.album = ""
        root.selectedSongs = []
        root.allSelected = false
        root.station = ""
        search.forceActiveFocus(Qt.ShortcutFocusReason)
    }
    function unique(songs, field) {
        var map = Object.create(null)
        songs.forEach(s => { var key = s[field]; if (!map[key]) map[key] = {key: key, label: field === "albumId" ? s.album : s.artist, count: 0}; map[key].count++ })
        return Object.keys(map).map(k => ({key: k, label: map[k].label, detail: String(map[k].count)})).sort((a,b) => a.label.localeCompare(b.label))
    }
    function select(keys, key, modifiers, rows) {
        if ((modifiers & Qt.ShiftModifier) && keys.length) {
            var start = rows.findIndex(r => r.key === keys[0]), end = rows.findIndex(r => r.key === key)
            if (start >= 0 && end >= 0) return rows.slice(Math.min(start, end), Math.max(start, end) + 1).map(r => r.key)
        }
        if (modifiers & Qt.ControlModifier) return keys.indexOf(key) >= 0 ? keys.filter(k => k !== key) : keys.concat([key])
        return [key]
    }
    function playMusic(items) {
        if (!items.length || app.busy) return
        selectedQueue = []
        app.send({cmd: "replace_play", ids: items.map(s => s.id)})
    }
    function appendMusic(items) {
        if (!items.length || app.busy) return
        app.send({cmd: "add", ids: items.map(s => s.id)})
    }
    function addMusic() { app.send({cmd: "add", ids: chosenSongs.map(s => s.id)}) }
    function playQueue(key) { app.send({cmd: "play", index: app.state.queue.findIndex(s => s.key === key)}) }
    function move(delta) {
        var index = app.state.queue.findIndex(s => s.key === selectedQueue[0])
        if (index >= 0) app.send({cmd: "move", index: index, delta: delta})
    }
    color: Theme.Color.background
    border.color: Style.normalBorderFor(Theme.Color.foreground, Theme.Color.accent)
    radius: Style.cornerRadius
    Connections {
        target: app
        ignoreUnknownSignals: true
        function onRadioSaved(stationId) {
            if (!root.radioMode || app.tab !== "library") return
            root.radioTab = "saved"; root.focusSearch()
            if (app.songs.some(row => row.id === stationId)) root.station = stationId
            Qt.callLater(function() { if (root.radioMode && app.tab === "library" && root.radioTab === "saved") stationList.focusList() })
        }
        function onSavedPlaylistsChanged() { if (!(app.savedPlaylists || []).some(r => r.id === root.savedPlaylistId)) root.savedPlaylistId = "" }
        function onConnectedChanged() { root.hostedDeleteId = ""; if (app.connected) Qt.callLater(root.openHosted) }
        function onOpenedChanged() { if (!app.opened) root.hostedDeleteId = "" }
        function onHostedBusyChanged() {
            if (!app.hostedBusy && root.hostedDeleteFocusPending) {
                root.hostedDeleteFocusPending = false
                if (root.hostedMode) Qt.callLater(root.focusSaved)
            }
        }
        function onReadyChanged() { if (app.ready) Qt.callLater(root.openHosted) }
        function onHostedPlaylistsChanged() {
            if (!(app.hostedPlaylists || []).some(r => r.id === root.hostedPlaylistId)) { root.hostedPlaylistId = ""; root.hostedSong = "" }
            if (root.hostedMode && root.hostedFocusPending && (app.hostedPlaylists || []).length) {
                root.hostedFocusPending = false
                Qt.callLater(function() { if (root.hostedMode) hostedList.focusList() })
            }
        }
        function onHostedCreated(key) { root.hostedPlaylistId = key; root.hostedSong = ""; hostedName.clear() }
        function onRecentItemsChanged() { if (!(app.recentItems || []).some(r => r.id === root.recentId)) root.recentId = "" }
        function onSongsChanged() { Qt.callLater(function() {
            if (!root.filtered.some(s => s.artist === root.artist)) root.artist = ""
            if (!root.artistSongs.some(s => s.albumId === root.album)) root.album = ""
            root.selectedSongs = root.selectedSongs.filter(id => root.albumSongs.some(s => s.id === id))
            root.focusRadioWhenReady()
        }) }
    }
    ColumnLayout {
        anchors.fill: parent; anchors.margins: Style.space(10); spacing: Style.space(8)
        RowLayout {
            AmpText { text: "OMAGAWD / MUSIC DESK"; font.bold: true; font.letterSpacing: 2 }
            Rectangle { Layout.fillWidth: true; height: 1; color: Style.normalBorderFor(Theme.Color.foreground, Theme.Color.accent) }
            AmpButton { text: "×"; hint: "Hide music desk"; implicitHeight: Style.space(24); onClicked: app.playlistOpen = false }
        }
        RowLayout {
            spacing: Style.space(6)
            AmpButton { objectName: "playlistTab"; text: "PLAYLIST"; hint: "Playlist (P)"; lit: root.playlistMode; onClicked: app.tab = "queue" }
            AmpButton { objectName: "libraryTab"; text: "LIBRARY"; hint: "Library (L)"; lit: app.tab === "library"; onClicked: app.tab = "library" }
            Item { Layout.fillWidth: true }
            AmpButton {
                id: accountButton
                text: radioMode ? "Radio ▾" : app.selectedLibrary === "local" ? (app.hasLocalSources ? "Local Music ▾" : "Sources ▾") : app.connected ? "Jellyfin ▾" : "Sources ▾"
                hint: "Choose music source"
                lit: app.tab === "sources" || app.tab === "connect"
                implicitWidth: accountLabel.implicitWidth + Style.space(14)
                contentItem: Row {
                    id: accountLabel
                    spacing: Style.space(5)
                    AmpText { text: "●"; visible: app.connected && app.selectedLibrary !== "local" && !root.radioMode; color: Theme.Color.accent; anchors.verticalCenter: parent.verticalCenter }
                    AmpText { text: accountButton.text; color: Theme.Color.foreground; font.bold: accountButton.lit; anchors.verticalCenter: parent.verticalCenter }
                }
                onClicked: sourceMenu.open()
                Controls.Menu {
                    id: sourceMenu
                    x: accountButton.width - width
                    y: accountButton.height + Style.space(4)
                    width: Style.space(195)
                    padding: Style.space(4)
                    background: Rectangle { color: Theme.Color.background; border.color: Style.normalBorderFor(Theme.Color.foreground, Theme.Color.accent); radius: Style.cornerRadius }
                    SourceAction {
                        objectName: "jellyfinSource"
                        text: app.connected ? "Jellyfin" : "Connect to Jellyfin…"
                        enabled: !app.busy
                        onTriggered: {
                            const remote = app.libraries.find(item => item.id === app.lastRemoteLibrary)
                                || app.libraries.find(item => item.id !== "local" && item.id !== "radio")
                            if (app.connected && remote) { app.showLibrary(); app.send({cmd: "library", folder: remote.id}) }
                            else app.showAccount()
                        }
                    }
                    SourceAction {
                        text: "Local Music"
                        visible: app.hasLocalSources || false
                        height: visible ? implicitHeight : 0
                        enabled: !app.busy
                        onTriggered: { app.showLibrary(); app.send({cmd: "library", folder: "local"}) }
                    }
                    SourceAction {
                        objectName: "radioSource"
                        text: "Radio"
                        onTriggered: { root.radioTab = "saved"; root.focusSearch(); root.radioFocusPending = true; app.showLibrary(); app.send({cmd: "library", folder: "radio"}); root.focusRadioWhenReady() }
                    }
                }
            }
        }
        Rectangle { Layout.fillWidth: true; height: 1; color: Style.normalBorderFor(Theme.Color.foreground, Theme.Color.accent) }
        RowLayout {
            objectName: "playlistSections"
            visible: root.playlistMode
            Layout.fillWidth: true
            spacing: Style.space(6)
            AmpButton { objectName: "queueSection"; text: "QUEUE"; hint: "Current playback queue"; lit: app.tab === "queue"; onClicked: app.tab = "queue" }
            AmpButton { objectName: "savedPlaylistsTab"; text: "SAVED"; hint: "Named playlists"; lit: app.tab === "saved"; onClicked: app.tab = "saved" }
            AmpButton { objectName: "recentTab"; text: "RECENT"; hint: "Recently played albums and stations"; lit: app.tab === "recent"; onClicked: app.tab = "recent" }
            Item { Layout.fillWidth: true }
        }
        RowLayout {
            visible: app.tab === "settings"
            Layout.fillWidth: true
            Repeater {
                model: [{key: "playback", label: "PLAYBACK"}, {key: "sources", label: "SOURCES"}, {key: "updates", label: "UPDATES"}, {key: "shortcuts", label: "KEYS"}]
                AmpButton {
                    required property var modelData
                    objectName: "settings-" + modelData.key
                    text: modelData.label; lit: app.settingsSection === modelData.key
                    onClicked: { app.editingJellyfin = false; app.settingsSection = modelData.key; if (modelData.key === "updates") app.checkUpdates(false) }
                }
            }
            Item { Layout.fillWidth: true }
        }
        Controls.ScrollView {
            visible: app.tab === "settings" && app.settingsSection === "playback"
            Layout.fillWidth: true; Layout.fillHeight: true; contentWidth: availableWidth; clip: true
            ColumnLayout {
                width: parent.width; spacing: Style.space(12)
                AmpToggle { objectName: "gaplessToggle"; text: "Gapless albums"; checked: app.state.gapless !== false; onToggled: app.send({cmd: "gapless", value: checked}) }
                AmpText { Layout.fillWidth: true; text: "Continuous playback between tracks with matching audio formats. Network buffering can still cause a pause."; wrapMode: Text.WordWrap; elide: Text.ElideNone; opacity: 0.65 }
                AmpToggle { objectName: "normalizationToggle"; text: "Volume normalization"; checked: !!app.state.normalization; onToggled: app.send({cmd: "normalization", value: checked}) }
                AmpText { Layout.fillWidth: true; text: "Balance loudness automatically across music and radio. May soften volume contrasts and add buffering."; wrapMode: Text.WordWrap; elide: Text.ElideNone; opacity: 0.65 }
                AmpToggle { objectName: "reduceMotionToggle"; text: "Reduce motion"; checked: !!app.state.reduceMotion; onToggled: app.send({cmd: "reduce_motion", value: checked}) }
                AmpText { Layout.fillWidth: true; text: "Keep the llama still while music plays."; wrapMode: Text.WordWrap; opacity: 0.65 }
                AmpToggle { objectName: "rememberRecentToggle"; text: "Remember recently played"; checked: app.state.keepRecent !== false; onToggled: app.send({cmd: "keep_recent", value: checked}) }
                AmpButton { objectName: "clearRecent"; text: "Clear recently played"; enabled: !!(app.recentItems || []).length; onClicked: app.send({cmd: "recent_clear"}) }
            }
        }
        ColumnLayout {
            visible: app.tab === "saved"
            Layout.fillWidth: true
            RowLayout {
                AmpButton { objectName: "hostedScope"; text: "JELLYFIN"; lit: root.savedScope === "jellyfin"; onClicked: root.savedScope = "jellyfin" }
                AmpButton { objectName: "deviceScope"; text: "ON DEVICE"; lit: root.savedScope === "device"; onClicked: root.savedScope = "device" }
                Item { Layout.fillWidth: true }
            }
        }
        ColumnLayout {
            visible: root.hostedMode
            Layout.fillWidth: true; Layout.fillHeight: true; spacing: Style.space(8)
            RowLayout {
                Layout.fillWidth: true
                AmpTextField { id: hostedName; app: root.app; objectName: "hostedPlaylistName"; maximumLength: 80; Layout.fillWidth: true; placeholderText: "Playlist name"; Accessible.name: "New Jellyfin playlist name"; enabled: app.connected && !app.hostedBusy; onAccepted: if (createHosted.enabled) createHosted.clicked() }
                AmpButton { id: createHosted; objectName: "createHostedPlaylist"; text: "CREATE"; hint: "Create a private Jellyfin playlist from the queue"; enabled: root.hostedQueue && !!hostedName.text.trim() && !app.hostedBusy; onClicked: app.createHosted(hostedName.text) }
            }
            AmpText {
                Layout.fillWidth: true; wrapMode: Text.WordWrap; elide: Text.ElideNone; opacity: 0.65
                text: !app.connected ? "Connect to Jellyfin in Settings → Sources." : root.hostedQueue ? "Create from your queue · private on Jellyfin." : "Queue Jellyfin songs to create a playlist."
            }
            TextList {
                id: hostedList; objectName: "hostedPlaylistList"
                Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: Style.space(90)
                enabled: app.connected && (!app.hostedBusy || app.hostedAction === "read")
                heading: "JELLYFIN PLAYLISTS"
                rows: (app.hostedPlaylists || []).map(r => ({key: r.id, label: r.name, detail: r.count === null ? "" : String(r.count)}))
                selected: [root.hostedPlaylistId]
                emptyText: !app.connected ? "Connect to Jellyfin first." : app.hostedBusy ? "Loading playlists…" : "No music playlists yet. Create one from your queue."
                onChosen: function(key) { root.chooseHosted(key) }
                onNavigated: function(key) { root.chooseHosted(key) }
                onActivated: function(key) { if (!app.hostedBusy) app.loadHosted(key, true, 0) }
            }
            TextList {
                id: hostedTracks; objectName: "hostedPlaylistTracks"
                Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: Style.space(130)
                enabled: !app.hostedBusy
                heading: "SONGS"
                rows: app.hostedItemsId === root.hostedPlaylistId ? (app.hostedSongs || []).map(r => ({key: r.entry, label: r.artist + " — " + r.title, detail: app.time(r.duration)})) : []
                selected: [root.hostedSong]
                emptyText: app.hostedBusy ? "Loading…" : root.hostedPlaylistId ? "This playlist is empty." : "Choose a Jellyfin playlist above."
                onChosen: function(key) { root.hostedSong = key }
                onNavigated: function(key) { root.hostedSong = key }
                onActivated: function(key) { app.loadHosted(root.hostedPlaylistId, true, Number(key)) }
            }
            AmpText { Layout.fillWidth: true; visible: !!app.hostedNotice; text: app.hostedNotice || ""; color: Theme.Color.accent; wrapMode: Text.WordWrap; elide: Text.ElideNone }
            AmpText { Layout.fillWidth: true; visible: !!app.hostedError; text: app.hostedError || ""; color: Theme.Color.urgent; wrapMode: Text.WordWrap; elide: Text.ElideNone }
            ColumnLayout {
                visible: !!root.hostedDeleteId
                Layout.fillWidth: true
                AmpText { text: "Delete “" + root.hostedDeleteName + "” from Jellyfin? Songs and the current queue are kept."; Layout.fillWidth: true; wrapMode: Text.WordWrap; elide: Text.ElideNone }
                RowLayout {
                    AmpButton { id: cancelHostedDelete; objectName: "cancelHostedDelete"; text: "CANCEL"; enabled: !app.hostedBusy; onClicked: { root.hostedDeleteId = ""; root.focusSaved() } Keys.onEscapePressed: clicked(); Keys.onReturnPressed: clicked(); Keys.onEnterPressed: clicked() }
                    AmpButton { id: confirmHostedDelete; objectName: "confirmHostedDelete"; text: "DELETE"; enabled: !!root.hostedDeleteId && app.connected && !app.hostedBusy; onClicked: { const key = root.hostedDeleteId; root.hostedDeleteId = ""; root.hostedDeleteFocusPending = true; app.deleteHosted(key) } Keys.onEscapePressed: cancelHostedDelete.clicked(); Keys.onReturnPressed: clicked(); Keys.onEnterPressed: clicked() }
                }
            }
            RowLayout {
                visible: !root.hostedDeleteId
                AmpButton { objectName: "loadHostedPlaylist"; text: "LOAD"; hint: "Load into the queue, paused"; enabled: !!root.hostedPlaylistId && !app.hostedBusy; onClicked: app.loadHosted(root.hostedPlaylistId, false, 0) }
                AmpButton { objectName: "playHostedPlaylist"; text: "PLAY"; enabled: !!root.hostedPlaylistId && !app.hostedBusy; onClicked: app.loadHosted(root.hostedPlaylistId, true, 0) }
                Item { Layout.fillWidth: true }
                AmpButton { objectName: "deleteHostedPlaylist"; text: "DELETE"; hint: "Delete the selected playlist from Jellyfin"; enabled: !!root.hostedSelected && root.hostedSelected.canDelete !== false && app.connected && !app.hostedBusy; onClicked: { root.hostedDeleteName = root.hostedSelected.name; root.hostedDeleteId = root.hostedPlaylistId; cancelHostedDelete.forceActiveFocus() } }
                AmpButton { objectName: "retryHostedPlaylists"; text: "RETRY"; visible: !!app.hostedError; enabled: !app.hostedBusy; onClicked: app.refreshHosted(true) }
            }
        }
        ColumnLayout {
            visible: app.tab === "saved" && root.savedScope === "device"
            Layout.fillWidth: true; Layout.fillHeight: true; spacing: Style.space(10)
            RowLayout {
                Layout.fillWidth: true
                AmpTextField { id: playlistName; app: root.app; objectName: "playlistName"; Layout.fillWidth: true; maximumLength: 80; placeholderText: "Playlist name"; Accessible.name: "Playlist name"; onAccepted: if (text.trim() && app.state.queue.length) app.send({cmd: "playlist_save", name: text}) }
                AmpButton { objectName: "saveQueue"; text: "SAVE QUEUE"; enabled: !!playlistName.text.trim() && app.state.queue.length > 0; onClicked: app.send({cmd: "playlist_save", name: playlistName.text}) }
            }
            TextList {
                id: savedList
                addEnabled: true; addHeld: app.optionHeld || false
                Layout.fillWidth: true; Layout.fillHeight: true
                heading: "SAVED PLAYLISTS"; rows: (app.savedPlaylists || []).map(r => ({key: r.id, label: r.name, detail: String(r.count)})); selected: [root.savedPlaylistId]
                emptyText: "Give your queue a name and save it above."
                onChosen: function(key) { root.savedPlaylistId = key; playlistName.text = (app.savedPlaylists || []).find(r => r.id === key).name }
                onNavigated: function(key) { root.savedPlaylistId = key; playlistName.text = (app.savedPlaylists || []).find(r => r.id === key).name }
                onActivated: function(key) { app.send({cmd: "collection_load", section: "playlists", id: key, play: true}) }
                onAppendRequested: function(key) { app.send({cmd: "collection_append", id: key}) }
            }
            RowLayout {
                AmpButton { objectName: "loadSavedPlaylist"; text: "LOAD"; enabled: !!root.savedPlaylistId; onClicked: app.send({cmd: "collection_load", id: root.savedPlaylistId, play: false}) }
                AmpButton { text: "PLAY"; enabled: !!root.savedPlaylistId; onClicked: app.send({cmd: "collection_load", id: root.savedPlaylistId, play: true}) }
                AmpButton { objectName: "appendSavedPlaylist"; text: "+ ADD"; hint: "Add the saved playlist to the queue"; enabled: !!root.savedPlaylistId; onClicked: app.send({cmd: "collection_append", id: root.savedPlaylistId}) }
                AmpButton { objectName: "renamePlaylist"; text: "RENAME"; enabled: !!root.savedPlaylistId && !!playlistName.text.trim() && (app.savedPlaylists || []).some(r => r.id === root.savedPlaylistId && r.name !== playlistName.text.trim()); onClicked: app.send({cmd: "playlist_rename", id: root.savedPlaylistId, name: playlistName.text}) }
                Item { Layout.fillWidth: true }
                AmpButton { objectName: "deletePlaylist"; text: "DELETE"; hint: "Forget this named playlist; keep files and current queue"; enabled: !!root.savedPlaylistId; onClicked: { app.send({cmd: "playlist_delete", id: root.savedPlaylistId}); root.savedPlaylistId = "" } }
            }
        }
        ColumnLayout {
            visible: app.tab === "recent"
            Layout.fillWidth: true; Layout.fillHeight: true
            TextList {
                id: recentList
                Layout.fillWidth: true; Layout.fillHeight: true
                heading: "RECENTLY PLAYED"; rows: (app.recentItems || []).map(r => ({key: r.id, label: r.name, detail: r.source === "radio" ? "RADIO" : String(r.count)})); selected: [root.recentId]
                emptyText: "Albums and stations appear here after you play them."
                onChosen: function(key) { root.recentId = key }
                onNavigated: function(key) { root.recentId = key }
                onActivated: function(key) { app.send({cmd: "collection_load", section: "recent", id: key, play: true}) }
            }
            RowLayout {
                AmpButton { text: "PLAY"; enabled: !!root.recentId; onClicked: app.send({cmd: "collection_load", section: "recent", id: root.recentId, play: true}) }
                Item { Layout.fillWidth: true }
                AmpButton { text: "CLEAR RECENT"; enabled: !!(app.recentItems || []).length; onClicked: { app.send({cmd: "recent_clear"}); root.recentId = "" } }
            }
        }
        Controls.ScrollView {
            visible: app.tab === "settings" && app.settingsSection === "shortcuts"
            Layout.fillWidth: true; Layout.fillHeight: true
            contentWidth: availableWidth
            clip: true
            ColumnLayout {
                width: parent.width
                spacing: Style.space(10)
                AmpText { text: "KEYBOARD SHORTCUTS"; font.bold: true; Layout.fillWidth: true }
                Repeater {
                    model: [
                        ["P / L", "Playlist / library (outside text fields)"],
                        ["Ctrl+F / ⌘F", "Clear filters and focus search"],
                        ["Tab / Shift+Tab", "Cycle through artists, albums and songs or focus the station list"],
                        ["↑ / ↓ / Home / End", "Browse without starting playback"],
                        ["Space / click", "Select or toggle an artist/album filter"],
                        ["Return / double-click", "Play the selection or start from a queue entry"],
                        ["Alt+Return / Alt-click", "Append music, a station or a saved device playlist"],
                        ["Shift+↑/↓ / Shift-click", "Select a range of songs or queue entries"],
                        ["Ctrl-click", "Toggle individual songs or queue entries"],
                        ["Ctrl+A / ⌘A", "Select the entire queue"],
                        ["Delete / Backspace", "Remove selected queue entries"],
                        ["Alt+↑/↓", "Move the current queue entry"],
                        ["Escape", "Hide the player and keep listening"],
                        ["Media keys", "Play/pause, previous, next, even while hidden"]
                    ]
                    delegate: ColumnLayout {
                        required property var modelData
                        Layout.fillWidth: true; spacing: Style.space(2)
                        AmpText { text: modelData[0]; color: Theme.Color.accent; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                        AmpText { text: modelData[1]; Layout.fillWidth: true; wrapMode: Text.WordWrap; elide: Text.ElideNone; opacity: 0.7 }
                    }
                }
                AmpText { text: "On a Mac keyboard, use Option for Alt. You can bind Super+Alt+O in Omarchy to open the player."; Layout.fillWidth: true; wrapMode: Text.WordWrap; elide: Text.ElideNone; opacity: 0.7 }
            }
        }
        ColumnLayout {
            visible: app.tab === "settings" && app.settingsSection === "updates"
            Layout.fillWidth: true; Layout.fillHeight: true; spacing: Style.space(10)
            AmpText {
                objectName: "updateStatus"
                text: {
                    const info = app.updateInfo || {}
                    if (app.updateChecking) return "Checking for updates…"
                    if (app.updateError) return "Update check unavailable"
                    if (!info.current) return "Check for the latest Omarchy release"
                    if (info.available) return "Update available · " + info.current + " → " + info.latest
                    if (info.latest && info.current !== info.latest)
                        return "Installed · " + info.current + "    Latest release · " + info.latest
                    return "You’re up to date · " + info.current
                }
                color: (app.updateInfo || {}).available ? Theme.Color.accent : Theme.Color.foreground
                Layout.fillWidth: true; wrapMode: Text.WordWrap; elide: Text.ElideNone
            }
            AmpText {
                text: app.updateError || ""
                visible: !!app.updateError; color: Theme.Color.urgent
                Layout.fillWidth: true; wrapMode: Text.WordWrap; elide: Text.ElideNone
            }
            Controls.ScrollView {
                Layout.fillWidth: true; Layout.fillHeight: true
                contentWidth: availableWidth; clip: true
                AmpText {
                    objectName: "updateNotes"
                    width: parent.width
                    text: (app.updateInfo || {}).notes ? "Release notes · " + app.updateInfo.latest + "\n\n" + app.updateInfo.notes
                        : "Published Omarchy release notes appear here. Checks run when you open the player, at most once every six hours."
                    wrapMode: Text.WordWrap; elide: Text.ElideNone
                }
            }
            AmpText {
                text: app.updateTerminalOpened ? "Finish or cancel in the terminal, then check again." : (app.updateInfo || {}).managed ? "Updates pause music and keep your queue and position. Confirm the changes in the terminal." : "Updating here needs a Git-managed OmaGAWD installation. See the README for installation instructions."
                visible: !!(app.updateInfo || {}).current && (app.updateTerminalOpened || !!(app.updateInfo || {}).available || !(app.updateInfo || {}).managed)
                Layout.fillWidth: true; wrapMode: Text.WordWrap; elide: Text.ElideNone; opacity: 0.65
            }
            RowLayout {
                Layout.fillWidth: true
                AmpButton { objectName: "checkUpdates"; text: "Check"; enabled: !app.updateChecking && !app.updateInstalling; onClicked: app.checkUpdates(true) }
                AmpButton { objectName: "viewUpdateRelease"; text: "Release notes ↗"; visible: !!(app.updateInfo || {}).url; onClicked: app.viewUpdateRelease() }
                Item { Layout.fillWidth: true }
                AmpButton { objectName: "installUpdate"; visible: !!(app.updateInfo || {}).available || app.updateInstalling || app.updateTerminalOpened; text: app.updateInstalling ? "Preparing…" : app.updateTerminalOpened ? "Updater opened" : "Update"; lit: true; enabled: !!(app.updateInfo || {}).available && !!(app.updateInfo || {}).managed && app.ready && !app.updateInstalling && !app.updateChecking && !app.updateTerminalOpened; onClicked: app.installUpdate() }
            }
        }
        ColumnLayout {
            visible: app.tab === "sources" || (app.tab === "settings" && app.settingsSection === "sources" && !app.editingJellyfin)
            Layout.fillWidth: true; Layout.fillHeight: true
            spacing: Style.space(10)
            RowLayout {
                Layout.fillWidth: true
                AmpText { text: app.connected ? "Jellyfin · " + app.username : "Jellyfin not connected"; Layout.fillWidth: true }
                AmpButton { objectName: "jellyfinAccount"; text: app.connected ? "Account…" : "Connect…"; onClicked: app.showAccount() }
            }
            Rectangle { Layout.fillWidth: true; height: 1; color: Style.normalBorderFor(Theme.Color.foreground, Theme.Color.accent) }
            RowLayout {
                Layout.fillWidth: true
                AmpText { text: "LOCAL MUSIC"; font.pixelSize: Style.font.caption; Layout.fillWidth: true }
                AmpButton { id: addLocalFiles; objectName: "addLocalFiles"; text: "+ Files"; enabled: app.ready && !app.busy; onClicked: app.chooseLocal(false) }
                AmpButton { id: addLocalFolder; objectName: "addLocalFolder"; text: "+ Folder"; enabled: app.ready && !app.busy; onClicked: app.chooseLocal(true) }
            }
            ListView {
                id: localSourceList
                objectName: "localSourceList"
                visible: count > 0
                Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: Style.space(90)
                clip: true; spacing: Style.space(10)
                boundsBehavior: Flickable.StopAtBounds
                model: app.localSources || []
                Controls.ScrollBar.vertical: Controls.ScrollBar { }
                delegate: Column {
                    required property string modelData
                    width: localSourceList.width
                    spacing: Style.space(4)
                    RowLayout {
                        width: parent.width
                        spacing: Style.space(10)
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: Style.space(4)
                            AmpText { Layout.fillWidth: true; text: modelData.split("/").filter(Boolean).pop() || "/"; wrapMode: Text.WrapAnywhere; elide: Text.ElideNone }
                            AmpText { objectName: "localSourcePath"; Layout.fillWidth: true; text: modelData; font.pixelSize: Style.font.caption; wrapMode: Text.WrapAnywhere; elide: Text.ElideNone; opacity: 0.6 }
                        }
                        AmpButton { objectName: "removeLocalSource"; text: "Remove"; hint: "Forget this source; keep files and the current queue"; enabled: app.ready && !app.busy; onClicked: app.removeLocal(modelData) }
                    }
                    Rectangle { width: parent.width; height: 1; color: Style.normalBorderFor(Theme.Color.foreground, Theme.Color.accent) }
                }
            }
            AmpText { visible: !localSourceList.count; text: "No local music added yet."; Layout.fillWidth: true; opacity: 0.6 }
            Item { visible: !localSourceList.count; Layout.fillHeight: true }
        }
        ColumnLayout {
            visible: app.tab === "settings" && app.settingsSection === "sources" && app.editingJellyfin
            Layout.fillWidth: true; Layout.fillHeight: true
            spacing: Style.space(8)
            RowLayout {
                Layout.fillWidth: true
                AmpText { text: "JELLYFIN"; font.bold: true; Layout.fillWidth: true }
                AmpButton { objectName: "backToSources"; text: "Sources"; enabled: !app.busy; onClicked: app.showSources() }
            }
            AmpText { text: app.connected ? "Connected as " + app.username : "Sign in to your server."; opacity: 0.65; Layout.fillWidth: true }
            AmpText {
                objectName: "jellyfinHttpsNote"
                visible: !app.connected
                text: "Use an HTTPS address with a trusted certificate. If your server only supports HTTP, set up HTTPS on Jellyfin or a reverse proxy first."
                Layout.fillWidth: true
                opacity: 0.65
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
            }
            AmpText { text: "JELLYFIN SERVER"; font.pixelSize: Style.font.caption; visible: !app.connected }
            AmpTextField { app: root.app; font.pixelSize: Style.font.bodySmall; verticalPadding: Style.space(5); id: server; objectName: "serverInput"; maximumLength: 4096; Layout.fillWidth: true; text: app.serverUrl; placeholderText: "https://music.example.com"; visible: !app.connected; enabled: !app.busy; Accessible.name: "Jellyfin server URL" }
            RowLayout {
                visible: !app.connected
                Layout.fillWidth: true; spacing: Style.space(8)
                ColumnLayout {
                    Layout.fillWidth: true
                    AmpText { text: "USERNAME"; font.pixelSize: Style.font.caption }
                    AmpTextField { app: root.app; font.pixelSize: Style.font.bodySmall; verticalPadding: Style.space(5); id: username; objectName: "usernameInput"; maximumLength: 256; text: app.savedUsername; Layout.fillWidth: true; placeholderText: "Username"; enabled: !app.busy; Accessible.name: "Username" }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    AmpText { text: "PASSWORD"; font.pixelSize: Style.font.caption }
                    AmpTextField { app: root.app; font.pixelSize: Style.font.bodySmall; verticalPadding: Style.space(5); id: password; objectName: "passwordInput"; maximumLength: 4096; Layout.fillWidth: true; password: true; placeholderText: "Password"; enabled: !app.busy; Accessible.name: "Password"; onAccepted: login.clicked() }
                }
            }
            RowLayout {
                AmpButton {
                    id: login; text: app.busy ? "CONNECTING…" : "CONNECT →"
                    visible: !app.connected; enabled: app.ready && !app.busy && server.text.trim() !== "" && username.text.trim() !== ""
                    onClicked: {
                        if (!enabled) return
                        app.send({cmd: "login", url: server.text, username: username.text, password: password.text})
                        password.clear()
                    }
                }
                AmpButton { visible: app.connected; text: "SIGN OUT"; onClicked: { app.send({cmd: "logout"}); password.clear() } }
                AmpText {
                    objectName: "signInNotice"
                    text: !app.connected ? "OmaGAWD never saves your password."
                        : app.remembered ? "Sign-in saved in your keyring." : "Signed in for this session only."
                    opacity: 0.65; font.pixelSize: Style.font.caption
                    Layout.fillWidth: true; wrapMode: Text.WordWrap; elide: Text.ElideNone
                }
            }
            Item { Layout.fillHeight: true }
        }
        ColumnLayout {
            visible: app.tab === "library"
            Layout.fillWidth: true; Layout.fillHeight: true; spacing: Style.space(10)
            RowLayout {
                Layout.fillWidth: true
                AmpTextField { app: root.app;
                    id: search
                    objectName: "librarySearch"
                    Layout.fillWidth: true
                    font.pixelSize: Style.font.bodySmall
                    verticalPadding: Style.space(5)
                    rightPadding: clearSearch.width + Style.space(4)
                    placeholderText: "Search"
                    Accessible.name: "Search library"
                    maximumLength: 160
                    onAccepted: if (root.radioMode && root.radioTab === "discover") root.discoverRadio()
                    onTextChanged: { root.artist = ""; root.album = ""; root.selectedSongs = []; root.allSelected = false; root.radioEdited() }
                    Controls.ToolButton {
                        id: clearSearch
                        visible: enabled
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: Style.space(26)
                        height: parent.height - Style.space(4)
                        enabled: !!search.text || !!root.artist || !!root.album || root.selectedSongs.length > 0 || !!radioGenre.text || !!radioCountry.text || !!radioLanguage.text
                        hoverEnabled: true
                        Accessible.name: "Clear search and filters"
                        contentItem: AmpText { text: "×"; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; opacity: clearSearch.enabled ? 1 : 0.35 }
                        background: Rectangle { color: clearSearch.down ? Style.pressedFill : clearSearch.hovered ? Style.hoverFill : "transparent" }
                        UI.PanelToolTip { visible: clearSearch.hovered && clearSearch.enabled; text: "Clear search and filters" }
                        onClicked: {
                            radioGenre.clear(); radioCountry.clear(); radioLanguage.clear()
                            search.clear()
                            root.artist = ""
                            root.album = ""
                            root.selectedSongs = []
                            root.allSelected = false
                            search.forceActiveFocus(Qt.MouseFocusReason)
                        }
                    }
                }
                Controls.ComboBox {
                    id: folders
                    objectName: "musicFolders"
                    visible: !root.radioMode && app.libraries.some(item => item.id !== "local")
                    Layout.preferredWidth: Style.space(135)
                    Layout.preferredHeight: search.implicitHeight
                    currentIndex: app.selectedLibrary ? app.libraries.findIndex(item => item.id === app.selectedLibrary) : 0
                    model: app.libraries; textRole: "name"; valueRole: "id"; enabled: !app.busy
                    font.family: Style.font.family; font.pixelSize: Style.font.bodySmall
                    Accessible.name: "Music folder"
                    indicator: AmpText { x: folders.width - width - Style.space(8); anchors.verticalCenter: parent.verticalCenter; text: "▾" }
                    delegate: Controls.ItemDelegate {
                        required property int index
                        width: folders.width - Style.space(8)
                        implicitHeight: Style.space(28)
                        highlighted: folders.highlightedIndex === index
                        contentItem: AmpText {
                            text: app.libraries[index] ? app.libraries[index].name : ""
                            color: folders.currentIndex === index ? Theme.Color.accent : Theme.Color.foreground
                            verticalAlignment: Text.AlignVCenter
                        }
                        background: Rectangle {
                            color: parent.highlighted ? Style.hoverFill : folders.currentIndex === parent.index ? Style.selectedFill : "transparent"
                            radius: Style.cornerRadius
                        }
                    }
                    popup: Controls.Popup {
                        y: folders.height + Style.space(4)
                        width: folders.width
                        padding: Style.space(4)
                        implicitHeight: Math.min(contentItem.implicitHeight + 2 * padding, Style.space(240))
                        background: Rectangle {
                            color: Theme.Color.background
                            border.color: Style.normalBorderFor(Theme.Color.foreground, Theme.Color.accent)
                            radius: Style.cornerRadius
                        }
                        contentItem: ListView {
                            clip: true
                            implicitHeight: contentHeight
                            model: folders.popup.visible ? folders.delegateModel : null
                            currentIndex: folders.highlightedIndex
                            boundsBehavior: Flickable.StopAtBounds
                            Controls.ScrollIndicator.vertical: Controls.ScrollIndicator { }
                        }
                    }
                    contentItem: AmpText { text: folders.displayText; verticalAlignment: Text.AlignVCenter; leftPadding: Style.space(8); rightPadding: Style.space(22) }
                    background: Rectangle { color: Style.normalFill; border.color: Style.normalBorderFor(Theme.Color.foreground, Theme.Color.accent); radius: Style.cornerRadius }
                    onActivated: { root.folder = currentValue; root.artist = ""; root.album = ""; root.selectedSongs = []; root.allSelected = false; app.send({cmd: "library", folder: currentValue}) }
                }
            }
            RowLayout {
                visible: root.radioMode
                Layout.fillWidth: true
                AmpButton { objectName: "savedRadioTab"; text: "SAVED"; lit: root.radioTab === "saved"; onClicked: { root.radioTab = "saved"; root.focusSearch(); Qt.callLater(function() { stationList.focusList() }) } }
                AmpButton { objectName: "discoverRadioTab"; text: "DISCOVER"; lit: root.radioTab === "discover"; onClicked: { root.radioTab = "discover"; root.focusSearch() } }
                Item { Layout.fillWidth: true }
            }
            RowLayout {
                visible: root.radioMode && root.radioTab === "discover"
                Layout.fillWidth: true
                AmpTextField { app: root.app; id: radioGenre; objectName: "radioGenre"; Layout.fillWidth: true; Layout.preferredWidth: 1; maximumLength: 160; font.pixelSize: Style.font.bodySmall; verticalPadding: Style.space(5); placeholderText: "Genre"; Accessible.name: "Radio genre"; onTextChanged: root.radioEdited(); onAccepted: root.discoverRadio() }
                AmpTextField { app: root.app; id: radioCountry; objectName: "radioCountry"; Layout.fillWidth: true; Layout.preferredWidth: 1; maximumLength: 160; font.pixelSize: Style.font.bodySmall; verticalPadding: Style.space(5); placeholderText: "Country"; Accessible.name: "Radio country"; onTextChanged: root.radioEdited(); onAccepted: root.discoverRadio() }
                AmpTextField { app: root.app; id: radioLanguage; objectName: "radioLanguage"; Layout.fillWidth: true; Layout.preferredWidth: 1; maximumLength: 160; font.pixelSize: Style.font.bodySmall; verticalPadding: Style.space(5); placeholderText: "Language"; Accessible.name: "Radio language"; onTextChanged: root.radioEdited(); onAccepted: root.discoverRadio() }
                AmpButton { objectName: "radioSearchButton"; text: "SEARCH"; enabled: app.ready && !app.radioBusy; onClicked: root.discoverRadio() }
            }
            TextList {
                id: stationList
                objectName: "radioStations"
                visible: root.radioMode
                Layout.fillWidth: true; Layout.fillHeight: true
                heading: "STATION"
                detailFraction: 0.28
                rows: root.filtered.map(s => ({key: s.id, label: s.title, detail: root.radioCountryLabel(s.country)}))
                selected: [root.station]
                playing: app.current && app.current.source === "radio" ? app.current.id : ""
                addEnabled: true; addHeld: app.optionHeld || false
                emptyText: root.emptyStations
                onNavigated: function(key) { root.station = key }
                onChosen: function(key) { root.station = key }
                onActivated: function(key) { root.playMusic(root.radioRows.filter(s => s.id === key)) }
                onAppendRequested: function(key) { root.appendMusic(root.radioRows.filter(s => s.id === key)) }
            }
            RowLayout {
                visible: root.radioMode
                Layout.fillWidth: true
                AmpButton { objectName: "saveDiscoveredRadio"; visible: root.radioTab === "discover"; text: "+ SAVE"; enabled: !!root.station; onClicked: app.send({cmd: "radio_save", id: root.station}) }
                AmpButton { objectName: "forgetRadioStation"; visible: root.radioTab === "saved"; text: "− FORGET"; hint: "Remove from saved stations and keep the queue"; enabled: !!root.station; onClicked: app.send({cmd: "radio_remove", id: root.station}) }
                Item { Layout.fillWidth: true }
                AmpButton { objectName: "moreRadioResults"; visible: root.radioTab === "discover" && !!app.radioMore; text: "MORE"; enabled: !app.radioBusy; onClicked: app.searchRadio(root.radioFields(), app.radioOffset) }
            }
            GridLayout {
                visible: !root.radioMode
                columns: 2
                Layout.fillWidth: true; Layout.fillHeight: true; columnSpacing: Style.space(8); rowSpacing: Style.space(8)
                TextList {
                    Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.preferredHeight: Math.max(Style.space(100), root.height * 0.24)
                    onActivated: function(key) { root.playMusic(key ? app.songs.filter(s => s.artist === key) : root.filtered) }
                    id: artistList
                    addEnabled: true
                    addHeld: app.optionHeld || false
                    onAppendRequested: function(key) { root.appendMusic(key ? app.songs.filter(s => s.artist === key) : root.filtered) }
                    heading: "ARTIST"; rows: root.artistBrowserRows; itemCount: root.artistRows.length; selected: [root.artist]
                    onNavigated: function(key) { root.allSelected = !key; if (root.artist !== key) { root.artist = key; root.album = ""; root.selectedSongs = [] } }
                    emptyText: app.busy ? "Reading library…" : app.songs.length ? "No matching artists" : "No artists yet"
                    onChosen: function(key) { root.allSelected = !key; root.artist = root.artist === key ? "" : key; root.album = ""; root.selectedSongs = [] }
                }
                TextList {
                    Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.preferredHeight: Math.max(Style.space(100), root.height * 0.24)
                    onActivated: function(key) { root.playMusic(key ? app.songs.filter(s => s.albumId === key) : root.artistSongs) }
                    id: albumList
                    addEnabled: true
                    addHeld: app.optionHeld || false
                    onAppendRequested: function(key) { root.appendMusic(key ? app.songs.filter(s => s.albumId === key) : root.artistSongs) }
                    heading: "ALBUM"; rows: root.albumBrowserRows; itemCount: root.albumRows.length; selected: [root.album]
                    onNavigated: function(key) { root.allSelected = !key; if (root.album !== key) { root.album = key; root.selectedSongs = [] } }
                    emptyText: app.songs.length ? "No matching albums" : "No albums yet"
                    onChosen: function(key) { root.allSelected = !key; root.album = root.album === key ? "" : key; root.selectedSongs = [] }
                }
                TextList {
                    Layout.columnSpan: 2; Layout.fillHeight: true; Layout.fillWidth: true
                    id: songList
                    addEnabled: true
                    addHeld: app.optionHeld || false
                    onAppendRequested: function(key) { root.appendMusic(app.songs.filter(s => s.id === key)) }
                    heading: "SONG"; rows: root.songRows; selected: root.selectedSongs
                    onNavigated: function(key, modifiers) { root.selectedSongs = root.select(root.selectedSongs, key, modifiers & Qt.ShiftModifier, root.songRows) }
                    emptyText: app.busy ? "Reading library…" : app.songs.length ? "No matching songs"
                        : app.selectedLibrary === "local" && !app.hasLocalSources
                            ? "Add music in Settings → Sources\nor choose Radio from the source menu."
                            : "No songs in this library."
                    onChosen: function(key, modifiers) { root.selectedSongs = root.select(root.selectedSongs, key, modifiers, root.songRows) }
                    onActivated: function(key) { root.playMusic(app.songs.filter(s => s.id === key)) }
                }
            }
            RowLayout {
                visible: !root.radioMode
                AmpButton { objectName: "addSelectedMusic"; text: root.hasMusicSelection ? "+ ADD " + root.chosenSongs.length : "+ ADD"; hint: "Add selected songs, album, or artist to playlist"; enabled: root.hasMusicSelection && root.chosenSongs.length > 0 && !app.busy; onClicked: root.addMusic() }
                Item { Layout.fillWidth: true }
                AmpText { text: "Alt+click or Alt+Return to add"; font.pixelSize: Style.font.caption; opacity: 0.65 }
            }
        }
        ColumnLayout {
            visible: app.tab === "queue"
            Layout.fillWidth: true; Layout.fillHeight: true; spacing: Style.space(10)
            TextList {
                Layout.fillWidth: true; Layout.fillHeight: true
                id: queueList
                playlistKeys: true
                onRemoveRequested: function(key) {
                    app.send({cmd: "remove", keys: root.selectedQueue.indexOf(key) >= 0 ? root.selectedQueue : [key]})
                    root.selectedQueue = []
                }
                onMoveRequested: function(key, delta) {
                    root.selectedQueue = [key]
                    root.move(delta)
                }
                onSelectAllRequested: root.selectedQueue = root.queueRows.map(row => row.key)
                heading: "QUEUE"; rows: root.queueRows; selected: root.selectedQueue
                playing: app.current ? app.current.key : ""
                emptyText: "Your queue is empty.\nPress L to open the library."
                onChosen: function(key, modifiers) { root.selectedQueue = root.select(root.selectedQueue, key, modifiers, root.queueRows) }
                onActivated: function(key) { root.playQueue(key) }
            }
            RowLayout {
                AmpButton { text: "REMOVE"; hint: "Remove selected tracks from the queue"; enabled: root.selectedQueue.length > 0; onClicked: { app.send({cmd: "remove", keys: root.selectedQueue}); root.selectedQueue = [] } }
                AmpButton { text: "↑"; hint: "Move selected track up"; enabled: root.selectedQueue.length === 1 && root.selectedQueueIndex > 0; onClicked: root.move(-1) }
                AmpButton { text: "↓"; hint: "Move selected track down"; enabled: root.selectedQueue.length === 1 && root.selectedQueueIndex >= 0 && root.selectedQueueIndex < root.queueRows.length - 1; onClicked: root.move(1) }
                Item { Layout.fillWidth: true }
                AmpButton { text: "CLEAR"; enabled: app.state.queue.length > 0; onClicked: { app.send({cmd: "clear"}); root.selectedQueue = [] } }
            }
        }
        AmpText {
            Layout.fillWidth: true
            visible: !!text
            text: {
                if (app.error) return app.error
                if (app.busy) return "Loading…"
                if (app.tab === "queue") {
                    const total = app.state.queue.reduce((n, s) => n + (s.duration || 0), 0)
                    return total > 0 ? app.time(total) + " total" : ""
                }
                if (app.tab === "library" && root.radioMode && root.radioTab === "discover" && root.filtered.length)
                    return app.radioError || (app.radioBusy ? "Searching…" : "")
                return ""
            }
            color: app.error ? Theme.Color.urgent : Theme.Color.foreground
            opacity: app.error ? 1 : 0.6
            wrapMode: Text.WordWrap; elide: Text.ElideNone; font.pixelSize: Style.font.caption
        }
    }
}
