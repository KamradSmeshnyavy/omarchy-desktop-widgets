import QtQuick

// «Дерево» Nodes: поле поиска, от него слева вниз ствол, на нём строки; выбранная — белая и выдвинута вправо.
// Общее для лаунчера (NdApps) и буфера обмена (NdClip). Поле поднимается от середины экрана, строки выезжают по одной
// слева, стоят — чуть покачиваются волной (ndBob). Размеры — пиксели видео, начало координат — угол поля.
// Строка: { id, title, sub, pic (адрес картинки), mark (знак в рамке, если картинки нет), chips: [{ id, text, act, x, w }] }.
Item {
  id: tree
  required property var cross
  required property bool live          // страница открыта
  property real boxW: 436
  property real from: 134              // середина первой строки
  property int icon: 28
  property int thumb: 28
  property real titleX: 57
  property string hint: ""
  property string tally: ""
  property string query: ""
  property var rows: []                // все строки
  property int sel: 0
  property int lead: 0
  property bool ready: true            // данные пришли: можно выпускать строки
  readonly property int most: 8
  readonly property real pitch: 66.3
  readonly property var pal: cross.pal
  readonly property var cur: rows[sel] || null
  function u(v) { return cross.u(v) }

  onRowsChanged: { sel = Math.max(0, Math.min(sel, rows.length - 1)); reveal() }
  onSelChanged: reveal()
  onQueryChanged: { sel = 0; lead = 0; caret.on = true; blink.restart() }
  function reveal() { lead = Math.max(0, Math.min(Math.max(0, rows.length - most), sel < lead ? sel : sel >= lead + most ? sel - most + 1 : lead)) }
  function step(d) { if (rows.length) sel = Math.max(0, Math.min(rows.length - 1, sel + d)) }
  function roll(d) { var n = Math.max(0, Math.min(Math.max(0, rows.length - most), lead + d)); if (n !== lead) { lead = n; sel = Math.max(n, Math.min(n + most - 1, sel)) } }
  function rowY(slot) { return from + pitch * slot }

  // ── появление ──
  // (не Behavior: его enabled и само значение меняются от одного live, и поле порой вставало на место без движения)
  property real rise: 0
  NumberAnimation { id: lift; target: tree; property: "rise"; from: 0; to: 1; duration: 160; easing.type: Easing.OutCubic }
  readonly property bool rising: lift.running
  function raise() { if (live) lift.restart(); else { lift.stop(); rise = 0; out = 0 } }
  property int out: 0                  // сколько строк уже выпущено
  onLiveChanged: raise()
  Component.onCompleted: raise()
  Timer { interval: tree.out === 0 ? 110 : 33; repeat: true; running: tree.live && tree.ready && tree.out < tree.most; onTriggered: tree.out++ }

  // ── покачивание: волна по строкам, полный ход за 5,2 с ──
  readonly property real bob: cross.setting("ndBob", 5)
  property real phase: 0
  Timer { interval: 33; repeat: true; running: tree.live && tree.bob > 0; onTriggered: tree.phase = (tree.phase + 0.0399) % 6.28318 }

  // правка строки поиска с клавиатуры; true — клавиша наша
  function type(e) {
    var ctrl = (e.modifiers & Qt.ControlModifier) !== 0
    if (e.key === Qt.Key_Backspace) { query = ctrl ? query.replace(/\S*\s*$/, "") : query.slice(0, -1); return true }
    if (ctrl && (e.key === Qt.Key_U || e.key === 0x413)) { query = ""; return true }
    if (ctrl && (e.key === Qt.Key_W || e.key === 0x426)) { query = query.replace(/\S*\s*$/, ""); return true }
    if (e.key === Qt.Key_Down || (ctrl && (e.key === Qt.Key_J || e.key === Qt.Key_N || e.key === 0x41e))) { cross.byKeys(); step(1); return true }
    if (e.key === Qt.Key_Up || (ctrl && (e.key === Qt.Key_K || e.key === 0x41b))) { cross.byKeys(); step(-1); return true }
    if (e.key === Qt.Key_PageDown) { cross.byKeys(); step(most); return true }
    if (e.key === Qt.Key_PageUp) { cross.byKeys(); step(-most); return true }
    if (e.key === Qt.Key_Home) { cross.byKeys(); step(-rows.length); return true }
    if (e.key === Qt.Key_End) { cross.byKeys(); step(rows.length); return true }
    if (!ctrl && !(e.modifiers & (Qt.AltModifier | Qt.MetaModifier)) && e.text.length === 1 && e.text >= " " && e.text !== "\x7f") { query += e.text; return true }
    return false
  }

  // ── места для рамки и мыши: act(i), координаты — от угла поля ──
  function cells(act, alt) {
    var out = []
    for (var s = 0; s < most && lead + s < rows.length; s++) (i => {
      var on = i === sel
      out.push({ id: "row:" + rows[i].id, x: on ? 19 : 0, y: rowY(i - lead) - 26, w: boxW, h: 52, pad: 4, slot: i - lead, hover: () => { tree.sel = i }, act: () => act(i), alt: alt ? () => alt(i) : null })
      if (on) (rows[i].chips || []).forEach(c => out.push({ id: "chip:" + c.id, x: c.x + 19, y: rowY(i - lead) - 26, w: c.w, h: 52, pad: 4, slot: i - lead, mouse: true, act: c.act }))
    })(lead + s)
    return out
  }
  function sway(slot) { return slot < 0 ? 0 : Math.sin(phase - slot * 0.78) * bob }
  readonly property string focusId: cur ? "row:" + cur.id : ""

  // ── поле ──
  readonly property color wire: pal.mix(pal.dim, pal.ink, 0.62)
  NdBox {
    pal: tree.pal
    y: tree.u(44) * (1 - tree.rise); width: tree.u(tree.boxW); height: tree.u(82)
    opacity: Math.min(1, tree.rise * 1.3)
    arm: tree.u(14); thick: 1; border.color: tree.pal.mix(tree.pal.box, tree.pal.ink, 0.55)
    NdT {
      id: ask
      cross: tree.cross; px: 24; cy: 41; size: 27; w: tree.boxW - 150; elide: Text.ElideLeft
      text: tree.query === "" ? tree.hint : tree.query; color: tree.query === "" ? tree.pal.faint : tree.pal.ink
      font.weight: Font.Light
    }
    Rectangle {
      id: caret
      property bool on: true
      x: Math.round(tree.query === "" ? tree.u(24) : ask.x + ask.width + tree.u(/\s$/.test(tree.query) ? 9 : 2)); y: tree.u(26); width: 2; height: tree.u(31)
      color: tree.pal.ink; opacity: on ? 1 : 0
      Timer { id: blink; interval: 530; repeat: true; running: tree.live; onTriggered: caret.on = !caret.on }
    }
    NdT { cross: tree.cross; edge: tree.boxW - 17; cy: tree.topTally; size: 12.5; text: tree.tally; color: tree.pal.sub }
  }
  property real topTally: 41

  // ── ствол: растёт за последней выехавшей строкой ──
  readonly property int shown: Math.min(out, rows.length - lead, most)
  Rectangle { x: tree.u(-24); y: tree.u(41) - 1; width: tree.u(24); height: 2; color: tree.wire; opacity: tree.rise }
  Rectangle {
    id: trunk
    x: tree.u(-24); y: tree.u(41) - 1; width: 2; color: tree.wire
    height: tree.shown > 0 ? Math.max(0, tree.u(tree.rowY(tree.shown - 1) - 41 + tree.sway(tree.shown - 1)) + 2) : 0
    Behavior on height { enabled: grow.running; NumberAnimation { duration: 90 } }
    Timer { id: grow; interval: 400 }
    Connections { target: tree; function onShownChanged() { grow.restart() } }
  }

  // ── строки: восемь мест; у места без строки прежнее содержимое гаснет и уезжает ──
  Repeater {
    model: tree.most
    Item {
      id: row
      required property int index
      readonly property var now: tree.live && index < tree.out ? tree.rows[tree.lead + index] || null : null
      property var was: null
      onNowChanged: if (now) was = now
      readonly property var d: now || was || ({})
      readonly property bool on: now !== null && tree.lead + index === tree.sel
      property real r: now ? 1 : 0
      Behavior on r { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
      property real pick: on ? 1 : 0
      Behavior on pick { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
      visible: r > 0.004 && was !== null
      opacity: r
      width: tree.u(tree.boxW); height: tree.u(52)
      transformOrigin: Item.Left; scale: 0.92 + 0.08 * r
      x: tree.u(19 * pick - 26 * (1 - r)); y: tree.u(tree.rowY(index) - 26 + tree.sway(index))
      Rectangle { x: -width; anchors.verticalCenter: parent.verticalCenter; width: tree.u(24 + 19 * row.pick); height: 2; color: tree.wire; opacity: row.r > 0.98 ? 1 : 0 }
      NdBox { anchors.fill: parent; pal: tree.pal; arm: tree.u(12); thick: 2 }
      Rectangle { anchors.fill: parent; color: tree.pal.ink; opacity: row.pick }

      // картинка, а без неё — знак в рамке
      Rectangle {
        id: slot
        readonly property bool empty: art.status !== Image.Ready
        readonly property real s: tree.u(tree.thumb)
        x: tree.u(tree.titleX - 15) - s; anchors.verticalCenter: parent.verticalCenter
        width: s; height: s; color: empty ? tree.pal.box : "transparent"
        border { width: empty || tree.thumb > 30 ? 1 : 0; color: tree.pal.faint }
        Image {
          id: art
          anchors { fill: parent; margins: tree.thumb > 30 ? 1 : 0 }
          source: row.d.pic || ""; asynchronous: true; mipmap: true
          fillMode: tree.thumb > 30 ? Image.PreserveAspectCrop : Image.PreserveAspectFit
          sourceSize: Qt.size(width * 2, tree.thumb > 30 ? 0 : height * 2)
        }
        Rectangle { visible: slot.empty && !row.d.mark; anchors.centerIn: parent; width: Math.round(tree.u(9)); height: width; color: tree.pal.ink }
        Text { visible: slot.empty && !!row.d.mark; anchors.centerIn: parent; text: row.d.mark || ""; color: tree.pal.ink; font { family: tree.pal.font; pixelSize: tree.cross.fs(13) } }
      }
      readonly property real room: tree.boxW - tree.titleX - 16 - (on ? tree.side : 0)
      NdT { cross: tree.cross; px: tree.titleX; cy: row.d.sub ? 18 : 26; size: 15.5; w: row.room; text: row.d.title || ""; font.weight: Font.Medium; color: row.pick > 0.5 ? tree.pal.inv : tree.pal.ink }
      NdT { cross: tree.cross; px: tree.titleX; cy: 36; size: 12; w: row.room; text: row.d.sub || ""; color: tree.pal.sub }
      Repeater {
        model: row.on ? row.d.chips || [] : []
        NdT { required property var modelData; cross: tree.cross; cx: modelData.x + modelData.w / 2; cy: 26; size: 11.5; gap: 0.6; text: modelData.text; color: tree.cross.focusId === "chip:" + modelData.id ? tree.pal.inv : tree.pal.sub }
      }
    }
  }
  property real side: 56               // место справа под знаки выбранной строки
}
