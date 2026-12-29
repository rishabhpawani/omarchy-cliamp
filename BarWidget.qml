import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "rishabhpawani.cliamp"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property var service: bar?.shell?.serviceFor(moduleName) ?? null
  readonly property bool playing: service?.player?.player.state === "playing"
  property bool popupOpen: false
  function close() { popupOpen = false }

  Connections {
    target: root.service
    // every monitor has its own bar; answer only on the focused one
    function onOpenRequested() {
      var screen = root.QsWindow.window?.screen
      if (root.popupOpen || !screen || Hyprland.monitorFor(screen) === Hyprland.focusedMonitor)
        root.popupOpen = !root.popupOpen
    }
  }
  // scrolling on the icon skips; one song per flick
  Timer { id: skipPause; interval: 500 }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.service?.loading ? "󰔟" : root.playing ? "󰎈" : "󰎊"
    tooltipText: strings.t("tooltip")
    onWheelMoved: function(delta) {
      if (!delta || skipPause.running || !root.service?.player) return
      skipPause.start()
      root.service.call(delta < 0 ? "player.next" : "player.prev")
    }
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) root.service?.command(["toggle"])
      else root.popupOpen = !root.popupOpen
    }
  }

  KeyboardPanel {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    focusTarget: content
    contentWidth: popup.fittedContentWidth(Style.space(400))
    contentHeight: popup.fittedContentHeight(content.implicitHeight)

    Content {
      id: content
      width: parent.width
      bar: root.bar
      service: root.service
      open: root.popupOpen
      onDismiss: root.close()
    }
  }
}
