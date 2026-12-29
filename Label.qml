import QtQuick
import qs.Commons
import qs.Commons as Commons

// Titles and lyrics come from the network, so always plain text.
Text {
  textFormat: Text.PlainText
  elide: Text.ElideRight
  color: Commons.Color.popups.text
  font.family: Style.font.family
  font.pixelSize: Style.font.body
}
