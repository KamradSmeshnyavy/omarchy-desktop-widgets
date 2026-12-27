import QtQuick

// Плитка предмета Guardian: заливка и кант по редкости, значок GdIcon, число в углу; выбранная — в белой рамке с зазором,
// выключенная — серая. hot — под курсором или выбрана с клавиатуры.
Item {
  id: tile
  required property var pal
  property string icon: ""
  property int level: 2
  property string rarity: "common"
  property string badge: ""
  property bool off: false
  property bool hot: false
  property real size: 72
  property alias glow: flash.opacity
  implicitWidth: size; implicitHeight: size
  readonly property var look: pal.rarity(rarity)
  Rectangle {
    anchors.fill: parent
    border { width: 2; color: tile.off ? tile.pal.alpha(tile.pal.fg, 0.4) : tile.look.border }
    gradient: Gradient {
      GradientStop { position: 0; color: tile.off ? tile.pal.alpha(tile.pal.fg, 0.13) : tile.look.top }
      GradientStop { position: 1; color: tile.off ? tile.pal.alpha(tile.pal.fg, 0.08) : tile.look.bottom }
    }
  }
  GdIcon { anchors.centerIn: parent; size: tile.size * 0.54; kind: tile.icon; level: tile.level; color: tile.off ? tile.pal.dim : "#ffffff" }
  Rectangle {
    visible: tile.badge !== ""
    anchors { right: parent.right; bottom: parent.bottom; margins: 3 }
    width: bt.implicitWidth + 7; height: 15
    color: Qt.rgba(0, 0, 0, 0.55)
    Text { id: bt; anchors.centerIn: parent; text: tile.badge; color: "#ffffff"; font { family: tile.pal.font; pixelSize: 11; weight: Font.DemiBold; features: { "tnum": 1 } } }
  }
  Rectangle { id: flash; anchors.fill: parent; color: "#ffffff"; opacity: tile.hot ? 0.12 : 0; Behavior on opacity { NumberAnimation { duration: 140 } } }
  Rectangle {
    anchors { fill: parent; margins: tile.hot ? -5 : -1 }
    opacity: tile.hot ? 1 : 0
    color: "transparent"; border { width: 1; color: tile.pal.bright }
    Behavior on anchors.margins { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    Behavior on opacity { NumberAnimation { duration: 140 } }
  }
}
