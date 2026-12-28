import QtQuick

// Квадрат громкости Nodes: 13 точек на сторону, 48 всего; горят по часовой стрелке от левого верхнего угла, внутри — число.
// Одинаковый файл в kamradsmeshnyavy.{osd, widgets} — правку переносить в оба.
Rectangle {
  id: sq
  required property var pal
  required property real k
  property real t: 1                // проявление
  property bool live: true          // показан: число меняется плавно
  property real frac: 0
  property bool muted: false
  property string label: ""
  property string number: String(Math.round(frac * 100))
  readonly property real dot: pal.snap(6 * k)
  readonly property real step: pal.snap(12 * k)
  readonly property real pad: Math.round(10 * k)
  width: step * 12 + dot + pad * 2; height: width
  color: pal.alpha(pal.box, 0.88)
  opacity: t
  scale: 0.96 + 0.04 * t
  property real lit: muted ? 0 : frac * 48
  Behavior on lit { enabled: sq.live && sq.t > 0.5; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
  Repeater {
    model: 48
    Rectangle {
      required property int index
      readonly property int side: Math.floor(index / 12)
      readonly property int i: index % 12
      x: sq.pad + sq.step * (side === 0 ? i : side === 1 ? 12 : side === 2 ? 12 - i : 0)
      y: sq.pad + sq.step * (side === 0 ? 0 : side === 1 ? i : side === 2 ? 12 : 12 - i)
      width: sq.dot; height: sq.dot
      color: index + 0.5 <= sq.lit ? sq.pal.ink : sq.pal.line
    }
  }
  Text {
    anchors.horizontalCenter: parent.horizontalCenter
    y: Math.round(parent.height / 2 - height / 2 - (sq.label ? 7 * sq.k : 0))
    text: sq.number
    color: sq.muted ? sq.pal.faint : sq.pal.ink
    font { family: sq.pal.font; pixelSize: 44 * sq.k; weight: Font.Medium }
  }
  Text {
    anchors.horizontalCenter: parent.horizontalCenter
    y: Math.round(parent.height / 2 + 20 * sq.k)
    text: sq.label
    color: sq.pal.sub
    font { family: sq.pal.label; pixelSize: Math.max(11, 11 * sq.k); letterSpacing: sq.k }
  }
}
