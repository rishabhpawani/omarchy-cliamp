import QtQuick
import Quickshell.Io

// One `cliamp remote call` at a time; a newer request replaces a waiting one.
Item {
  id: root
  property var next: null
  signal done(var data)

  function call(method, params) {
    next = ["cliamp", "remote", "call", method].concat(params ? ["--params", JSON.stringify(params)] : [])
    if (!proc.running) flush()
  }
  function flush() {
    if (!next) return
    proc.command = next
    next = null
    proc.running = true
  }

  Process {
    id: proc
    stdout: StdioCollector {
      onStreamFinished: {
        // a failed call still answers, so the view can stop waiting
        var data = {}
        try { data = JSON.parse(text) } catch (e) {}
        root.done(data)
      }
    }
    onExited: Qt.callLater(root.flush)
  }
}
