import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

// Дашборд HEX — «recon board»: окно tmux на весь экран под баром, шесть панелей на живых данных (omarchy-hex-recon board / log):
//   0 clock — время из шестнадцатеричных цифр, календарь, погода     2 traffic — приём и отдача за последние минуты
//   1 hosts — соседи по сети и узлы Tailscale, как вывод nmap         3 sockets — какая программа с кем говорит
//   4 top   — ядра, память, самые занятые программы                   5 auth — sudo, входы, UFW, ошибки
// Внизу — hexdump строки о системе и строка состояния tmux. Клавиши — как в tmux без префикса: 0…5, Tab и ←→ — панель,
// ↑↓ — строка (в clock — месяц), z — развернуть панель, Enter — действие строки, y — копировать, x — завершить программу
// (спросит y/n), s — сортировка top, Esc — закрыть. Скрипты работают, только пока дашборд открыт; трафик пишется всегда,
// чтобы график не начинался с пустого места. Внешние адреса скрыты («mask» в hex.json).
PanelWindow {
  id: win
  required property var host
  readonly property string kind: String(host.value("dashStyle"))
  readonly property bool on: host.dashboardOpen && kind === "hex"
  readonly property string tool: Quickshell.env("HOME") + "/.local/bin/omarchy-hex-recon"
  readonly property var veil: pal.opt.mask === false ? ["--full"] : []

  HxPal { id: pal }
  // HEX Minimal: небольшое окно с тремя панелями (часы, трафик, программы); узлы, сокеты и вход — по 1 / 3 / 5 во всё окно
  readonly property bool calm: pal.look.variant === "minimal"
  readonly property var main: calm ? [0, 2, 4] : [0, 1, 2, 3, 4, 5]
  function show(p) { pane = p; if (main.indexOf(p) === -1) zoom = true }
  function unzoom() { zoom = false; if (main.indexOf(pane) === -1) pane = 4 }
  function step(d) { if (zoom) pane = (pane + d + 6) % 6; else pane = main[(main.indexOf(pane) + d + main.length) % main.length] }
  readonly property var look: pal
  TextMetrics { id: ch; font.family: pal.font; font.pixelSize: pal.size; text: "0" }
  readonly property real cw: ch.advanceWidth
  readonly property int rh: pal.size + 5
  component T: Text {
    color: pal.fg
    font.family: pal.font; font.pixelSize: pal.size
    textFormat: Text.PlainText; elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
    height: win.rh
  }

  property real t: 0
  Behavior on t { NumberAnimation { duration: win.on ? 180 : 120; easing.type: Easing.OutCubic } }
  Binding { target: win; property: "t"; value: win.on ? 1 : 0 }
  visible: t > 0.001
  screen: host.focusedScreen
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Normal
  exclusiveZone: 0
  color: "transparent"
  WlrLayershell.namespace: "omarchy-dashboard"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: on ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

  function close() { host.dashboardOpen = false }
  function run(a) { Quickshell.execDetached(a) }

  // ── данные ──
  property var net: ({})
  property var sys: ({})
  property var logs: []
  Process {
    command: [win.tool, "board", "--watch", "2"].concat(win.veil)
    running: win.on
    stdout: SplitParser { onRead: l => { try { var o = JSON.parse(l); win.net = o.net; win.sys = o.sys } catch (e) {} } }
  }
  Process {
    command: [win.tool, "log"].concat(win.veil)
    running: win.on
    onStarted: win.logs = []
    // одинаковые записи — одной строкой со счётчиком на месте последней: UFW твердит одно и то же раз в минуту
    stdout: SplitParser { onRead: l => { try { win.pending.push(JSON.parse(l)); settle.restart() } catch (e) {} } }
  }
  property var pending: []
  Timer {
    id: settle; interval: 120
    onTriggered: {
      var by = ({}), all = win.logs.concat(win.pending)
      win.pending = []
      for (var i = 0; i < all.length; i++) {
        var e = all[i], key = e.who + "\n" + e.m, was = by[key]
        delete by[key]
        by[key] = { t: e.t, k: e.k, who: e.who, m: e.m, n: (was ? was.n : 0) + (e.n || 1) }
      }
      win.logs = Object.keys(by).map(k => by[k]).slice(-120)
    }
  }
  property date now: new Date()
  Timer { interval: 1000; repeat: true; running: win.on; triggeredOnStart: true; onTriggered: { var d = new Date(); if (d.getMinutes() !== win.now.getMinutes() || d - win.now > 60000) win.now = d } }

  // трафик: счётчики ядра раз в 2 с, пока включён HEX и за компьютером кто-то есть
  readonly property int keep: 420
  property var rates: []           // [[принято, отдано] байт/с], новые — в конце
  property var last: null
  IdleMonitor { id: idle; timeout: 120; respectInhibitors: false; enabled: win.kind === "hex" }
  FileView { id: dev; path: "/proc/net/dev"; blockLoading: true; printErrors: false }
  Timer {
    interval: 2000; repeat: true; running: win.kind === "hex" && !idle.isIdle
    onRunningChanged: win.last = null
    onTriggered: {
      dev.reload()
      var rx = 0, tx = 0, at = Date.now()
      String(dev.text()).split("\n").forEach(l => {
        var p = l.split(":")
        if (p.length < 2 || !/^\s*(en|eth|wl|ww|usb)/.test(p[0])) return
        var v = p[1].trim().split(/\s+/)
        rx += Number(v[0]); tx += Number(v[8])
      })
      if (win.last) {
        var dt = (at - win.last.at) / 1000
        win.rates.push([Math.max(0, (rx - win.last.rx) / dt), Math.max(0, (tx - win.last.tx) / dt)])
        if (win.rates.length > win.keep) win.rates.shift()
        if (win.visible) win.ratesChanged()
      }
      win.last = { rx: rx, tx: tx, at: at }
    }
  }

  function bytes(n) {
    var u = ["B", "K", "M", "G", "T"], i = 0
    while (n >= 1000 && i < 4) { n /= 1024; i++ }
    return (i > 0 && n < 10 ? n.toFixed(1) : Math.round(n)) + u[i]
  }
  function gauge(k, n) { n = Math.max(0, n); var f = Math.round(Math.max(0, Math.min(1, k || 0)) * n); return "[" + "|".repeat(f) + " ".repeat(n - f) + "]" }
  function pad(s, n) { s = String(s); return s.length >= n ? s.slice(0, n) : s + " ".repeat(n - s.length) }
  function lpad(s, n) { s = String(s); return " ".repeat(Math.max(0, n - s.length)) + s }

  // ── строки панелей: { c: [[текст, ширина в знаках (0 — остаток), цвет]], … } ──
  readonly property var hosts: {
    var n = net, out = []
    if (!n.self) return []
    var add = (name, ip, state, tint, r) => out.push({ copy: /^[\d.]+$/.test(ip) ? ip : "", c: [[name, 17, pal.fg], [ip, 16, pal.dim], [state, 9, tint], [r && r.rx + r.tx > 0 ? bytes(r.rx + r.tx) + "/s" : "", 0, pal.accent2]] })
    add(n.self.name, n.self.ip || "-", "self", pal.accent, n.self)
    if (n.gw) add("gateway", n.gw.ip, "gateway", pal.okay)
    if (n.wan) add(n.wan.name, n.wan.place || "-", n.wan.name === "tunnel" ? "vpn" : "direct", n.wan.name === "tunnel" ? pal.okay : pal.warn)
    ;(n.lan || []).forEach(h => add(h.name, h.ip, "up", pal.okay, h))
    ;(n.peers || []).forEach(h => add(h.name, h.ip, "tailnet", pal.accent, h))
    return out
  }
  readonly property var socks: {
    var n = net, by = ({}), out = []
    ;(n.remote || []).forEach(r => by[r.id] = r)
    ;(n.procs || []).forEach(p => {
      out.push({ app: p.name, copy: p.name, head: true, c: [[p.name, 0, pal.bright]], r: [p.n + " open", p.rx + p.tx > 0 ? lpad("↓" + bytes(p.rx), 7) + lpad("↑" + bytes(p.tx), 7) : ""] })
      var to = p.to.map(i => by[i]).filter(x => x)
      to.forEach((x, i) => out.push({ app: p.name, copy: x.name + ":" + x.port, c: [[(i === to.length - 1 ? " └─ " : " ├─ ") + x.name + ":" + x.port, 0, pal.fg]],
        r: [x.n > 1 ? "x" + x.n : "", x.rx + x.tx > 0 ? lpad("↓" + bytes(x.rx), 7) + lpad("↑" + bytes(x.tx), 7) : lpad("idle", 14)] }))
    })
    return out
  }
  property bool byMem: false
  readonly property int nameCols: Math.max(16, Math.min(60, Math.floor((zoom ? field.width : field.c) / cw) - 3 - 9 - 7 - 5))
  readonly property var tops: (sys.procs || []).filter(p => p.cpu > 0 || p.mem > 0).sort((a, b) => byMem ? b.mem - a.mem : b.cpu - a.cpu || b.mem - a.mem).map(p => ({
    pid: p.pid, start: p.start, app: p.name, copy: String(p.pid), mine: p.mine,
    c: [[lpad(p.pid, 7), 9, pal.dim], [p.name, nameCols, p.mine ? pal.fg : pal.warn], [lpad(p.cpu.toFixed(1), 5), 7, p.cpu > 50 ? pal.alert : p.cpu > 5 ? pal.accent2 : pal.dim], [lpad(bytes(p.mem), 5), 0, pal.fg]] }))
  readonly property var auths: logs.map(e => ({ copy: e.t + " " + e.who + ": " + e.m,
    c: [["[" + e.k + "]", 4, e.k === "+" ? pal.okay : e.k === "-" ? pal.warn : e.k === "!" ? pal.alert : pal.accent], [e.t, 6, pal.dim], [e.who, 9, pal.accent2], [(e.n > 1 ? "x" + e.n + " " : "") + e.m, 0, pal.fg]] }))

  // ── панели и клавиши ──
  readonly property var names: ["clock", "hosts", "traffic", "sockets", "top", "auth"]
  property int pane: 1
  property bool zoom: false
  property var rows: [0, 0, 0, 0, 0, -1]     // выбранная строка по панелям; auth: -1 — держаться последней
  property int month: 0
  property var ask: null                     // { text, go } — вопрос y/n в строке состояния
  property string note: ""
  Timer { id: noteGone; interval: 3000; onTriggered: win.note = "" }
  function say(s) { note = s; noteGone.restart() }
  function list(p) { return p === 1 ? hosts : p === 3 ? socks : p === 4 ? tops : p === 5 ? auths : [] }
  function row(p) { var n = list(p).length; return rows[p] < 0 ? n - 1 : Math.min(rows[p], n - 1) }
  function pick(p, i) { var r = rows.slice(), n = list(p).length; r[p] = p === 5 && i >= n - 1 ? -1 : Math.max(0, Math.min(n - 1, i)); rows = r }
  onOnChanged: if (on) { unzoom(); month = 0; ask = null; note = ""; rows = [0, 0, 0, 0, 0, -1]; keysItem.forceActiveFocus() }

  // окно программы по имени процесса; у браузеров и Electron имя процесса и класс окна совпадают не всегда — ищем вхождение
  function jump(app) {
    var a = app.toLowerCase().replace(/[^a-z0-9]/g, "")
    var w = a.length > 1 ? Hyprland.toplevels.values.find(t => {
      var c = String(t.lastIpcObject ? t.lastIpcObject.class || "" : "").toLowerCase().replace(/[^a-z0-9.]/g, "").split(".").pop()
      return c !== "" && (c.indexOf(a) !== -1 || a.indexOf(c) !== -1)
    }) : null
    if (!w) { say("no window of " + app); return }
    focusLater.addr = String(w.address).replace(/^0x/, ""); close(); focusLater.restart()
  }
  Timer { id: focusLater; property string addr; interval: 180; onTriggered: win.run(["hyprctl", "eval", "hl.dispatch(hl.dsp.focus({ window = 'address:0x" + addr + "' }))"]) }
  function copy(s) { if (s) { run(["wl-copy", "--", s]); say("copied: " + s) } }
  function act(p) {
    var r = list(p)[row(p)]
    if (p === 0) month = 0
    else if (p === 2) { if (zoom) unzoom(); else zoom = true }
    else if (r) { if (p === 3 || p === 4) jump(r.app); else copy(r.copy) }
  }
  Process {
    id: killer
    property string app
    stdout: StdioCollector { onStreamFinished: win.say(text.trim() === "ok" ? "sent TERM to " + killer.app : killer.app + ": " + text.trim()) }
  }
  function end(r) {
    if (!r) return
    if (!r.mine) { say(r.app + " is not yours"); return }
    ask = { text: "kill " + r.app + " (" + r.pid + ")? (y/n)", go: () => { killer.app = r.app; killer.command = [tool, "kill", String(r.pid), String(r.start)]; killer.running = true } }
  }
  function keys(e) {
    var k = e.key, s = String(e.text).toLowerCase(), i = s === "" ? -1 : "яныйчролд".indexOf(s)
    if (i >= 0) s = "zysqxhjkl"[i]              // русская раскладка
    if (e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return
    if (ask) { var a = ask; ask = null; if (s === "y") a.go(); else say("cancelled"); return }
    if (k === Qt.Key_Escape || s === "q") { if (zoom) unzoom(); else close() }
    else if (/^[0-5]$/.test(s)) show(Number(s))
    else if (k === Qt.Key_Tab || k === Qt.Key_Right || s === "l") step(1)
    else if (k === Qt.Key_Backtab || k === Qt.Key_Left || s === "h") step(-1)
    else if (k === Qt.Key_Down || s === "j") { if (pane === 0) month++; else pick(pane, row(pane) + 1) }
    else if (k === Qt.Key_Up || s === "k") { if (pane === 0) month--; else pick(pane, row(pane) - 1) }
    else if (k === Qt.Key_PageDown) pick(pane, row(pane) + 10)
    else if (k === Qt.Key_PageUp) pick(pane, row(pane) - 10)
    else if (k === Qt.Key_Home) pick(pane, 0)
    else if (k === Qt.Key_End) pick(pane, 9999)
    else if (k === Qt.Key_Return || k === Qt.Key_Enter) act(pane)
    else if (s === "z") { if (zoom) unzoom(); else zoom = true }
    else if (s === "y") { var r = list(pane)[row(pane)]; if (r) copy(r.copy) }
    else if (s === "s" && pane === 4) byMem = !byMem
    else if (s === "x" && pane === 4) end(tops[row(4)])
  }

  // ── вид ──
  component Pane: Item {
    id: pn
    required property int no
    property string extra: ""
    property rect cell                       // место в сетке; развёрнутая занимает всё поле
    readonly property bool lit: win.pane === no
    default property alias content: body.data
    visible: win.zoom ? lit : win.main.indexOf(no) !== -1
    x: win.zoom ? 0 : cell.x; y: win.zoom ? 0 : cell.y
    width: win.zoom ? field.width : cell.width; height: win.zoom ? field.height : cell.height
    Rectangle {
      anchors { fill: parent; topMargin: Math.round(win.rh / 2) }
      color: "transparent"; border { width: 1; color: pn.lit ? pal.accent : pal.line }
      TapHandler { onTapped: win.pane = pn.no }
    }
    Rectangle {
      x: win.cw * 2; width: cap.implicitWidth + win.cw * 2; height: win.rh; color: pal.bg
      HxDecode { id: cap; pal: win.look; shown: win.on; x: win.cw; height: parent.height; value: pn.no + ":" + win.names[pn.no]; color: pn.lit ? pal.accent : pal.dim; font.bold: pn.lit }
    }
    Rectangle {
      visible: pn.extra !== ""
      anchors { right: parent.right; rightMargin: win.cw * 2 }
      width: ex.implicitWidth + win.cw * 2; height: win.rh; color: pal.bg
      T { id: ex; x: win.cw; text: pn.extra; color: pal.dim }
    }
    Item { id: body; clip: true; anchors { fill: parent; topMargin: win.rh + 2; leftMargin: win.cw * 1.5; rightMargin: win.cw * 1.5; bottomMargin: 6 } }
  }
  // список строк: показывает столько, сколько влезло, выбранная всегда видна
  component Rows: Item {
    id: rw
    required property int no
    readonly property var all: win.list(no)
    readonly property int fit: Math.max(1, Math.floor(height / win.rh))
    readonly property int cur: win.row(no)
    property int first: 0
    onCurChanged: place()
    onFitChanged: place()
    onAllChanged: place()
    function place() { var f = first; if (cur < f) f = cur; if (cur >= f + fit) f = cur - fit + 1; first = Math.max(0, Math.min(f, all.length - fit)) }
    Repeater {
      model: Math.min(rw.fit, rw.all.length)
      Rectangle {
        id: ln
        required property int index
        readonly property int at: rw.first + index
        readonly property var r: rw.all[at] || ({ c: [] })
        readonly property bool lit: win.pane === rw.no && at === rw.cur
        y: index * win.rh; width: rw.width; height: win.rh
        color: lit ? pal.accent : lh.hovered ? pal.panel : "transparent"
        Row {
          Repeater {
            model: ln.r.c.length
            T {
              required property int index
              readonly property var c: ln.r.c[index] || ["", 1, pal.fg]
              width: c[1] > 0 ? win.cw * c[1] : Math.max(0, ln.width - x - (ln.r.r ? tail.width : 0))
              text: c[0]; color: ln.lit ? pal.bg : c[2]
            }
          }
        }
        Row {
          id: tail
          anchors.right: parent.right
          T { width: win.cw * 9; text: ln.r.r ? ln.r.r[0] : ""; color: ln.lit ? pal.bg : pal.dim }
          T { width: win.cw * 14; text: ln.r.r ? ln.r.r[1] : ""; color: ln.lit ? pal.bg : ln.r.head ? pal.accent2 : pal.dim }
        }
        HoverHandler { id: lh; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: { win.pane = rw.no; win.pick(rw.no, ln.at) } onDoubleTapped: win.act(rw.no) }
      }
    }
    WheelHandler { onWheel: w => { win.pane = rw.no; win.pick(rw.no, rw.cur + (w.angleDelta.y > 0 ? -3 : 3)) } }
    T { visible: rw.all.length === 0; text: win.sys.tasks ? "nothing here" : "collecting..."; color: pal.dim }
  }

  Rectangle {
    visible: win.calm
    anchors.fill: parent; opacity: win.t
    color: pal.alpha(pal.bg, 0.45)
    MouseArea { anchors.fill: parent; onClicked: win.close() }
  }
  Rectangle {
    anchors.centerIn: parent
    width: win.calm ? Math.min(parent.width - 40, Math.round(win.cw * 112)) : parent.width
    height: win.calm ? Math.min(parent.height - 40, win.rh * 28) : parent.height
    color: pal.alpha(pal.bg, 0.96)
    opacity: win.t
    MouseArea { anchors.fill: parent }
    Item { id: keysItem; focus: true; Keys.onPressed: e => { win.keys(e); e.accepted = true } }

    Item {
      id: field
      anchors { fill: parent; margins: 12; topMargin: 6; bottomMargin: win.rh + 6 + (win.zoom || win.calm ? 0 : dump.height + 8) }
      readonly property int gap: 6
      readonly property int a: Math.round(width * (win.calm ? 0.42 : 0.31))
      readonly property int c: win.calm ? width - a - gap : Math.round(width * 0.33)
      readonly property int b: win.calm ? a : width - a - c - gap * 2
      readonly property int ha: win.rh * 16 + 14

      Pane {
        no: 0; extra: Qt.formatDate(win.now, "ddd dd MMM").toLowerCase()
        cell: Qt.rect(0, 0, field.a, field.ha)
        Item { width: parent.width; height: field.ha - win.rh - 8; clip: true; anchors.verticalCenter: parent.verticalCenter; scale: win.zoom ? 2 : 1
          // цифры 3×5 из шестнадцатеричных знаков: меняются раз в минуту вместе со временем
          Column {
            id: big
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property var shape: ["111101101101111", "010110010010111", "111001111100111", "111001111001111", "101101111001001", "111100111001111", "111100111101111", "111001001001001", "111101111101111", "111101111001111"]
            readonly property string time: Qt.formatTime(win.now, "HHmm")
            property int seed: 0
            readonly property var lines: {
              var out = [], hex = "0123456789abcdef", s = seed
              for (var y = 0; y < 5; y++) {
                var l = ""
                for (var d = 0; d < 4; d++) {
                  if (d === 2) l += y === 1 || y === 3 ? " :: " : "    "
                  for (var x = 0; x < 3; x++) l += shape[Number(time[d])][y * 3 + x] === "1" ? hex[Math.floor(Math.random() * 16)] + hex[Math.floor(Math.random() * 16)] : "  "
                  if (d !== 1) l += "  "
                }
                out.push(l)
              }
              return out
            }
            Timer { interval: 60; repeat: true; running: win.on && big.seed < 6 && pal.decode !== "off"; onTriggered: big.seed++ }
            Connections { target: win; function onOnChanged() { if (win.on) big.seed = 0 } }
            Repeater { model: 5; T { required property int index; text: big.lines[index]; color: pal.accent; font.bold: true; height: win.rh - 3 } }
          }
          T {
            id: sky
            anchors { horizontalCenter: parent.horizontalCenter; top: big.bottom; topMargin: 4 }
            readonly property var w: win.host.weather
            readonly property var sorts: [[[0], "clear"], [[1, 2], "partly cloudy"], [[3], "overcast"], [[45, 48], "fog"], [[51, 53, 55, 56, 57], "drizzle"], [[61, 63, 65, 66, 67, 80, 81, 82], "rain"], [[71, 73, 75, 77, 85, 86], "snow"], [[95, 96, 99], "thunderstorm"]]
            text: !w ? win.calm ? "" : "weather: set a city in Customizer" : w.error ? String(w.error)
              : Math.round(w.temp) + "° " + ((sorts.find(s => s[0].indexOf(w.code) !== -1) || ["", ""])[1]) + ", " + Math.round(w.min) + "…" + Math.round(w.max) + "°, wind " + Math.round(w.wind)
            color: pal.dim
          }
          Column {
            id: cal
            anchors { horizontalCenter: parent.horizontalCenter; top: sky.bottom; topMargin: 4 }
            readonly property date first: new Date(win.now.getFullYear(), win.now.getMonth() + win.month, 1)
            readonly property int start: win.host.locale.firstDayOfWeek % 7
            readonly property int lead: (first.getDay() - start + 7) % 7
            readonly property int days: new Date(first.getFullYear(), first.getMonth() + 1, 0).getDate()
            T { anchors.horizontalCenter: parent.horizontalCenter; text: (win.month === 0 ? "" : "< ") + Qt.formatDate(cal.first, "MMMM yyyy").toLowerCase() + (win.month === 0 ? "" : " >"); color: pal.accent2 }
            Grid {
              columns: 7
              Repeater {
                model: 7
                T { required property int index; width: win.cw * 4; horizontalAlignment: Text.AlignHCenter; color: pal.dim
                  text: ["su", "mo", "tu", "we", "th", "fr", "sa"][(cal.start + index) % 7] }
              }
              Repeater {
                model: 42
                Rectangle {
                  required property int index
                  readonly property int d: index - cal.lead + 1
                  readonly property bool today: win.month === 0 && d === win.now.getDate()
                  width: win.cw * 4; height: win.rh - 1; color: today ? pal.accent : "transparent"
                  T { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; text: parent.d > 0 && parent.d <= cal.days ? parent.d : ""
                    color: parent.today ? pal.bg : (cal.start + parent.index) % 7 % 6 === 0 ? pal.dim : pal.fg }
                }
              }
            }
          }
        }
      }

      Pane {
        no: 1; extra: win.hosts.length + " up"
        cell: Qt.rect(0, field.ha + field.gap, field.a, field.height - field.ha - field.gap)
        T { text: win.pad("HOST", 17) + win.pad("ADDRESS", 16) + win.pad("STATE", 9) + "RATE"; color: pal.dim; width: parent.width }
        Rows { no: 1; anchors { fill: parent; topMargin: win.rh } }
      }

      Pane {
        no: 2
        readonly property var cur: win.rates.length ? win.rates[win.rates.length - 1] : [0, 0]
        extra: "↓ " + win.bytes(cur[0]) + "/s  ↑ " + win.bytes(cur[1]) + "/s"
        cell: win.calm ? Qt.rect(0, field.ha + field.gap, field.a, field.height - field.ha - field.gap) : Qt.rect(field.a + field.gap, 0, field.b, field.ha)
        Canvas {
          id: graph
          anchors.fill: parent
          Connections { target: win; function onRatesChanged() { graph.requestPaint() } function onVisibleChanged() { graph.requestPaint() } }
          onWidthChanged: requestPaint()
          onHeightChanged: requestPaint()
          Connections { target: win.look; function onAccentChanged() { graph.requestPaint() } }
          // сетка точек, как у брайля: приём — вверх от середины, отдача — вниз; у каждой половины свой масштаб
          onPaint: {
            var g = getContext("2d"), st = 4, n = Math.floor(width / st), mid = Math.round(height / 2), r = win.rates.slice(-n)
            g.clearRect(0, 0, width, height)
            var peak = [1024, 1024]
            r.forEach(v => { peak[0] = Math.max(peak[0], v[0]); peak[1] = Math.max(peak[1], v[1]) })
            g.fillStyle = String(pal.line)
            for (var x = 0; x < n; x++) g.fillRect(x * st, mid, 2, 1)
            var half = Math.floor((mid - win.rh) / st)
            for (var side = 0; side < 2; side++) {
              g.fillStyle = String(side ? pal.accent2 : pal.accent)
              for (var i = 0; i < r.length; i++) {
                var h = Math.round(Math.sqrt(r[i][side] / peak[side]) * half), px = (n - r.length + i) * st
                for (var k = 0; k < h; k++) g.fillRect(px, side ? mid + 3 + k * st : mid - 4 - k * st, 2, 2)
              }
            }
            graph.peak = peak
          }
          property var peak: [0, 0]
        }
        T { text: "rx peak " + win.bytes(graph.peak[0]) + "/s"; color: pal.dim }
        T { anchors.bottom: parent.bottom; text: "tx peak " + win.bytes(graph.peak[1]) + "/s"; color: pal.dim }
        T { anchors { right: parent.right; bottom: parent.bottom } text: Math.max(1, Math.round(Math.min(win.rates.length, graph.width / 4) / 30)) + " min"; color: pal.dim }
      }

      Pane {
        no: 3; extra: (win.net.remote || []).length + " remote"
        cell: Qt.rect(field.a + field.gap, field.ha + field.gap, field.b, field.height - field.ha - field.gap)
        Rows { no: 3; anchors.fill: parent }
      }

      Pane {
        no: 4; extra: (win.sys.load ? "load " + win.sys.load[0] : "") + (win.sys.temp ? "  " + win.sys.temp + "°" : "")
        readonly property int split: Math.round(field.height * 0.58)
        cell: win.calm ? Qt.rect(field.a + field.gap, 0, field.c, field.height) : Qt.rect(field.a + field.b + field.gap * 2, 0, field.c, split)
        Column {
          id: meters
          width: parent.width
          readonly property var cores: win.sys.cores || []
          readonly property int wide: Math.floor(width / 2 / win.cw)
          Grid {
            columns: 2
            Repeater {
              model: win.calm ? 0 : meters.cores.length
              T {
                required property int index
                readonly property int v: meters.cores[index] || 0
                width: Math.floor(meters.width / 2)
                text: win.lpad(index, 2) + win.gauge(v / 100, meters.wide - 9) + win.lpad(v, 3) + "%"
                color: v > 85 ? pal.alert : v > 40 ? pal.accent2 : pal.accent
              }
            }
          }
          Repeater {
            // [подпись, [занято, всего], значение справа]
            model: (win.calm ? [["cpu", [meters.cores.reduce((a, b) => a + b, 0), meters.cores.length * 100], ""]] : []).concat([["mem", win.sys.mem], ["dsk", win.sys.disk]])
            T {
              required property var modelData
              readonly property var v: modelData[1] || [0, 1]
              width: meters.width; color: v[0] / v[1] > 0.9 ? pal.alert : pal.okay
              text: modelData[0] + win.gauge(v[0] / v[1], Math.floor(meters.width / win.cw) - 17) + win.lpad(modelData.length > 2 ? Math.round(v[0] / (v[1] || 1) * 100) + "%" : win.bytes(v[0]) + "/" + win.bytes(v[1]), 11)
            }
          }
          T { text: win.pad("    PID", 9) + win.pad("PROGRAM", win.nameCols) + win.pad(win.byMem ? " cpu%" : " CPU%", 7) + (win.byMem ? "  MEM" : "  mem"); color: pal.dim; width: parent.width }
        }
        Rows { no: 4; anchors { fill: parent; topMargin: meters.height } }
      }

      Pane {
        no: 5; extra: "sudo ssh ufw errors"
        readonly property int split: Math.round(field.height * 0.58)
        cell: Qt.rect(field.a + field.b + field.gap * 2, split + field.gap, field.c, field.height - split - field.gap)
        Rows { no: 5; anchors.fill: parent }
      }
    }

    // hexdump: те же 16 байт в строке, что у hexdump -C, данные — о самой системе
    Item {
      id: dump
      visible: !win.zoom && !win.calm
      anchors { left: parent.left; right: parent.right; bottom: bar.top; leftMargin: 12 + win.cw; rightMargin: 12; bottomMargin: 4 }
      height: win.rh * 3
      clip: true
      readonly property int up: Number(win.sys.up || 0)
      readonly property string src: "Linux " + (win.sys.kernel || "") + " up " + Math.floor(up / 3600) + "h" + win.lpad(Math.floor(up / 60) % 60, 2).replace(" ", "0") + "m tasks " + (win.sys.tasks || 0)
        + " load " + (win.sys.load || []).join(" ") + " mem " + (win.sys.mem ? bytes_(win.sys.mem[0]) : "") + " swap " + bytes_(win.sys.swap || 0) + " dev " + (win.net.self ? win.net.self.dev : "") + " "
      function bytes_(n) { return win.bytes(n) }
      property int off: 0
      Timer { interval: 700; repeat: true; running: dump.visible && win.on; onTriggered: dump.off += 1 }
      function dumpLine(n) {
        var h = "", a = "", s = src
        for (var i = 0; i < 16; i++) { var c = s.charCodeAt((n * 16 + i) % s.length) & 255; h += (c < 16 ? "0" : "") + c.toString(16) + (i === 7 ? "  " : " "); a += c > 31 && c < 127 ? String.fromCharCode(c) : "." }
        return win.lpad((n * 16).toString(16), 8).replace(/ /g, "0") + "  " + h + " |" + a + "|"
      }
      Repeater {
        model: 6
        T { required property int index; x: index % 2 * Math.floor(dump.width / 2); y: Math.floor(index / 2) * win.rh; color: pal.dim; opacity: 0.75; text: dump.dumpLine(dump.off * 2 + index) }
      }
    }

    // строка состояния tmux
    Rectangle {
      id: bar
      anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
      height: win.rh + 2
      color: win.ask ? pal.warn : pal.panel
      Row {
        visible: !win.ask
        height: parent.height
        Rectangle { width: win.cw * 9; height: parent.height; color: pal.accent; T { anchors.centerIn: parent; text: "[recon]"; color: pal.bg; font.bold: true } }
        Repeater {
          model: 6
          T {
            required property int index
            height: bar.height; leftPadding: win.cw
            text: index + ":" + win.names[index] + (win.pane === index ? win.zoom ? "*Z" : "*" : " ")
            color: win.pane === index ? pal.accent : pal.dim
            TapHandler { onTapped: win.show(index) }
          }
        }
      }
      T {
        x: win.ask ? win.cw : bar.width - width - win.cw; height: parent.height
        color: win.ask ? pal.bg : win.note ? pal.bright : pal.dim
        text: win.ask ? win.ask.text : win.note || win.calm && "z zoom  esc close" || ["j/k month  enter today", "enter copy address", "", "enter go to window  y copy", "enter go to window  x kill  s sort", "enter copy line"][win.pane] + "   z zoom  esc close"
      }
    }
  }
}
