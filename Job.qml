import QtQuick
import Quickshell.Io

// A helper process with a deadline and a limit on its output. It runs under
// timeout(1), which stops everything the helper started, not only the helper.
Item {
  id: root
  property var command: []
  property alias running: proc.running
  property int seconds: 60
  property alias limit: collected.limit
  property bool reported: true
  signal finished(int code, string text)

  // start through here: a launch that fails changes nothing else to report from
  function start() {
    reported = false
    proc.running = true
  }

  function report(code) {
    if (reported) return
    reported = true
    var failed = collected.overflow
    var text = collected.take()
    finished(failed ? 1 : code, text)
  }

  Process {
    id: proc
    command: ["timeout", "--kill-after=2", String(root.seconds)].concat(root.command)
    stdout: Capped { id: collected; onOverflowed: proc.signal(15) }
    onExited: function(code) { root.report(code) }
    // a launch that failed never "exits", so answer for it
    onRunningChanged: if (!running) Qt.callLater(() => root.report(1))
  }
}
