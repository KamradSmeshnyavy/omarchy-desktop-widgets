import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray

// Центр Nodes, вверх: что играет и трей. Меню значка открывается плашкой справа, к нему ведёт линия.
Item {
  id: root
  required property var cross
  readonly property var pal: cross.pal
  readonly property var player: cross.host.trackPlayer || null
  readonly property bool song: player !== null && String(player.trackTitle || "") !== ""
  readonly property var items: SystemTray.items.values
  readonly property string first: song || !items.length ? "music:player" : "music:tray0"

  // position у MPRIS сам не обновляется; секундомер — пока панель на экране
  property real at: 0
  function clockIn() { at = player ? Number(player.position) || 0 : 0 }
  Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: root.cross.open && root.player !== null; onTriggered: root.clockIn() }
  readonly property real len: player ? Number(player.length) || 0 : 0
  readonly property real part: len > 0 ? Math.max(0, Math.min(1, at / len)) : 0
  function mmss(s) { s = Math.max(0, Math.round(s)); return Math.floor(s / 60) + ":" + (s % 60 < 10 ? "0" : "") + s % 60 }
  function step(d) { if (!player) return; if (d > 0 && player.canGoNext) player.next(); else if (d < 0 && player.canGoPrevious) player.previous() }
  function seek(d) { if (player && player.canSeek && len > 0) { player.position = Math.max(0, Math.min(len - 1, at + d)); Qt.callLater(clockIn) } }
  function toggle() { if (player && player.canTogglePlaying) player.togglePlaying() }

  readonly property var cells: {
    var out = [{ id: "music:player", x: 4, y: 4, w: 414, h: 104, pad: 0, act: (px, py) => {
      // щелчок по полосе — перемотка, остальное — пауза
      if (py > 60 && py < 76 && px > 18 && root.len > 0 && root.player && root.player.canSeek) { root.player.position = root.len * Math.min(0.99, (px - 18) / 377); Qt.callLater(root.clockIn) }
      else root.toggle()
    }, side: d => root.seek(d * 5), wheel: d => root.step(-d) }]
    if (song) {
      out.push({ id: "music:prev", mouse: true, x: 136, y: 76, w: 44, h: 22, pad: 0, act: () => root.step(-1) })
      out.push({ id: "music:next", mouse: true, x: 242, y: 76, w: 44, h: 22, pad: 0, act: () => root.step(1) })
    }
    for (var i = 0; i < Math.min(8, items.length); i++) out.push(trayCell(i))
    return out
  }
  function trayCell(i) {
    return { id: "music:tray" + i, x: 18 + i * 38, y: 120, w: 32, h: 32, pad: 3, icon: i,
      act: () => { var it = root.items[i]; if (!it) return; if (it.onlyMenu || !it.activate) root.openMenu(i); else { it.activate(); root.cross.close() } },
      alt: () => root.openMenu(i), wheel: d => { var it = root.items[i]; if (it) it.scroll(d > 0 ? 120 : -120, false) } }
  }
  // стрелка вверх на значке — его меню
  function key(id, dir) {
    var c = cells.find(z => z.id === id)
    if (c && c.icon !== undefined && dir === "right" && c.icon === Math.min(8, items.length) - 1) { openMenu(c.icon); return true }
    return false
  }
  readonly property var hot: {
    var m = /^music:tray(\d+)$/.exec(cross.focusId)
    return m ? items[Number(m[1])] || null : menuOf
  }

  // ── меню значка ──
  property var menuOf: null
  property var stack: []
  property int from: 0
  property int lead: 0
  readonly property bool menuOpen: menuOf !== null
  QsMenuOpener { id: rootMenu; menu: root.menuOf ? root.menuOf.menu : null }
  Component { id: subMenu; QsMenuOpener {} }
  function openMenu(i) {
    var it = items[i]
    if (!it || !it.hasMenu) return
    drop(); from = i; menuOf = it; lead = 0
    pickFirst.restart()
  }
  // строки меню приходят от программы чуть позже
  Timer { id: pickFirst; interval: 30; property int n: 0; onTriggered: { var r = root.menuCells.find(z => !z.mouse); if (r) { n = 0; root.cross.focusId = r.id } else if (root.menuOpen && n++ < 20) restart() } }
  function drop() { var s = stack; stack = []; for (var i = s.length - 1; i >= 0; i--) s[i].opener.destroy() }
  function enter(e) { var o = subMenu.createObject(root, { menu: e }); if (o) { stack = stack.concat([{ opener: o, title: String(e.text || "") }]); lead = 0; pickFirst.restart() } }
  function closeMenu() { drop(); menuOf = null }
  function back() {
    if (!menuOpen) return false
    if (stack.length) { var s = stack.slice(), l = s.pop(); stack = s; l.opener.destroy(); lead = 0; pickFirst.restart() }
    else { closeMenu(); cross.focusId = "music:tray" + from }
    return true
  }
  Component.onDestruction: drop()
  readonly property var rows: {
    if (!menuOpen) return []
    var list = (stack.length ? stack[stack.length - 1].opener : rootMenu).children, all = list && list.values ? list.values : [], out = []
    all.forEach(e => { if (!e.isSeparator) out.push(e); else if (out.length && !out[out.length - 1].isSeparator) out.push(e) })
    if (out.length && out[out.length - 1].isSeparator) out.pop()
    return out
  }
  readonly property int fit: 13
  readonly property var shownRows: rows.slice(lead, lead + fit)
  function menuKey(id, dir) {
    if (dir === "left") { back(); return true }
    var i = Number(id.split(":")[2]), step = dir === "down" ? 1 : dir === "up" ? -1 : 0
    if (dir === "right") { var e = rows[i]; if (e && e.hasChildren) enter(e); return true }
    for (var j = i + step; j >= 0 && j < rows.length; j += step) if (!rows[j].isSeparator && rows[j].enabled) {
      if (j < lead) lead = j; else if (j >= lead + fit) lead = j - fit + 1
      cross.focusId = "menu:row:" + j
      break
    }
    return true
  }
  readonly property var menuCells: {
    var y = 40, out = []
    shownRows.forEach((e, n) => {
      if (e.isSeparator) { y += 9; return }
      if (e.enabled) out.push({ id: "menu:row:" + (lead + n), x: 8, y: y + 1, w: 283, h: 33, pad: 4, act: () => { if (e.hasChildren) root.enter(e); else { e.triggered(); root.cross.close() } }, alt: () => root.back(),
        wheel: d => root.lead = Math.max(0, Math.min(root.rows.length - root.fit, root.lead - d)) })
      y += 34
    })
    return out
  }
  readonly property real menuH: shownRows.reduce((s, e) => s + (e.isSeparator ? 9 : 34), 44)

  NdBox { anchors.fill: parent; pal: root.pal; arm: root.cross.u(17); thick: 2 }
  NdT { cross: root.cross; px: 18; cy: 27; size: 16; w: 384; text: root.song ? root.player.trackTitle : root.pal.tr("Nothing playing", "Ничего не играет"); color: root.song ? root.pal.ink : root.pal.sub; font.weight: Font.Medium }
  NdT { cross: root.cross; px: 18; cy: 46; size: 12.5; w: 384; text: root.song ? String(root.player.trackArtist || root.player.identity || "") : ""; color: root.pal.sub }
  Repeater {
    model: 38
    Rectangle {
      required property int index
      readonly property bool lit: root.song && index < Math.max(root.part > 0 ? 1 : 0, Math.round(root.part * 38))
      x: root.cross.u(18 + index * 10); y: root.cross.u(64); width: root.cross.u(7); height: width
      color: lit ? root.pal.ink : root.pal.line; opacity: lit ? 1 : 0.6
    }
  }
  NdT { visible: root.song; cross: root.cross; tech: true; px: 18; cy: 87; size: 12; text: root.mmss(root.at); color: root.pal.sub }
  NdT { visible: root.song && root.len > 0; cross: root.cross; tech: true; edge: 398; cy: 87; size: 12; text: root.mmss(root.len); color: root.pal.sub }
  component Word: NdT { property string cell: ""; visible: root.song; cross: root.cross; tech: true; cy: 87; size: 12; gap: 1.6; color: root.cross.focusId === cell ? root.pal.accent : root.pal.sub }
  Word { cx: 157; text: "PREV"; cell: "music:prev" }
  Word { cx: 211; text: root.player && root.player.isPlaying ? "PAUSE" : "PLAY"; cell: "music:player" }
  Word { cx: 264; text: "NEXT"; cell: "music:next" }
  Rectangle { x: 1; y: root.cross.u(111); width: parent.width - 2; height: 1; color: root.pal.line; opacity: 0.6 }
  Repeater {
    model: Math.min(8, root.items.length)
    Rectangle {
      id: slot
      required property int index
      readonly property var it: root.items[index] || null
      x: root.cross.u(18 + index * 38); y: root.cross.u(120); width: root.cross.u(32); height: width
      color: "transparent"
      border { width: 1; color: root.menuOpen && root.from === index ? root.pal.ink : root.pal.line }
      IconImage { anchors.centerIn: parent; implicitSize: Math.round(root.cross.u(20)); source: slot.it ? slot.it.icon : ""; asynchronous: true }
      Rectangle { visible: slot.it !== null && slot.it.status === Status.NeedsAttention; anchors { right: parent.right; top: parent.top } width: 5; height: 5; color: root.pal.accent }
    }
  }
  NdT {
    cross: root.cross; edge: 402; cy: 136; size: 12; w: 150; color: root.pal.sub
    text: root.hot ? String(root.hot.title || root.hot.tooltipTitle || root.hot.id || "") : root.items.length ? "" : root.pal.tr("Tray is empty", "Трей пуст")
  }

  // меню: низ — вровень с низом панели, как на видео; длинное уходит вниз
  readonly property real menuY: Math.max(-cross.roomTop(162), 162 - menuH)
  Item {
    visible: root.menuOpen
    x: root.cross.u(446); y: root.cross.u(root.menuY); width: root.cross.u(299); height: root.cross.u(root.menuH)
    Rectangle { x: -root.cross.u(26); y: root.cross.u(136 - root.menuY); width: root.cross.u(26); height: 2; color: root.pal.accent }
    NdBox { anchors.fill: parent; pal: root.pal; arm: root.cross.u(17); thick: 1 }
    NdT { cross: root.cross; px: 16; cy: 20; size: 12.5; w: 190; font.weight: Font.Medium; font.capitalization: Font.AllUppercase
      text: root.stack.length ? root.stack[root.stack.length - 1].title.replace(/_(?=\S)/, "") : root.menuOf ? String(root.menuOf.title || root.menuOf.id || "") : "" }
    NdT { cross: root.cross; edge: 283; cy: 20; size: 10; color: root.pal.sub; text: root.pal.tr("Esc back", "Esc назад") }
    Rectangle { x: 1; y: root.cross.u(37); width: parent.width - 2; height: 1; color: root.pal.line }
    Repeater {
      model: root.shownRows
      Item {
        id: row
        required property var modelData
        required property int index
        readonly property bool on: root.cross.focusId === "menu:row:" + (root.lead + index)
        readonly property var kind: modelData.buttonType
        readonly property bool ticked: modelData.checkState === Qt.Checked
        x: root.cross.u(8); width: root.cross.u(283); height: root.cross.u(modelData.isSeparator ? 9 : 34)
        y: root.cross.u(40 + root.shownRows.slice(0, index).reduce((s, e) => s + (e.isSeparator ? 9 : 34), 0))
        Rectangle { visible: row.on; anchors.fill: parent; anchors.topMargin: 1; color: root.pal.ink }
        Rectangle { visible: !row.on; x: root.cross.u(6); width: root.cross.u(271); height: 1; y: parent.height - 1; color: row.modelData.isSeparator ? root.pal.faint : root.pal.line; opacity: 0.8 }
        NdT { visible: !row.modelData.isSeparator; cross: root.cross; px: 12; cy: 17; size: 13.5; w: 225; text: String(row.modelData.text || "").replace(/_(?=\S)/, ""); color: row.on ? root.pal.inv : row.modelData.enabled ? root.pal.ink : root.pal.faint }
        NdT { visible: !row.modelData.isSeparator && row.modelData.hasChildren; cross: root.cross; edge: 271; cy: 17; size: 13; text: "›"; color: row.on ? root.pal.inv : root.pal.sub }
        Rectangle { visible: !row.modelData.isSeparator && !row.modelData.hasChildren && String(row.kind) !== "0" && row.ticked; x: root.cross.u(262); y: root.cross.u(13); width: root.cross.u(8); height: width; color: root.pal.accent }
      }
    }
  }
}
