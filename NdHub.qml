import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Wayland

// Режим узлов Nodes (на видео — «SHOW-OFF MODE»; здесь Super+U): посреди экрана HUB, от него точечными линиями с бегущей
// искрой — панели AUDIO, CHRONO, курс валюты и HYDRO (сколько выпито воды). Панели носят мышью: линия идёт следом, панель
// клонится, вода плещется; Shift+R — разложить как было. E или щелчок по HUB — список панелей: что показывать (цифры 1–7);
// ещё есть AGENTS (лимиты ИИ-агентов), SYSTEM и CALENDAR; × в шапке панели её убирает. W — стакан, Shift+W — вернуть, пробел — пауза, Esc — закрыть.
// Открывают «nd hub toggle» и IPC `widgets hub`. Раскладка и вода — ~/.local/state/omarchy/nodes-hub.json.
// Размеры — пиксели видео 1920×1080 от середины экрана. Всё движется, только пока режим открыт.
Scope {
  id: root
  required property var host
  readonly property bool on: host.rice === "nodes"
  readonly property var pal: ndPal
  NdPal { id: ndPal }
  property bool open: false
  property var screen: null
  readonly property real k: screen ? ndPal.scale(screen.width, screen.height) : 0.88
  function u(v) { return v * k }
  function fs(v) { return Math.max(11, v * k) }
  function setting(key, def) { var v = Number(host.value(key)); return isNaN(v) ? def : v }
  function two(n) { return n < 10 ? "0" + n : String(n) }

  function show() { if (!on || open) return; screen = host.focusedScreen || Quickshell.screens[0]; today(); picking = false; open = true }
  function close() { open = false }
  function command(what) {
    if (!on) return
    if (what === "water") { today(); drink() }
    else if (what === "undo") { today(); undo() }
    else if (what === "reset") reset()
    else if (what === "panels") { show(); picking = !picking }
    else if (what.indexOf("panel ") === 0 && names.indexOf(what.slice(6)) >= 0) flip(what.slice(6))
    else if (what === "close" || (open && what !== "open")) close()
    else show()
  }
  onOnChanged: if (!on) close()
  Connections {
    target: Hyprland
    function onRawEvent(e) {
      if (e.name === "workspacev2" && root.open) root.close()
      else if (e.name === "custom" && e.data.indexOf("nd hub") === 0) root.command(e.data.slice(7).trim())
      else if (e.name === "custom" && root.open && /^nd cross /.test(e.data)) root.close()
    }
  }
  property real shown: open ? 1 : 0
  Behavior on shown { NumberAnimation { duration: root.open ? 160 : 130; easing.type: Easing.OutQuad } }
  readonly property bool up: open || shown > 0.004
  onUpChanged: Quickshell.execDetached(["hyprctl", "eval", "if NodesBridge then NodesBridge.veil(" + up + ", 'hub') end"])

  // ── память: места панелей и вода ──
  readonly property var homes: ({ audio: [-777, -42], hydro: [-502, -455], rate: [222, -293], chrono: [201, -38], agents: [-190, -455], system: [510, -38], month: [-150, 104] })
  // все панели по порядку клавиш; которых нет в off, те на экране
  readonly property var names: ["chrono", "audio", "hydro", "rate", "agents", "system", "month"]
  readonly property var labels: ({ chrono: ndPal.tr("CHRONO", "ВРЕМЯ"), audio: ndPal.tr("AUDIO", "МУЗЫКА"), hydro: ndPal.tr("HYDRO", "ВОДА"), rate: ndPal.tr("RATE", "КУРС"),
    agents: ndPal.tr("AGENTS", "АГЕНТЫ"), system: ndPal.tr("SYSTEM", "СИСТЕМА"), month: ndPal.tr("CALENDAR", "КАЛЕНДАРЬ") })
  property var off: ["system", "month"]
  property bool picking: false
  function has(n) { return off.indexOf(n) < 0 && (n !== "hydro" || goal > 0) }
  function flip(n) { off = has(n) ? off.concat([n]) : off.filter(x => x !== n); save() }
  property var pos: ({})
  property var log: []             // стаканы за сегодня, мл
  property string day: ""
  FileView {
    id: memo
    path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/omarchy/nodes-hub.json"
    printErrors: false; blockLoading: true; atomicWrites: true
    onLoaded: { try { var o = JSON.parse(text()); root.pos = o.pos || {}; root.day = o.day || ""; root.log = o.log || []; if (Array.isArray(o.off)) root.off = o.off } catch (e) {} }
  }
  function save() { memo.setText(JSON.stringify({ pos: pos, off: off, day: day, log: log }) + "\n") }
  function today() { var d = Qt.formatDate(new Date(), "yyyy-MM-dd"); if (d !== day) { day = d; log = [] } }
  function place(name, x, y) { var o = Object.assign({}, pos); o[name] = [Math.round(x), Math.round(y)]; pos = o }
  function reset() { pos = {}; save() }
  readonly property int ml: log.reduce((s, x) => s + x, 0)
  readonly property int goal: Math.max(0, setting("ndWaterGoal", 2000))
  readonly property int glass: Math.max(50, setting("ndGlass", 250))
  signal poured()
  signal taken()
  function drink() { log = log.concat([glass]); save(); poured() }
  function undo() { if (!log.length) return; log = log.slice(0, -1); save(); taken() }

  // ── курс ──
  readonly property var pair: { var m = String(host.value("ndPair") || "USD RUB").toUpperCase().match(/[A-Z0-9]{2,10}/g) || []; return m.length > 1 ? m.slice(0, 2) : ["USD", "RUB"] }
  property var rate: ({})
  onPairChanged: { rate = {}; if (open) ask.restart() }
  Timer { id: ask; interval: 30; onTriggered: { rater.running = false; rater.running = true } }
  Timer { interval: 1800000; repeat: true; triggeredOnStart: true; running: root.open && root.has("rate"); onTriggered: ask.restart() }
  Process {
    id: rater
    command: [String(Qt.resolvedUrl("nodes/rate.py")).replace("file://", "")].concat(root.pair)
    stdout: StdioCollector { onStreamFinished: { try { root.rate = JSON.parse(text) } catch (e) {} } }
  }
  function money(v) {
    if (!v) return "--.--"
    if (v >= 1000) return String(Math.round(v)).replace(/\B(?=(\d{3})+$)/g, " ")
    return v.toFixed(v >= 1 ? 2 : v >= 0.01 ? 4 : 6)
  }
  readonly property var signs: ({ RUB: "₽", USD: "$", EUR: "€", GBP: "£", JPY: "¥", IDR: "RP", KZT: "₸", UAH: "₴", TRY: "₺", INR: "₹", KRW: "₩", GEL: "₾", BTC: "₿" })

  // ── музыка ──
  readonly property var player: host.trackPlayer || null
  readonly property bool song: player !== null && String(player.trackTitle || "") !== ""
  readonly property bool sounds: song && player.isPlaying
  NdSound { id: sound; wanted: root.open && root.sounds && root.has("audio") }
  property real at: 0
  function clockIn() { at = player ? Number(player.position) || 0 : 0 }
  Timer { interval: 500; repeat: true; triggeredOnStart: true; running: root.open && root.song; onTriggered: root.clockIn() }
  readonly property real len: player ? Number(player.length) || 0 : 0
  function mmss(s) { s = Math.max(0, Math.round(s)); return Math.floor(s / 60) + ":" + two(s % 60) }

  // ── лимиты агентов: записи, которые ведёт Omarchy (omarchy-agent-usage-update); устарели — обновить ──
  property var agents: []
  property bool asked: false
  Process {
    id: usage
    command: ["sh", "-c", 'd="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/agents/usage"\n'
      + 'r() { jq -c -s "[.[] | select((.limits | length) > 0) | {id, name, tier: .tierLabel, limits, at: .limitsFetchedAt, stale: .limitsStale}]" "$d"/*.json 2>/dev/null || echo "[]"; }\n'
      + 'r; if [ -z "$(find "$d" -name "*.json" -mmin -3 -print -quit 2>/dev/null)" ]; then omarchy-agent-usage-update --limits-only >/dev/null 2>&1; r; fi']
    stdout: SplitParser { onRead: line => { try { root.agents = root.tidy(JSON.parse(line)); root.asked = true } catch (e) {} } }
  }
  Timer { interval: 240000; repeat: true; triggeredOnStart: true; running: root.open && root.has("agents"); onTriggered: usage.running = true }
  function tidy(list) {
    list.forEach(a => {
      a.rows = (a.limits || []).filter(l => Number(l.percent) >= 0).map(l => {
        var s = String(l.label || "").toLowerCase(), h = s.match(/(\d+)\s*-?\s*h/), end = new Date(String(l.resetsAt || "")).getTime()
        var span = /month|30-day/.test(s) ? 30 : /week|7-day|seven/.test(s) ? 7 : 0
        return { p: Number(l.percent), end: isFinite(end) ? end : 0, tag: span ? span + ndPal.tr("D", "Д") : h ? h[1] + ndPal.tr("H", "Ч") : "KEY",
          full: span === 30 ? ndPal.tr("MONTH", "МЕСЯЦ") : span === 7 ? ndPal.tr("WEEK", "НЕДЕЛЯ") : h ? ndPal.tr("SESSION", "СЕССИЯ") : ndPal.tr("KEY", "КЛЮЧ") }
      }).slice(0, 2)
      a.top = a.rows.reduce((m, r) => !m || r.p > m.p ? r : m, null)
    })
    return list.filter(a => a.rows.length).sort((a, b) => b.top.p - a.top.p || (a.name < b.name ? -1 : 1)).slice(0, 5)
  }
  function used(r) { return r.end && r.end <= clock.date.getTime() ? 0 : Math.max(0, Math.min(1, r.p)) }   // окно лимита прошло — снова ноль
  function until(ms) {
    var m = Math.floor((ms - clock.date.getTime()) / 60000), h = Math.floor(m / 60), d = Math.floor(h / 24)
    if (m < 1) return ndPal.tr("NOW", "СЕЙЧАС")
    return d ? d + ndPal.tr("D ", " Д ") + h % 24 + ndPal.tr("H", " Ч") : h ? h + ndPal.tr("H ", " Ч ") + m % 60 + ndPal.tr("M", " М") : m + ndPal.tr("M", " М")
  }

  // ── система: процессор и память из /proc, раз в две секунды и только с панелью ──
  property var cpu: []            // последние доли занятого процессора, 0…1
  property var ram: ({ part: 0, used: 0, all: 0 })
  property var lastCpu: null
  property int boot: 0
  FileView { id: fStat; path: "/proc/stat"; printErrors: false
    onLoaded: {
      var f = text().split("\n")[0].trim().split(/\s+/).slice(1, 9).map(Number), all = f.reduce((s, x) => s + x, 0), idle = f[3] + f[4], w = root.lastCpu
      root.lastCpu = { all: all, idle: idle }
      if (w && all > w.all) root.cpu = root.cpu.concat([1 - (idle - w.idle) / (all - w.all)]).slice(-36)
    } }
  FileView { id: fMem; path: "/proc/meminfo"; printErrors: false
    onLoaded: { var t = text(), n = k => Number((t.match(new RegExp("^" + k + ":\\s+(\\d+)", "m")) || [0, 0])[1]) / 1048576, all = n("MemTotal"), free = n("MemAvailable"); root.ram = { part: all ? 1 - free / all : 0, used: all - free, all: all } } }
  FileView { id: fUp; path: "/proc/uptime"; printErrors: false; onLoaded: root.boot = parseInt(text()) || 0 }
  Timer { interval: 2000; repeat: true; triggeredOnStart: true; running: root.open && root.has("system"); onTriggered: { fStat.reload(); fMem.reload(); fUp.reload() } }
  readonly property var bat: UPower.displayDevice

  SystemClock { id: clock; precision: SystemClock.Seconds; enabled: root.up }
  FileView { id: load; path: "/proc/loadavg"; printErrors: false; property real n: 0; onLoaded: n = parseFloat(text()) || 0 }
  Timer { interval: 4000; repeat: true; triggeredOnStart: true; running: root.open; onTriggered: load.reload() }

  LazyLoader {
    active: root.on && root.up
    PanelWindow {
      id: win
      screen: root.screen || Quickshell.screens[0]
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      WlrLayershell.namespace: "omarchy-nodes-hub"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
      readonly property real halfW: width / 2 / root.k
      readonly property real halfH: height / 2 / root.k

      // часы движения: 30 кадров, пока ничего не происходит, 60 — пока льётся вода или панель в руке
      property real t: 0
      property real was: Date.now()
      Timer {
        interval: water.lively || win.held !== "" ? 16 : 33; repeat: true; running: root.up
        onTriggered: { var n = Date.now(); win.t += Math.min(0.1, (n - win.was) / 1000); win.was = n }
      }

      Rectangle {   // притушенный стол, как под центром
        anchors.fill: parent
        readonly property real a: Math.max(0.05, Math.min(1, root.setting("ndDim", 50) / 100))
        function ch(d, b) { return Math.max(0, Math.min(1, (d - b * (1 - a)) / a)) }
        color: Qt.rgba(ch(ndPal.dim.r, ndPal.bg.r), ch(ndPal.dim.g, ndPal.bg.g), ch(ndPal.dim.b, ndPal.bg.b), a)
        opacity: root.shown
      }
      Canvas {
        anchors.fill: parent; opacity: root.shown
        readonly property color ink: ndPal.faint
        onInkChanged: requestPaint()
        onPaint: {
          var g = getContext("2d"), s = root.u(96); g.reset(); g.fillStyle = ndPal.alpha(ink, 0.8)
          for (var x = s / 2; x < width; x += s) for (var y = s / 2; y < height; y += s) { var a = Math.round(x), b = Math.round(y); g.fillRect(a - 3, b, 7, 1); g.fillRect(a, b - 3, 1, 7) }
        }
      }

      // ── надписи по углам ──
      property real mx: width / 2
      property real my: height / 2
      property bool known: false
      Item {
        anchors.fill: parent; opacity: root.shown
        component Tag: NdT { cross: root; tech: true; size: 11.5; gap: 2; color: ndPal.sub }
        Tag { px: 28; cy: 30; text: String(Quickshell.env("USER") || "nodes").toUpperCase() + "//OS   " + (load.n > 3 ? "SYS.BUSY" : "SYS.IDLE") + "   " + root.two(clock.hours) + ":" + root.two(clock.minutes) + ":" + root.two(clock.seconds) }
        Tag { edge: win.width / root.k - 28; cy: 30; text: ndPal.tr("SHOW-OFF MODE // ESC", "РЕЖИМ УЗЛОВ // ESC") }
        Tag { px: 28; cy: win.height / root.k - 28; color: ndPal.faint
          text: ndPal.tr("E PANELS    W +" + root.glass + " ML    SHIFT+W UNDO    SHIFT+R LAYOUT    SPACE PAUSE    ESC CLOSE", "E  ПАНЕЛИ     W  +" + root.glass + " МЛ     SHIFT+W  ОТМЕНА     SHIFT+R  РАСКЛАДКА     ПРОБЕЛ  ПАУЗА     ESC  ЗАКРЫТЬ") }
        Tag { edge: win.width / root.k - 28; cy: win.height / root.k - 28; text: "X:" + String(Math.round(win.mx)).padStart(4, "0") + "  Y:" + String(Math.round(win.my)).padStart(4, "0") }
      }

      FocusScope {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: e => {
          var shift = (e.modifiers & Qt.ShiftModifier) !== 0
          if (e.modifiers & (Qt.MetaModifier | Qt.ControlModifier | Qt.AltModifier)) return
          // W и R — по месту клавиши: в русской раскладке те же
          if (e.key === Qt.Key_Escape) { if (root.picking) root.picking = false; else root.close() }
          else if (e.nativeScanCode === 26 || e.key === Qt.Key_E) root.picking = !root.picking
          else if (root.picking && e.nativeScanCode >= 10 && e.nativeScanCode < 10 + root.names.length) root.flip(root.names[e.nativeScanCode - 10])
          else if (e.nativeScanCode === 25 || e.key === Qt.Key_W) { if (root.goal > 0) shift ? root.undo() : root.drink() }
          else if ((e.nativeScanCode === 27 || e.key === Qt.Key_R) && shift) root.reset()
          else if (e.key === Qt.Key_Space) { if (root.player && root.player.canTogglePlaying) root.player.togglePlaying() }
          else return
          e.accepted = true
        }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: root.close() }

        Item {
          id: group
          x: Math.round(win.width / 2); y: Math.round(win.height / 2); width: 0; height: 0
          opacity: root.shown

          // ── линия от узла к панели ──
          component Port: Rectangle {
            width: root.u(9); height: width; color: ndPal.box; border { width: 1; color: ndPal.ink }
            Rectangle { anchors.centerIn: parent; width: root.u(3); height: width; color: ndPal.accent }
          }
          component Link: Item {
            id: link
            required property var to
            required property int order
            readonly property real px: to.nx + to.wide / 2
            readonly property real py: to.ny + to.tall / 2
            readonly property bool flat: Math.abs(px) > to.wide / 2 + 46
            readonly property int side: flat ? (px > 0 ? 1 : -1) : py > 0 ? 1 : -1
            readonly property real sx: flat ? side * 30 : 0
            readonly property real sy: flat ? 0 : side > 0 ? 62 : -30   // вниз — из-под подписи узла
            readonly property real ex: flat ? px - side * to.wide / 2 : px
            readonly property real ey: flat ? py : py - side * to.tall / 2
            // под прямыми углами, углы срезаны на 14
            readonly property var way: {
              var p = [Qt.point(root.u(sx), root.u(sy))], add = (x, y) => p.push(Qt.point(root.u(x), root.u(y)))
              if (flat) {
                var m = (sx + ex) / 2, dy = ey - sy, c = Math.min(14, Math.abs(dy) / 2, Math.abs(ex - sx) / 2), v = dy > 0 ? 1 : -1
                add(m - side * c, sy); add(m, sy + v * c); add(m, ey - v * c); add(m + side * c, ey)
              } else {
                var n = (sy + ey) / 2, dx = ex - sx, q = Math.min(14, Math.abs(dx) / 2, Math.abs(ey - sy) / 2), h = dx > 0 ? 1 : -1
                add(sx, n - side * q); add(sx + h * q, n); add(ex - h * q, n); add(ex, n + side * q)
              }
              add(ex, ey)
              return p
            }
            opacity: Math.max(0, to.r * 2 - 1); visible: to.visible
            Shape {
              preferredRendererType: Shape.CurveRenderer
              ShapePath { strokeColor: ndPal.sub; strokeWidth: 1; fillColor: "transparent"; strokeStyle: ShapePath.DashLine; dashPattern: [1, 3]; capStyle: ShapePath.FlatCap; PathPolyline { path: link.way } }
            }
            // искра; остановка у панели — короткая пауза
            PathInterpolator { id: run; path: Path { PathPolyline { path: link.way } } progress: Math.min(1, ((win.t / 2.6 + link.order * 0.27) % 1) * 1.12) }
            Rectangle { x: ndPal.snap(run.x - 2); y: ndPal.snap(run.y - 2); width: 4; height: 4; color: ndPal.accent }
            Port { x: ndPal.snap(root.u(link.ex) - width / 2); y: ndPal.snap(root.u(link.ey) - height / 2) }
          }

          // ── узел ──
          Item {
            id: core
            Repeater {
              model: [{ s: 46, c: ndPal.faint, v: -9 }, { s: 38, c: ndPal.accent, v: 14 }]
              Rectangle { required property var modelData; width: root.u(modelData.s); height: width; x: -width / 2; y: -width / 2; color: "transparent"; antialiasing: true; border { width: 1; color: modelData.c } rotation: 45 + win.t * modelData.v }
            }
            Rectangle { width: root.u(8 + 5 * sound.beat); height: width; x: -width / 2; y: -width / 2; color: ndPal.ink }
            HoverHandler { id: over; cursorShape: Qt.PointingHandCursor; margin: root.u(34) }
            TapHandler { margin: root.u(34); gesturePolicy: TapHandler.WithinBounds; onTapped: root.picking = !root.picking }
            NdT { cross: root; tech: true; cx: 0; cy: 48; size: 11.5; gap: 2; color: over.hovered || root.picking ? ndPal.accent : ndPal.sub; text: "HUB//" + String(Quickshell.env("USER") || "ND").replace(/[aeiouy]/gi, "").slice(0, 4).toUpperCase() + "-" + root.two(root.screen ? Math.max(0, Quickshell.screens.indexOf(root.screen)) : 0) }
          }

          // ── панель ──
          component Panel: Item {
            id: pan
            required property string name
            required property int order
            required property string title
            required property string no
            required property real wide
            required property real tall
            default property alias inner: body.data
            readonly property var home: root.pos[name] || root.homes[name]
            // место в пикселях видео, не дальше края экрана
            property real tx: Math.max(8 - win.halfW, Math.min(win.halfW - wide - 8, home[0]))
            property real ty: Math.max(8 - win.halfH, Math.min(win.halfH - tall - 8, home[1]))
            Behavior on tx { enabled: win.held !== pan.name; NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
            Behavior on ty { enabled: win.held !== pan.name; NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
            property real r: 0           // вылет из узла
            readonly property real nx: (tx + wide / 2) * r - wide / 2
            readonly property real ny: (ty + tall / 2) * r - tall / 2
            // убранная панель улетает обратно в узел
            readonly property bool want: root.has(name)
            property bool born: false
            visible: want || r > 0.02
            onWantChanged: if (born) { grow.stop(); fly.to = want ? 1 : 0; fly.restart() }
            NumberAnimation { id: fly; target: pan; property: "r"; duration: 420; easing.type: Easing.OutCubic }
            SequentialAnimation {
              id: grow
              PauseAnimation { duration: 60 + pan.order * 120 }
              NumberAnimation { target: pan; property: "r"; to: 1; duration: 520; easing.type: Easing.OutCubic }
            }
            x: ndPal.snap(root.u(nx)); y: ndPal.snap(root.u(ny)); width: Math.round(root.u(wide)); height: Math.round(root.u(tall))
            scale: 0.15 + 0.85 * r; opacity: Math.min(1, r * 1.6)
            z: win.held === name ? 9 : win.top === name ? 5 : 1
            property real lean: 0
            Behavior on lean { SpringAnimation { spring: 2.4; damping: 0.16; epsilon: 0.02 } }
            rotation: lean
            Component.onCompleted: { win.panels = win.panels.concat([pan]); born = true; if (want) grow.start() }
            NdBox { id: body; anchors.fill: parent; pal: ndPal; arm: root.u(12); thick: 2
              MouseArea {   // взять и нести
                id: grip
                anchors.fill: parent
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.ArrowCursor
                property real gx: 0
                property real gy: 0
                property real px: 0
                onPressed: e => { var p = mapToItem(group, e.x, e.y); gx = p.x / root.k - pan.tx; gy = p.y / root.k - pan.ty; px = p.x; win.held = pan.name; win.top = pan.name }
                onPositionChanged: e => {
                  var p = mapToItem(group, e.x, e.y), dx = (p.x - px) / root.k
                  px = p.x
                  root.place(pan.name, p.x / root.k - gx, p.y / root.k - gy)
                  pan.lean = Math.max(-6, Math.min(6, dx * 0.45)); pan.moved(dx)
                  calm.restart()
                }
                onReleased: { win.held = ""; pan.lean = 0; root.save() }
                onCanceled: { win.held = ""; pan.lean = 0 }
              }
              Timer { id: calm; interval: 70; onTriggered: { pan.lean = 0; pan.moved(0) } }
              Rectangle { id: lamp; x: root.u(14); y: root.u(15); width: root.u(6); height: width; color: ndPal.accent; opacity: Math.floor(win.t / 0.7 + pan.order * 0.5) % 2 ? 0.25 : 1 }
              NdDecode { cross: root; tech: true; px: 28; cy: 18; size: 12; gap: 1.8; wait: 200 + pan.order * 120; say: pan.title }
              NdT { cross: root; tech: true; edge: pan.wide - 16; cy: 18; size: 11; gap: 1.4; color: shut.containsMouse ? ndPal.accent : ndPal.faint; text: win.hot === pan || root.picking ? "×" : pan.no; font.pixelSize: root.fs(text === "×" ? 16 : 11) }
              MouseArea { id: shut; x: parent.width - width; width: root.u(40); height: root.u(32); hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.flip(pan.name) }
              Rectangle { x: root.u(14); y: Math.round(root.u(32)); width: parent.width - 2 * x; height: 1; color: ndPal.line }
            }
            signal moved(real dx)
          }
          Link { to: chrono; order: 0 }
          Link { to: audio; order: 1 }
          Link { to: hydro; order: 2 }
          Link { to: rate; order: 3 }
          Link { to: ai; order: 4 }
          Link { to: sys; order: 5 }
          Link { to: month; order: 6 }

          // ── CHRONO ──
          Panel {
            id: chrono
            name: "chrono"; order: 0; title: ndPal.tr("CHRONO", "ВРЕМЯ"); no: "N-01"; wide: 280; tall: 340
            Item {
              x: root.u(140); y: root.u(152)
              Rectangle { width: root.u(220); height: width; radius: width / 2; x: -radius; y: -radius; color: "transparent"; border { width: 1; color: ndPal.faint } antialiasing: true }
              Repeater {
                model: 60
                Rectangle {
                  required property int index
                  readonly property bool big: index % 5 === 0
                  width: big ? 2 : 1; height: root.u(big ? 9 : 3); x: -width / 2; y: -root.u(big ? 104 : 101); color: big ? ndPal.ink : ndPal.faint; antialiasing: true
                  transform: Rotation { origin { x: width / 2; y: root.u(big ? 104 : 101) } angle: index * 6 }
                }
              }
              component Hand: Rectangle {
                property real len: 60
                property real tail: 9
                property real turn: 0
                width: 2; height: root.u(len + tail); x: -width / 2; y: -root.u(len); antialiasing: true; color: ndPal.ink
                transform: Rotation { origin { x: 1; y: root.u(len) } angle: turn }
              }
              Hand { len: 56; turn: (clock.hours % 12) * 30 + clock.minutes / 2 }
              Hand { len: 88; turn: clock.minutes * 6 + clock.seconds / 10 }
              Hand { len: 98; tail: 16; width: 1; color: ndPal.accent; turn: clock.seconds * 6 }
              Rectangle { width: 4; height: 4; x: -2; y: -2; color: ndPal.accent }
            }
            NdDots { anchors.horizontalCenter: parent.horizontalCenter; y: ndPal.snap(root.u(274)); pitch: ndPal.snap(5 * root.k); dot: ndPal.snap(4 * root.k); advance: ndPal.snap(29 * root.k); on: ndPal.ink; off: ndPal.cell
              text: root.two(clock.hours) + (clock.seconds % 2 ? " " : ":") + root.two(clock.minutes) }
            NdT { cross: root; tech: true; cx: 140; cy: 320; size: 11.5; gap: 2; color: ndPal.sub
              text: clock.date.toLocaleDateString(ndPal.locale, "ddd").toUpperCase() + " " + Qt.formatDate(clock.date, "dd.MM.yyyy") + "  ·  " + root.two(clock.seconds) }
          }

          // ── AUDIO ──
          Panel {
            id: audio
            name: "audio"; order: 1; title: ndPal.tr("AUDIO // LIVE", "МУЗЫКА // LIVE"); no: "N-03"; wide: 400; tall: 300
            readonly property string art: root.song ? String(root.player.trackArtUrl || "") : ""
            NdTone { id: tint; art: audio.art; base: ndPal.accent; light: ndPal.light }
            Rectangle { x: root.u(16); y: root.u(42); width: root.u(104); height: width; color: ndPal.cell
              NdT { cross: root; tech: true; visible: audio.art === ""; cx: 52; cy: 52; size: 11; gap: 1.5; color: ndPal.faint; text: ndPal.tr("NO COVER", "НЕТ ОБЛОЖКИ"); w: 100 }
              Image { anchors.fill: parent; source: audio.art; sourceSize { width: 26; height: 26 } fillMode: Image.PreserveAspectCrop; smooth: false; asynchronous: true }
              MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (root.player && root.player.canTogglePlaying) root.player.togglePlaying() }
            }
            NdDecode { cross: root; px: 136; cy: 54; size: 15; w: 248; font.weight: Font.Medium; say: root.song ? String(root.player.trackTitle) : ndPal.tr("Nothing playing", "Ничего не играет") }
            NdT { cross: root; px: 136; cy: 77; size: 12; w: 248; color: ndPal.sub; text: root.song ? String(root.player.trackArtist || root.player.identity || "") : "" }
            NdT { cross: root; px: 136; cy: 95; size: 11; w: 248; color: ndPal.faint; text: root.song ? String(root.player.trackAlbum || "") : "" }
            Repeater {
              model: 23
              Rectangle { required property int index; x: ndPal.snap(root.u(136 + index * 10.8)); y: ndPal.snap(root.u(115)); width: ndPal.snap(root.u(8.6)); height: ndPal.snap(root.u(4))
                color: root.len > 0 && index < Math.max(root.at > 0 ? 1 : 0, Math.round(root.at / root.len * 23)) ? tint.tone : ndPal.line }
            }
            MouseArea { x: root.u(136); y: root.u(108); width: root.u(248); height: root.u(18); enabled: root.player !== null && root.player.canSeek && root.len > 0; cursorShape: Qt.PointingHandCursor
              onClicked: e => { root.player.position = root.len * Math.min(0.99, e.x / width); Qt.callLater(root.clockIn) } }
            NdT { cross: root; tech: true; visible: root.song; px: 136; cy: 134; size: 11.5; gap: 1.2; color: ndPal.sub; text: root.mmss(root.at) + "  /  " + (root.len > 0 ? root.mmss(root.len) : "--:--") }
            Item {
              id: spec
              x: root.u(16); y: root.u(162); width: root.u(368); height: rowsN * step
              readonly property int rowsN: 14
              readonly property real step: ndPal.snap(root.u(8))
              readonly property real gapW: ndPal.snap(root.u(10.3))
              Repeater {
                model: 36
                Rectangle { required property int index; readonly property int lit: Math.max(root.sounds ? 1 : 0, Math.round((sound.levels[index] || 0) * spec.rowsN)); x: ndPal.snap(index * spec.width / 36); width: ndPal.snap(root.u(7)); height: lit * spec.step; y: spec.height - height; color: tint.tone }
              }
              Repeater { model: spec.rowsN; Rectangle { required property int index; y: index * spec.step; width: spec.width; height: ndPal.snap(root.u(2.4)); color: ndPal.box } }
              Repeater { model: root.sounds ? 0 : 36; Rectangle { required property int index; x: ndPal.snap(index * spec.width / 36); y: spec.height - ndPal.snap(root.u(2)); width: ndPal.snap(root.u(7)); height: ndPal.snap(root.u(2)); color: ndPal.line } }
            }
          }

          // ── HYDRO ──
          Panel {
            id: hydro
            name: "hydro"; order: 2; title: ndPal.tr("HYDRO", "ВОДА"); no: "N-07"; wide: 300; tall: 380
            onMoved: dx => water.tip = Math.max(-0.22, Math.min(0.22, -dx * 0.02))
            readonly property bool done: root.ml >= root.goal
            NdT { cross: root; tech: true; px: 16; cy: 52; size: 11; gap: 1.2; w: 146; color: hydro.done ? ndPal.accent : ndPal.sub
              readonly property int n: Math.ceil((root.goal - root.ml) / root.glass)
              text: (hydro.done ? ndPal.tr("GOAL REACHED", "НОРМА ВЫПИТА") : ndPal.ru ? "ЕЩЁ " + ndPal.count(n, [], ["стакан", "стакана", "стаканов"]) : ndPal.count(n, ["glass to go", "glasses to go"], [])).toUpperCase() }
            component Key: Rectangle {
              id: btn
              property string label: ""
              property color ink: ndPal.sub
              signal tap()
              y: Math.round(root.u(42)); height: Math.round(root.u(21)); color: hot.containsMouse ? ink : "transparent"; border { width: 1; color: ink }
              Text { anchors.centerIn: parent; text: btn.label; color: hot.containsMouse ? ndPal.inv : btn.ink; font { family: /[А-Яа-я]/.test(text) ? ndPal.font : ndPal.tech; pixelSize: root.fs(11.5); letterSpacing: root.u(1) } }
              MouseArea { id: hot; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: btn.tap() }
            }
            Key { x: Math.round(root.u(166)); width: Math.round(root.u(28)); label: "↶"; ink: root.log.length ? ndPal.sub : ndPal.line; onTap: root.undo() }
            Key { x: Math.round(root.u(200)); width: Math.round(root.u(84)); label: "+ " + root.glass + ndPal.tr(" ML", " МЛ"); ink: ndPal.accent; onTap: root.drink() }
            // отметки уровня: видны, пока вода ниже них
            Repeater {
              model: root.goal > 0 ? Math.min(20, Math.floor(root.goal / 500)) : 0
              Item {
                required property int index
                readonly property int mark: root.goal - index * 500
                readonly property real yy: water.y + (water.rowOf(mark)) * water.step
                visible: root.ml < mark - root.goal * 0.03; y: ndPal.snap(yy)
                Rectangle { x: root.u(272); width: root.u(12); height: 1; color: ndPal.faint }
                NdT { cross: root; tech: true; edge: 266; cy: 0; size: 11; color: ndPal.faint; text: String(mark / 1000) + ndPal.tr(" L", " Л") }
              }
            }
            ShaderEffect {
              id: water
              readonly property real step: ndPal.snap(root.u(6))
              x: Math.round((parent.width - width) / 2); y: Math.round(root.u(84)); width: cols * step; height: rows * step
              readonly property real cols: Math.floor(root.u(270) / step)
              readonly property real rows: Math.floor(root.u(286) / step)
              readonly property real full: ndPal.snap(root.u(4)) / step
              readonly property real t: win.t
              readonly property color ink: ndPal.ink
              function rowOf(ml) { return 6 + (rows - 6) * (1 - Math.min(1.06, ml / Math.max(1, root.goal))) }
              property real level: rowOf(root.ml)
              Behavior on level { NumberAnimation { duration: 1100; easing.type: Easing.InOutQuad } }
              property real amp: 0.7
              property real tip: 0
              Behavior on tip { SpringAnimation { spring: 1.6; damping: 0.09; epsilon: 0.0005 } }
              property real at: 32
              property real pour: 0
              property real since: -1
              readonly property real fall: since < 0 ? -1 : t - since
              readonly property bool lively: splash.running || Math.abs(tip) > 0.004
              // целые числа шейдер читает неверно: всё, что ему, — real
              fragmentShader: Qt.resolvedUrl("shaders/ndwater.frag.qsb")
              SequentialAnimation {
                id: splash
                ScriptAction { script: { water.at = Math.floor(water.cols * (0.25 + Math.random() * 0.55)); water.since = water.t } }
                PauseAnimation { duration: 260 }
                ParallelAnimation {
                  NumberAnimation { target: water; property: "pour"; to: 1; duration: 260; easing.type: Easing.OutCubic }
                  NumberAnimation { target: water; property: "amp"; to: 2.6; duration: 420; easing.type: Easing.OutQuad }
                }
                PauseAnimation { duration: 520 }
                NumberAnimation { target: water; property: "pour"; to: 0; duration: 420; easing.type: Easing.OutBack }
                ScriptAction { script: water.since = -1 }
                NumberAnimation { target: water; property: "amp"; to: 0.7; duration: 2200; easing.type: Easing.OutCubic }
              }
              Connections {
                target: root
                function onPoured() { splash.restart() }
                function onTaken() { water.tip = 0.12; settle.restart() }
              }
              Timer { id: settle; interval: 90; onTriggered: water.tip = 0 }
              // та же волна, что в шейдере
              function surface(c) { return level + (c - cols / 2) * tip + amp * (Math.sin(c * 0.31 + t * 1.9) * 0.6 + Math.sin(c * 0.13 - t * 1.25) * 0.4) }
              // число плывёт по поверхности, каждая цифра — на своей волне
              Repeater {
                model: ((root.ml / 1000).toFixed(2) + ndPal.tr("L", "Л")).split("")
                Text {
                  required property string modelData
                  required property int index
                  readonly property bool unit: index === 4 && root.ml < 10000 || index === 5
                  readonly property real col: 3 + index * 24 * root.k / water.step
                  x: root.u(8 + index * 24 + (unit ? 5 : 0)); y: water.surface(col) * water.step - root.u(unit ? 21 : 46)
                  rotation: Math.atan(water.surface(col + 1.5) - water.surface(col - 1.5)) / 3 * 57
                  text: modelData; color: unit ? ndPal.sub : ndPal.ink; style: Text.Outline; styleColor: ndPal.box
                  font { family: unit && ndPal.ru ? ndPal.font : ndPal.tech; pixelSize: root.u(unit ? 17 : 46) }
                }
              }
            }
          }

          // ── AGENTS: сколько лимита занято; крупно — тот, что ближе всех к концу ──
          component Cells: Item {   // шкала из клеток
            id: bar
            property real part: 0
            property int n: 12
            property real step: 8
            property color tone: part >= 0.95 ? ndPal.alert : part >= 0.8 ? ndPal.accent : ndPal.ink
            width: n * root.u(step); height: ndPal.snap(root.u(6))
            Repeater {
              model: bar.n
              Rectangle { required property int index; x: ndPal.snap(index * root.u(bar.step)); width: ndPal.snap(root.u(bar.step - 2)); height: bar.height; color: index < Math.ceil(bar.part * bar.n - 0.02) ? bar.tone : ndPal.line }
            }
          }
          Panel {
            id: ai
            readonly property var first: root.agents[0] || null
            readonly property real p: first ? root.used(first.top) : 0
            name: "agents"; order: 4; title: ndPal.tr("AGENTS // LIMITS", "АГЕНТЫ // ЛИМИТЫ"); no: "N-02"; wide: 380; tall: first ? 132 + root.agents.length * 40 : 96
            NdT { cross: root; visible: ai.first === null; px: 16; cy: 64; size: 13; w: 348; color: ndPal.sub; text: root.asked ? ndPal.tr("No agent reports its limits", "Ни один агент не сообщает лимиты") : ndPal.tr("Reading…", "Читаю…") }
            Item {
              anchors.fill: parent; visible: ai.first !== null
              NdDots { x: ndPal.snap(root.u(16)); y: ndPal.snap(root.u(50)); pitch: ndPal.snap(7 * root.k); dot: ndPal.snap(5.6 * root.k); advance: ndPal.snap(41 * root.k)
                on: ai.p >= 0.95 ? ndPal.alert : ai.p >= 0.8 ? ndPal.accent : ndPal.ink; off: ndPal.cell; text: String(Math.round(ai.p * 100)).padStart(2, "0") + "%" }
              NdT { cross: root; edge: 364; cy: 58; size: 15; font.weight: Font.Medium; text: ai.first ? ai.first.name : "" }
              NdT { cross: root; tech: true; edge: 364; cy: 78; size: 11.5; gap: 1.2; color: ndPal.sub; text: ai.first ? ai.first.top.full + (ai.first.tier ? "  ·  " + String(ai.first.tier).toUpperCase() : "") : "" }
              NdT { cross: root; tech: true; edge: 364; cy: 95; size: 11.5; gap: 1.2; color: ndPal.accent; text: ai.first && ai.first.top.end ? ndPal.tr("RESET IN ", "СБРОС ЧЕРЕЗ ") + root.until(ai.first.top.end) : "" }
              Repeater {
                model: root.agents
                Item {
                  id: agent
                  required property var modelData
                  required property int index
                  y: Math.round(root.u(118 + index * 40)); width: parent.width; height: Math.round(root.u(40))
                  Rectangle { x: root.u(14); width: parent.width - 2 * x; height: 1; color: ndPal.line }
                  NdT { cross: root; px: 16; cy: 21; size: 13; w: 96; color: agent.modelData.top.p > 0 ? ndPal.ink : ndPal.sub; text: agent.modelData.name }
                  Repeater {
                    model: agent.modelData.rows
                    Item {
                      id: lim
                      required property var modelData
                      required property int index
                      readonly property real p: root.used(modelData)
                      x: root.u(118 + index * 130); width: root.u(116); height: parent.height
                      NdT { cross: root; tech: true; px: 0; cy: 14; size: 11; gap: 1; color: ndPal.faint; text: lim.modelData.tag }
                      NdT { cross: root; tech: true; edge: 114; cy: 14; size: 11.5; color: lim.p >= 0.8 ? ndPal.accent : ndPal.sub; text: Math.round(lim.p * 100) + "%" }
                      Cells { y: ndPal.snap(root.u(25)); n: 15; step: 7.75; part: lim.p }
                    }
                  }
                }
              }
            }
          }

          // ── SYSTEM ──
          Panel {
            id: sys
            name: "system"; order: 5; title: ndPal.tr("SYSTEM", "СИСТЕМА"); no: "N-04"; wide: 290; tall: 250
            readonly property real load: root.cpu.length ? root.cpu[root.cpu.length - 1] : 0
            Item {
              id: graph
              x: root.u(16); y: root.u(46); width: root.u(258); height: 10 * step
              readonly property real step: ndPal.snap(root.u(7))
              Repeater { model: 36; Rectangle { required property int index; readonly property var v: root.cpu[root.cpu.length - 36 + index]; x: ndPal.snap(index * graph.width / 36); width: ndPal.snap(root.u(5)); height: v === undefined ? ndPal.snap(root.u(2)) : Math.max(1, Math.round(v * 10)) * graph.step; y: graph.height - height; color: v === undefined ? ndPal.line : index === 35 ? ndPal.accent : ndPal.sub } }
              Repeater { model: 10; Rectangle { required property int index; y: index * graph.step; width: graph.width; height: ndPal.snap(root.u(2)); color: ndPal.box } }
            }
            component Gauge: Item {
              id: gauge
              property string label: ""
              property string say: ""
              property real part: 0
              property bool low: false
              x: root.u(16); width: root.u(258); height: root.u(34)
              NdT { cross: root; tech: true; px: 0; cy: 8; size: 11; gap: 1.2; color: ndPal.faint; text: gauge.label }
              NdT { cross: root; tech: true; edge: 258; cy: 8; size: 12; color: ndPal.ink; text: gauge.say }
              Cells { y: ndPal.snap(root.u(18)); n: 26; step: 9.95; part: gauge.part; tone: gauge.low ? ndPal.alert : ndPal.ink }
            }
            Gauge { y: root.u(126); label: ndPal.tr("CPU", "ПРОЦЕССОР"); part: sys.load; low: sys.load > 0.95; say: Math.round(sys.load * 100) + "%" }
            Gauge { y: root.u(162); label: ndPal.tr("MEMORY", "ПАМЯТЬ"); part: root.ram.part; low: root.ram.part > 0.92; say: root.ram.used.toFixed(1) + " / " + root.ram.all.toFixed(1) + ndPal.tr(" GB", " ГБ") }
            Gauge { y: root.u(198); visible: root.bat !== null && root.bat.isLaptopBattery; label: ndPal.tr("BATTERY", "ЗАРЯД"); part: visible ? root.bat.percentage : 0; low: part < 0.15
              say: visible ? (root.bat.changeRate > 0.05 ? root.bat.changeRate.toFixed(1) + ndPal.tr(" W  ·  ", " ВТ  ·  ") : "") + Math.round(root.bat.percentage * 100) + "%" : "" }
            NdT { cross: root; tech: true; px: 16; cy: 236; size: 11; gap: 1; color: ndPal.faint; text: ndPal.tr("UP ", "РАБОТАЕТ ") + (root.boot >= 86400 ? Math.floor(root.boot / 86400) + ndPal.tr("D ", " Д ") : "") + root.two(Math.floor(root.boot / 3600) % 24) + ":" + root.two(Math.floor(root.boot / 60) % 60) }
          }

          // ── CALENDAR ──
          Panel {
            id: month
            name: "month"; order: 6; title: root.labels.month; no: "N-05"; wide: 300; tall: 268
            readonly property date now: clock.date
            readonly property int year: now.getFullYear()
            readonly property int mon: now.getMonth()
            readonly property int day: now.getDate()
            readonly property int lead: (new Date(year, mon, 1).getDay() + 6) % 7
            readonly property int days: new Date(year, mon + 1, 0).getDate()
            NdT { cross: root; tech: true; cx: 150; cy: 52; size: 12; gap: 2; text: ndPal.locale.standaloneMonthName(month.mon).toUpperCase() + " " + month.year }
            Repeater { model: 7; NdT { required property int index; cross: root; tech: true; cx: 33 + index * 39; cy: 78; size: 11; color: ndPal.faint; text: ndPal.locale.dayName((index + 1) % 7, Locale.ShortFormat).toUpperCase() } }
            Repeater {
              model: month.days
              Item {
                id: d
                required property int index
                readonly property int at: index + month.lead
                readonly property bool now: index + 1 === month.day
                x: root.u(33 + at % 7 * 39); y: root.u(104 + Math.floor(at / 7) * 28)
                Rectangle { visible: d.now; width: ndPal.snap(root.u(30)); height: ndPal.snap(root.u(22)); x: -width / 2; y: -height / 2; color: ndPal.accent }
                NdT { cross: root; tech: true; cx: 0; cy: 0; size: 13; color: d.now ? ndPal.inv : index + 1 < month.day ? ndPal.faint : d.at % 7 > 4 ? ndPal.sub : ndPal.ink; text: String(d.index + 1) }
              }
            }
          }

          // ── список панелей: E или щелчок по узлу ──
          NdBox {
            id: list
            pal: ndPal; arm: root.u(12); z: 20
            visible: opacity > 0.01; opacity: root.picking ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 140 } }
            readonly property real row: Math.round(root.u(30))
            width: Math.round(root.u(208)); height: Math.round(root.u(40)) + row * root.names.length + Math.round(root.u(10))
            x: -Math.round(root.u(366)); y: Math.round(root.u(104))
            MouseArea { anchors.fill: parent }
            NdT { cross: root; tech: true; px: 16; cy: 20; size: 12; gap: 1.8; text: ndPal.tr("PANELS", "ПАНЕЛИ") }
            NdT { cross: root; tech: true; edge: 192; cy: 20; size: 11; gap: 1; color: ndPal.faint; text: "1–7" }
            Repeater {
              model: root.names
              Rectangle {
                id: item
                required property string modelData
                required property int index
                readonly property bool on: root.has(modelData)
                x: root.u(6); y: Math.round(root.u(38)) + index * list.row; width: list.width - 2 * x; height: list.row; color: touch.containsMouse ? ndPal.line : "transparent"
                NdT { cross: root; tech: true; px: 10; cy: 15; size: 12; color: ndPal.faint; text: String(item.index + 1) }
                Rectangle { x: ndPal.snap(root.u(32)); y: ndPal.snap((parent.height - height) / 2); width: ndPal.snap(root.u(11)); height: width; color: item.on ? ndPal.accent : "transparent"; border { width: 1; color: item.on ? ndPal.accent : ndPal.sub } }
                NdT { cross: root; tech: true; px: 56; cy: 15; size: 12.5; gap: 1.4; color: item.on ? ndPal.ink : ndPal.sub; text: root.labels[item.modelData] }
                MouseArea { id: touch; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.flip(item.modelData) }
              }
            }
          }

          // ── курс ──
          Panel {
            id: rate
            name: "rate"; order: 3; title: root.pair.join(" // "); no: "N-06"; wide: 300; tall: 132
            readonly property var r_: root.rate
            readonly property real diff: r_.rate && r_.prev ? (r_.rate / r_.prev - 1) * 100 : 0
            readonly property string mark: root.signs[root.pair[1]] || root.pair[1]
            NdT { id: sign; cross: root; px: 16; cy: 70; size: 13; tech: !/[^A-Z0-9$€£¥]/.test(text); color: ndPal.sub; text: rate.mark }
            NdDots {
              id: digits
              readonly property real fit: Math.min(1, (root.u(276) - x) / (Math.max(1, text.length) * 31.6 * root.k))
              x: Math.max(ndPal.snap(root.u(42)), sign.x + sign.width + root.u(8)); y: ndPal.snap(root.u(42) + (1 - fit) * root.u(18))
              pitch: ndPal.snap(5.5 * root.k * fit); dot: ndPal.snap(4.5 * root.k * fit); advance: ndPal.snap(31.6 * root.k * fit)
              on: ndPal.ink; off: ndPal.cell; text: root.money(rate.r_.rate)
            }
            NdT { cross: root; tech: true; px: 16; cy: 95; size: 12; gap: 1; color: rate.r_.prev ? ndPal.accent : ndPal.sub
              text: rate.r_.error ? (rate.r_.error === "pair" ? ndPal.tr("UNKNOWN PAIR", "НЕТ ТАКОЙ ПАРЫ") : ndPal.tr("NO CONNECTION", "НЕТ СЕТИ")) : rate.r_.prev ? (rate.diff < 0 ? "▼ " : "▲ +") + rate.diff.toFixed(2) + "%" : "" }
            NdT { cross: root; tech: true; px: 16; cy: 113; size: 11; gap: 1; color: ndPal.faint
              text: rate.r_.at ? ndPal.tr("UPDATED ", "ОБНОВЛЕНО ") + Qt.formatDateTime(new Date(rate.r_.at * 1000), "dd.MM hh:mm") + "  //  1 " + root.pair[0] : "" }
          }
        }

        // ── рамка: квадрат за курсором, над панелью — вокруг неё ──
        Rectangle {
          id: ring
          readonly property var over: win.held !== "" ? win.panels.find(p => p.name === win.held) : win.hot
          readonly property real sq: Math.round(root.u(70))
          x: over ? group.x + over.x - root.u(6) : ndPal.snap(win.mx - sq / 2); y: over ? group.y + over.y - root.u(6) : ndPal.snap(win.my - sq / 2)
          width: over ? over.width + root.u(12) : sq; height: over ? over.height + root.u(12) : sq
          visible: win.known; color: "transparent"; border { width: 2; color: ndPal.ink }
          opacity: root.shown
          Behavior on x { enabled: win.held === ""; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
          Behavior on y { enabled: win.held === ""; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
          Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
          Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        }
        HoverHandler {
          property bool first: true
          onPointChanged: {
            var p = point.position
            if (first) { first = false; win.mx = p.x; win.my = p.y; return }   // окно появилось под стоящей мышью
            if (p.x === win.mx && p.y === win.my) return
            win.mx = p.x; win.my = p.y; win.known = true
            var x = p.x - group.x, y = p.y - group.y, best = null
            win.panels.forEach(q => { if (q.visible && x >= q.x && y >= q.y && x <= q.x + q.width && y <= q.y + q.height && (!best || q.z > best.z)) best = q })
            win.hot = best
          }
        }
      }
      property var panels: []
      property var hot: null
      property string held: ""
      property string top: ""
    }
  }
}
