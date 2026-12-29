import Quickshell.Io

// Collects a stream as it arrives and gives up past a limit, instead of
// buffering whatever the other side sends.
SplitParser {
  id: root
  property int limit: 4 * 1024 * 1024 // characters
  property string text: ""
  property bool overflow: false
  signal overflowed()

  splitMarker: ""
  onRead: function(chunk) {
    if (overflow) return
    if (text.length + chunk.length > limit) { overflow = true; text = ""; overflowed() }
    else text += chunk
  }
  function take() {
    var out = text
    text = ""
    overflow = false
    return out
  }
  // the complete lines so far; an unfinished one stays for the next chunk
  function lines() {
    var parts = text.split("\n")
    text = parts.pop()
    return parts
  }
}
