import QtQuick
import qs.Commons
import qs.Commons as Commons

// Vertical -12..12 gain slider for the equalizer.
Item {
  id: root
  property real value: 0
  property bool selected: false
  signal released(real value)

  property real drag: 0
  readonly property real shown: area.pressed ? drag : value
  readonly property real knobY: (12 - Math.max(-12, Math.min(12, shown))) / 24 * (height - knob.height)

  Rectangle {
    anchors.horizontalCenter: parent.horizontalCenter
    width: Style.space(4)
    height: parent.height
    radius: width / 2
    color: Style.selectedFillFor(Commons.Color.popups.text, Commons.Color.accent)
  }
  // fill from the 0 dB line to the knob
  Rectangle {
    anchors.horizontalCenter: parent.horizontalCenter
    width: Style.space(4)
    y: Math.min(knob.y + knob.height / 2, parent.height / 2)
    height: Math.abs(knob.y + knob.height / 2 - parent.height / 2)
    color: Commons.Color.accent
  }
  Rectangle {
    id: knob
    anchors.horizontalCenter: parent.horizontalCenter
    y: root.knobY
    width: Style.space(14)
    height: width
    radius: width / 2
    color: root.selected ? Commons.Color.accent : Commons.Color.popups.text
    Behavior on y {
      enabled: !area.pressed
      NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic }
    }
  }
  MouseArea {
    id: area
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    preventStealing: true
    function at(y) { return Math.round(Math.max(-12, Math.min(12, 12 - y / height * 24))) }
    onPressed: function(mouse) { root.drag = at(mouse.y) }
    onPositionChanged: function(mouse) { root.drag = at(mouse.y) }
    onReleased: root.released(root.drag)
  }
}
