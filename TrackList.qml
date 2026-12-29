import QtQuick
import qs.Commons
import qs.Commons as Commons

// Rows of { title, sub, current, lead }. Mouse and keyboard.
ListView {
  id: root
  property string actionIcon: ""
  property string trailingIcon: ""
  signal activated(int row)
  signal action(int row)

  clip: true
  spacing: Style.space(2)
  boundsBehavior: Flickable.StopAtBounds
  currentIndex: 0
  highlightFollowsCurrentItem: false

  function move(step) {
    currentIndex = Math.max(0, Math.min(count - 1, currentIndex + step))
    positionViewAtIndex(currentIndex, ListView.Contain)
  }

  delegate: Rectangle {
    id: line
    required property var modelData
    required property int index
    readonly property bool hot: hover.hovered || index === root.currentIndex
    width: ListView.view.width
    height: Style.space(48)
    radius: Style.space(8)
    color: hot ? Style.hoverFillFor(Commons.Color.popups.text, Commons.Color.accent) : "transparent"
    Behavior on color { ColorAnimation { duration: Style.duration(120) } }

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: { root.currentIndex = line.index; root.activated(line.index) } }

    Label {
      id: lead
      visible: text !== ""
      width: visible ? Style.space(36) : Style.space(4)
      anchors.verticalCenter: parent.verticalCenter
      horizontalAlignment: Text.AlignHCenter
      text: line.modelData.lead ?? ""
      color: line.modelData.current ? Commons.Color.accent : Commons.Color.popups.text
      opacity: line.modelData.current ? 1 : 0.5
      font.pixelSize: line.modelData.current ? Style.font.icon : Style.font.bodySmall
    }
    Column {
      anchors.verticalCenter: parent.verticalCenter
      x: lead.visible ? lead.width + Style.space(4) : Style.space(12)
      width: parent.width - x - Style.space(44)
      spacing: Style.space(2)
      Label {
        width: parent.width
        text: line.modelData.title
        font.bold: line.modelData.current === true
        color: line.modelData.current ? Commons.Color.accent : Commons.Color.popups.text
      }
      Label {
        width: parent.width
        visible: text !== ""
        text: line.modelData.sub ?? ""
        font.pixelSize: Style.font.bodySmall
        opacity: 0.6
      }
    }
    Label {
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(40)
      height: parent.height
      verticalAlignment: Text.AlignVCenter
      horizontalAlignment: Text.AlignHCenter
      text: root.actionIcon || root.trailingIcon
      font.pixelSize: Style.font.icon
      // row actions stay out of the way until the row is pointed at or selected
      opacity: root.actionIcon === "" ? 0.5 : line.hot ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Style.duration(120) } }
      TapHandler {
        enabled: root.actionIcon !== ""
        gesturePolicy: TapHandler.ReleaseWithinBounds
        onTapped: root.action(line.index)
      }
    }
  }
}
