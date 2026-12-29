import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

// Draws cliamp's 10 spectrum bands. Click to change the style.
Item {
  id: root
  property bool live: false
  property int style: 0 // 0 bars, 1 mirrored, 2 dots
  property var bands: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
  signal picked(int style)

  Process {
    running: root.live
    command: ["cliamp", "visstream", "--fps", "30"]
    stdout: SplitParser {
      onRead: function(line) {
        try { root.bands = JSON.parse(line).bands } catch (e) {}
      }
    }
  }

  Row {
    id: row
    anchors.fill: parent
    spacing: Style.space(4)
    Repeater {
      model: 10
      Item {
        id: column
        required property int index
        property real level: Math.max(0, Math.min(1, Number(root.bands[index]) || 0))
        Behavior on level { NumberAnimation { duration: Style.duration(70) } }
        width: (row.width - row.spacing * 9) / 10
        height: row.height

        Rectangle {
          visible: root.style !== 2
          width: parent.width
          height: Math.max(2, parent.height * column.level)
          y: root.style === 1 ? (parent.height - height) / 2 : parent.height - height
          color: Commons.Color.accent
        }
        Repeater {
          model: root.style === 2 ? 8 : 0
          Rectangle {
            required property int index
            width: height
            height: column.height / 8 - 2
            x: (column.width - width) / 2
            y: column.height - (index + 1) * column.height / 8
            radius: width / 2
            color: Commons.Color.accent
            opacity: index < Math.round(column.level * 8) ? 1 : 0.15
          }
        }
      }
    }
  }

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: root.picked((root.style + 1) % 3)
  }
}
