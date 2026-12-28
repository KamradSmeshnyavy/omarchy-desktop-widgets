import QtQuick

// Страница таймера в центре Nodes: «nd cross timer» (Super+Shift+N). Стрелки вверх / вниз — минута, влево / вправо — пять,
// цифры — набрать минуты, Enter или пробел — пуск и пауза, R — сброс. Сам отсчёт — NdTimer.qml, он идёт и без окна.
Item {
  id: root
  required property var cross
  required property bool live
  readonly property var pal: cross.pal
  readonly property var t: cross.host.ndTimer || null
  readonly property bool busy: t !== null && t.busy
  property int want: 1500             // сколько поставить, пока таймер не идёт
  property string typed: ""           // набранные цифрами минуты
  property string query: ""
  property string focusId: ""
  readonly property int shown: busy ? t.left : typed !== "" ? Math.min(359999, Number(typed) * 60) : want
  Timer { id: slow; interval: 1600; onTriggered: root.settle() }
  function settle() { if (typed !== "") { want = Math.max(60, Math.min(5999, Number(typed)) * 60); typed = "" } }
  function begin(text) { typed = ""; focusId = ""; if (t) want = t.start; if (/^\d+$/.test(text)) { typed = text; slow.restart() } }
  function add(min) { settle(); if (busy) t.shift(min * 60); else want = Math.max(60, Math.min(359940, want + min * 60)) }
  function go() { settle(); if (!t) return; if (busy) t.pause(); else { t.begin(want); cross.close() } }
  function reset() { typed = ""; if (busy) t.clear(); else if (t) want = t.start }
  function key(e) {
    var big = e.modifiers & Qt.ShiftModifier ? 5 : 1
    if (e.key === Qt.Key_Up) add(big)
    else if (e.key === Qt.Key_Down) add(-big)
    else if (e.key === Qt.Key_Right) add(5)
    else if (e.key === Qt.Key_Left) add(-5)
    else if (e.key >= Qt.Key_0 && e.key <= Qt.Key_9 && !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier)) && !busy) { typed = (typed + e.text).replace(/^0+/, "").slice(-4); slow.restart() }
    else if (e.key === Qt.Key_Backspace && typed !== "") { typed = typed.slice(0, -1); slow.restart() }
    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) go()
    else if (e.key === Qt.Key_R || e.key === 0x41a || e.key === Qt.Key_Delete) reset()
    else return false
    return true
  }
  function wheel(d) { add(d) }
  readonly property var chips: [
    { t: busy ? t.going ? pal.tr("PAUSE", "ПАУЗА") : pal.tr("GO ON", "ДАЛЬШЕ") : pal.tr("START", "ПУСК"), x: 18, w: 120, on: true, act: () => go() },
    { t: pal.tr("RESET", "СБРОС"), x: 146, w: 84, act: () => reset() },
    { t: "-5", x: 246, w: 34, act: () => add(-5) }, { t: "-1", x: 286, w: 34, act: () => add(-1) }, { t: "+1", x: 328, w: 34, act: () => add(1) }, { t: "+5", x: 368, w: 34, act: () => add(5) }
  ]
  readonly property var cells: chips.map((c, i) => ({ id: "chip:" + i, x: -210 + c.x, y: 25, w: c.w, h: 34, pad: 4, act: c.act }))
  function sway(slot) { return 0 }
  function over(p) { return Math.abs(p.x) <= 210 && p.y >= -135 && p.y <= 95 }

  NdBox {
    pal: root.pal; arm: root.cross.u(12); thick: 2
    x: root.pal.snap(root.cross.u(-210)); y: root.pal.snap(root.cross.u(-135)); width: root.cross.u(420); height: root.cross.u(230)
    NdT { cross: root.cross; tech: true; px: 18; cy: 22; size: 12; gap: 2; color: root.pal.sub; text: root.pal.tr("TIMER", "ТАЙМЕР") }
    NdT { cross: root.cross; tech: true; edge: 402; cy: 22; size: 12; gap: 1; color: root.busy && root.t.going ? root.pal.accent : root.pal.sub
          text: !root.busy ? "" : root.t.going ? root.pal.tr("until ", "до ") + new Date(root.t.end).toLocaleTimeString(root.pal.locale, "HH:mm") : root.pal.tr("PAUSED", "ПАУЗА") }
    NdDots {
      readonly property string s: root.t ? root.t.clock(root.shown) : "25:00"
      readonly property real f: s.length > 5 ? 0.72 : 1
      anchors.horizontalCenter: parent.horizontalCenter; y: Math.round(root.cross.u(82) - height / 2); text: s
      pitch: root.pal.snap(10.5 * f * root.cross.k); dot: root.pal.snap(8.7 * f * root.cross.k); advance: root.pal.snap(62 * f * root.cross.k)
      on: root.busy && !root.t.going ? root.pal.sub : root.pal.ink; off: root.pal.mix(root.pal.box, root.pal.cell, 0.75)
    }
    // сколько осталось: 48 делений
    Repeater {
      model: 48
      Rectangle { required property int index; x: root.pal.snap(root.cross.u(18 + index * 8.03)); y: Math.round(root.cross.u(136)); width: root.pal.snap(root.cross.u(5.8)); height: Math.round(root.cross.u(6))
        color: !root.busy ? root.pal.line : index < Math.ceil(root.t.left / Math.max(1, root.t.total) * 48) ? root.pal.ink : root.pal.line }
    }
    Repeater {
      model: root.chips
      Rectangle {
        required property var modelData
        x: root.cross.u(modelData.x); y: root.cross.u(160); width: root.cross.u(modelData.w); height: root.cross.u(34)
        color: modelData.on ? root.pal.ink : "transparent"; border { width: modelData.on ? 0 : 1; color: root.pal.line }
        NdT { cross: root.cross; cx: parent.modelData.w / 2; cy: 17; size: 12.5; gap: 0.8; font.weight: Font.Medium; text: parent.modelData.t; color: parent.modelData.on ? root.pal.inv : root.pal.ink }
      }
    }
    NdT { cross: root.cross; px: 18; cy: 212; size: 11.5; color: root.pal.faint; w: 384; text: root.pal.tr("digits set minutes  ·  ↑↓ 1  ←→ 5  ·  Enter start  ·  R reset", "цифры — минуты  ·  ↑↓ 1  ←→ 5  ·  Enter — пуск  ·  R — сброс") }
  }
}
