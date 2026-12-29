import QtQuick
import Quickshell.Services.Mpris
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Another media player (browser, Spotify, ...) that is playing right now.
Rectangle {
  id: root
  property string heading: ""
  readonly property var player: Mpris.players.values.find(p => p.isPlaying
    && p.dbusName !== "org.mpris.MediaPlayer2.cliamp" && !p.dbusName.endsWith(".playerctld")) ?? held
  // keep showing it after a pause from here, so it can be resumed
  property var held: null
  readonly property bool present: player !== null && Mpris.players.values.indexOf(player) !== -1

  implicitHeight: column.implicitHeight + Style.space(24)
  radius: Style.space(10)
  color: Commons.Color.popups.background
  border.width: 1
  border.color: Commons.Color.popups.border

  component Control: Button {
    foreground: Commons.Color.popups.text
    focusable: true
    iconSize: Style.space(22)
  }

  Column {
    id: column
    anchors.centerIn: parent
    width: parent.width - Style.space(24)
    spacing: Style.space(6)
    Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: root.heading + " · " + (root.player?.identity ?? ""); font.pixelSize: Style.font.bodySmall; opacity: 0.6 }
    Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: root.player?.trackTitle ?? ""; font.bold: true }
    Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: root.player?.trackArtist ?? "" }
    Row {
      anchors.horizontalCenter: parent.horizontalCenter
      spacing: Style.space(12)
      Control { iconText: "󰒮"; onClicked: if (root.player?.canGoPrevious) root.player.previous() }
      Control {
        iconText: root.player?.isPlaying ? "󰏤" : "󰐊"
        onClicked: if (root.player?.canTogglePlaying) { root.held = root.player; root.player.togglePlaying() }
      }
      Control { iconText: "󰒭"; onClicked: if (root.player?.canGoNext) root.player.next() }
    }
  }
}
