import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import Quickshell.Wayland

// Центр Nodes (Super+Space): часы с батареей и пингом, от них — стрелками или hjkl — микшер (влево), уведомления
// (вправо), музыка с треем (вверх), система (вниз); Enter на часах раскрывает все четыре крестом. Рамка фокуса
// перелетает между частями, а без неё ходит за мышью квадратом. С мышью панели плывут от курсора и чуть наклоняются,
// с клавиатуры стоят ровно. Стол под ними размыт и притушен.
// Открывают события Hyprland «nd cross toggle|open|close|all|<сторона>» (клавиши — keys.lua темы) и IPC `widgets cross`;
// жест — «nd pull start | <dx> <dy> | end»: за пальцами идёт сначала сам центр, затем панель, в чью сторону повели.
// Работает с любым райсом: цвета — из темы (NdPal), своё у Nodes — эмодзи у курсора, «Игра», таймер, окна режима узлов.
// Начать печатать — часы сменяет лаунчер (NdApps); так же вместо них открываются буфер обмена (NdClip) и обзор столов
// (NdOver), таймер (NdTime), заметка (NdNote), дашборд (NdDash), плеер (NdPlay) и меню выключения (NdPower): «nd cross
// apps|clip|over|timer|note|dash|play|power». Страница сама разбирает клавиши (key), а рамка, мышь и размытие — здесь.
// Размеры — пиксели видео 1920×1080 от его середины; панели — NdMusic, NdMixer, NdInbox, NdSystem (у каждой cells —
// места, куда встаёт фокус: x y w h pad, act, alt, wheel, side, pull; mouse — только для мыши).
Scope {
  id: root
  required property var host
  readonly property bool ndRice: host.rice === "nodes"     // свой райс: рядом мост и остальные окна Nodes
  readonly property var pal: ndPal
  NdPal { id: ndPal }

  property bool open: false
  property bool all: false
  property string side: ""
  property string focusId: "clock"
  property bool byMouse: false
  property var screen: null
  readonly property real k: screen ? ndPal.scale(screen.width, screen.height) : 0.88
  function u(v) { return v * k }
  function fs(v) { return Math.max(11, v * k) }
  function setting(key, def) { var v = Number(host.value(key)); return isNaN(v) ? def : v }

  readonly property var sides: ({
    music: { x: -210, y: -323, w: 420, h: 162, dx: 0, dy: -1, home: "down" }, mixer: { x: -656, y: -270, w: 420, h: 420, dx: -1, dy: 0, home: "right" },
    inbox: { x: 236, y: -270, w: 420, h: 420, dx: 1, dy: 0, home: "left" }, system: { x: -210, y: 41, w: 420, h: 412, dx: 0, dy: 1, home: "up" }
  })
  readonly property var ways: ({ up: "music", left: "mixer", right: "inbox", down: "system" })

  SurfState { id: state_; live: root.open }
  readonly property int tray: SystemTray.items.values.length   // слушаем трей всегда: программы отмечаются в нём при запуске
  readonly property alias st: state_

  // ── открыть и закрыть ──
  function show() {
    if (!open && !pulling) screen = host.focusedScreen
    if (!open) { byMouse = false; focusId = "clock"; all = false; side = ""; page = "clock"; from = ""; under = false; bare = false }
    if (!open) snd.play("menu")
    open = true
  }
  NdSnd { id: snd; wanted: root.host.flag("ndSounds") }
  onSpotChanged: if (open && !byMouse) snd.play("tick")
  function close() { handing = false; if (open) { snd.play("close"); open = false; shutMenus() } }
  function shutMenus() { for (var n in parts) if (parts[n] && parts[n].closeMenu) parts[n].closeMenu() }

  // ── передача в меню Omarchy («>», «?», «!», «/» в лаунчере) ──
  // Меню — другое окно, и поле у него стоит на месте поля лаунчера (NdView: from = "centre"). Притемнение и размытие всё это
  // время держит центр (under): две тени разом гасили стол, а смена одной на другую мигала. Меню рисует только своё
  // дерево; «nd menu in» — оно на экране, наше поле под ним можно убрать (bare), «nd menu out» — оно гаснет, гаснем вместе.
  // У остальных райсов вид меню свой: центр просто гаснет, когда оно появилось.
  property bool handing: false
  property bool under: false
  property bool bare: false
  Timer { id: strip; interval: 1; onTriggered: root.bare = root.under }
  property string sent: ""          // что уже отдано меню, skip — сколько знаков строки поиска туда не входит
  property int skip: 0
  function toMenu(filter, drop) {
    if (handing) return
    var settled = !byMouse
    handing = true; skip = drop; byMouse = false; focusId = "page"
    wait.interval = !settled ? 200 : paper && paper.rising ? 25 : 1      // поле доезжает (остальное займёт открытие меню), панели возвращаются из-под курсора
    wait.restart(); lost.restart()
  }
  function typed() { return paper && paper.query !== undefined ? paper.query.slice(skip) : "" }
  Timer {
    id: wait
    onTriggered: if (root.handing) {
      root.sent = root.typed()
      var p = { menu: "root", filter: root.sent }
      if (root.ndRice) p.from = "centre"
      Quickshell.execDetached(["omarchy-shell", "shell", "summon", "omarchy.menu", JSON.stringify(p)])
    }
  }
  Timer { id: lost; interval: 1500; onTriggered: if (root.handing) root.close() }
  function late() {                   // допечатанное, пока меню открывалось и забирало клавиатуру
    var more = typed()
    if (more.length > sent.length && more.indexOf(sent) === 0) Quickshell.execDetached(["omarchy-shell", "shell", "call", "omarchy.menu", "more", more.slice(sent.length)])
    sent = more
  }
  function menuCame() {
    late()
    handing = false
    if (ndRice) under = true
    else open = false
  }
  function menuEvent(what) {
    if (what === "in" && handing && ndRice) menuCame()      // окно меню бывает готово заранее (NdView.warm), и openlayer не придёт
    if (!under) return
    if (what === "in") strip.restart()
    else if (what === "out") close()
  }
  // меню выключения: у Nodes — страница центра, у остальных — своё
  function leave() { if (host.value("powerStyle") === "nodes") turn("power"); else { close(); Quickshell.execDetached(["omarchy-shell", "widgets", "openPower"]) } }
  // обзор столов: у Nodes — страница центра, у остальных — свой
  function overview(text) { if (host.value("overviewStyle") === "nodes") turn("over", text); else { close(); Quickshell.execDetached(["omarchy-shell", "widgets", "toggleOverview"]) } }

  // ── страницы вместо часов: лаунчер, буфер обмена, обзор столов ──
  property string page: "clock"
  property string from: ""            // «clock» — страницу открыли с часов: Esc вернёт к ним
  property var paper: null            // открытая страница
  readonly property bool face_: page === "clock"
  readonly property var papers: ({ apps: true, clip: true, over: true, timer: true, note: true, dash: true, play: true, power: true })
  function turn(name, text) {
    var was = open
    show()
    from = was && page !== name ? (page === "clock" ? "clock" : from) : was ? from : ""
    all = false; side = ""; shutMenus()
    page = name
    if (paper) paper.begin(text || "")
    else seed = text || ""
    if (!byMouse) focusId = "page"
  }
  property string seed: ""
  function byKeys() { byMouse = false; focusId = "page" }
  function more(page) { close(); host.openPage(page) }   // страница панели настроек (sheet/SysShared.qml)
  function keysBack() { keys.forceActiveFocus() }   // страница с полями ввода вернула клавиатуру
  function toClock() { page = "clock"; from = ""; if (!byMouse) focusId = "clock" }
  // флаги хозяина (overviewOpen, dashboardOpen, playerOpen, powerOpen — клавиши, жесты, IPC) всегда говорят правду, как бы
  // страницу ни открыли; обратную сторону ведёт Widgets.qml (ndPage)
  readonly property string upPage: open ? page : ""
  onUpPageChanged: host.ndSync(upPage)
  function command(what) {
    if (under && open) {               // клавиша центра, пока открыто меню: закрыть его, и мы погаснем вместе с ним
      Quickshell.execDetached(["omarchy-shell", "shell", "hide", "omarchy.menu"])
      if (what === "" || what === "toggle" || what === "close") return
      under = false; bare = false
    }
    if (what === "timer" && host.ndTimer && host.ndTimer.ringing) { host.ndTimer.stop(); return }
    if (what === "close") close()
    else if (papers[what]) { if (open && page === what) close(); else turn(what, "") }
    else if (!face_ && open && what !== "") { if (what === "toggle") close(); else { toClock(); command(what) } }
    else if (what === "toggle" || what === "") { if (open) close(); else show() }
    else if (what === "open") show()
    else if (what === "all") { if (open && all) close(); else { show(); all = true } }
    else if (sides[what]) { if (open && side === what && !all) close(); else { show(); go(what) } }
  }
  Connections {
    target: Hyprland
    function onRawEvent(e) {
      if (e.name === "workspacev2") { if (root.open && !root.under) root.close(); return }
      if (e.name === "closelayer") { if (root.under && e.data === "omarchy-menu") root.menuEvent("out"); return }
      if (e.name === "openlayer") { if (root.handing && e.data === "omarchy-menu") root.menuCame(); return }
      if (e.name !== "custom") return
      if (e.data.indexOf("nd menu ") === 0) root.menuEvent(e.data.slice(8).trim())
      else if (e.data.indexOf("nd cross") === 0) root.command(e.data.slice(9).trim())
      else if (e.data.indexOf("nd pull ") === 0) root.pull(e.data.split(" ").slice(2))
    }
  }
  // размытие под центром включает мост и сам возвращает прежние настройки
  readonly property bool up: open || pulling || shown > 0.004
  readonly property string veilFile: decodeURIComponent(String(Qt.resolvedUrl("nodes/veil.lua")).replace("file://", ""))
  onUpChanged: Quickshell.execDetached(["hyprctl", "eval", "if NodesBridge then NodesBridge.veil(" + up + ") else dofile('" + veilFile + "')(" + up + ") end"])

  // cliphist не хранит время: отмечаем его сами, когда меняется база (сам файл не читаем — он бывает в сотни мегабайт)
  FileView {
    path: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/cliphist/db"
    preload: false; watchChanges: true; printErrors: false
    onFileChanged: marks.restart()
  }
  Timer { id: marks; interval: 400; onTriggered: if (!marker.running) marker.running = true }
  Process { id: marker; command: [String(Qt.resolvedUrl("nodes/clips.py")).replace("file://", ""), "mark"] }

  // ── жест ──
  property bool pulling: false
  property bool gliding: false      // пальцы на тачпаде: места идут за ними без анимации
  property real pullK: 0
  property string pullSide: ""
  property real pullP: 0
  property real gx: 0
  property real gy: 0
  property real used: 0
  function pull(f) {
    if (f[0] === "start") {
      if (!open) { page = "clock"; from = ""; screen = host.focusedScreen; byMouse = false; touched = false; focusId = "clock"; all = false; side = "" }
      gx = 0; gy = 0; used = open ? 0 : 110; pullK = open ? 1 : 0; pullSide = ""; pullP = 0
      gliding = true; pulling = true
    } else if (f[0] === "end") {
      if (!pulling) return
      gliding = false
      var yes = f[1] !== "cancel" && pullK > 0.4, to = yes && pullP > 0.35 ? pullSide : ""
      if (yes) { open = true; if (to !== "") go(to) } else open = false
      pulling = false
    } else if (pulling) {
      gx += Number(f[0]); gy += Number(f[1])
      if (used > 0) {            // первые 110 точек вниз проявляют часы
        pullK = Math.max(0, Math.min(1, gy / used))
        if (pullK >= 1) { used = 0; gx = 0; gy = 0 }
        return
      }
      // пока панель едва вышла, сторону можно сменить; вниз — с запасом: палец и так идёт туда
      if (pullSide === "" || pullP < 0.3) {
        var flat = Math.abs(gx) > Math.max(0, Math.abs(gy) - (gy > 0 ? 90 : 0))
        pullSide = flat ? (gx > 0 ? "inbox" : "mixer") : gy > 0 ? "system" : "music"
      }
      var s = sides[pullSide]
      pullP = Math.max(0, Math.min(1, (gx * s.dx + gy * s.dy - (pullSide === "system" ? 90 : 24)) / 150))
      if (pullP === 0) pullSide = ""
    }
  }
  property real shown: pulling ? pullK : open ? 1 : 0
  Behavior on shown { enabled: !root.gliding; NumberAnimation { duration: root.open ? 130 : 110; easing.type: Easing.OutQuad } }
  function wants(name) { return open && face_ && (all || side === name) }

  // ── фокус ──
  property var parts: ({ music: null, mixer: null, inbox: null, system: null })
  function part(name, item) { var p = Object.assign({}, parts); p[name] = item; parts = p }
  function owner(id) { return id.indexOf("menu:") === 0 ? (fly ? fly.part : "music") : id.split(":")[0] }
  // открытое меню сбоку (NdFly) и панель, из-под которой оно выехало
  readonly property var fly: { for (var n in parts) { var p = parts[n]; if (p && p.fly && p.fly.open && wants(n)) return p.fly } return null }
  function within(name) { return owner(focusId) === name }
  // всё, на что можно встать: место уже в координатах центра
  readonly property var stops: {
    if (!face_) return paper && paper.cells ? paper.cells : []
    var out = [{ id: "clock", part: "clock", x: -210, y: -135, w: 420, h: 150, pad: 4, act: (px, py) => root.tapClock(px, py) }]
    Object.keys(sides).forEach(name => {
      var p = parts[name], s = sides[name]
      if (!p || !wants(name)) return
      p.cells.forEach(c => out.push(Object.assign({}, c, { part: name, x: c.x + s.x, y: c.y + s.y })))
    })
    if (fly) fly.cells.forEach(c => out.push(Object.assign({}, c, { part: "menu", x: c.x + sides[fly.part].x, y: c.y + sides[fly.part].y })))
    return out
  }
  // место исчезло (уведомления пришли, программа замолчала) — встаём на первое в той же панели
  onStopsChanged: Qt.callLater(refocus)
  function refocus() {
    if (byMouse || !open || !face_ || focused || focusId === "") return
    var p = parts[owner(focusId)]
    focusId = menuOpen ? focusId : p && wants(owner(focusId)) && stops.some(s => s.id === p.first) ? p.first : "clock"
  }
  readonly property string spot: focusId === "page" && paper ? paper.focusId : focusId
  readonly property var focused: stops.find(s => s.id === spot) || null
  readonly property bool menuOpen: fly !== null
  function go(name) { side = name; var p = parts[name]; focusId = p ? p.first : name + ":0" }
  function home() { shutMenus(); side = ""; focusId = "clock" }
  function tapClock(px, py) {
    if (px !== undefined) {   // щелчок у края часов — та сторона
      var to = px < 50 ? "mixer" : px > 392 ? "inbox" : py < 20 ? "music" : py > 130 ? "system" : ""
      if (to !== "") { if (side === to && !all) side = ""; else { all = false; side = to } return }
    }
    all = !all; side = ""
  }
  function near(from, list, dir) {
    var ax = from.x + from.w / 2, ay = from.y + from.h / 2, best = null, cost = 1e9
    list.forEach(s => {
      if (s.mouse || s.id === from.id) return
      var dx = s.x + s.w / 2 - ax, dy = s.y + s.h / 2 - ay
      var on = dir === "left" ? -dx : dir === "right" ? dx : dir === "up" ? -dy : dy, off = dir === "left" || dir === "right" ? Math.abs(dy) : Math.abs(dx)
      if (on < 6 || off > on * 2.2) return
      if (on + off * 2 < cost) { cost = on + off * 2; best = s }
    })
    return best
  }
  function move(dir) {
    byMouse = false
    var f = focused
    if (!f) { focusId = "clock"; return }
    if (f.id === "clock") { var to = ways[dir]; if (all) focusId = parts[to] ? parts[to].first : "clock"; else go(to); return }
    if (f.part === "menu") { fly.key(dir); return }
    var p = parts[f.part]
    if (f.side && (dir === "left" || dir === "right")) { f.side(dir === "right" ? 1 : -1); return }
    if (p.key(f.id, dir)) return
    var next = near(f, stops.filter(s => s.part === f.part), dir)
    if (next) { focusId = next.id; return }
    if (dir === sides[f.part].home) { if (all) focusId = "clock"; else home(); return }
    if (all) { next = near(f, stops.filter(s => s.part !== f.part), dir); if (next) focusId = next.id }
  }
  function tab(step) {
    byMouse = false
    if (menuOpen) { fly.key(step > 0 ? "down" : "up"); return }
    var p = parts[side]
    if (p && p.tab && within(side)) { p.tab(); return }
    var l = stops.filter(s => !s.mouse), i = l.findIndex(s => s.id === focusId)
    if (l.length) focusId = l[(i + step + l.length) % l.length].id
  }
  function press(alt) { var f = focused; if (!f) return; var a = alt ? f.alt : f.act; if (a) { snd.play("toggle"); a() } }
  function goBack() {
    if (!face_) { if (from === "clock") toClock(); else close(); return }
    if (menuOpen) { fly.back(); return }
    if (side !== "" && !all) { home(); return }
    close()
  }
  function roomTop(name) { return screen ? Math.max(0, (screen.height / 2) / k + sides[name].y - 14) : 0 }   // сколько места над панелью

  // ── пинг: раз в 3 с, пока центр открыт ──
  // Через VPN с туннелем (sing-box, v2ray) на ping отвечает сам туннель за 0–1 мс: тогда меряется ответ сервера по HTTP
  property string ping: ""
  Process {
    id: pinger
    command: ["sh", "-c", "t=$(LC_ALL=C ping -n -c 1 -W 2 1.1.1.1 2>/dev/null | sed -n 's/.*time=\\([0-9]*\\).*/\\1/p'); [ \"${t:-0}\" -ge 3 ] && { echo \"$t\"; exit; }; " +
      "command curl -sf -o /dev/null --max-time 2 -w '%{time_pretransfer} %{time_starttransfer}\\n' http://cp.cloudflare.com/generate_204 | LC_ALL=C awk '{ printf \"%d\\n\", ($2 - $1) * 1000 }'"]
    stdout: StdioCollector { onStreamFinished: { var v = parseFloat(text); root.ping = isNaN(v) ? "---" : String(Math.min(999, Math.round(v))).padStart(3, "0") } }
  }
  Timer { interval: 3000; repeat: true; triggeredOnStart: true; running: root.open && root.face_; onTriggered: if (!pinger.running) pinger.running = true }
  SystemClock { id: clock; precision: SystemClock.Minutes; enabled: root.up }
  function two(n) { return n < 10 ? "0" + n : String(n) }

  PanelWindow {
    id: win
    screen: root.screen || Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: root.up
    WlrLayershell.namespace: "omarchy-nodes-cross"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.open && !root.under ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // притушить стол до ndPal.dim: сила — настройка «Dim», цвет подобран так, чтобы ровный фон стал ровно им
    Rectangle {
      id: veil
      anchors.fill: parent
      readonly property real a: Math.max(0.05, Math.min(1, root.setting("ndDim", 50) / 100))
      function ch(d, b) { return Math.max(0, Math.min(1, (d - b * (1 - a)) / a)) }
      color: Qt.rgba(ch(ndPal.dim.r, ndPal.bg.r), ch(ndPal.dim.g, ndPal.bg.g), ch(ndPal.dim.b, ndPal.bg.b), a)
      opacity: root.shown
    }

    // ── мышь ──
    property real mx: width / 2
    property real my: height / 2
    property bool known: false
    readonly property real nx: root.byMouse && width > 0 ? Math.max(-1, Math.min(1, mx / width * 2 - 1)) : 0
    readonly property real ny: root.byMouse && height > 0 ? Math.max(-1, Math.min(1, my / height * 2 - 1)) : 0
    readonly property real drift: root.setting("ndDrift", 30) * root.k
    readonly property real tilt: root.setting("ndTilt", 3)
    onVisibleChanged: if (!visible) known = false

    // крестики: рисуются один раз, плывут навстречу панелям; у курсора — ярче
    Item {
      id: field
      readonly property real step: Math.round(96 * root.k)
      x: -step + Math.round(((win.width / 2) % step) + group.sx * -0.6); y: -step + Math.round(group.sy * -0.6)
      width: win.width + step * 2; height: win.height + step * 2
      opacity: root.shown
      visible: root.page !== "over"
      Canvas {
        anchors.fill: parent
        readonly property color ink: ndPal.faint
        onInkChanged: requestPaint()
        onWidthChanged: requestPaint()
        onPaint: {
          var g = getContext("2d"); g.reset(); g.fillStyle = ndPal.alpha(ink, 0.55)
          for (var x = field.step; x < width; x += field.step) for (var y = field.step; y < height; y += field.step) { g.fillRect(x - 3, y, 7, 1); g.fillRect(x, y - 3, 1, 7) }
        }
      }
      Repeater {
        model: root.byMouse && win.known ? 9 : 0
        Item {
          required property int index
          readonly property real gx: (Math.round((win.mx - field.x) / field.step) + index % 3 - 1) * field.step
          readonly property real gy: (Math.round((win.my - field.y) / field.step) + Math.floor(index / 3) - 1) * field.step
          x: gx; y: gy
          opacity: Math.max(0, 1 - Math.hypot(gx + field.x - win.mx, gy + field.y - win.my) / (field.step * 1.5))
          Rectangle { x: -3; width: 7; height: 1; color: ndPal.ink }
          Rectangle { y: -3; width: 1; height: 7; color: ndPal.ink }
        }
      }
    }

    // обзор: вместо крестиков — сетка во весь экран, оси и линии по краям выбранной карточки
    Loader {
      active: root.page === "over" && root.up
      anchors.fill: parent
      opacity: root.shown
      sourceComponent: Item {
        id: net
        readonly property real step: Math.round(72 * root.k)
        readonly property var e: root.paper && root.paper.edges ? root.paper.edges : null
        readonly property real ox: Math.round(win.width / 2 + group.sx * 0.5)
        readonly property real oy: Math.round(win.height / 2 + group.sy * 0.5 + (e ? e.mid : 0))
        Repeater { model: Math.ceil(net.width / net.step) + 1; Rectangle { required property int index; x: net.ox % net.step + (index - (index * net.step > net.width ? 1 : 0)) * net.step; width: 1; height: net.height; color: ndPal.line; opacity: 0.45 } }
        Repeater { model: Math.ceil(net.height / net.step) + 1; Rectangle { required property int index; y: net.oy % net.step + index * net.step; height: 1; width: net.width; color: ndPal.line; opacity: 0.45 } }
        component Axis: Rectangle { color: ndPal.faint; opacity: 0.8 }
        Axis { x: net.ox; width: 1; height: net.height }
        Axis { y: net.oy; height: 1; width: net.width }
        component Edge: Axis {
          property real to: 0
          Behavior on to { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        }
        Edge { to: net.e ? group.x + net.e.x1 : 0; x: Math.round(to); width: 1; height: net.height; visible: net.e !== null }
        Edge { to: net.e ? group.x + net.e.x2 : 0; x: Math.round(to); width: 1; height: net.height; visible: net.e !== null }
        Edge { to: net.e ? group.y + net.e.y1 : 0; y: Math.round(to); height: 1; width: net.width; visible: net.e !== null }
        Edge { to: net.e ? group.y + net.e.y2 : 0; y: Math.round(to); height: 1; width: net.width; visible: net.e !== null }
      }
    }

    Item {
      id: group
      // середина экрана; дрейф от курсора — до «Drift» пикселей видео, наклон — до «Tilt» градусов
      property real sx: ndPal.snap(-win.nx * win.drift)
      property real sy: ndPal.snap(-win.ny * win.drift)
      property real rx: win.ny * win.tilt
      property real ry: -win.nx * win.tilt
      Behavior on sx { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
      Behavior on sy { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
      Behavior on rx { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
      Behavior on ry { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
      x: Math.round(win.width / 2) + sx; y: Math.round(win.height / 2) + sy
      width: 0; height: 0
      transform: [
        Rotation { axis { x: 1; y: 0; z: 0 } angle: group.rx },
        Rotation { axis { x: 0; y: 1; z: 0 } angle: group.ry }
      ]
      opacity: root.bare ? 0 : root.shown

      component Side: Item {
        id: part
        required property string name
        property alias source: load.source
        readonly property var s: root.sides[name]
        property real r: root.pulling && root.pullSide === name ? Math.max(root.pullP, root.wants(name) ? 1 : 0) : root.wants(name) ? 1 : 0
        Behavior on r { enabled: !root.gliding; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        readonly property real shift: root.u(Math.min(170, (s.dx !== 0 ? s.w : s.h) * 0.45)) * (1 - r)
        x: ndPal.snap(root.u(s.x) - s.dx * shift); y: ndPal.snap(root.u(s.y) - s.dy * shift)
        width: root.u(s.w); height: root.u(s.h)
        opacity: Math.min(1, r * 1.25)
        visible: r > 0.004 && root.face_
        Loader {
          id: load
          anchors.fill: parent
          active: false
          onLoaded: root.part(part.name, item)
          onStatusChanged: if (status === Loader.Error) console.warn("NdCross: не загрузилась часть", part.name)
        }
        // панель создаётся при первом показе и дальше живёт: повторно выезжает сразу
        // остальные готовятся, пока видны одни часы: первый выезд не ждёт
        Timer { interval: 260; running: root.open && !load.active; onTriggered: part.wake(true) }
        readonly property bool need: root.wants(name) || (root.pulling && root.pullSide === name)
        onNeedChanged: wake(false)
        Component.onCompleted: wake(false)
        function wake(now) { if ((need || now === true) && !load.active) { load.setSource(name === "music" ? "NdMusic.qml" : name === "mixer" ? "NdMixer.qml" : name === "inbox" ? "NdInbox.qml" : "NdSystem.qml", { cross: root }); load.active = true } }
      }
      // страницы: лаунчер и буфер создаются заранее и живут, обзор — только пока открыт
      component Paper: Loader {
        required property string name
        readonly property bool on: root.page === name && root.up
        property bool wake: false
        active: on || (wake && name !== "over")
        visible: on
        onOnChanged: if (on) wake = true
        onLoaded: if (on) { root.paper = item; item.begin(root.seed) }
        Binding { target: root; property: "paper"; value: item; when: on && item !== null; restoreMode: Binding.RestoreNone }
      }
      Paper { id: pApps; name: "apps"; sourceComponent: Component { NdApps { cross: root; live: root.open && root.page === "apps" } } }
      Paper { name: "clip"; sourceComponent: Component { NdClip { cross: root; live: root.open && root.page === "clip" } } }
      Paper { name: "timer"; sourceComponent: Component { NdTime { cross: root; live: root.open && root.page === "timer" } } }
      Paper { name: "note"; sourceComponent: Component { NdNote { cross: root; live: root.open && root.page === "note" } } }
      Paper { name: "dash"; sourceComponent: Component { NdDash { cross: root; live: root.open && root.page === "dash" } } }
      Paper { name: "play"; sourceComponent: Component { NdPlay { cross: root; live: root.open && root.page === "play" } } }
      Paper { name: "power"; sourceComponent: Component { NdPower { cross: root; live: root.open && root.page === "power" } } }
      Paper { name: "over"; sourceComponent: Component { NdOver { cross: root; live: root.open && root.page === "over" } } }
      Timer { interval: 320; running: root.open && !pApps.wake; onTriggered: pApps.wake = true }

      Side { id: sMixer; name: "mixer" }
      Side { id: sInbox; name: "inbox" }
      Side { id: sSystem; name: "system" }
      Side { id: sMusic; name: "music" }

      component Link: Rectangle {
        required property var to
        color: root.side === to.name || root.within(to.name) ? ndPal.accent : ndPal.ink
        opacity: Math.max(0, to.r * 2 - 1) * (color === ndPal.accent ? 1 : 0.75)
        visible: to.visible && root.face_
      }
      Link { to: sMusic; x: -1; y: root.u(-161); width: 2; height: root.u(26) }
      Link { to: sSystem; x: -1; y: root.u(15); width: 2; height: root.u(26) }
      Link { to: sMixer; x: root.u(-236); y: root.u(-60) - 1; width: root.u(26); height: 2 }
      Link { to: sInbox; x: root.u(210); y: root.u(-60) - 1; width: root.u(26); height: 2 }

      // ── часы ──
      NdBox {
        id: face
        visible: root.face_
        pal: ndPal
        x: ndPal.snap(root.u(-210)); y: ndPal.snap(root.u(-135)); width: root.u(420); height: root.u(150)
        arm: root.u(10); thick: 1
        NdDots {
          x: ndPal.snap(root.u(98)); y: ndPal.snap(root.u(22)); text: root.two(clock.hours) + ":" + root.two(clock.minutes)
          pitch: ndPal.snap(8 * root.k); dot: ndPal.snap(6.6 * root.k); advance: ndPal.snap(46 * root.k)
          on: ndPal.ink; off: ndPal.mix(ndPal.box, ndPal.cell, 0.75)
        }
        NdT {
          cross: root; tech: true; cx: 209; cy: 99; size: 13; gap: ndPal.ru ? 2.4 : 4; color: ndPal.sub
          text: clock.date.toLocaleDateString(ndPal.locale, "dddd").toUpperCase() + "  ·  " + root.two(clock.date.getDate()) + "." + root.two(clock.date.getMonth() + 1) + "." + clock.date.getFullYear()
        }
        NdT { cross: root; tech: true; cx: 209; cy: 118; size: 13; gap: 2
          readonly property var timer: root.host.ndTimer || null
          readonly property bool ticks: timer !== null && timer.busy
          color: ticks && timer.going ? ndPal.accent : ndPal.ink
          text: ticks ? ndPal.tr("TIMER  ", "ТАЙМЕР  ") + timer.clock(timer.left) : "PING  " + (root.ping || "---") + " MS" }

        // батарея: пять делений, мало — красная, заряжается — оранжевый контакт
        Item {
          readonly property var dev: UPower.displayDevice
          readonly property bool there: dev !== null && dev.isLaptopBattery
          readonly property real p: there ? dev.percentage : 0
          readonly property bool feed: there && (dev.state === UPowerDeviceState.Charging || dev.state === UPowerDeviceState.FullyCharged || dev.state === UPowerDeviceState.PendingCharge)
          readonly property color ink: p <= 0.15 && !feed ? ndPal.alert : ndPal.ink
          id: cell
          visible: there
          x: ndPal.snap(root.u(375)); y: ndPal.snap(root.u(22))
          Rectangle { width: root.u(22); height: root.u(90); color: "transparent"; border { width: 1; color: ndPal.faint } }
          Rectangle { x: root.u(7); y: -root.u(4); width: root.u(8); height: root.u(3); color: cell.feed ? ndPal.accent : ndPal.ink }
          Repeater {
            model: 5
            Rectangle { required property int index; x: root.u(4); y: root.u(4 + index * 17); width: root.u(14); height: root.u(14); color: 5 - index <= Math.max(1, Math.round(cell.p * 5)) ? cell.ink : ndPal.cell }
          }
          NdT { cross: root; tech: true; cx: 11.5; cy: 102; size: 12; gap: 1; text: Math.round(cell.p * 100); color: ndPal.sub }
        }
        component Mark: Canvas {
          required property string name
          required property int turn      // 0 вверх, 90 вправо, 180 вниз, 270 влево
          readonly property color ink: root.all ? ndPal.ink : root.side === name || (root.pulling && root.pullSide === name) ? ndPal.accent : ndPal.faint
          width: Math.round(root.u(10)); height: Math.round(root.u(6)); rotation: turn
          onInkChanged: requestPaint()
          onPaint: { var g = getContext("2d"); g.reset(); g.fillStyle = ink; g.beginPath(); g.moveTo(0, height); g.lineTo(width / 2, 0); g.lineTo(width, height); g.fill() }
        }
        Mark { name: "music"; turn: 0; anchors.horizontalCenter: parent.horizontalCenter; y: root.u(9) }
        Mark { name: "system"; turn: 180; anchors.horizontalCenter: parent.horizontalCenter; y: root.u(135) }
        Mark { name: "mixer"; turn: 270; x: root.u(8); anchors.verticalCenter: parent.verticalCenter }
        Mark { name: "inbox"; turn: 90; x: root.u(401); anchors.verticalCenter: parent.verticalCenter }
      }

      // ── рамка фокуса ──
      Rectangle {
        id: ring
        readonly property var f: root.focused
        readonly property real pad: f ? root.u(f.pad) : 0
        readonly property real sq: Math.round(root.u(70))
        readonly property bool free: !f && root.byMouse && win.known
        readonly property real tx: f ? root.u(f.x) - pad : win.mx - group.x - sq / 2
        readonly property real wave: f && f.slot !== undefined && root.paper ? root.u(root.paper.sway(f.slot)) : 0
        readonly property real ty: f ? root.u(f.y) - pad : win.my - group.y - sq / 2
        x: ndPal.snap(tx); y: ndPal.snap(ty) + wave; width: ndPal.snap(f ? root.u(f.w) + pad * 2 : sq); height: ndPal.snap(f ? root.u(f.h) + pad * 2 : sq)
        visible: f !== null || free
        color: "transparent"
        // пока часы одни и клавиш не трогали, рамки на них нет — как у автора
        opacity: root.focusId === "clock" && !root.byMouse && !root.touched ? 0 : 1
        z: root.page === "over" ? -1 : 0
        border { width: 2; color: f && root.face_ ? ndPal.accent : ndPal.ink }
        Behavior on border.color { ColorAnimation { duration: 180 } }
        Behavior on opacity { NumberAnimation { duration: 90 } }
        Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
      }
    }

    FocusScope {
      id: keys
      anchors.fill: parent
      focus: true
      MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        property var held: null
        property var carried: null       // окно в обзоре, которое взяли мышью
        property bool moving: false
        property real px: 0
        property real py: 0
        // точка в координатах центра (пиксели видео), уже без дрейфа и наклона
        function at(x, y) { var p = mapToItem(group, x, y); return Qt.point(p.x / root.k, p.y / root.k) }
        function hit(p) {
          var l = root.stops
          for (var i = l.length - 1; i >= 0; i--) if (p.x >= l[i].x && p.x <= l[i].x + l[i].w && p.y >= l[i].y && p.y <= l[i].y + l[i].h) return l[i]
          return null
        }
        function over(p) {   // внутри открытой панели или меню
          if (!root.face_) return root.paper ? root.paper.over(p) : true
          if (root.menuOpen && root.fly.over(p.x - root.sides[root.fly.part].x, p.y - root.sides[root.fly.part].y)) return true
          return Object.keys(root.sides).some(n => { var s = root.sides[n]; return root.wants(n) && p.x >= s.x && p.x <= s.x + s.w && p.y >= s.y && p.y <= s.y + s.h })
        }
        onPositionChanged: e => {
          var first = !win.known
          win.mx = e.x; win.my = e.y; win.known = true
          if (first && !pressed) return          // окно появилось под стоящей мышью — это ещё не движение
          if (held) { held.pull(at(e.x, e.y).y - root.sides[held.part].y); return }
          if (carried) {
            var q = at(e.x, e.y)
            if (moving || Math.hypot(e.x - px, e.y - py) > 8) { moving = true; root.focusId = ""; root.paper.dragTo(carried.drag, q.x, q.y) }
            return
          }
          root.byMouse = true; root.touched = true
          var h = hit(at(e.x, e.y))
          if (root.menuOpen && h && h.part !== "menu") h = null
          var id = h ? h.id : ""
          if (id === root.focusId) return
          root.focusId = id
          if (h && h.hover) h.hover()
        }
        onPressed: e => {
          var p = at(e.x, e.y), h = hit(p)
          win.mx = e.x; win.my = e.y; win.known = true
          root.byMouse = true; root.touched = true
          if (!h) { if (root.menuOpen && !over(p)) root.fly.back(); else if (!over(p)) root.close(); return }
          root.focusId = h.id
          if (h.hover) h.hover()
          if (e.button === Qt.LeftButton && h.drag) { carried = h; moving = false; px = e.x; py = e.y }
          if (e.button === Qt.LeftButton && h.pull) { held = h; h.pull(p.y - root.sides[h.part].y) }
        }
        onReleased: e => {
          if (held) { held = null; return }
          if (carried) { carried = null; if (moving) { moving = false; root.paper.drop(); return } }
          var p = at(e.x, e.y), h = hit(p)
          if (!h || h.id !== root.focusId) return
          var a = e.button === Qt.RightButton ? h.alt : h.act
          if (a) a(p.x - h.x, p.y - h.y)
        }
        onCanceled: { held = null; if (moving) root.paper.drop(); carried = null; moving = false }
        property real turn: 0
        onWheel: e => {
          turn += e.angleDelta.y || -e.pixelDelta.y
          var n = Math.trunc(turn / 120)
          if (n === 0) return
          turn -= n * 120
          if (!root.face_) { if (root.paper) root.paper.wheel(n > 0 ? 1 : -1); return }
          var h = hit(at(e.x, e.y))
          if (h && h.wheel) for (var i = 0; i < Math.min(3, Math.abs(n)); i++) h.wheel(n > 0 ? 1 : -1)
        }
      }
      readonly property var arrows: { var o = Object.assign({}, root.letters); o[Qt.Key_Left] = "left"; o[Qt.Key_Down] = "down"; o[Qt.Key_Up] = "up"; o[Qt.Key_Right] = "right"; return o }
      Keys.onPressed: e => {
        if (!root.face_) {
          if (e.modifiers & Qt.MetaModifier) return
          if (root.paper && root.paper.key(e)) e.accepted = true
          else if (e.key === Qt.Key_Escape) { root.goBack(); e.accepted = true }
          return
        }
        if (e.modifiers & (Qt.AltModifier | Qt.MetaModifier)) return
        var ctrl = (e.modifiers & Qt.ControlModifier) !== 0
        if (ctrl && !root.letters[e.key]) return
        // буквы — это поиск; hjkl ходят, только когда открыта панель (или с Ctrl)
        if (!ctrl && e.text.length === 1 && e.text > " " && e.text !== "\x7f" && !((root.side !== "" || root.all) && root.letters[e.key])) { root.turn("apps", e.text); e.accepted = true; return }
        root.touched = true
        if (arrows[e.key] !== undefined) root.move(arrows[e.key])
        else if (e.key === Qt.Key_Tab) root.tab(1)
        else if (e.key === Qt.Key_Backtab) root.tab(-1)
        else if (e.key === Qt.Key_Space && root.focused && root.focused.menu) root.press(true)   // значок трея, Wi-Fi, Bluetooth: пробел — меню, Enter — главное действие
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) root.press((e.modifiers & Qt.ShiftModifier) !== 0)
        else if (e.key === Qt.Key_Menu) root.press(true)
        else if (e.key === Qt.Key_Escape) root.goBack()
        else return
        e.accepted = true
      }
    }
  }
  // hjkl и те же клавиши в русской раскладке
  readonly property var letters: { var o = {}; o[Qt.Key_H] = o[0x420] = "left"; o[Qt.Key_J] = o[0x41e] = "down"; o[Qt.Key_K] = o[0x41b] = "up"; o[Qt.Key_L] = o[0x414] = "right"; return o }
  property bool touched: false
  onOpenChanged: if (open) touched = false
}
