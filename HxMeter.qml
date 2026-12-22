import QtQuick

// Тонкая шкала спокойного HEX: value — 0…1. live — тянется мышью (moved(v)).
Item {
  id: mt
  required property var pal
  property real value: 0
  property color tint: pal.accent
  property bool live: false
  signal moved(real v)
  width: 120; height: 16
  readonly property real part: Math.max(0, Math.min(1, value || 0))
  Rectangle { y: 6.5; width: parent.width; height: 3; radius: 1.5; color: mt.pal.line }
  Rectangle { y: 6.5; width: parent.width * mt.part; height: 3; radius: 1.5; color: mt.tint; Behavior on width { enabled: !drag.pressed; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } } }
  Rectangle { visible: mt.live; x: (parent.width - width) * mt.part; y: 3; width: 10; height: 10; radius: 5; color: mt.pal.bright }
  MouseArea {
    id: drag
    anchors.fill: parent; enabled: mt.live; cursorShape: Qt.PointingHandCursor
    onPressed: m => mt.moved(Math.max(0, Math.min(1, m.x / width)))
    onPositionChanged: m => { if (pressed) mt.moved(Math.max(0, Math.min(1, m.x / width))) }
  }
}
