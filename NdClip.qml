import QtQuick
import Quickshell
import Quickshell.Io

// Буфер обмена Nodes: «nd cross clip» (Super+Ctrl+V; у автора Super+V) или «;» в лаунчере. Слева дерево записей cliphist с
// фильтрами, справа — выбранная целиком. Enter — вставить, Shift+Enter — только скопировать, Alt+1…7 или Tab — фильтр,
// Ctrl+P — закрепить, Delete — удалить, Ctrl+Delete — очистить показанное (спросит ещё раз). Данные — nodes/clips.py.
Item {
  id: root
  required property var cross
  required property bool live
  readonly property var pal: cross.pal
  property alias query: tree.query
  readonly property real ox: -372
  readonly property real oy: -342
  readonly property string tool: String(Qt.resolvedUrl("nodes/clips.py")).replace("file://", "")

  property var all: []
  property var info: ({})              // id → { n, pic, full }: узнаём для видимых строк
  property bool loaded: false
  Process {
    id: read
    command: [root.tool, "list"]
    stdout: StdioCollector { onStreamFinished: { try { root.all = JSON.parse(text) } catch (e) { root.all = [] } root.loaded = true } }
  }
  function load() { read.running = false; read.running = true }
  onLiveChanged: if (live) load(); else { sure = false; info = ({}) }
  Component.onCompleted: if (live) load()

  // ── фильтры ──
  readonly property var tabs: [["all", "ALL", "ВСЕ"], ["text", "TEXT", "ТЕКСТ"], ["link", "LINKS", "ССЫЛКИ"], ["image", "IMAGES", "ФОТО"], ["code", "CODE", "КОД"], ["file", "FILES", "ФАЙЛЫ"], ["pin", "PINNED", "ЗАКРЕП"]]
  property int tab: 0
  function fits(c, t) { return t === "all" || (t === "pin" ? c.pin : c.kind === t) }
  readonly property var some: tabs.map(t => all.some(c => fits(c, t[0])))
  function pickTab(i) { if (i < 0 || i >= tabs.length || !some[i]) return; tab = i; tree.sel = 0; tree.lead = 0; sure = false }
  function turnTab(d) { for (var i = tab + d; i >= 0 && i < tabs.length; i += d) if (some[i]) { pickTab(i); return } }
  onSomeChanged: if (loaded && !some[tab]) tab = 0
  readonly property var found: {
    var words = tree.query.toLowerCase().split(/\s+/).filter(w => w !== "")
    return all.filter(c => fits(c, tabs[tab][0]) && words.every(w => c.text.toLowerCase().indexOf(w) !== -1))
  }
  readonly property var chip: [{ id: "pin", text: "PIN", x: tree.boxW - 76, w: 34, act: () => root.pin() }, { id: "del", text: "DEL", x: tree.boxW - 42, w: 34, act: () => root.drop() }]
  readonly property var chipOff: [{ id: "pin", text: "UNPIN", x: tree.boxW - 60, w: 50, act: () => root.pin() }]
  readonly property var marks: ({ text: "Aa", code: "{ }", link: "://", file: "/", image: "" })
  readonly property var rows: found.map(c => ({ id: c.id, title: c.kind === "image" ? pal.tr("Image", "Картинка") : c.text.trim().replace(/\s+/g, " "), sub: about(c), mark: marks[c.kind], pic: pic(c), chips: c.pin ? chipOff : chip }))
  readonly property var names: ({ text: pal.tr("TEXT", "ТЕКСТ"), image: pal.tr("IMAGE", "КАРТИНКА"), link: pal.tr("LINK", "ССЫЛКА"), code: pal.tr("CODE", "КОД"), file: pal.tr("FILE", "ФАЙЛ") })
  function pic(c) { var p = (info[c.id] || {}).pic || c.pic || ""; return p === "" ? "" : "file://" + p }
  function size(n) { return n < 1024 ? n + " B" : n < 1048576 ? (n / 1024).toFixed(1) + " KB" : (n / 1048576).toFixed(1) + " MB" }
  function when(t) {
    if (!t) return ""
    var d = new Date(t * 1000), now = new Date(), same = d.toDateString() === now.toDateString()
    return cross.two(same ? d.getHours() : d.getDate()) + (same ? ":" : ".") + cross.two(same ? d.getMinutes() : d.getMonth() + 1)
  }
  function about(c) {
    var n = (info[c.id] || {}).n || c.n
    return [c.kind === "text" ? "" : c.kind === "image" && pal.ru ? c.ext : names[c.kind], n ? size(n) : c.kind === "image" ? c.about : "", when(c.t), c.pin && tab !== 6 ? pal.tr("PINNED", "ЗАКРЕПЛЕНО") : ""].filter(s => s).join("  ·  ")
  }

  // ── подробности видимых строк: одним запросом, когда список остановился ──
  readonly property string need: live && loaded ? found.slice(tree.lead, tree.lead + tree.most).filter(c => !info[c.id]).map(c => c.id).join(" ") : ""
  onNeedChanged: if (need !== "") ask.restart()
  Timer { id: ask; interval: 40; onTriggered: if (root.need !== "" && !tell.running) { tell.command = [root.tool, "info"].concat(root.need.split(" ")); tell.running = true } }
  Process {
    id: tell
    stdout: StdioCollector { onStreamFinished: { try { root.info = Object.assign({}, root.info, JSON.parse(text)) } catch (e) {} } }
    onExited: code => { if (code === 0 && root.need !== "") ask.restart() }
  }

  // ── дела ──
  readonly property var cur: found[tree.sel] || null
  Process { id: work; onExited: root.load() }
  function act(args) { if (work.running) return; work.command = [tool].concat(args); work.running = true }
  function take(copyOnly) { if (!cur) return; var id = cur.id; cross.close(); Quickshell.execDetached([tool, copyOnly ? "copy" : "paste", id]) }
  function pin() { if (cur) act(["pin", cur.id]) }
  function drop() { if (cur && !cur.pin) act(["del", cur.id]) }
  property bool sure: false
  readonly property var burnable: found.filter(c => !c.pin)
  Timer { interval: 4000; running: root.sure; onTriggered: root.sure = false }
  onFoundChanged: sure = false
  function empty() { if (!burnable.length) return; if (!sure) { sure = true; return } sure = false; act(["del"].concat(burnable.map(c => c.id))) }

  function begin(text) { tree.query = text || ""; tree.sel = 0; tree.lead = 0; tab = 0; sure = false }
  function key(e) {
    var ctrl = (e.modifiers & Qt.ControlModifier) !== 0, shift = (e.modifiers & Qt.ShiftModifier) !== 0
    if ((e.modifiers & Qt.AltModifier) && e.key >= Qt.Key_1 && e.key <= Qt.Key_7) { pickTab(e.key - Qt.Key_1); return true }
    if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { take(shift); return true }
    if (e.key === Qt.Key_Tab || (e.key === Qt.Key_Right && !ctrl)) { turnTab(1); return true }
    if (e.key === Qt.Key_Backtab || (e.key === Qt.Key_Left && !ctrl)) { turnTab(-1); return true }
    if (ctrl && (e.key === Qt.Key_P || e.key === 0x417)) { pin(); return true }
    if (e.key === Qt.Key_Delete) { if (ctrl) empty(); else drop(); return true }
    return tree.type(e)
  }
  function wheel(d) { tree.roll(-d) }
  readonly property string focusId: tree.focusId
  readonly property var cells: tree.cells(i => { tree.sel = i; root.take(false) }, i => { tree.sel = i; root.take(true) })
    .concat(tabs.map((t, i) => ({ id: "tab:" + i, x: i * 66, y: 95, w: 66, h: 27, pad: 3, mouse: true, act: () => root.pickTab(i) })))
    .concat([{ id: "empty", x: 348, y: 44, w: 97, h: 26, pad: 4, mouse: true, act: () => root.empty() }])
    .map(c => Object.assign(c, { x: c.x + ox, y: c.y + oy }))
  function sway(slot) { return tree.sway(slot) }
  function over(p) { return p.x >= ox - 24 && p.x <= ox + 820 && p.y >= oy && p.y <= oy + 122 || p.x >= ox + 500 && p.x <= ox + 820 && p.y >= oy && p.y <= oy + 654 }

  NdTree {
    id: tree
    x: root.cross.u(root.ox); y: root.cross.u(root.oy)
    cross: root.cross; live: root.live; ready: root.loaded; rows: root.rows
    boxW: 462; from: 169; thumb: 42; titleX: 63; side: 84; topTally: 25
    hint: root.pal.tr("Search clipboard", "Найти в буфере")
    tally: root.pal.count(root.found.length, ["item", "items"], ["запись", "записи", "записей"])
  }
  Item {
    x: tree.x; y: tree.y; opacity: tree.rise
    // очистить
    Rectangle {
      x: root.cross.u(348); y: root.cross.u(44) + root.cross.u(44) * (1 - tree.rise); width: root.cross.u(97); height: root.cross.u(26)
      color: root.sure ? root.pal.ink : "transparent"; border { width: 1; color: root.pal.mix(root.pal.box, root.pal.ink, 0.45) }
      opacity: root.burnable.length ? 1 : 0.4
      NdT { cross: root.cross; cx: 48.5; cy: 13; size: 11.5; gap: 1; font.weight: Font.Medium; color: root.sure ? root.pal.inv : root.pal.ink
        text: root.sure ? root.pal.tr("SURE? ", "ТОЧНО? ") + root.burnable.length : root.pal.tr("EMPTY", "ОЧИСТИТЬ") }
    }
    // фильтры
    Repeater {
      model: root.tabs
      Rectangle {
        required property int index
        required property var modelData
        readonly property bool on: index === root.tab
        x: root.cross.u(index * 66); y: root.cross.u(95); width: root.cross.u(66) + 1; height: root.cross.u(27)
        color: root.pal.mix(root.pal.box, root.pal.ink, on ? 1 : 0); border { width: 1; color: root.pal.line }
        Behavior on color { ColorAnimation { duration: 110 } }
        NdT { cross: root.cross; cx: 33; cy: 13.5; size: 11; gap: root.pal.ru ? 0.2 : 1; text: root.pal.tr(parent.modelData[1], parent.modelData[2]); font.weight: Font.Medium
          color: parent.on ? root.pal.inv : root.some[parent.index] ? root.pal.ink : root.pal.faint }
      }
    }
  }

  // ── просмотр ──
  Item {
    x: root.cross.u(root.ox + 520); y: root.cross.u(root.oy - 2); width: root.cross.u(300); height: root.cross.u(654)
    opacity: root.live ? 1 : 0
    // связь с выбранной строкой
    Rectangle {
      readonly property int slot: tree.sel - tree.lead
      visible: root.cur !== null && tree.out > slot
      x: root.cross.u(-39); width: root.cross.u(39); height: 2; color: tree.wire
      y: root.cross.u(tree.rowY(slot) + 2 + tree.sway(slot)) - 1
    }
    NdBox { anchors.fill: parent; pal: root.pal; arm: root.cross.u(12); thick: 2 }
    readonly property var c: root.cur
    readonly property var i: c ? root.info[c.id] || ({}) : ({})
    id: pane
    NdT { cross: root.cross; px: 16; cy: 20; size: 11.5; gap: 2; color: root.pal.sub; text: pane.c ? root.names[pane.c.kind] : "—" }
    Rectangle { x: root.cross.u(15); y: root.cross.u(36); width: root.cross.u(270); height: 1; color: root.pal.line }
    Image {
      id: big
      visible: pane.c !== null && pane.c.kind === "image"
      x: root.cross.u(16); y: root.cross.u(48); width: root.cross.u(268); height: root.cross.u(548)
      source: visible ? root.pic(pane.c) : ""; asynchronous: true; mipmap: true
      sourceSize.width: width * 2
      fillMode: Image.PreserveAspectFit; verticalAlignment: Image.AlignTop
    }
    Text {
      visible: pane.c !== null && pane.c.kind !== "image"
      x: root.cross.u(16); y: root.cross.u(48); width: root.cross.u(268); height: root.cross.u(548); clip: true
      text: pane.c ? pane.i.full || pane.c.text : ""; textFormat: Text.PlainText; wrapMode: Text.WrapAnywhere; elide: Text.ElideRight
      color: root.pal.ink; lineHeight: 1.12
      font { family: root.pal.code; pixelSize: root.cross.fs(12.5) }
    }
    Rectangle { x: root.cross.u(15); y: root.cross.u(615); width: root.cross.u(270); height: 1; color: root.pal.line }
    NdT { cross: root.cross; px: 16; cy: 632; size: 11.5; gap: 0.4; w: 268; color: root.pal.sub
      text: !pane.c ? "" : pane.c.kind === "image" ? [root.about(pane.c), pane.c.w + "×" + pane.c.h].join("  ·  ") : root.about(pane.c) }
  }
}
