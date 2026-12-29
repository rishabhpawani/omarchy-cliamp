import QtQuick
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import qs.Commons
import qs.Commons as Commons
import qs.Ui

FocusScope {
  id: root
  property var bar: null
  property var service: null
  property bool open: false
  signal dismiss()

  readonly property var info: service?.player ?? null
  readonly property var track: info?.track ?? null
  readonly property bool playing: info?.player.state === "playing"
  readonly property real duration: info?.player.duration ?? 0
  readonly property bool loading: service?.loading ?? false
  readonly property var results: service?.results ?? []
  readonly property var tabs: ["playing", "queue", "browse", "lyrics", "eq"]
  property int tab: 0
  property real position: 0
  property var queue: []
  property int queueOffset: 0
  // positions below mean nothing once the queue has changed, so cliamp is told which queue they are from
  property int queueRevision: -1
  property var source: null // provider being browsed
  property var providers: []
  property var playlists: []
  property var lyrics: []
  property bool lyricsSynced: false
  property var eqInfo: ({ presets: [], frequencies: [] })
  property int band: 0
  // "" closed, "output" or "playlist"
  property string sheet: ""
  // what the sheet draws; stays put while it fades out
  property string shownSheet: ""
  property var devices: []
  property var lists: []
  property bool searchOpen: false
  property bool helpOpen: false
  property bool lyricsLoading: false
  property string toast: ""
  readonly property var tabIcons: ["󰎆", "󰲸", "󰉋", "󰦨", "󰺢"]
  readonly property bool showResults: searchOpen && (results.length > 0 || service?.searching === true || service?.searchFailed === true)
  readonly property var bands: info?.settings.eq.bands ?? []
  readonly property int pageHeight: Style.space(500)

  implicitHeight: column.implicitHeight

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function clock(s) { return Math.floor(s / 60) + ":" + String(Math.floor(s % 60)).padStart(2, "0") }
  function call(method, params) { service?.call(method, params) }
  function seek(to) {
    if (!(duration > 0) || track?.live) return
    position = Math.max(0, Math.min(duration, to))
    call("player.seek", { position: Math.round(position) })
  }
  function volume(step) { call("player.volume", { delta: step }) }
  function setBand(i, gain) { call("eq.band", { band: i, gain: Math.max(-12, Math.min(12, Math.round(gain))) }) }
  function preset(step) {
    var list = eqInfo.presets.filter(p => p !== "Custom")
    if (!list.length) return
    var i = list.indexOf(info.settings.eq.preset)
    call("eq.set", { preset: list[(i + step + list.length) % list.length] })
  }

  function art() {
    // a real web address only: a local file name must never become a request
    var path = String(track?.path ?? "")
    var id = service?.youtube.test(path) ? /(?:[?&]v=|youtu\.be\/)([\w-]{11})(?![\w-])/.exec(path) : null
    if (id) return "https://i.ytimg.com/vi/" + id[1] + "/mqdefault.jpg"
    // other sources: only take a cover cliamp has on disk, never an arbitrary web address
    var player = Mpris.players.values.find(p => p.dbusName === "org.mpris.MediaPlayer2.cliamp")
    var url = String(player?.trackArtUrl ?? "")
    return url.startsWith("file://") ? url : ""
  }

  // fetch only what the visible tab needs
  function refresh() {
    if (!open || !info) return
    if (tab === 1) {
      queueOffset = Math.max(0, info.queue.index - 20)
      queueRpc.call("queue.list", { offset: queueOffset, limit: 200 })
    } else if (tab === 2) {
      if (!source) providerRpc.call("provider.list")
    } else if (tab === 3) {
      lyrics = []
      var ask = !!track && service?.lyricsOnline === true
      lyricsLoading = ask
      if (ask) lyricsRpc.call("lyrics.get")
    } else if (tab === 4) {
      eqRpc.call("eq.get")
    }
  }
  function openSheet(kind) {
    if (!info || (kind === "playlist" && !track)) return
    if (searchOpen) closeSearch()
    helpOpen = false
    sheet = shownSheet = kind
    sheetList.currentIndex = 0
    if (kind === "output") { service.readOutput(); deviceRpc.call("device.list") }
    else localRpc.call("provider.playlists", { provider: "local", limit: 100 })
  }
  function closeSheet() {
    sheet = ""
    newList.text = ""
    newList.focus = false
    keys.forceActiveFocus()
  }
  function say(text) { toast = text; toastTimer.restart() }
  function deviceName(name) {
    var node = Pipewire.nodes.values.find(n => n.name === name)
    return node?.nickname || node?.description || name
  }
  function addToList(id) {
    call("playlist.add", { provider: "local", playlist: id, tracks: [track] })
    say(strings.t("playlist.added"))
    closeSheet()
  }
  function createList(name) {
    if (!name || !track) return
    createRpc.call("playlist.create", { provider: "local", name: name })
    createRpc.name = name
  }
  function chooseSheet(i) {
    // row 0 is "system default"
    if (sheet === "output") { service.setOutput(i === 0 ? "" : devices[i - 1].name); closeSheet() }
    else addToList(lists[i].id)
  }
  function openSearch() {
    searchOpen = true
    helpOpen = false
    search.forceActiveFocus()
  }
  function closeSearch() {
    searchOpen = false
    search.text = ""
    search.focus = false
    if (service) { service.results = []; service.searchFailed = false }
    keys.forceActiveFocus()
  }
  function choose(mode, i) {
    service.add(mode, results[i])
    closeSearch()
    if (mode === "next") { toast = strings.t("added"); toastTimer.restart() }
  }
  function select(i) {
    if (searchOpen) closeSearch()
    helpOpen = false
    tab = i
  }
  function showCurrent() {
    var row = info.queue.index - queueOffset
    queueList.currentIndex = Math.max(0, row)
    queueList.positionViewAtIndex(Math.max(0, row), ListView.Center)
  }
  function browse(provider) {
    source = provider
    playlists = []
    if (provider?.catalog) catalogRpc.call("provider.catalog", { provider: provider.key, limit: 100 })
    else if (provider) listRpc.call("provider.playlists", { provider: provider.key, limit: 100 })
  }
  function openBrowseRow(i) {
    if (!source) { browse(providers[i]); return }
    call("queue.load", { provider: source.key, playlist: playlists[i].id })
    tab = 0
  }

  property bool queueFresh: true
  onTabChanged: { queueFresh = true; refresh() }
  onOpenChanged: {
    if (!open) { closeSearch(); closeSheet(); helpOpen = false; return }
    position = info?.player.position ?? 0
    service?.readPosition() // the last report may be old
    queueFresh = true
    refresh()
  }
  onInfoChanged: position = info?.player.position ?? 0
  readonly property string queueKey: info ? info.queue.revision + ":" + info.queue.index : ""
  onQueueKeyChanged: if (tab === 1) refresh()
  readonly property string trackKey: track?.path ?? ""
  onTrackKeyChanged: if (tab === 3) refresh()

  Rpc {
    id: queueRpc
    onDone: function(data) {
      // a new model resets the scroll, so put it back
      var keep = queueList.currentIndex, scroll = queueList.contentY
      root.queue = data.items ?? []
      root.queueRevision = data.revision ?? -1
      if (root.queueFresh) { root.queueFresh = false; root.showCurrent(); return }
      queueList.currentIndex = Math.min(keep, root.queue.length - 1)
      queueList.contentY = scroll
    }
  }
  Rpc { id: providerRpc; onDone: function(data) { root.providers = data.items ?? [] } }
  Rpc { id: catalogRpc; onDone: function(data) { if (root.source) listRpc.call("provider.playlists", { provider: root.source.key, limit: 100 }) } }
  Rpc {
    id: listRpc
    // ids ending in ":ask" want a prompt only the terminal player can show
    onDone: function(data) { root.playlists = (data.items ?? []).filter(p => !String(p.id).endsWith(":ask")) }
  }
  Rpc { id: lyricsRpc; onDone: function(data) { root.lyricsLoading = false; root.lyrics = data.lines ?? []; root.lyricsSynced = data.synced === true } }
  Rpc { id: deviceRpc; onDone: function(data) { root.devices = data.items ?? [] } }
  Rpc { id: localRpc; onDone: function(data) { root.lists = (data.items ?? []).filter(p => p.id !== "Favorites" && p.id !== "Recently Played") } }
  Rpc {
    id: createRpc
    property string name: ""
    // an error answer is empty, so only a new playlist gets the song
    onDone: function(data) { if (Object.keys(data).length) root.addToList(data.id ?? data.playlist?.id ?? name) }
  }
  Rpc { id: eqRpc; onDone: function(data) { root.eqInfo = data } }

  // cliamp only reports the position when something changes, so count in between
  Timer {
    interval: 500
    repeat: true
    running: root.open && root.playing && !root.loading
    onTriggered: root.position += 0.5 * root.info.settings.speed
  }

  Keys.onPressed: function(event) {
    if (!search.activeFocus && !newList.activeFocus && key(event.key, event.modifiers)) event.accepted = true
  }

  function key(k, modifiers) {
    if (sheet !== "") {
      if (k === Qt.Key_Escape) closeSheet()
      else if (k === Qt.Key_Down || k === Qt.Key_J) sheetList.move(1)
      else if (k === Qt.Key_Up || k === Qt.Key_K) sheetList.move(-1)
      else if ((k === Qt.Key_Return || k === Qt.Key_Enter) && sheetList.count) chooseSheet(sheetList.currentIndex)
      return true
    }
    var list = showResults ? resultList : tab === 1 ? queueList : tab === 2 ? browseList : null
    if (k === Qt.Key_Escape) {
      if (helpOpen) helpOpen = false
      else if (searchOpen) closeSearch()
      else if (tab === 2 && source) browse(null)
      else dismiss()
    } else if (k === Qt.Key_Slash) openSearch()
    else if (k === Qt.Key_Question) helpOpen = !helpOpen
    else if (k >= Qt.Key_1 && k <= Qt.Key_5) select(k - Qt.Key_1)
    else if (k === Qt.Key_Backspace && tab === 2 && source) browse(null)
    else if (k === Qt.Key_Space) call("player.toggle")
    else if (k === Qt.Key_N) call("player.next")
    else if (k === Qt.Key_P) call("player.prev")
    else if (k === Qt.Key_S) call("queue.shuffle")
    else if (k === Qt.Key_R) call("queue.repeat")
    else if (k === Qt.Key_F) call("track.favorite")
    else if (k === Qt.Key_A) service?.setAutoplay(!service.autoplay)
    else if (k === Qt.Key_V) service?.cycleVis()
    else if (k === Qt.Key_O) openSheet("output")
    else if (k === Qt.Key_L) openSheet("playlist")
    else if (k === Qt.Key_Plus || k === Qt.Key_Equal) volume(3)
    else if (k === Qt.Key_Minus) volume(-3)
    else if (list && (k === Qt.Key_Down || k === Qt.Key_J)) {
      if (list === queueList && (modifiers & Qt.ShiftModifier)) moveQueued(1)
      else list.move(1)
    } else if (list && (k === Qt.Key_Up || k === Qt.Key_K)) {
      if (list === queueList && (modifiers & Qt.ShiftModifier)) moveQueued(-1)
      else list.move(-1)
    } else if (list && (k === Qt.Key_Return || k === Qt.Key_Enter)) {
      if (list === resultList && (modifiers & Qt.ShiftModifier)) list.action(list.currentIndex)
      else list.activated(list.currentIndex)
    } else if (list === queueList && (k === Qt.Key_Delete || k === Qt.Key_X)) queueList.action(queueList.currentIndex)
    else if (tab === 4 && (k === Qt.Key_Left || k === Qt.Key_Right)) band = (band + (k === Qt.Key_Right ? 1 : 9)) % 10
    else if (tab === 4 && (k === Qt.Key_Up || k === Qt.Key_Down)) setBand(band, bands[band] + (k === Qt.Key_Up ? 1 : -1))
    else if (tab === 4 && (k === Qt.Key_BracketLeft || k === Qt.Key_BracketRight)) preset(k === Qt.Key_BracketRight ? 1 : -1)
    else if (k === Qt.Key_Left) seek(position - 10)
    else if (k === Qt.Key_Right) seek(position + 10)
    else return false
    return true
  }

  function moveQueued(step) {
    var from = queueOffset + queueList.currentIndex
    var to = from + step
    if (to < 0 || to >= (info?.queue.length ?? 0)) return
    queueList.move(step)
    call("queue.move", { from: from, to: to, if_revision: queueRevision })
  }

  component Control: Button {
    foreground: Commons.Color.popups.text
    focusable: true
    iconSize: Style.font.icon
    horizontalPadding: Style.space(12)
    verticalPadding: Style.space(8)
  }

  // Pages share one spot and cross-fade, sliding from the side their tab is on.
  component Page: Item {
    property bool active: false
    property int at: 0
    anchors.fill: parent
    visible: opacity > 0
    enabled: active && !root.helpOpen && root.sheet === ""
    opacity: active ? 1 : 0
    property real shift: active ? 0 : Style.space(at < root.tab ? -24 : 24)
    transform: Translate { x: shift }
    Behavior on opacity { NumberAnimation { duration: Style.duration(active ? 180 : 100); easing.type: Easing.OutCubic } }
    Behavior on shift { NumberAnimation { duration: Style.duration(180); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }
  }

  component Empty: Label {
    anchors.centerIn: parent
    opacity: 0.6
  }

  Item { id: keys; focus: true }
  Connections {
    target: root.service
    function onPositionRead(seconds) { root.position = seconds }
  }
  Timer { id: toastTimer; interval: 2000; onTriggered: root.toast = "" }

  Column {
    id: column
    width: parent.width
    spacing: Style.space(14)

    Item {
      width: parent.width
      height: Style.space(40)

      Row {
        id: nav
        spacing: Style.space(4)
        visible: opacity > 0
        opacity: root.searchOpen ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: Style.duration(120) } }
        Repeater {
          model: root.tabs
          Rectangle {
            id: pill
            required property string modelData
            required property int index
            readonly property bool current: root.tab === index
            readonly property real small: Style.space(44)
            // the open tab takes the room left by the icons and shows its name
            width: current ? column.width - small * 5 - nav.spacing * 5 : small
            height: Style.space(40)
            radius: height / 2
            clip: true
            color: current ? Style.selectedFillFor(Commons.Color.popups.text, Commons.Color.accent)
              : tap.containsMouse ? Style.hoverFillFor(Commons.Color.popups.text, Commons.Color.accent) : "transparent"
            Behavior on width { NumberAnimation { duration: Style.duration(180); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }
            Behavior on color { ColorAnimation { duration: Style.duration(120) } }
            Accessible.role: Accessible.PageTab
            Accessible.name: strings.t("tab." + modelData)

            Row {
              anchors.centerIn: parent
              spacing: Style.space(8)
              Label {
                text: root.tabIcons[pill.index]
                font.pixelSize: Style.font.icon
                color: pill.current ? Commons.Color.accent : Commons.Color.popups.text
              }
              Label {
                visible: pill.current
                width: Math.min(implicitWidth, Math.max(0, column.width - pill.small * 6 - nav.spacing * 5))
                anchors.verticalCenter: parent.verticalCenter
                text: strings.t("tab." + pill.modelData)
                font.bold: true
              }
            }
            MouseArea {
              id: tap
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.select(pill.index)
            }
          }
        }
      }
      Control {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: !root.searchOpen
        iconText: "󰍉"
        tooltipText: strings.t("search")
        onClicked: root.openSearch()
      }

      TextField {
        id: search
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - closer.width - Style.space(8)
        visible: opacity > 0
        opacity: root.searchOpen ? 1 : 0
        scale: root.searchOpen ? 1 : 0.97
        Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
        placeholderText: strings.t("search")
        onAccepted: { root.service?.find(text.trim()); keys.forceActiveFocus() }
        Keys.onEscapePressed: root.closeSearch()
      }
      Control {
        id: closer
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: root.searchOpen
        iconText: "󰅖"
        tooltipText: strings.t("close")
        onClicked: root.closeSearch()
      }
    }

    Item {
      id: stage
      width: parent.width
      height: root.pageHeight
      clip: true

      // not running
      Column {
        anchors.centerIn: parent
        width: parent.width
        spacing: Style.space(16)
        visible: root.info === null && !root.showResults
        Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "󰎊"; font.pixelSize: Style.space(56); opacity: 0.4 }
        Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: strings.t("closed") }
        Control {
          anchors.horizontalCenter: parent.horizontalCenter
          selected: true
          iconText: "󰐊"
          text: strings.t("start")
          onClicked: root.service?.start()
        }
        Control {
          anchors.horizontalCenter: parent.horizontalCenter
          visible: root.service?.resumable ?? false
          iconText: "󰋚"
          text: strings.t("resume")
          onClicked: root.service?.resume()
        }
        OtherPlayer {
          width: parent.width
          heading: strings.t("other")
          visible: present
        }
      }

      // search results
      Page {
        active: root.showResults
        at: 9
        TrackList {
          id: resultList
          anchors.fill: parent
          actionIcon: "󰐒"
          model: root.results.map((t, i) => ({ title: t.title, sub: t.artist + "  ·  " + root.clock(t.duration), lead: String(i + 1) }))
          onActivated: function(i) { root.choose("play", i) }
          onAction: function(i) { root.choose("next", i) }
        }
        Empty { visible: !root.results.length; text: strings.t(root.service?.searchFailed ? "search.failed" : "search.busy") }
      }

      // now playing
      Page {
        active: !root.showResults && root.info !== null && root.tab === 0
        at: 0
        Column {
          width: parent.width
          spacing: Style.space(12)

          Rectangle {
            id: cover
            width: parent.width
            height: Math.min(Math.round(width * 9 / 16), Style.space(225))
            radius: Style.space(10)
            clip: true
            color: Style.selectedFillFor(Commons.Color.popups.text, Commons.Color.accent)
            readonly property bool vis: root.service?.visOn ?? true

            Label {
              anchors.centerIn: parent
              visible: image.status !== Image.Ready
              text: "󰎆"
              font.pixelSize: Style.space(64)
              opacity: 0.25
            }
            Image {
              id: image
              anchors.fill: parent
              sourceSize: Qt.size(640, 360)
              fillMode: Image.PreserveAspectCrop
              asynchronous: true
              source: root.open && root.track ? root.art() : ""
              opacity: status === Image.Ready ? 1 : 0
              Behavior on opacity { NumberAnimation { duration: Style.duration(250); easing.type: Easing.OutCubic } }
            }
            Rectangle {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.bottom: parent.bottom
              height: parent.height * 0.65
              opacity: cover.vis ? 1 : 0
              Behavior on opacity { NumberAnimation { duration: Style.duration(180) } }
              gradient: Gradient {
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.8) }
              }
            }
            Visualizer {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.bottom: parent.bottom
              anchors.margins: Style.space(12)
              height: parent.height * 0.42
              visible: opacity > 0
              opacity: cover.vis ? 0.9 : 0
              Behavior on opacity { NumberAnimation { duration: Style.duration(180) } }
              service: root.service
              live: root.open && root.tab === 0 && cover.vis && root.info !== null
              style: root.service?.visStyle ?? 0
              onPicked: function(s) { root.service?.setVisStyle(s) }
            }
            Rectangle {
              anchors.fill: parent
              color: Qt.rgba(0, 0, 0, 0.55)
              visible: opacity > 0
              opacity: root.loading ? 1 : 0
              Behavior on opacity { NumberAnimation { duration: Style.duration(160) } }
              Column {
                anchors.centerIn: parent
                spacing: Style.space(10)
                Label {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: "󰝲"
                  color: "white"
                  font.pixelSize: Style.space(44)
                  RotationAnimation on rotation {
                    from: 0; to: 360
                    duration: 900
                    loops: Animation.Infinite
                    running: root.open && root.loading && !Style.reduceMotion
                  }
                }
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: strings.t("loading"); color: "white" }
              }
            }
            OtherPlayer {
              anchors.centerIn: parent
              width: parent.width - Style.space(32)
              heading: strings.t("other")
              visible: present && !root.playing && !root.loading
            }
            Rectangle {
              anchors.top: parent.top
              anchors.right: parent.right
              anchors.margins: Style.space(8)
              width: eye.implicitWidth
              height: eye.implicitHeight
              radius: height / 2
              color: Qt.rgba(0, 0, 0, 0.6)
              Control {
                id: eye
                iconText: "󰺢"
                foreground: cover.vis ? Commons.Color.accent : "white"
                opacity: cover.vis ? 1 : 0.6
                tooltipText: strings.t("visualizer")
                Accessible.name: tooltipText
                onClicked: root.service?.setVisOn(!cover.vis)
              }
            }
          }

          Item {
            width: parent.width
            height: Style.space(58)
            Column {
              anchors.verticalCenter: parent.verticalCenter
              width: parent.width - heart.width - adder.width - Style.space(8)
              spacing: Style.space(4)
              Label {
                width: parent.width
                wrapMode: Text.Wrap
                maximumLineCount: 2
                text: root.track?.title ?? strings.t("idle")
                font.pixelSize: Style.font.subtitle
                font.bold: true
              }
              Label { width: parent.width; visible: text !== ""; text: root.track?.artist ?? ""; opacity: 0.6 }
            }
            Control {
              id: adder
              anchors.right: heart.left
              anchors.verticalCenter: parent.verticalCenter
              visible: root.track !== null
              iconText: "󰐒"
              tooltipText: strings.t("playlist")
              onClicked: root.openSheet("playlist")
            }
            Control {
              id: heart
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              visible: root.track !== null
              iconText: root.track?.favorite ? "󰋑" : "󰋕"
              foreground: root.track?.favorite ? Commons.Color.accent : Commons.Color.popups.text
              tooltipText: strings.t("favorite")
              onClicked: root.call("track.favorite")
            }
          }

          Column {
            width: parent.width
            spacing: Style.space(2)
            readonly property bool seekable: root.duration > 0 && !root.track?.live
            opacity: seekable ? 1 : 0.3
            PanelSlider {
              width: parent.width
              enabled: parent.seekable
              bar: root.bar
              maximum: Math.max(1, root.duration)
              step: 5
              value: parent.seekable ? Math.min(root.position, root.duration) : 0
              onReleased: function(v) { root.seek(v) }
            }
            Item {
              width: parent.width
              height: elapsed.implicitHeight
              Label { id: elapsed; text: parent.parent.seekable ? root.clock(Math.min(root.position, root.duration)) : "–:––"; font.pixelSize: Style.font.bodySmall; opacity: 0.6 }
              Label { anchors.right: parent.right; text: parent.parent.seekable ? root.clock(root.duration) : "–:––"; font.pixelSize: Style.font.bodySmall; opacity: 0.6 }
            }
          }

          Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Style.space(16)
            Control { anchors.verticalCenter: parent.verticalCenter; iconText: "󰒟"; selected: root.info?.queue.shuffle === true; tooltipText: strings.t("shuffle"); onClicked: root.call("queue.shuffle") }
            Control { anchors.verticalCenter: parent.verticalCenter; iconText: "󰒮"; iconSize: Style.space(24); tooltipText: strings.t("previous"); onClicked: root.call("player.prev") }
            Control {
              width: Style.space(56)
              height: width
              radius: width / 2
              selected: true
              iconText: root.loading ? "󰝲" : root.playing ? "󰏤" : "󰐊"
              iconSpinning: root.loading
              iconSize: Style.space(28)
              tooltipText: strings.t("toggle")
              onClicked: root.call("player.toggle")
            }
            Control { anchors.verticalCenter: parent.verticalCenter; iconText: "󰒭"; iconSize: Style.space(24); tooltipText: strings.t("next"); onClicked: root.call("player.next") }
            Control {
              anchors.verticalCenter: parent.verticalCenter
              readonly property string mode: String(root.info?.queue.repeat ?? "off").toLowerCase()
              iconText: mode === "one" ? "󰑘" : mode === "all" ? "󰑖" : "󰑗"
              selected: mode !== "off"
              tooltipText: strings.t("repeat")
              onClicked: root.call("queue.repeat")
            }
          }

          Row {
            width: parent.width
            spacing: Style.space(10)
            readonly property bool muted: root.info?.settings.muted === true
            readonly property real db: root.info?.settings.volume ?? 0
            Control {
              id: speaker
              anchors.verticalCenter: parent.verticalCenter
              iconText: parent.muted ? "󰝟" : "󰕾"
              tooltipText: strings.t("mute")
              onClicked: root.call("player.mute")
            }
            PanelSlider {
              anchors.verticalCenter: parent.verticalCenter
              width: parent.width - speaker.width - outputs.width - parent.spacing * 2 - Style.space(8)
              bar: root.bar
              minimum: -30
              maximum: 6
              step: 1
              value: Math.max(-30, parent.db)
              opacity: parent.muted ? 0.4 : 1
              onReleased: function(v) { root.call("player.volume", { db: Math.round(v) }) }
            }
            Control {
              id: outputs
              anchors.verticalCenter: parent.verticalCenter
              iconText: "󰓃"
              tooltipText: strings.t("output")
              onClicked: root.openSheet("output")
            }
          }
        }

        Item {
          anchors.bottom: parent.bottom
          width: parent.width
          height: tools.height
          ToggleSwitch {
            id: auto
            anchors.verticalCenter: parent.verticalCenter
            x: Style.space(4)
            checked: root.service?.autoplay ?? false
            onToggled: root.service?.setAutoplay(!checked)
          }
          Label {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: auto.right
            anchors.leftMargin: Style.space(10)
            width: parent.width - auto.width - tools.width - Style.space(24)
            text: strings.t(root.service?.fetching ? "autoplay.fetching" : root.service?.failed ? "autoplay.failed" : "autoplay")
          }
          Row {
            id: tools
            anchors.right: parent.right
            Control { iconText: "󰋖"; tooltipText: strings.t("help"); onClicked: root.helpOpen = true }
            Control { iconText: "󰐥"; tooltipText: strings.t("quit"); onClicked: root.service.command(["quit"]) }
          }
        }
      }

      Page {
        active: !root.showResults && root.info !== null && root.tab === 1
        at: 1
        TrackList {
          id: queueList
          anchors.fill: parent
          actionIcon: "󰅖"
          model: root.queue.map((t, i) => {
            var current = root.queueOffset + i === root.info?.queue.index
            return { title: t.title, sub: t.artist ?? "", current: current, lead: current ? "󰎈" : String(root.queueOffset + i + 1) }
          })
          onActivated: function(i) { root.call("queue.play", { index: root.queueOffset + i, if_revision: root.queueRevision }) }
          onAction: function(i) { root.call("queue.remove", { index: root.queueOffset + i, if_revision: root.queueRevision }) }
        }
      }

      Page {
        active: !root.showResults && root.info !== null && root.tab === 2
        at: 2
        Control {
          id: back
          visible: root.source !== null
          height: visible ? implicitHeight : 0
          iconText: "󰁍"
          text: root.source?.name ?? ""
          onClicked: root.browse(null)
        }
        TrackList {
          id: browseList
          anchors.fill: parent
          anchors.topMargin: back.visible ? back.height + Style.space(8) : 0
          trailingIcon: root.source ? "󰐊" : "󰅂"
          model: root.source
            ? root.playlists.map(p => ({ title: p.name, sub: p.track_count ? strings.tn("tracks", p.track_count).arg(Commons.I18n.formatNumber(p.track_count)) : "" }))
            : root.providers.map(p => ({ title: p.name, lead: "󰉋" }))
          onActivated: function(i) { root.openBrowseRow(i) }
        }
      }

      Page {
        active: !root.showResults && root.info !== null && root.tab === 3
        at: 3
        ListView {
          id: words
          anchors.fill: parent
          clip: true
          spacing: Style.space(14)
          model: root.lyrics
          readonly property int now: {
            var found = -1
            if (root.lyricsSynced)
              for (var i = 0; i < root.lyrics.length && root.lyrics[i].start <= root.position; i++) found = i
            return found
          }
          // glide to the line being sung
          preferredHighlightBegin: height * 0.4
          preferredHighlightEnd: height * 0.6
          highlightRangeMode: now >= 0 ? ListView.ApplyRange : ListView.NoHighlightRange
          highlightMoveDuration: Style.duration(280)
          highlightMoveVelocity: -1
          // assigned, not bound: a new model resets currentIndex
          onNowChanged: currentIndex = now
          onCountChanged: currentIndex = now
          delegate: Label {
            required property var modelData
            required property int index
            width: ListView.view.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: modelData.text || "♪"
            font.pixelSize: Style.font.subtitle
            font.bold: index === words.now
            color: index === words.now ? Commons.Color.accent : Commons.Color.popups.text
            opacity: words.now < 0 || index === words.now ? 1 : 0.45
            Behavior on opacity { NumberAnimation { duration: Style.duration(200) } }
          }
        }
        Empty { visible: !root.lyrics.length && !root.lyricsLoading && root.service?.lyricsOnline === true; text: strings.t("lyrics.none") }
        Column {
          anchors.centerIn: parent
          width: parent.width - Style.space(32)
          spacing: Style.space(12)
          visible: root.service?.lyricsOnline !== true
          Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; text: strings.t("lyrics.consent") }
          Control {
            anchors.horizontalCenter: parent.horizontalCenter
            iconText: "󰗊"
            text: strings.t("lyrics.enable")
            onClicked: { root.service.enableLyrics(); root.refresh() }
          }
        }
      }

      Page {
        active: !root.showResults && root.info !== null && root.tab === 4
        at: 4
        Grid {
          id: presets
          x: 1
          width: parent.width - 2
          columns: 4
          spacing: Style.space(6)
          Repeater {
            model: root.eqInfo.presets.filter(p => p !== "Custom")
            Control {
              required property string modelData
              width: (presets.width - presets.spacing * 3) / 4
              text: modelData
              fontSize: Style.font.bodySmall
              horizontalPadding: Style.space(4)
              bordered: true
              focusable: false
              selected: root.info?.settings.eq.preset === modelData
              onClicked: root.call("eq.set", { preset: modelData })
            }
          }
        }
        Row {
          anchors.top: presets.bottom
          anchors.topMargin: Style.space(24)
          anchors.bottom: parent.bottom
          width: parent.width
          Repeater {
            model: 10
            Item {
              id: strip
              required property int index
              readonly property real hz: root.eqInfo.frequencies[index] ?? 0
              width: parent.width / 10
              height: parent.height
              Label {
                id: gain
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: Commons.I18n.formatNumber(Math.round(root.bands[strip.index] ?? 0))
                font.pixelSize: Style.font.bodySmall
              }
              VSlider {
                anchors.top: gain.bottom
                anchors.bottom: freq.top
                anchors.margins: Style.space(8)
                width: parent.width
                value: root.bands[strip.index] ?? 0
                selected: root.band === strip.index
                onReleased: function(v) { root.band = strip.index; root.setBand(strip.index, v) }
              }
              Label {
                id: freq
                anchors.bottom: parent.bottom
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: strip.hz >= 1000 ? strip.hz / 1000 + "k" : strip.hz
                font.pixelSize: Style.font.bodySmall
                color: root.band === strip.index ? Commons.Color.accent : Commons.Color.popups.text
              }
            }
          }
        }
      }

      // pick an output device or a playlist
      Rectangle {
        anchors.fill: parent
        color: Commons.Color.popups.background
        visible: opacity > 0
        opacity: root.sheet !== "" ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.duration(150) } }
        MouseArea { anchors.fill: parent; hoverEnabled: true }
        Label {
          x: Style.space(12)
          anchors.verticalCenter: dismissSheet.verticalCenter
          text: strings.t(root.shownSheet === "output" ? "output" : "playlist")
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }
        Control { id: dismissSheet; anchors.right: parent.right; iconText: "󰅖"; tooltipText: strings.t("close"); onClicked: root.closeSheet() }
        TextField {
          id: newList
          anchors.top: dismissSheet.bottom
          anchors.topMargin: Style.space(12)
          width: parent.width
          visible: root.shownSheet === "playlist"
          height: visible ? implicitHeight : 0
          placeholderText: strings.t("playlist.new")
          onAccepted: root.createList(text.trim())
          Keys.onEscapePressed: root.closeSheet()
        }
        TrackList {
          id: sheetList
          anchors.top: newList.bottom
          anchors.topMargin: Style.space(8)
          anchors.bottom: parent.bottom
          width: parent.width
          model: root.shownSheet === "output"
            ? [""].concat(root.devices.map(d => d.name)).map(name => {
              var current = (root.service?.outputDevice ?? "") === name
              return { title: name ? root.deviceName(name) : strings.t("output.default"), current: current, lead: current ? "󰄬" : "󰓃" }
            })
            : root.lists.map(p => ({ title: p.name, sub: p.track_count ? strings.tn("tracks", p.track_count).arg(Commons.I18n.formatNumber(p.track_count)) : "", lead: "󰲸" }))
          onActivated: function(i) { root.chooseSheet(i) }
        }
      }

      // shortcuts, on request only
      Rectangle {
        anchors.fill: parent
        color: Commons.Color.popups.background
        visible: opacity > 0
        opacity: root.helpOpen ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.duration(150) } }
        MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: root.helpOpen = false }
        Label {
          x: Style.space(12)
          anchors.verticalCenter: dismissHelp.verticalCenter
          text: strings.t("help")
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }
        Control {
          id: dismissHelp
          anchors.right: parent.right
          iconText: "󰅖"
          onClicked: root.helpOpen = false
        }
        Column {
          anchors.top: dismissHelp.bottom
          anchors.topMargin: Style.space(12)
          x: Style.space(12)
          width: parent.width - x * 2
          Repeater {
            model: strings.t("keys." + root.tabs[root.tab]).split(" · ")
              .concat(root.tab === 0 ? ["O " + strings.t("output"), "L " + strings.t("playlist")] : [])
            // each entry is "<key> <what it does>"
            Item {
              required property string modelData
              readonly property int gap: modelData.indexOf(" ")
              width: parent.width
              height: Style.space(32)
              Label { anchors.verticalCenter: parent.verticalCenter; text: parent.modelData.slice(parent.gap + 1) }
              Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(Style.space(36), cap.implicitWidth + Style.space(16))
                height: Style.space(26)
                radius: Style.space(6)
                color: Style.selectedFillFor(Commons.Color.popups.text, Commons.Color.accent)
                Label { id: cap; anchors.centerIn: parent; text: parent.parent.modelData.slice(0, parent.parent.gap); font.pixelSize: Style.font.bodySmall }
              }
            }
          }
        }
      }

      Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Style.space(12)
        width: note.implicitWidth + Style.space(32)
        height: note.implicitHeight + Style.space(16)
        radius: height / 2
        color: Commons.Color.popups.text
        visible: opacity > 0
        opacity: root.toast !== "" ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.duration(160) } }
        Label { id: note; anchors.centerIn: parent; text: root.toast; color: Commons.Color.popups.background }
      }
    }
  }
}
