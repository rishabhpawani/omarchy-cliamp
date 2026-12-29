import QtQuick

// One `cliamp remote call` at a time; a newer request replaces a waiting one.
Item {
  id: root
  property var next: null
  signal done(var data)

  function call(method, params) {
    next = ["cliamp", "remote", "call", method].concat(params ? ["--params", JSON.stringify(params)] : [])
    if (!job.running) flush()
  }
  function flush() {
    if (!next) return
    job.command = next
    next = null
    job.running = true
  }

  Job {
    id: job
    timeout: 30000
    onFinished: function(code, text) {
      // a failed call still answers, so the view can stop waiting
      var data = {}
      try { data = JSON.parse(text) } catch (e) {}
      root.done(data)
      Qt.callLater(root.flush)
    }
  }
}
