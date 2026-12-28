import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

// Обзор столов Nodes («nd cross over», overviewStyle: nodes). Карточки столов на линиях дерева, внизу — scratchpad;
// окна стоят, как на столе, с живым снимком и значком. Набор текста отбирает окна, Tab — следующее окно, стрелки — стол,
// Shift+стрелки — перенести окно, Enter — перейти, Delete — закрыть, мышью — щёлкнуть или перетащить.
// Живьём снимается только выбранное окно, остальные — раз в секунду. Размеры — пиксели видео от середины экрана.
Item {
  id: root
  required property var cross
  required property bool live
  readonly property var pal: cross.pal
  readonly property var screen: cross.screen
  // пять карточек в ряд шире нашего экрана: свой масштаб
  readonly property real k: screen ? Math.min(cross.k, screen.width / 1760, screen.height / (lower - upper + 80)) : 0.8
  readonly property real f: k / cross.k
  QtObject {
    id: own
    readonly property var pal: root.pal
    readonly property real k: root.k
    function u(v) { return v * k }
    function fs(v) { return Math.max(11, v * k) }
  }
  function u(v) { return v * k }

  // ── столы и окна ──
  function ipc(w) { return w.lastIpcObject || ({}) }
  function cls(w) { return String(ipc(w).class || (w.wayland ? w.wayland.appId : "") || "?") }
  function short(w) { return cls(w).split(".").pop().toLowerCase() }
  function keyOf(w) { return w.workspace ? String(w.workspace.name) : "" }
  readonly property var wins: Hyprland.toplevels.values.filter(w => keyOf(w) !== "" && ipc(w).size && ipc(w).mapped !== false)
  readonly property int most: Hyprland.workspaces.values.reduce((n, w) => Math.max(n, Math.min(20, w.id)), 10)
  readonly property string here: { var m = Hyprland.monitorFor(screen); return m && m.activeWorkspace ? String(m.activeWorkspace.name) : "1" }
  readonly property real ratio: screen ? screen.height / screen.width : 0.5625
  // столов в ряду и ширина карточки: ряд всегда во всю ширину (с видео — пять по 310)
  readonly property int per: Math.max(4, Math.min(8, Math.round(Number(cross.host.value("ndOverRow")) || 5)))
  readonly property real cw: (1650 - 25 * (per - 1)) / per
  readonly property real ch: Math.round(cw * ratio)
  readonly property real sh: Math.round(193 * ratio)
  readonly property int lines: Math.ceil(most / per)
  readonly property real tall: 144 + lines * (ch + 46) + 8 + sh + 34      // от верха шапки до подсказок
  readonly property real upper: -Math.round(tall / 2) - 8
  readonly property real lower: upper + tall
  function rowTop(i) { return upper + 144 + i * (ch + 46) }
  readonly property real padTop: rowTop(lines) + 8
  // карточка: { key, name, label, x, y, w, h }
  readonly property var cards: {
    var out = []
    for (var i = 0; i < most; i++) out.push({ key: String(i + 1), label: cross.two(i + 1), x: -824 + (cw + 25) * (i % per), y: rowTop(Math.floor(i / per)), w: cw, h: ch, row: Math.floor(i / per) })
    pal.tickPads([]).forEach((p, j) => out.push({ key: "special:" + p.slice(1), label: ["A", "S", "D"][j] || p.slice(1, 3).toUpperCase(), x: -824 + 218 * j, y: padTop, w: 193, h: sh, row: lines, pad: true }))
    return out
  }
  function cardOf(key) { return cards.find(c => c.key === key) || null }
  // окна по карточкам: сначала плавающие ниже, чтобы щелчок доставался верхнему
  readonly property var tiles: {
    var out = []
    cards.forEach(c => {
      var list = wins.filter(w => keyOf(w) === c.key).sort((a, b) => (ipc(a).floating ? 1 : 0) - (ipc(b).floating ? 1 : 0) || ipc(a).at[0] - ipc(b).at[0] || ipc(a).at[1] - ipc(b).at[1])
      list.forEach(w => {
        var o = ipc(w), m = w.monitor || (w.workspace ? w.workspace.monitor : null), mw = m ? m.width / m.scale : 1440, mh = m ? m.height / m.scale : 900
        var kx = (c.w - 4) / mw, ky = (c.h - 4) / mh, x = (o.at[0] - (m ? m.x : 0)) * kx, y = (o.at[1] - (m ? m.y : 0)) * ky
        var x1 = Math.max(0, x), y1 = Math.max(0, y), x2 = Math.min(c.w - 4, x + o.size[0] * kx), y2 = Math.min(c.h - 4, y + o.size[1] * ky)
        // в прокрутке часть окон стоит за краем экрана: полоска у этого края
        if (x2 - x1 < 12) { x1 = x < 0 ? 0 : c.w - 16; x2 = x1 + 12 }
        if (y2 - y1 < 12) { y1 = y < 0 ? 0 : c.h - 16; y2 = y1 + 12 }
        out.push({ id: "win:" + w.address, w: w, card: c.key, x: c.x + 2 + x1, y: c.y + 2 + y1, width: x2 - x1, height: y2 - y1 })
      })
    })
    return out
  }
  // ── отбор и выбор ──
  property string query: ""
  property bool fresh: true      // ещё ничего не выбирали: окна могли прийти позже, чем открылся обзор
  function fits(w) { var s = (cls(w) + " " + w.title).toLowerCase(); return query.toLowerCase().split(/\s+/).every(q => s.indexOf(q) !== -1) }
  readonly property var hits: query.trim() === "" ? tiles : tiles.filter(t => fits(t.w))
  property string card: ""       // выбранный стол
  property string win: ""        // выбранное окно (win:адрес) или пусто
  readonly property var tile: tiles.find(t => t.id === win) || null
  readonly property var slot: cardOf(card)
  function pickCard(key) { card = key; var l = hits.filter(t => t.card === key); var a = l.find(t => t.w.activated) || l.slice().sort((p, q) => (ipc(p.w).focusHistoryID ?? 99) - (ipc(q.w).focusHistoryID ?? 99))[0]; win = a ? a.id : "" }
  function pickWin(id) { var t = tiles.find(z => z.id === id); if (t) { card = t.card; win = id } }
  onQueryChanged: if (query.trim() !== "") { if (hits.length && !hits.some(t => t.id === win)) pickWin(hits[0].id) } else if (card !== "" && win === "") pickCard(card)
  onTilesChanged: if (live && (win !== "" ? !tile : fresh)) Qt.callLater(settle)
  function settle() { if (live && (win !== "" ? !tile : fresh)) pickCard(card !== "" ? card : here) }

  function begin(text) { Hyprland.refreshToplevels(); Hyprland.refreshWorkspaces(); query = text || ""; fresh = true; if (query === "") pickCard(here) }
  Component.onCompleted: if (live) begin("")

  // ── дела ──
  function addr(w) { return "window = 'address:0x" + String(w.address).replace(/^0x/, "") + "'" }
  function hl(code) { Quickshell.execDetached(["hyprctl", "eval", "hl.dispatch(" + code + ")"]); later.restart() }
  Timer { id: later; interval: 160; onTriggered: Hyprland.refreshToplevels() }
  // фокус — когда слой с клавиатурой уже закрылся, иначе Hyprland вернёт его прежнему окну
  function leave(code) { Quickshell.execDetached(["sh", "-c", "sleep 0.09; exec hyprctl eval \"$1\"", "sh", "hl.dispatch(" + code + ")"]); cross.close() }
  function go() {
    if (tile) leave("hl.dsp.focus({ " + addr(tile.w) + " })")
    else if (card.indexOf("special:") === 0) leave("hl.dsp.workspace.toggle_special('" + card.slice(8) + "')")
    else if (card !== "") leave("hl.dsp.focus({ workspace = '" + card + "' })")
  }
  function carry(t, key) { if (!t || t.card === key) return; hl("hl.dsp.window.move({ workspace = '" + key + "', follow = false, " + addr(t.w) + " })"); card = key; win = t.id }
  function shut(t) { if (t) hl("hl.dsp.window.close({ " + addr(t.w) + " })") }
  function beside(dir) {
    var a = slot; if (!a) return null
    var ax = a.x + a.w / 2, best = null, cost = 1e9
    cards.forEach(c => {
      var cx = c.x + c.w / 2
      if (dir === "left" || dir === "right") { if (c.row !== a.row || (dir === "left" ? cx >= ax : cx <= ax)) return; if (Math.abs(cx - ax) < cost) { cost = Math.abs(cx - ax); best = c } }
      else if (c.row === a.row + (dir === "up" ? -1 : 1) && Math.abs(cx - ax) < cost) { cost = Math.abs(cx - ax); best = c }
    })
    return best
  }
  readonly property var arrows: { var o = {}; o[Qt.Key_Left] = "left"; o[Qt.Key_Right] = "right"; o[Qt.Key_Up] = "up"; o[Qt.Key_Down] = "down"; return o }
  function key(e) {
    fresh = false
    var ctrl = (e.modifiers & Qt.ControlModifier) !== 0, dir = arrows[e.key] || (ctrl ? cross.letters[e.key] : undefined)
    if (dir) { cross.byKeys(); var c = beside(dir); if (c) { if (e.modifiers & Qt.ShiftModifier) carry(tile, c.key); else pickCard(c.key) } return true }
    if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) { cross.byKeys(); var l = hits, i = l.findIndex(t => t.id === win); if (l.length) pickWin(l[(i + (e.key === Qt.Key_Tab ? 1 : l.length - 1) + l.length) % l.length].id); return true }
    if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { go(); return true }
    if (e.key === Qt.Key_Delete) { shut(tile); return true }
    if (e.key === Qt.Key_Escape && query !== "") { query = ""; return true }
    if (e.key === Qt.Key_Backspace) { query = ctrl ? "" : query.slice(0, -1); return true }
    if (!ctrl && !(e.modifiers & (Qt.AltModifier | Qt.MetaModifier)) && e.text.length === 1 && e.text >= " " && e.text !== "\x7f") {
      // цифра без набранного текста — на стол с этим номером
      if (query === "" && e.text >= "0" && e.text <= "9") { pickCard(e.text === "0" ? "10" : e.text); go(); return true }
      if (query !== "" || e.text !== " ") query += e.text
      return true
    }
    return false
  }
  function wheel(d) {}
  function sway(slot) { return 0 }
  function over(p) { return false }

  // ── места (координаты центра — в его масштабе) ──
  function cell(o) { return Object.assign(o, { x: o.x * f, y: o.y * f, w: o.w * f, h: o.h * f }) }
  readonly property string focusId: win !== "" ? win : "card:" + card
  readonly property var cells: cards.map(c => cell({ id: "card:" + c.key, x: c.x, y: c.y, w: c.w, h: c.h, pad: 2, hover: () => { root.fresh = false; root.pickCard(c.key); root.win = "" }, act: () => { root.pickCard(c.key); root.win = ""; root.go() } }))
    .concat(tiles.map(t => cell({ id: t.id, x: t.x, y: t.y, w: t.width, h: t.height, pad: 2, hover: () => root.pickWin(t.id), act: () => { root.pickWin(t.id); root.go() }, alt: () => root.shut(t), drag: t })))

  // ── перетаскивание ──
  property var held: null
  property real hx: 0
  property real hy: 0
  readonly property var target: held ? cards.find(c => hx >= c.x && hx <= c.x + c.w && hy >= c.y && hy <= c.y + c.h) || null : null
  function dragTo(t, x, y) { held = t; hx = x / f; hy = y / f }
  function drop() { var t = held, c = target; held = null; if (t && c) carry(t, c.key) }

  // линии по краям выбранной карточки — их рисует центр во весь экран
  readonly property var edges: { var c = target || slot; return c ? { x1: c.x * k, x2: (c.x + c.w) * k, y1: c.y * k, y2: (c.y + c.h) * k, mid: (upper + 32) * k } : null }
  readonly property color wire: pal.mix(pal.dim, pal.ink, 0.62)
  readonly property int count: tiles.length
  readonly property color note: pal.mix(pal.dim, pal.ink, pal.light ? 0.85 : 0.6)     // подписи прямо на притемнённом столе

  // ── шапка ──
  NdBox {
    pal: root.pal; arm: root.u(12); thick: 2
    x: root.u(-260); y: root.u(root.upper); width: root.u(520); height: root.u(64)
    NdT { cross: own; px: 18; cy: 20; size: 11.5; gap: 1.6; color: root.pal.sub; text: root.query === "" ? root.pal.tr("OVERVIEW", "ОБЗОР") : root.pal.tr("FILTER", "ПОИСК") }
    NdT { id: head; cross: own; px: 18; cy: 40; size: 14.5; w: 360; font.weight: Font.Medium
      text: root.query !== "" ? root.query : root.tile ? root.short(root.tile.w) + "  ·  " + root.tile.w.title : root.pal.tr("Empty", "Пусто") }
    Rectangle { visible: root.query !== ""; x: head.x + head.width + root.u(3); y: root.u(30); width: 2; height: root.u(20); color: root.pal.ink }
    NdT { cross: own; edge: 502; cy: 20; size: 11.5; gap: root.pal.ru ? 0.6 : 1.4; color: root.pal.sub
      text: (root.query === "" ? "" : root.hits.length + " / ") + root.pal.count(root.count, ["WINDOW", "WINDOWS"], ["ОКНО", "ОКНА", "ОКОН"]) }
    NdT { cross: own; edge: 502; cy: 40; size: 12.5; gap: 1; color: root.pal.sub; font.weight: Font.Medium; text: root.slot ? (root.slot.pad ? "" : root.pal.tr("WS ", "СТОЛ ")) + root.slot.label : "" }
  }

  // ── линии дерева ──
  component Wire: Rectangle { color: root.wire }
  Wire { x: root.u(-851); y: root.u(root.upper + 32) - 1; width: root.u(591); height: 2 }
  Wire { x: root.u(-851); y: root.u(root.upper + 32) - 1; width: 2; height: root.u(root.padTop - 18 - root.upper - 32) }
  Repeater {
    model: root.lines + 1
    Item {
      id: bus
      required property int index
      readonly property var list: root.cards.filter(c => c.row === index)
      readonly property real lead: (index < root.lines ? root.rowTop(index) : root.padTop) - 18
      Wire { x: root.u(-851); y: root.u(bus.lead) - 1; height: 2; width: bus.list.length ? root.u(bus.list[bus.list.length - 1].x + bus.list[0].w / 2 + 851) : 0 }
      Repeater { model: bus.list; Wire { required property var modelData; x: root.u(modelData.x + modelData.w / 2) - 1; y: root.u(bus.lead); width: 2; height: root.u(18) } }
    }
  }
  NdT { cross: own; px: -840; cy: root.rowTop(0) - 30; size: 10.5; gap: 1.6; color: root.note; text: root.pal.tr("WORKSPACES", "СТОЛЫ") }
  NdT { cross: own; px: -840; cy: root.padTop - 30; size: 10.5; gap: 1.6; color: root.note; text: root.pal.tr("SPECIAL", "SCRATCHPAD") }

  // ── карточки ──
  Repeater {
    model: root.cards
    Item {
      id: ws
      required property var modelData
      readonly property var c: modelData
      readonly property int n: root.tiles.reduce((s, t) => s + (t.card === c.key ? 1 : 0), 0)
      readonly property bool lit: root.held ? root.target === c : root.card === c.key
      x: root.u(c.x); y: root.u(c.y); width: root.u(c.w); height: root.u(c.h)
      Rectangle { visible: ws.c.key === root.here; x: 0; y: root.u(-9) - height / 2; width: Math.round(root.u(8)); height: width; color: root.pal.ink }
      NdT { cross: own; px: ws.c.key === root.here ? 14 : 0; cy: -9; size: 11; gap: 1.2; color: ws.lit ? root.pal.ink : root.note; text: ws.c.label + (ws.n ? "  ·  " + ws.n : "") }
      NdBox { anchors.fill: parent; pal: root.pal; arm: root.u(12); thick: 2; color: ws.lit && root.held ? root.pal.mix(root.pal.box, root.pal.ink, 0.12) : root.pal.box }
      NdT { visible: ws.n === 0; cross: own; cx: ws.c.w / 2; cy: ws.c.h / 2; size: ws.c.pad ? 28 : 44; font.weight: Font.Light; color: root.pal.mix(root.pal.box, root.pal.ink, 0.22); text: ws.c.label }
    }
  }

  // ── окна ──
  readonly property bool moving: cross.host.value("ndOverLive") !== false     // выключено — один снимок на окно
  Timer { id: pulse; interval: 1000; repeat: true; running: root.live && root.moving && !root.held }
  Repeater {
    // ключ — само окно: при перестановке снимок не начинается заново
    model: ScriptModel { values: root.wins }
    Item {
      id: pv
      required property var modelData
      readonly property var t: root.tiles.find(z => z.w === modelData) || null
      readonly property bool on: t !== null && t.id === root.win
      readonly property bool dragged: root.held !== null && t !== null && root.held.id === t.id
      visible: t !== null
      z: dragged ? 3 : on ? 2 : 1
      opacity: dragged ? 0.8 : root.query === "" || (t && root.hits.indexOf(t) !== -1) ? 1 : 0.22
      Behavior on opacity { NumberAnimation { duration: 120 } }
      width: t ? root.u(t.width) : 0; height: t ? root.u(t.height) : 0
      x: t ? dragged ? root.u(root.hx) - width / 2 : root.u(t.x) : 0; y: t ? dragged ? root.u(root.hy) - height / 2 : root.u(t.y) : 0
      Rectangle { anchors.fill: parent; color: root.pal.win; border { width: 1; color: root.pal.line } }
      ScreencopyView {
        id: snap
        anchors { fill: parent; margins: 1 }
        captureSource: root.live ? pv.modelData.wayland : null
        live: pv.on && root.moving
        constraintSize: Qt.size(width, height)
        opacity: hasContent ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 140 } }
        Connections { target: pulse; function onTriggered() { if (!snap.live && snap.hasContent) snap.captureFrame() } }
      }
      Rectangle { anchors.fill: parent; color: "transparent"; border { width: pv.on ? 2 : 1; color: pv.on ? root.pal.ink : root.pal.faint } }
      // значок: пока снимка нет и у маленьких окон — в середине, иначе в углу
      Rectangle {
        readonly property bool mid: !snap.hasContent || pv.width < root.u(50) || pv.height < root.u(50)
        readonly property real s: Math.min(root.u(29), pv.width - 2, pv.height - 2)
        visible: s > 8
        width: s; height: s; color: root.pal.box; border { width: 1; color: root.pal.faint }
        x: mid ? (pv.width - s) / 2 : root.u(4); y: mid ? (pv.height - s) / 2 : pv.height - s - root.u(4)
        Image {
          id: ic
          anchors { fill: parent; margins: Math.round(parent.s * 0.14) }
          readonly property var e: DesktopEntries.heuristicLookup(root.cls(pv.modelData))
          source: e && e.icon ? (String(e.icon)[0] === "/" ? "file://" + e.icon : Quickshell.iconPath(e.icon, true)) : Quickshell.iconPath(root.short(pv.modelData), true)
          sourceSize: Qt.size(64, 64); asynchronous: true; mipmap: true
        }
        Rectangle { visible: ic.status !== Image.Ready; anchors.centerIn: parent; width: Math.round(parent.s * 0.3); height: width; color: root.pal.ink }
      }
    }
  }

  NdT {
    cross: own; cx: 0; cy: root.lower - 6; size: 11.5; gap: 0.5; color: root.note
    text: (root.pal.ru ? ["Текст — отбор", "Tab — окно", "Стрелки — стол", "Shift+стрелки — перенести", "Enter — перейти", "Del — закрыть", "Мышь — тащить", "Esc — назад"]
      : ["Type filter", "Tab window", "Arrows workspace", "Shift+Arrows move window", "Enter go", "Del close", "Drag move", "Esc back"]).join("     ")
  }
}
