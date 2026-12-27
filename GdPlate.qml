import QtQuick

// Плашка стихии Guardian — как шапка игрока в меню: цвет стихии, уходящий в фон, дуги у дальнего края и тёмные полосы.
Item {
  id: plate
  required property var pal
  property color from: pal.accent
  property color to: pal.mix(pal.bg, pal.accent, 0.3)
  property color ink: "#ffffff"
  property real arcs: 0.32            // яркость дуг; под текстом — слабее
  clip: true
  Rectangle {
    anchors.fill: parent
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0; color: plate.from }
      GradientStop { position: 0.72; color: plate.pal.mix(plate.to, plate.from, 0.5) }
      GradientStop { position: 1; color: plate.to }
    }
  }
  Repeater {
    model: 9
    Rectangle {
      required property int index
      readonly property real r: 16 + index * 11
      x: plate.width - 70 - r; y: plate.height + 14 - r
      width: 2 * r; height: 2 * r; radius: r
      color: "transparent"
      border { width: 5; color: plate.pal.alpha(plate.ink, plate.arcs * (1 - index * 0.095)) }
      antialiasing: true
    }
  }
  Repeater {
    model: Math.ceil(plate.width / 34) + 1
    Rectangle {
      required property int index
      x: index * 34 - 12; y: -plate.height / 2
      width: 9; height: plate.height * 2
      rotation: 45; antialiasing: true
      color: Qt.rgba(0, 0, 0, 0.09)
    }
  }
}
