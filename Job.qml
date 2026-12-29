import QtQuick
import Quickshell.Io

// A helper process with a deadline and a limit on its output.
Item {
  id: root
  property alias command: proc.command
  property alias running: proc.running
  property int timeout: 60000
  property alias limit: collected.limit
  signal finished(int code, string text)

  Process {
    id: proc
    stdout: Capped { id: collected; onOverflowed: proc.signal(9) }
    onExited: function(code) {
      var failed = collected.overflow
      var text = collected.take()
      root.finished(failed ? 1 : code, text)
    }
  }
  Timer { interval: root.timeout; running: proc.running; onTriggered: proc.signal(9) }
}
