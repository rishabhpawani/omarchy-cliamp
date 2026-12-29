import QtQuick
import qs.Commons
import qs.Commons as Commons

// Draws cliamp's 10 spectrum bands. Click to change the style.
Item {
  id: root
  property bool live: false
  property int style: 0
  // 0 bars, 1 mirrored, 2 dots, 3 peaks, 4 blocks, 5 wave, 6 area, 7 radial
  readonly property int styles: 8
  property var service: null
  readonly property var bands: service?.bands ?? []
  signal picked(int style)

  function level(i) { return Math.max(0, Math.min(1, Number(bands[i]) || 0)) }

  // peaks hang for a moment and then fall
  property var peaks: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
  onBandsChanged: {
    if (style === 3) peaks = peaks.map((p, i) => Math.max(level(i), p - 0.02))
    if (style >= 5) canvas.requestPaint()
  }
  onStyleChanged: canvas.requestPaint()

  Timer {
    interval: 33
    repeat: true
    running: root.live
    onTriggered: root.service?.readBands()
  }

  Row {
    id: row
    anchors.fill: parent
    spacing: Style.space(4)
    visible: root.style < 5
    Repeater {
      model: 10
      Item {
        id: column
        required property int index
        property real level: root.level(index)
        Behavior on level { NumberAnimation { duration: Style.duration(70) } }
        width: (row.width - row.spacing * 9) / 10
        height: row.height

        Rectangle {
          visible: root.style === 0 || root.style === 1 || root.style === 3
          width: parent.width
          height: Math.max(2, parent.height * column.level * (root.style === 3 ? 0.9 : 1))
          y: root.style === 1 ? (parent.height - height) / 2 : parent.height - height
          color: Commons.Color.accent
        }
        Rectangle {
          visible: root.style === 3
          width: parent.width
          height: Style.space(3)
          y: (parent.height - height) * (1 - (root.peaks[column.index] ?? 0))
          color: Commons.Color.popups.text
        }
        Repeater {
          model: root.style === 2 || root.style === 4 ? 8 : 0
          Rectangle {
            required property int index
            readonly property bool dot: root.style === 2
            width: dot ? height : column.width
            height: column.height / 8 - 2
            x: (column.width - width) / 2
            y: column.height - (index + 1) * column.height / 8
            radius: dot ? width / 2 : 1
            color: Commons.Color.accent
            opacity: index < Math.round(column.level * 8) ? 1 : 0.15
          }
        }
      }
    }
  }

  Canvas {
    id: canvas
    anchors.fill: parent
    visible: root.style >= 5
    onPaint: {
      var g = getContext("2d")
      g.reset()
      g.strokeStyle = g.fillStyle = String(Commons.Color.accent)
      g.lineWidth = Style.space(3)
      if (root.style === 7) {
        // ten bands, mirrored into twenty spokes round a circle
        var cx = width / 2, cy = height / 2, inner = height * 0.18
        g.lineCap = "round"
        g.beginPath()
        for (var s = 0; s < 40; s++) {
          var a = s / 40 * Math.PI * 2 - Math.PI / 2
          var r = inner + (height / 2 - inner - 2) * root.level(s < 20 ? Math.floor(s / 2) : Math.floor((39 - s) / 2))
          g.moveTo(cx + Math.cos(a) * inner, cy + Math.sin(a) * inner)
          g.lineTo(cx + Math.cos(a) * r, cy + Math.sin(a) * r)
        }
        g.stroke()
        return
      }
      var step = width / 9
      var y = i => height - 2 - (height - 4) * root.level(i)
      g.beginPath()
      g.moveTo(0, y(0))
      for (var i = 1; i < 10; i++)
        g.bezierCurveTo((i - 0.5) * step, y(i - 1), (i - 0.5) * step, y(i), i * step, y(i))
      if (root.style === 6) {
        g.lineTo(width, height)
        g.lineTo(0, height)
        g.closePath()
        g.globalAlpha = 0.6
        g.fill()
      } else {
        g.stroke()
      }
    }
  }

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: root.picked((root.style + 1) % root.styles)
  }
}
