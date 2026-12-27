import QtQuick

// Полоса характеристики: подпись справа налево, полоса, значение. v — 0…1; меняется плавно.
Row {
  id: b
  required property var pal
  property string label: ""
  property string value: ""
  property real v: 0
  property color tint: pal.bright
  property color ink: pal.fg
  property real labelW: 104
  property real valueW: 56
  property real thick: 11
  property real size: 13
  spacing: 10
  height: Math.max(20, size + 7)
  Text { width: b.labelW; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight; text: b.label; color: b.pal.alpha(b.ink, 0.82); font { family: b.pal.font; pixelSize: b.size } }
  Rectangle {
    width: b.width - b.labelW - b.valueW - 20; height: b.thick
    anchors.verticalCenter: parent.verticalCenter
    color: b.pal.alpha(b.ink, 0.15)
    Rectangle { width: Math.round(parent.width * Math.max(0, Math.min(1, b.v || 0))); height: parent.height; color: b.tint; Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } } }
  }
  Text { width: b.valueW; anchors.verticalCenter: parent.verticalCenter; text: b.value; color: b.ink; font { family: b.pal.font; pixelSize: b.size; features: { "tnum": 1 } } }
}
