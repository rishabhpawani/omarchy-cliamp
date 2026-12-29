import QtQuick
import Quickshell
import Quickshell.Io

// One per shell, so autoplay runs once however many bars exist.
Item {
  id: root

  property var player: null // last state from cliamp; null when it is not running
  property bool autoplay: true
  property bool settingsLoaded: false
  property bool fetching: extender.running
  property bool failed: false
  property int visStyle: 0
  property bool visOn: true
  property bool searching: finder.running
  property bool searchFailed: false
  readonly property string script: decodeURIComponent(String(Qt.resolvedUrl("autoplay.py")).replace("file://", ""))
  property string lastSeed: ""
  readonly property string stateFile: Quickshell.env("HOME") + "/.local/state/omarchy/rishabhpawani.cliamp-autoplay"

  property var results: []
  // true from a click until cliamp has audio
  property bool pending: false
  property string pendingFrom: ""
  readonly property bool loading: pending || player?.player.buffering === true

  function command(args) { Quickshell.execDetached(["timeout", "30", "cliamp"].concat(args)) }

  function expectSong() {
    pendingFrom = String(player?.track?.path ?? "")
    pending = true
    giveUp.restart()
  }

  function start() { Quickshell.execDetached(["python3", script, "--start"]) }

  function call(method, params) {
    if (["player.next", "player.prev", "queue.play", "queue.load"].indexOf(method) !== -1) expectSong()
    command(["remote", "call", method].concat(params ? ["--params", JSON.stringify(params)] : []))
  }

  function setAutoplay(on) {
    autoplay = on
    save()
    lastSeed = ""
    failed = false
    maybeExtend()
  }

  // cliamp reports the system default as "active" even after a switch, so read its own setting
  property string outputDevice: ""
  readonly property string configFile: socketPath.replace(/cliamp\.sock$/, "config.toml")
  function setOutput(name) {
    outputDevice = name
    if (name) call("device.set", { name: name })
    else Quickshell.execDetached(["python3", script, "--default-output", configFile])
  }
  FileView {
    id: config
    path: root.configFile
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
    onLoaded: root.outputDevice = /^audio_device\s*=\s*"([^"]*)"/m.exec(text())?.[1] ?? ""
  }

  // What was playing, so it can be picked up again after cliamp quits.
  readonly property string sessionFile: stateFile + "-session.json"
  property bool resumable: false
  property var sessionQueue: null
  property string sessionKey: ""
  signal openRequested()

  // shortcut: keeps at most 500 songs around the current one; page through queue.list if anyone needs more
  function saveSession() {
    var state = player?.player.state
    if (state !== "playing" && state !== "paused") return
    request("session-queue", "queue.list", { offset: Math.max(0, player.queue.index - 100), limit: 500 })
  }
  function resume() {
    expectSong()
    resumer.running = true
  }

  Job {
    id: resumer
    timeout: 90000
    command: ["python3", root.script, "--resume", root.sessionFile]
    onFinished: function(code) { if (code !== 0) root.pending = false }
  }
  FileView {
    id: session
    path: root.sessionFile
    printErrors: false
    onLoaded: root.resumable = true
  }
  Timer { id: saveSoon; interval: 2000; onTriggered: root.saveSession() }
  Timer {
    interval: 15000
    repeat: true
    running: root.player?.player.state === "playing"
    onTriggered: root.saveSession()
  }

  // keybindings: omarchy-shell cliamp <command>
  IpcHandler {
    target: "cliamp"
    function toggle(): void { root.call("player.toggle") }
    function next(): void { root.call("player.next") }
    function previous(): void { root.call("player.prev") }
    function shuffle(): void { root.call("queue.shuffle") }
    function repeat(): void { root.call("queue.repeat") }
    function favorite(): void { root.call("track.favorite") }
    function autoplay(): void { root.setAutoplay(!root.autoplay) }
    function open(): void { root.openRequested() }
  }

  function setVisStyle(style) {
    visStyle = style
    save()
  }

  function setVisOn(on) {
    visOn = on
    save()
  }

  // bars, mirrored, dots, off
  function cycleVis() {
    if (!visOn) { visStyle = 0; visOn = true }
    else if (visStyle === 7) visOn = false
    else visStyle += 1
    save()
  }

  function save() { saved.setText(JSON.stringify({ autoplay: autoplay, visStyle: visStyle, visOn: visOn })) }

  // a URL plays straight away; words list the matches to choose from
  function find(query) {
    if (finder.running || !query) return
    searchFailed = false
    results = []
    var url = /^https?:\/\//.test(query)
    finder.command = ["python3", script, url ? "--play" : "--search", query]
    if (url) expectSong()
    finder.running = true
  }

  function add(mode, track) {
    if (mode === "play") expectSong()
    Quickshell.execDetached(["python3", script, "--add", mode, JSON.stringify(track)])
    results = []
  }

  // only a song that already streams from YouTube; names of other songs never leave the machine
  readonly property var youtube: /^https?:\/\/((www|m|music)\.)?(youtube\.com\/watch\?|youtu\.be\/)/

  function maybeExtend() {
    if (!settingsLoaded || !autoplay || extender.running || !player || !player.track) return
    var q = player.queue
    var t = player.track
    if (player.player.state !== "playing" || t.live || q.repeat !== "off") return
    if (q.index !== q.length - 1 || t.path === lastSeed || !youtube.test(String(t.path))) return
    lastSeed = t.path
    failed = false
    extender.command = ["python3", script, String(t.path)]
    extender.running = true
  }

  FileView {
    id: saved
    path: root.stateFile
    printErrors: false
    onLoaded: {
      try {
        var s = JSON.parse(text())
        root.autoplay = s.autoplay !== false
        root.visStyle = Number(s.visStyle) || 0
        root.visOn = s.visOn !== false
      } catch (e) {}
      root.settingsLoaded = true
      root.maybeExtend()
    }
    // no saved file yet: the defaults are the choice
    onLoadFailed: function(error) {
      if (error !== FileViewError.FileNotFound) root.autoplay = false
      root.settingsLoaded = true
      root.maybeExtend()
    }
  }

  // One connection to cliamp's control socket (protocol 3, one JSON object a line),
  // so no extra cliamp process has to run just to pass data along.
  readonly property string socketPath: (Quickshell.env("CLIAMP_CONFIG_DIR")
    || (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/cliamp") + "/cliamp.sock"
  property var bands: []
  property bool awaitingBands: false
  signal positionRead(real seconds)

  function request(id, method, params) {
    if (!link.connected) return
    link.write(JSON.stringify({ version: 3, id: id, method: method, params: params }) + "\n")
    link.flush()
  }
  function readBands() {
    if (awaitingBands) return
    awaitingBands = true
    request("bands", "spectrum.get")
  }
  function readPosition() { request("position", "state.get") }

  function receive(line) {
    var message
    try { message = JSON.parse(line) } catch (e) { return }
    if (message.id === "bands") {
      awaitingBands = false
      if (message.ok) bands = message.result.bands
    } else if (message.id === "position") {
      if (message.ok) positionRead(message.result.player.position)
    } else if (message.id === "session-queue") {
      if (!message.ok || !message.result.items?.length) return
      sessionQueue = message.result
      request("session-position", "state.get")
    } else if (message.id === "session-position") {
      if (!message.ok || !sessionQueue) return
      var at = message.result.queue.index - sessionQueue.offset
      if (at < 0 || at >= sessionQueue.items.length) return
      session.setText(JSON.stringify({ tracks: sessionQueue.items, index: at, position: message.result.player.position }))
      resumable = true
    } else if (message.event === "state") {
      update(message.data)
    } else if (message.event === "events.overflow") {
      link.connected = false
    }
  }

  function update(now) {
    player = now
    var key = [now.queue.revision, now.queue.index, now.player.state].join()
    if (key !== sessionKey) { sessionKey = key; saveSoon.restart() }
    // cliamp took over (it is buffering), or the new song is already playing
    if (now.player.buffering || (now.player.state === "playing" && now.track?.path !== pendingFrom))
      pending = false
    maybeExtend()
  }

  Socket {
    id: link
    path: root.socketPath
    parser: Capped {
      id: incoming
      onRead: lines().forEach(line => root.receive(line))
      onOverflowed: link.connected = false
    }
    onConnectedChanged: {
      root.awaitingBands = false
      incoming.take()
      if (connected) root.request("state", "events.subscribe", { topics: ["state"] })
      else root.player = null
    }
  }
  // cliamp may start or quit at any time; trying a missing socket costs next to nothing
  Timer {
    interval: 2000
    repeat: true
    running: !link.connected
    triggeredOnStart: true
    onTriggered: { link.connected = false; link.connected = true }
  }

  Timer { id: giveUp; interval: 30000; onTriggered: root.pending = false }

  Job {
    id: finder
    timeout: 90000
    onFinished: function(code, text) {
      try { if (code === 0) root.results = JSON.parse(text) } catch (e) {}
      root.searchFailed = code !== 0
      if (code !== 0) root.pending = false
    }
  }

  Job {
    id: extender
    timeout: 120000
    onFinished: function(code) {
      root.failed = code !== 0
      root.maybeExtend()
    }
  }
}
