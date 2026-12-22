import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

// Обзор столов HEX — «choose-tree» из tmux (overviewStyle: tree). Сверху дерево: столы → окна → окна tmux внутри
// терминалов, внизу сеансы tmux, к которым никто не подключён. Снизу живое превью выбранного: стол целиком, одно окно
// или текст окна tmux (capture-pane). Клавиши — как у choose-tree:
//   Enter — перейти, 1…9 — на стол, ←→ — свернуть / раскрыть, / — поиск, t — пометить, m и цифра — перенести помеченные
//   (или выбранное) на стол, x — закрыть (спросит y/n), v — превью: половина / крупно / нет, Esc — закрыть.
// Мышью: щелчок — выбрать, двойной — перейти, средняя кнопка — закрыть окно, тащить окно на другой стол.
PanelWindow {
  id: ov
  required property var host
  HxPal { id: pal }
  readonly property var look: pal
  TextMetrics { id: ch; font.family: pal.font; font.pixelSize: pal.size; text: "0" }
  readonly property real cw: ch.advanceWidth
  readonly property int rh: pal.size + 5
  component T: Text {
    color: pal.fg
    font.family: pal.font; font.pixelSize: pal.size
    textFormat: Text.PlainText; elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
    height: ov.rh
  }

  screen: host.focusedScreen
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Normal
  exclusiveZone: 0
  color: "transparent"
  WlrLayershell.namespace: "omarchy-overview"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

  readonly property var monitor: Hyprland.monitorFor(screen)
  readonly property int here: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : 1
  readonly property string tool: Quickshell.env("HOME") + "/.local/bin/omarchy-hex-recon"
  Component.onCompleted: { Hyprland.refreshToplevels(); sel = "w" + here; shown = true; keysItem.forceActiveFocus() }
  property bool shown: false
  function close() { host.overviewOpen = false }
  function run(a) { Quickshell.execDetached(a) }
  function hl(code) { run(["hyprctl", "eval", "hl.dispatch(" + code + ")"]); later.restart() }
  // фокус — после того как слой с клавиатурой закрылся, иначе Hyprland вернёт его прежнему окну
  function leave(code) { run(["sh", "-c", "sleep 0.09; exec hyprctl eval \"$1\"", "sh", "hl.dispatch(" + code + ")"]); close() }
  // после переноса съёмка окна замирает — запустить её заново
  property bool moved: false
  Timer { id: recast; interval: 450; onTriggered: ov.moved = false }
  function carry(w, ws) { hl("hl.dsp.window.move({ workspace = '" + ws + "', follow = false, " + addr(w) + " })"); moved = true; recast.restart() }
  Timer { id: later; interval: 160; onTriggered: Hyprland.refreshToplevels() }

  // ── tmux ──
  property var mux: []
  Process {
    id: probe
    command: [ov.tool, "tree"]; running: true
    stdout: StdioCollector { onStreamFinished: { try { var o = JSON.parse(text); if (JSON.stringify(o) !== JSON.stringify(ov.mux)) ov.mux = o } catch (e) {} } }
  }
  Timer { interval: 2000; repeat: true; running: true; onTriggered: if (!probe.running) probe.running = true }

  // ── дерево: { key, kind: ws | win | mux | off, depth, text, note, mark, … } ──
  property var folded: ({})
  property var tagged: ({})
  property string find: ""
  property bool typing: false
  function ipc(w) { return w.lastIpcObject || ({}) }
  function cls(w) { return String(ipc(w).class || (w.wayland ? w.wayland.appId : "") || "?").split(".").pop().toLowerCase() }
  function num(n, w) { return n + " " + w + (n === 1 ? "" : "s") }
  readonly property var all: {
    var out = [], wins = Hyprland.toplevels.values, ids = {}, used = {}
    for (var i = 1; i <= 5; i++) ids[i] = true
    if (here > 0) ids[here] = true
    Hyprland.workspaces.values.forEach(w => { if (w.id > 0) ids[w.id] = true })
    var add = (id, name, focusName, list) => {
      list.sort((a, b) => { var p = ipc(a).at || [0, 0], q = ipc(b).at || [0, 0]; return p[0] - q[0] || p[1] - q[1] })
      out.push({ key: "w" + id, kind: "ws", depth: 0, ws: id, go: focusName, wins: list, kids: list.length, text: name, last: true,
        note: list.length ? num(list.length, "window") : "empty", mark: id === here ? "(attached)" : "" })
      list.forEach((w, n) => {
        var o = ipc(w), pid = Number(o.pid || 0), tm = pid ? mux.find(m => m.up.indexOf(pid) !== -1 && !used[m.session + pid]) : null
        if (tm) used[tm.session + pid] = true
        out.push({ key: "a" + w.address, kind: "win", up: "w" + id, depth: 1, ws: id, win: w, wins: [w], kids: tm ? tm.windows.length : 0, last: n === list.length - 1,
          text: cls(w), title: String(w.title || ""), note: tm ? "tmux " + tm.name + ", " + num(tm.windows.length, "window") : "",
          mark: (o.floating ? "float " : "") + (o.fullscreen ? "Z " : "") + (w.activated ? "*" : "") })
        if (tm) tm.windows.forEach((t, k) => out.push({ key: "t" + tm.session + t.id, kind: "mux", up: "a" + w.address, depth: 2, ws: id, win: w, tm: t, session: tm.session, kids: 0,
          last: k === tm.windows.length - 1, line: n < list.length - 1, text: t.index + ":" + t.name, title: t.path, note: t.cmd + (t.panes > 1 ? ", " + t.panes + " panes" : ""), mark: t.active ? "*" : "" }))
      })
    }
    Object.keys(ids).map(Number).sort((a, b) => a - b).forEach(id => add(id, String(id), String(id), wins.filter(w => w.workspace && w.workspace.id === id)))
    var special = {}
    wins.forEach(w => { var s = w.workspace ? String(w.workspace.name || "") : ""; if (s.indexOf("special:") === 0) (special[s] = special[s] || []).push(w) })
    Object.keys(special).sort().forEach(s => add(s, s.slice(8), s, special[s]))
    mux.filter(m => !m.up.length).forEach(m => {
      out.push({ key: "o" + m.session, kind: "off", depth: 0, session: m.session, name: m.name, kids: m.windows.length, last: true, text: "tmux " + m.name, note: num(m.windows.length, "window"), mark: "(detached)", tm: m.windows.find(t => t.active) || m.windows[0] })
      m.windows.forEach((t, k) => out.push({ key: "t" + m.session + t.id, kind: "mux", up: "o" + m.session, depth: 1, tm: t, session: m.session, name: m.name, kids: 0, last: k === m.windows.length - 1,
        text: t.index + ":" + t.name, title: t.path, note: t.cmd + (t.panes > 1 ? ", " + t.panes + " panes" : ""), mark: t.active ? "*" : "" }))
    })
    return out
  }
  readonly property var rows: {
    var by = {}, q = find.toLowerCase()
    all.forEach(r => by[r.key] = r)
    if (q !== "") {
      var keep = {}
      all.forEach(r => { if ((r.text + " " + (r.title || "") + " " + r.note).toLowerCase().indexOf(q) !== -1) for (var x = r; x; x = by[x.up]) keep[x.key] = true })
      return all.filter(r => keep[r.key])
    }
    return all.filter(r => { for (var x = by[r.up]; x; x = by[x.up]) if (folded[x.key]) return false; return true })
  }
  property string sel: ""
  readonly property var was: ({ at: 0 })    // место строки: пропала выбранная — остаться рядом
  readonly property int at: { var i = rows.findIndex(r => r.key === sel); return i >= 0 ? i : Math.min(was.at, rows.length - 1) }
  readonly property var cur: rows[at] || null
  onAtChanged: was.at = Math.max(0, at)
  function pick(i) { if (rows.length) sel = rows[Math.max(0, Math.min(rows.length - 1, i))].key }
  onFindChanged: if (find !== "") { var q = find.toLowerCase(), r = rows.find(x => (x.text + " " + (x.title || "") + " " + x.note).toLowerCase().indexOf(q) !== -1); if (r) sel = r.key }

  // ── действия ──
  property var ask: null                    // { text, go } — вопрос y/n
  property bool moving: false               // после m ждём цифру стола
  property string note: ""
  Timer { id: noteGone; interval: 2500; onTriggered: ov.note = "" }
  function say(s) { note = s; noteGone.restart() }
  function addr(w) { return "window = 'address:0x" + String(w.address).replace(/^0x/, "") + "'" }
  function go(r) {
    if (!r) return
    if (r.kind === "ws") leave(String(r.go).indexOf("special:") === 0 ? "hl.dsp.focus({ " + addr(r.wins[0]) + " })" : "hl.dsp.focus({ workspace = '" + r.go + "' })")
    else if (r.kind === "off" || !r.win) {
      if (r.kind === "mux") run(["tmux", "select-window", "-t", r.session + ":" + r.tm.id])
      run(["uwsm-app", "--", "xdg-terminal-exec", "-e", "tmux", "attach", "-t", r.session]); close()
    } else {
      if (r.kind === "mux") run(["tmux", "select-window", "-t", r.session + ":" + r.tm.id])
      leave("hl.dsp.focus({ " + addr(r.win) + " })")
    }
  }
  readonly property var targets: { var t = all.filter(r => tagged[r.key]); return t.length ? t : cur ? [cur] : [] }
  function end() {
    var t = targets.filter(r => r.kind !== "ws")
    if (!t.length) { say(cur && cur.kind === "ws" && cur.kids ? "choose a window, not a workspace" : "nothing to close"); return }
    var what = t.length > 1 ? num(t.length, "item") : t[0].kind === "off" ? "tmux session " + t[0].name : (t[0].kind === "mux" ? "tmux window " : "") + t[0].text
    ask = { text: "close " + what + "? (y/n)", go: () => {
      t.forEach(r => {
        if (r.kind === "win") hl("hl.dsp.window.close({ " + addr(r.win) + " })")
        else run(r.kind === "off" ? ["tmux", "kill-session", "-t", r.session] : ["tmux", "kill-window", "-t", r.session + ":" + r.tm.id])
      })
      tagged = ({}); again.restart()
    } }
  }
  Timer { id: again; interval: 300; onTriggered: { probe.running = true; Hyprland.refreshToplevels() } }
  function moveTo(ws) {
    var t = targets.reduce((a, r) => a.concat(r.kind === "ws" ? r.wins : r.kind === "win" ? [r.win] : []), [])
    if (!t.length) { say("only windows can be moved"); return }
    t.forEach(w => carry(w, ws))
    tagged = ({}); say(num(t.length, "window") + " moved to " + ws)
  }
  function fold(shut) {
    if (!cur) return
    if (shut && (!cur.kids || folded[cur.key]) && cur.up) { sel = cur.up; return }
    if (!cur.kids) return
    var f = Object.assign({}, folded); if (shut) f[cur.key] = true; else delete f[cur.key]; folded = f
  }
  function tag(r) { if (!r) return; var t = Object.assign({}, tagged); if (t[r.key]) delete t[r.key]; else t[r.key] = true; tagged = t }

  property int view: 0                      // превью: 0 — половина, 1 — крупно, 2 — нет
  function keys(e) {
    var k = e.key, raw = String(e.text), s = raw.toLowerCase(), i = s === "" ? -1 : "йролдяеьчмн.".indexOf(s), enter = k === Qt.Key_Return || k === Qt.Key_Enter
    if (ask) { var a = ask; ask = null; if (s === "y" || s === "н") a.go(); else say("cancelled"); return }
    if (moving) { moving = false; if (/^[1-9]$/.test(s)) moveTo(s); else say("cancelled"); return }
    if (typing) {
      if (enter) typing = false
      else if (k === Qt.Key_Escape) { typing = false; find = "" }
      else if (k === Qt.Key_Backspace) { if (find === "") typing = false; else find = find.slice(0, -1) }
      else if (k === Qt.Key_Down) pick(at + 1)
      else if (k === Qt.Key_Up) pick(at - 1)
      else if (raw >= " " && !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) find += raw
      return
    }
    if (e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return
    if (i >= 0) s = "qhjklztmxvy/"[i]       // русская раскладка
    if (k === Qt.Key_Escape || s === "q") { if (find !== "") find = ""; else close() }
    else if (enter) go(cur)
    else if (k === Qt.Key_Down || s === "j" || k === Qt.Key_Tab) pick(k === Qt.Key_Tab && at === rows.length - 1 ? 0 : at + 1)
    else if (k === Qt.Key_Up || s === "k" || k === Qt.Key_Backtab) pick(k === Qt.Key_Backtab && at === 0 ? rows.length - 1 : at - 1)
    else if (k === Qt.Key_Left || s === "h") fold(true)
    else if (k === Qt.Key_Right || s === "l") fold(false)
    else if (k === Qt.Key_Home) pick(0)
    else if (k === Qt.Key_End) pick(rows.length - 1)
    else if (/^[1-9]$/.test(s)) leave("hl.dsp.focus({ workspace = '" + s + "' })")
    else if (s === "/") typing = true
    else if (s === "t" || k === Qt.Key_Space) { tag(cur); pick(at + 1) }
    else if (s === "m") moving = true
    else if (s === "x" || k === Qt.Key_Delete) end()
    else if (s === "v") view = (view + 1) % 3
  }

  // ── вид ──
  Rectangle {
    anchors.fill: parent
    color: pal.alpha(pal.bg, 0.96)
    opacity: ov.shown ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 120 } }
    MouseArea { anchors.fill: parent }
    Item { id: keysItem; focus: true; Keys.onPressed: e => { ov.keys(e); e.accepted = true } }

    Item {
      id: list
      anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12; topMargin: 8 }
      height: Math.floor((ov.view === 2 ? bar.y - 16 : ov.view === 1 ? ov.rh * 6 : Math.min(Math.max(1, ov.rows.length) * ov.rh, bar.y * 0.42)) / ov.rh) * ov.rh
      clip: true
      readonly property int fit: Math.max(1, Math.floor(height / ov.rh))
      property int first: 0
      function place() { var f = first; if (ov.at < f) f = ov.at; if (ov.at >= f + fit) f = ov.at - fit + 1; first = Math.max(0, Math.min(f, ov.rows.length - fit)) }
      onFitChanged: place()
      Connections { target: ov; function onAtChanged() { list.place() } function onRowsChanged() { list.place() } }
      WheelHandler { onWheel: w => ov.pick(ov.at + (w.angleDelta.y > 0 ? -1 : 1)) }
      property var drag: null               // окно, которое тащат, и стол под ним
      property var over: null
      Repeater {
        model: Math.min(list.fit, ov.rows.length)
        Rectangle {
          id: ln
          required property int index
          readonly property int i: list.first + index
          readonly property var r: ov.rows[i] || ({ key: "", kind: "", depth: 0, text: "", note: "", mark: "" })
          readonly property bool lit: i === ov.at
          readonly property bool tagged: !!ov.tagged[r.key]
          readonly property color ink: lit ? pal.bg : pal.fg
          y: index * ov.rh; width: list.width; height: ov.rh
          color: lit ? pal.accent : list.drag && list.over === r.ws ? pal.line : mh.containsMouse ? pal.panel : "transparent"
          Row {
            T { width: ov.cw * 5; text: ln.r.kind === "ws" && /^[1-9]$/.test(ln.r.text) ? "(" + ln.r.text + ")" : ""; color: ln.lit ? pal.bg : pal.dim }
            T { text: ln.r.kind === "" ? "" : ln.r.depth === 0 ? (ln.r.kids ? ov.folded[ln.r.key] ? "+ " : "- " : "  ")
                : (ln.r.depth === 2 ? ln.r.line ? "  │   " : "      " : "  ") + (ln.r.last ? "└─" : "├─") + (ln.r.kids ? ov.folded[ln.r.key] ? "+ " : "- " : "> "); color: ln.lit ? pal.bg : pal.dim }
            T { id: nm; text: ln.r.text + (ln.tagged ? "*" : ""); font.bold: ln.r.depth === 0 || ln.tagged
              color: ln.lit ? pal.bg : ln.tagged ? pal.warn : ln.r.kind === "ws" ? pal.accent : ln.r.kind === "off" ? pal.accent2 : pal.fg }
            T { text: ln.r.note ? ": " + ln.r.note : ""; color: ln.lit ? pal.bg : pal.dim }
          }
          T { x: Math.round(ov.cw * 58); width: Math.max(0, parent.width - x - ov.cw * 14); text: ln.r.title || ""; color: ln.lit ? pal.bg : pal.dim }
          T { anchors { right: parent.right; rightMargin: ov.cw } text: ln.r.mark; color: ln.lit ? pal.bg : pal.accent2 }
          MouseArea {
            id: mh
            anchors.fill: parent; hoverEnabled: true; preventStealing: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            cursorShape: list.drag ? Qt.ClosedHandCursor : Qt.PointingHandCursor
            property real y0: 0
            onPressed: m => { y0 = m.y; if (m.button === Qt.LeftButton) ov.sel = ln.r.key }
            onPositionChanged: m => {
              if (!(m.buttons & Qt.LeftButton) || ln.r.kind !== "win" && !list.drag) return
              if (!list.drag && Math.abs(m.y - y0) > 8) list.drag = ln.r
              if (list.drag) { var p = ov.rows[list.first + Math.floor((ln.y + m.y) / ov.rh)]; list.over = p && Number(p.ws) > 0 ? p.ws : null }
            }
            onReleased: m => {
              var d = list.drag, to = list.over
              list.drag = null; list.over = null
              if (d) { if (to && to !== d.ws) { ov.tagged = ({}); ov.sel = d.key; ov.carry(d.win, to); ov.say(d.text + " moved to " + to) } }
              else if (m.button === Qt.MiddleButton) { ov.sel = ln.r.key; ov.tagged = ({}); ov.end() }
            }
            onDoubleClicked: m => { if (m.button === Qt.LeftButton) ov.go(ln.r) }
          }
        }
      }
      T { visible: ov.rows.length === 0; text: "no matches"; color: pal.dim }
    }

    // превью
    Item {
      id: box
      visible: ov.view !== 2
      anchors { left: parent.left; right: parent.right; top: list.bottom; bottom: bar.top; margins: 12; topMargin: 6; bottomMargin: 8 }
      Rectangle { anchors { fill: parent; topMargin: Math.round(ov.rh / 2) } color: "transparent"; border { width: 1; color: pal.line } }
      Rectangle {
        x: ov.cw * 2; width: cap.implicitWidth + ov.cw * 2; height: ov.rh; color: pal.bg
        HxDecode { id: cap; pal: ov.look; key: ov.sel; shown: ov.shown; x: ov.cw; height: parent.height; color: pal.accent
          value: !ov.cur ? "" : ov.cur.kind === "ws" ? "workspace " + ov.cur.text : ov.cur.text }
      }
      Item {
        id: stage
        anchors { fill: parent; topMargin: ov.rh + 4; leftMargin: 10; rightMargin: 10; bottomMargin: 10 }
        clip: true
        readonly property var wins: ov.cur && (ov.cur.kind === "ws" || ov.cur.kind === "win") ? ov.cur.wins : []
        readonly property bool whole: !!ov.cur && ov.cur.kind === "ws"
        readonly property real mw: ov.monitor ? ov.monitor.width / ov.monitor.scale : 1440
        readonly property real mh: ov.monitor ? ov.monitor.height / ov.monitor.scale : 900
        readonly property real k: Math.min(width / mw, height / mh)
        T { anchors.centerIn: parent; visible: stage.whole && stage.wins.length === 0; text: "empty workspace"; color: pal.dim }
        // стол целиком — в его пропорциях, окно — во всю высоту
        Rectangle { visible: stage.whole; anchors.centerIn: parent; width: stage.mw * stage.k; height: stage.mh * stage.k; color: "transparent"; border { width: 1; color: pal.line } }
        Repeater {
          model: stage.wins.length
          Item {
            id: pv
            required property int index
            readonly property var w: stage.wins[index] || null
            readonly property var o: w ? ov.ipc(w) : ({})
            readonly property var size: o.size || [100, 100]
            readonly property var mon: w && w.monitor ? w.monitor : ov.monitor
            readonly property real k: stage.whole ? stage.k : Math.min(stage.width / size[0], stage.height / size[1], 1)
            width: Math.max(20, size[0] * k); height: Math.max(14, size[1] * k)
            x: stage.whole ? (stage.width - stage.mw * stage.k) / 2 + ((o.at ? o.at[0] : 0) - (mon ? mon.x : 0)) * k : (stage.width - width) / 2
            y: stage.whole ? (stage.height - stage.mh * stage.k) / 2 + ((o.at ? o.at[1] : 0) - (mon ? mon.y : 0)) * k : (stage.height - height) / 2
            z: o.floating ? 2 : 1
            Rectangle { anchors.fill: parent; color: pal.panel; border { width: 1; color: ph.hovered ? pal.accent : pal.dim } }
            ScreencopyView { anchors { fill: parent; margins: 1 } captureSource: pv.w && !ov.moved ? pv.w.wayland : null; live: true; constraintSize: Qt.size(width, height) }
            HoverHandler { id: ph; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: ov.leave("hl.dsp.focus({ " + ov.addr(pv.w) + " })") }
          }
        }
        // окно tmux — текстом
        readonly property string pane: ov.cur && ov.cur.tm ? ov.cur.session + ":" + ov.cur.tm.id : ""
        property string text: ""
        onPaneChanged: { text = ""; shot.running = false; snap.restart() }
        Timer { id: snap; interval: 40; onTriggered: if (stage.pane !== "") shot.running = true }
        Timer { interval: 1000; repeat: true; running: stage.pane !== ""; onTriggered: if (!shot.running) shot.running = true }
        Process {
          id: shot
          command: ["tmux", "capture-pane", "-p", "-t", stage.pane]
          stdout: StdioCollector { onStreamFinished: if (stage.pane !== "") stage.text = text.replace(/\s+$/, "") }
        }
        Text {
          visible: stage.pane !== ""
          width: parent.width
          y: Math.min(0, parent.height - height)     // не влезло — видно конец, как в терминале
          text: stage.text; textFormat: Text.PlainText; color: pal.fg
          font.family: pal.font; font.pixelSize: pal.size; lineHeightMode: Text.FixedHeight; lineHeight: pal.size + 3
        }
      }
    }

    // строка состояния
    Rectangle {
      id: bar
      anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
      height: ov.rh + 2
      readonly property bool prompt: !!ov.ask || ov.moving || ov.typing
      color: prompt ? pal.warn : pal.panel
      Rectangle { visible: !bar.prompt; width: ov.cw * 8; height: parent.height; color: pal.accent; T { anchors.centerIn: parent; text: "[tree]"; color: pal.bg; font.bold: true } }
      T {
        x: bar.prompt ? ov.cw : ov.cw * 9; height: parent.height
        color: bar.prompt ? pal.bg : pal.fg
        text: ov.ask ? ov.ask.text : ov.moving ? "move to workspace (1-9): " : ov.typing ? "(search) " + ov.find + "_"
          : (ov.at + 1) + "/" + ov.rows.length + (Object.keys(ov.tagged).length ? "  " + Object.keys(ov.tagged).length + " tagged" : "") + (ov.find ? "  search: " + ov.find : "")
      }
      T {
        visible: !bar.prompt
        anchors { right: parent.right; rightMargin: ov.cw }
        height: parent.height; color: ov.note ? pal.bright : pal.dim
        text: ov.note || "enter go  1-9 workspace  / search  t tag  m move  x close  v preview  h/l fold  esc"
      }
    }
  }
}
