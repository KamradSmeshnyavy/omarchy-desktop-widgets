import QtQuick

// Клавиша в рамке, как в подсказках игры: [Enter] выбрать.
Row {
  id: k
  required property var pal
  property string cap: ""
  property string label: ""
  property color ink: pal.fg
  property int size: 12
  spacing: 6
  Rectangle {
    anchors.verticalCenter: parent.verticalCenter
    width: Math.max(height, t.implicitWidth + 8); height: k.size + 6
    color: "transparent"; radius: 2
    border { width: 1; color: k.pal.alpha(k.ink, 0.55) }
    Text { id: t; anchors.centerIn: parent; text: k.cap; color: k.ink; font { family: k.pal.font; pixelSize: k.size - 2; weight: Font.DemiBold } }
  }
  Text { visible: text !== ""; anchors.verticalCenter: parent.verticalCenter; text: k.label; color: k.ink; font { family: k.pal.font; pixelSize: k.size } }
}
