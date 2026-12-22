import QtQuick

// Переключатель спокойного HEX (look.variant "minimal"): бегунок в рельсе, включён — акцентом.
Rectangle {
  id: sw
  required property var pal
  property bool on: false
  width: 28; height: 16; radius: 8
  color: on ? pal.accent : pal.mix(pal.line, pal.dim, 0.25)
  Behavior on color { ColorAnimation { duration: 140 } }
  Rectangle {
    width: 12; height: 12; radius: 6; y: 2
    x: sw.on ? 14 : 2
    color: sw.on ? sw.pal.bg : sw.pal.fg
    Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
  }
}
