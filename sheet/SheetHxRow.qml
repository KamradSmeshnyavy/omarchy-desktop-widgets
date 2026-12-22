import QtQuick
import ".." as W

// Строка настроек спокойного HEX (SheetHx.qml, look.variant "minimal"): слева название, справа — переключатель, шкала со
// значением, выбранный вариант или галочка. w — окно, r — строка его rows, on — под курсором.
Item {
  id: l
  required property var w
  required property var r
  required property var pal
  property bool on: false
  signal pull(real v)
  readonly property bool head: r.k === "sep"
  component T: Text {
    font.family: l.pal.font; font.pixelSize: 13
    textFormat: Text.PlainText; elide: Text.ElideRight
    height: l.height; verticalAlignment: Text.AlignVCenter
    color: l.pal.fg
  }
  opacity: r.off ? 0.45 : 1
  T { visible: l.head; x: 12; y: 4; text: l.r.t; font.pixelSize: 12; color: l.pal.accent }
  T { id: lbl; visible: !l.head; x: 12; width: Math.min(implicitWidth, l.width - 24 - tail.width - 16); text: l.r.t; color: l.r.k === "info" ? l.pal.dim : l.on || l.r.k === "radio" && l.r.on ? l.pal.bright : l.pal.fg }
  Row {
    id: tail
    visible: !l.head
    anchors { right: parent.right; rightMargin: 12 }
    height: l.height; spacing: 10
    T { visible: text !== ""; text: l.r.where || ""; color: l.pal.dim }
    Repeater { model: l.r.sw || []; Rectangle { required property var modelData; anchors.verticalCenter: parent.verticalCenter; width: 18; height: 14; radius: 3; color: modelData; border { width: 1; color: l.pal.line } } }
    T {
      visible: text !== ""
      width: Math.min(implicitWidth, 250)
      text: l.r.k === "pick" ? l.w.pickLabel(l.r) : l.r.k === "color" ? l.r.pre.replace(/[()]/g, "") : l.r.k !== "num" && l.r.val ? l.r.val : ""
      color: l.r.k === "pick" ? l.w.soft : l.pal.dim
    }
    W.HxMeter {
      visible: l.r.k === "num"
      pal: l.pal; width: 140; anchors.verticalCenter: parent.verticalCenter
      live: visible && !l.r.off
      value: l.r.k === "num" ? (l.r.v - l.r.def.min) / (l.r.def.max - l.r.def.min) : 0
      onMoved: x => l.pull(x)
    }
    T { visible: l.r.k === "num"; width: 64; horizontalAlignment: Text.AlignRight; text: visible ? l.w.num(l.r.def, l.r.v) + l.r.def.unit : ""; color: l.w.soft }
    W.HxSwitch { visible: l.r.k === "toggle"; pal: l.pal; on: !!l.r.on; anchors.verticalCenter: parent.verticalCenter }
    T { visible: l.r.k === "radio" && !!l.r.on; text: "󰄬"; font.pixelSize: 15; color: l.pal.accent }
    T { visible: l.r.k === "menu" || l.r.k === "pick" || !!l.r.more; text: "›"; font.pixelSize: 16; color: l.pal.dim }
  }
}
