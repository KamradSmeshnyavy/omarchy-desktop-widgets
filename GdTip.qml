import QtQuick

// Подсказка предмета Guardian: цветная шапка (редкость), тёмное тело с содержимым вызывающего и чёрный подвал с клавишами.
Item {
  id: tip
  required property var pal
  property string rarity: "legendary"
  property string title: ""
  property string kind: ""
  property string note: ""
  property var keys: []              // [[клавиша, подпись], …]
  default property alias content: body.data
  implicitWidth: 318
  implicitHeight: head.height + body.implicitHeight + 28 + foot.height
  readonly property color ink: "#d5d7d6"
  component T: Text { color: tip.ink; font { family: tip.pal.font; pixelSize: 13 } textFormat: Text.PlainText; elide: Text.ElideRight }
  Rectangle { anchors.fill: parent; color: Qt.rgba(0.055, 0.063, 0.075, 0.95) }
  GdPlate {
    id: head
    pal: tip.pal; width: parent.width; height: 62
    readonly property var look: tip.pal.rarity(tip.rarity)
    from: look.top; to: tip.pal.mix(Qt.color(look.bottom), tip.pal.night, 0.12); arcs: 0.18
    T { x: 14; y: 10; width: parent.width - 28; text: tip.title.toUpperCase(); color: "#ffffff"; font { pixelSize: 19; weight: Font.Bold; letterSpacing: -0.3 } }
    T { x: 14; y: 36; text: tip.kind; color: Qt.rgba(1, 1, 1, 0.76) }
    T { anchors { right: parent.right; rightMargin: 14 } y: 36; text: tip.note; color: Qt.rgba(1, 1, 1, 0.76) }
  }
  Column { id: body; x: 14; y: head.height + 14; width: parent.width - 28; spacing: 8 }
  Rectangle {
    id: foot
    visible: tip.keys.length > 0
    anchors.bottom: parent.bottom
    width: parent.width; height: visible ? 34 : 0
    color: "#08090b"
    Row {
      anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
      spacing: 16
      Repeater { model: tip.keys; GdKey { required property var modelData; pal: tip.pal; cap: modelData[0]; label: modelData[1]; ink: tip.ink } }
    }
  }
}
