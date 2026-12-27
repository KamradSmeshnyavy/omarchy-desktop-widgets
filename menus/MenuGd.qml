import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import ".."

// Super+M райса Guardian — экран персонажа Destiny 2: в центре фигура (GdFigure: ядро, знак стихии или ноутбук; клавиша S или
// gdFigure в widgets.json), слева «оружие» — Wi-Fi, Bluetooth, звук, микрофон, блокировка, справа «броня» — ночной свет,
// тишина, «не засыпать», яркость, VPN, питание. Сверху слева ромб — смена стихии, справа «Сила»: сколько пакетов установлено.
// Рядом с выбранной плиткой — подсказка предмета. Клавиши: стрелки / hjkl — плитка, Enter — открыть или включить, F —
// выключатель у Wi-Fi, Bluetooth и звука, − и + — громкость и яркость, D — дашборд, I — настройки, Esc — назад.
// Раздел (wifi / bt / audio) раскрывается на месте фигуры; его рисует SectionBody, клавиши там — KeyNav.
MenuBase {
  id: m
  body: sbody
  GdPal { id: gp }
  readonly property var pal: gp
  GdStat { id: stat; live: m.open }
  component T: Text { color: gp.fg; font { family: gp.font; pixelSize: 13; features: { "tnum": 1 } } textFormat: Text.PlainText }

  readonly property string figure: host ? String(host.value("gdFigure") || "core") : "core"
  function turn() { var l = ["core", "emblem", "laptop"]; host.saveKeys({ gdFigure: l[(l.indexOf(figure) + 1) % 3] }) }

  // ── сила: число установленных пакетов; VPN ──
  property int power: 0
  property var vpn: ({})
  property string theme: ""
  Process { command: ["bash", "-c", "shopt -s nullglob; a=(/var/lib/pacman/local/*/); echo ${#a[@]}"]; running: m.open && !m.power; stdout: StdioCollector { onStreamFinished: m.power = Number(text) || 0 } }
  Process { id: vpnRead; command: ["bash", "-c", "command -v omarchy-wired-vpn >/dev/null && omarchy-wired-vpn"]; stdout: StdioCollector { onStreamFinished: { try { m.vpn = JSON.parse(text) } catch (e) { m.vpn = {} } } } }
  Timer { interval: 8000; repeat: true; running: m.open; triggeredOnStart: true; onTriggered: if (!vpnRead.running) vpnRead.running = true }
  Timer { id: vpnSoon; interval: 1500; onTriggered: vpnRead.running = true }

  // ── плитки ── [столбец, id]
  readonly property var colL: ["element", "wifi", "bt", "vol", "mic", "lock"]
  readonly property var colR: ["night", "dnd", "awake", "bright", "vpn", "power"]
  property string sel: "wifi"
  property bool byKey: false
  readonly property var active: st && st.ssid !== "" && md ? md.networks.find(n => n.active) || null : null
  readonly property var linked: md ? md.devices.filter(d => d.connected) : []
  // «Core Ultra … HD Audio Speaker» → «Speaker»
  function brief(n) { return String(n || "").replace(/^.* HD Audio (Controller )?(?=.)/, "") }
  function pct(v) { return String(Math.round(v * 100)) }
  // всё о плитке: значок, редкость, выключена ли, число в углу, подсказка
  readonly property var info: {
    var s = st, tr = gp.tr, on = tr("On", "Включено"), off = tr("Off", "Выключено"), net = active, o = {}
    if (!s || !md) return {}
    var key = { go: ["↵", tr("Open", "Открыть")], tog: ["↵", tr("Toggle", "Переключить")] }
    o.element = { t: gp.title, k: tr("Element", "Стихия"), r: "legendary", n: "", text: tr("Changes the theme: colours, wallpaper, emblem and cursor.", "Меняет тему: цвета, обои, знак и курсор."), keys: [["↵", tr("Change", "Сменить")]] }
    o.wifi = { icon: s.wifi ? "wifi" : "wifi-off", level: net ? (net.signal > 66 ? 2 : net.signal > 33 ? 1 : 0) : 0, off: !s.wifi, r: s.ssid ? "exotic" : "legendary", t: s.ssid || "Wi-Fi", k: tr("Wi-Fi network", "Сеть Wi-Fi"),
      n: s.ssid ? tr("Connected", "Подключено") : s.wifi ? tr("No connection", "Нет связи") : off, grid: md.networks.length, lit: md.networks.filter(n => n.saved).length,
      bars: [[tr("Signal", "Сигнал"), net ? net.signal / 100 : 0, net ? String(net.signal) : "", gp.bright], [tr("Download", "Приём"), Math.sqrt(stat.rx / 12.5e6), stat.rate(stat.rx, gp.ru), gp.okay], [tr("Upload", "Отдача"), Math.sqrt(stat.tx / 12.5e6), stat.rate(stat.tx, gp.ru), gp.accent]],
      keys: [["F", s.wifi ? tr("Turn off", "Выключить") : tr("Turn on", "Включить")], ["↵", tr("Networks", "Сети")]] }
    o.bt = { icon: !s.bt ? "bt-off" : linked.length ? "bt-on" : "bt", off: !s.bt, r: linked.length ? "exotic" : "legendary", badge: linked.length ? String(linked.length) : "", t: linked.length ? linked[0].name : "Bluetooth", k: "Bluetooth",
      n: !s.bt ? off : linked.length ? tr("Connected", "Подключено") : tr("No devices", "Нет устройств"), grid: md.devices.length, lit: linked.length,
      bars: linked.filter(d => d.battery >= 0).slice(0, 3).map(d => [d.name, d.battery / 100, String(d.battery), gp.gold]),
      text: linked.length ? "" : tr("Known devices: ", "Известных устройств: ") + md.devices.length, keys: [["F", s.bt ? tr("Turn off", "Выключить") : tr("Turn on", "Включить")], ["↵", tr("Devices", "Устройства")]] }
    o.vol = { icon: s.muted ? "vol-off" : "vol", level: s.vol < 0.34 ? 0 : s.vol < 0.67 ? 1 : 2, off: s.muted, r: s.vol > 1 ? "exotic" : "rare", badge: pct(s.vol), t: brief(md.sinkName(md.defaultSink)) || tr("Sound", "Звук"), k: tr("Sound output", "Выход звука"), n: s.muted ? tr("Muted", "Без звука") : "", grid: md.sinks.length, lit: 1,
      bars: [[tr("Volume", "Громкость"), s.vol, pct(s.vol), gp.bright], [tr("Microphone", "Микрофон"), s.micVol, s.micMuted ? tr("off", "нет") : pct(s.micVol), s.micMuted ? gp.dim : gp.bright]], keys: [["−", ""], ["+", tr("Level", "Уровень")], ["F", tr("Mute", "Звук")], ["↵", tr("Outputs", "Выходы")]] }
    o.mic = { icon: s.micMuted ? "mic-off" : "mic", off: s.micMuted, r: "rare", t: tr("Microphone", "Микрофон"), k: brief(md.sinkName(md.defaultSource)) || tr("Sound input", "Вход звука"), n: s.micMuted ? off : on, grid: md.sources.length, lit: 1, bars: [[tr("Level", "Уровень"), s.micVol, pct(s.micVol), gp.bright]], keys: [key.tog] }
    o.lock = { icon: "lock", empty: true, r: "common", t: tr("Lock", "Блокировка"), k: tr("Screen", "Экран"), n: "", text: tr("Locks the screen right away.", "Сразу закрывает экран паролем."), keys: [["↵", tr("Lock", "Закрыть")]] }
    o.night = { icon: "night", off: !s.night, r: "exotic", t: tr("Night light", "Ночной свет"), k: tr("Screen", "Экран"), n: s.night ? on : off, text: tr("Warmer colours in the evening.", "Тёплые цвета вечером."), keys: [key.tog] }
    o.dnd = { icon: s.dnd ? "msg-off" : "msg", off: !s.dnd, r: "legendary", t: tr("Do not disturb", "Не беспокоить"), k: tr("Notifications", "Уведомления"), n: s.dnd ? on : off, text: tr("In the history: ", "В истории: ") + s.notes.length + (s.notes.length === 8 ? "+" : ""), keys: [key.tog] }
    o.awake = { icon: "awake", off: !s.caffeine, r: "uncommon", t: tr("Stay awake", "Не засыпать"), k: tr("Power", "Питание"), n: s.caffeine ? on : off, text: tr("The screen does not turn off or lock on its own.", "Экран сам не гаснет и не блокируется."), keys: [key.tog] }
    o.bright = { icon: "bright", off: s.bright < 0, r: "legendary", badge: s.bright < 0 ? "" : pct(s.bright), t: tr("Brightness", "Яркость"), k: tr("Screen", "Экран"), n: "", bars: s.bright < 0 ? [] : [[tr("Level", "Уровень"), s.bright, pct(s.bright), gp.bright]], keys: [["−", ""], ["+", tr("Level", "Уровень")]] }
    var v = vpn || {}
    o.vpn = { icon: v.active ? "vpn" : "vpn-off", off: !v.active, r: "uncommon", t: v.active ? v.place || v.country || v.label || "VPN" : "VPN", k: v.active === "tailscale" ? "Tailscale" : v.active ? "v2rayN" : "Tailscale", n: v.active ? tr("Protected", "Защищено") : off,
      text: v.tailscale && v.tailscale.present ? (v.tailscale.up ? tr("Tailscale is on.", "Tailscale включён.") : tr("Tailscale is off.", "Tailscale выключен.")) : tr("Tailscale is not installed.", "Tailscale не установлен."), keys: v.tailscale && v.tailscale.present ? [["↵", v.tailscale.up ? tr("Tailscale off", "Выключить Tailscale") : tr("Tailscale on", "Включить Tailscale")]] : [] }
    o.power = { icon: "power", r: "legendary", t: tr("Power", "Питание"), k: tr("Session", "Сеанс"), n: stat.hasBat ? Math.round(stat.charge * 100) + " %" : "", bars: stat.hasBat ? [[tr("Charge", "Заряд"), stat.charge, Math.round(stat.charge * 100) + "", gp.gold]] : [],
      text: stat.batTime > 0 ? (stat.charging ? tr("Full in ", "До полного: ") : tr("Left: ", "Осталось: ")) + stat.span(stat.batTime, gp.ru) : "", keys: [["↵", tr("Shut down menu", "Меню выключения")]] }
    return o
  }
  function act(id) {
    if (!st) return
    if (id === "element") page = "element"
    else if (id === "wifi" || id === "bt") page = id
    else if (id === "vol") page = "audio"
    else if (id === "mic") st.toggleMic()
    else if (id === "lock") { close(); run(["omarchy-system-lock"]) }
    else if (id === "night") st.toggleNight(); else if (id === "dnd") st.toggleDnd(); else if (id === "awake") st.toggleCaffeine()
    else if (id === "vpn") { if (vpn.tailscale && vpn.tailscale.present) { run(["omarchy-wired-vpn", "tailscale"]); vpnSoon.restart() } }
    else if (id === "power") { close(); host.powerOpen = true }
  }
  function alt(id) {
    if (!st) return
    if (id === "wifi") st.toggleWifi(); else if (id === "bt") st.toggleBt()
    else if (id === "vol") { if (st.sink && st.sink.audio) st.sink.audio.muted = !st.sink.audio.muted } else act(id)
  }
  function level(id, d) {
    if (!st) return
    if (id === "bright") { if (st.bright >= 0) st.setBright(Math.max(0.02, Math.min(1, st.bright + d * 0.05))) }
    else if (id === "mic") st.setMic(Math.max(0, Math.min(1, st.micVol + d * 0.05)))
    else st.setVol(Math.max(0, Math.min(1, st.vol + d * 0.05)))
  }

  // ── стихии ──
  readonly property var elements: [["neutral", "Neutral", "#dfe3e6"], ["solar", "Solar", "#f5762a"], ["arc", "Arc", "#7aecf3"], ["void", "Void", "#b98ad8"], ["stasis", "Stasis", "#7ba6f0"], ["strand", "Strand", "#46dd7c"], ["prismatic", "Prismatic", "#f291c7"], ["light", "Light", "#5b93bd"]]
  property int pick: 0
  onPageChanged: if (page === "element") pick = Math.max(0, elements.findIndex(e => e[0] === gp.emblem))
  function wear(i) { run(["omarchy", "theme", "set", "guardian-" + elements[i][0]]); page = "" }

  onOpenChanged: if (open) { byKey = false; sel = "wifi"; theme = "" }
  function keys(e) {
    var k = e.key, s = String(e.text).toLowerCase(), i = s === "" ? -1 : "ролдашвы".indexOf(s), enter = k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space
    if (e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return false
    if (page === "wifi" || page === "bt" || page === "audio") return false       // раздел: поля и список — KeyNav
    if (i >= 0) s = "hjklfids"[i]                                           // русская раскладка
    if (page === "element") {
      if (k === Qt.Key_Left || s === "h") pick = (pick + 7) % 8
      else if (k === Qt.Key_Right || s === "l" || k === Qt.Key_Tab) pick = (pick + 1) % 8
      else if (enter) wear(pick)
      else return k !== Qt.Key_Escape
      return true
    }
    var col = colL.indexOf(sel) !== -1 ? colL : colR, at = col.indexOf(sel), was = sel
    if (k === Qt.Key_Up || s === "k") sel = col[(at + col.length - 1) % col.length]
    else if (k === Qt.Key_Down || s === "j") sel = col[(at + 1) % col.length]
    else if (k === Qt.Key_Tab) sel = at < col.length - 1 ? col[at + 1] : (col === colL ? colR : colL)[0]
    else if (k === Qt.Key_Backtab) sel = at > 0 ? col[at - 1] : (col === colL ? colR : colL)[5]
    else if (k === Qt.Key_Left || s === "h") sel = colL[at]
    else if (k === Qt.Key_Right || s === "l") sel = colR[at]
    else if (enter) act(sel)
    else if (s === "f") alt(sel)
    else if (s === "-" || s === "_") level(sel, -1)
    else if (s === "+" || s === "=") level(sel, 1)
    else if (s === "s") turn()
    else if (s === "d") { close(); host.dashboardOpen = true }
    else if (s === "i") { close(); host.prefsOpen = true }
    else return false
    if (sel !== was) byKey = true
    return true
  }

  // ── вид ── поле 1440 × 900 под баром, на другом экране — в масштабе
  readonly property int barH: 40
  Rectangle {
    anchors { fill: parent; topMargin: m.barH }
    opacity: m.k
    gradient: Gradient { GradientStop { position: 0; color: gp.light ? "#d3d6d7" : gp.panel } GradientStop { position: 1; color: gp.light ? "#c0c4c6" : gp.bg } }
    MouseArea { anchors.fill: parent; hoverEnabled: true; onPositionChanged: e => { m.look = Qt.point((e.x / width - 0.5) * 2, (e.y / height - 0.5) * 2) } onClicked: m.page !== "" ? m.back() : m.close() }
  }
  property point look: Qt.point(0, 0)
  property point eye: Qt.point(0, 0)
  // взгляд догоняет курсор плавно, пока меню открыто
  FrameAnimation {
    running: m.open && (Math.abs(m.look.x - m.eye.x) + Math.abs(m.look.y - m.eye.y) > 0.004)
    onTriggered: { var q = 1 - Math.exp(-frameTime * 7); m.eye = Qt.point(m.eye.x + (m.look.x - m.eye.x) * q, m.eye.y + (m.look.y - m.eye.y) * q) }
  }
  property real beat: 0
  NumberAnimation on beat { running: m.open && m.figure === "core" && m.page === ""; from: 0; to: 1; duration: 9000; loops: Animation.Infinite }

  Item {
    id: stage
    width: 1440; height: 900
    anchors.centerIn: parent
    scale: Math.min(m.width / 1440, m.height / 900)
    opacity: m.k

    // свечение стихии
    Shape {
      x: 720; y: 440; preferredRendererType: Shape.CurveRenderer
      ShapePath {
        strokeWidth: -1
        fillGradient: RadialGradient { centerX: 0; centerY: 0; focalX: 0; focalY: 0; centerRadius: 500; focalRadius: 0
          GradientStop { position: 0; color: gp.light ? Qt.rgba(1, 1, 1, 0.75) : gp.alpha(gp.accent, 0.3) } GradientStop { position: 1; color: gp.light ? Qt.rgba(1, 1, 1, 0) : gp.alpha(gp.accent, 0) } }
        PathAngleArc { radiusX: 500; radiusY: 500; startAngle: 0; sweepAngle: 360 }
      }
    }
    // круги и ромб
    Item {
      x: 720 - m.eye.x * 8; y: 440 - m.eye.y * 8
      opacity: m.page === "" ? 1 : 0.35
      Behavior on opacity { NumberAnimation { duration: 200 } }
      Repeater { model: [292, 240]; Rectangle { required property int modelData; x: -modelData; y: -modelData; width: 2 * modelData; height: width; radius: modelData; color: "transparent"; border { width: 1; color: gp.alpha(gp.fg, modelData === 292 ? 0.18 : 0.09) } } }
      Rectangle { x: -233; y: -233; width: 466; height: 466; rotation: 45; antialiasing: true; color: "transparent"; border { width: 1; color: gp.alpha(gp.fg, 0.13) } }
      Repeater { model: 72; Rectangle { required property int index; readonly property real a: index * Math.PI / 36; x: 298 * Math.cos(a) - 6; y: 298 * Math.sin(a) - 0.5; width: 12; height: 1; rotation: index * 5; antialiasing: true; color: gp.alpha(gp.fg, 0.22) } }
    }

    // ── фигура ──
    Item {
      id: hero
      x: 480; y: 200; width: 480; height: 480
      opacity: m.page === "" ? 1 : 0
      scale: (m.page === "" ? 1 : 0.86) * (0.94 + 0.06 * m.k)
      visible: opacity > 0.01
      Behavior on opacity { NumberAnimation { duration: 220 } }
      Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
      GdFigure { pal: gp; kind: m.figure; at: m.eye; beat: m.beat; anchors.centerIn: parent; scale: ({ core: 1.12, emblem: 1, laptop: 0.86 })[kind] || 1 }
      TapHandler { onTapped: m.turn() }
      HoverHandler { cursorShape: Qt.PointingHandCursor }
    }
    // имя компьютера
    Item {
      x: 560; y: 706; width: 320; height: 36
      opacity: hero.opacity; visible: opacity > 0.01
      Rectangle { anchors.fill: parent; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: gp.alpha(gp.accent, 0) } GradientStop { position: 0.3; color: gp.alpha(gp.accent, 0.5) } GradientStop { position: 0.7; color: gp.alpha(gp.accent, 0.5) } GradientStop { position: 1; color: gp.alpha(gp.accent, 0) } } }
      Repeater { model: 2; Rectangle { required property int index; y: index * 35; width: 320; height: 1; color: gp.alpha(gp.fg, 0.24) } }
      T { anchors.centerIn: parent; text: host_.text().trim().toUpperCase(); color: gp.bright; font { pixelSize: 12; weight: Font.DemiBold; letterSpacing: 4 } }
      FileView { id: host_; path: "/etc/hostname"; blockLoading: true; printErrors: false }
    }

    // ── стихия ──
    Item {
      id: gem
      readonly property bool hot: m.sel === "element" && m.page === ""
      x: 336; y: 92; width: 112; height: 112
      Rectangle {
        anchors.centerIn: parent; width: 77; height: 77; rotation: 45; antialiasing: true
        gradient: Gradient { GradientStop { position: 0; color: gp.accent } GradientStop { position: 1; color: gp.mix(gp.accent, gp.night, 0.55) } }
        border { width: 2; color: Qt.rgba(1, 1, 1, 0.75) }
        Rectangle { anchors { fill: parent; margins: 6 } color: "transparent"; border { width: 1; color: Qt.rgba(1, 1, 1, 0.24) } }
        Rectangle { anchors { fill: parent; margins: -6 } visible: gem.hot; color: "transparent"; border { width: 1; color: gp.bright } }
      }
      GdMark { anchors.centerIn: parent; width: 58; height: 58; kind: gp.emblem; color: gp.emblem === "neutral" ? "#1a1e23" : "#ffffff"; hole: gp.accent }
      Column {
        anchors { right: parent.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
        T { anchors.right: parent.right; text: gp.tr("Element", "Стихия").toUpperCase(); color: gp.dim; font { pixelSize: 10; letterSpacing: 2; weight: Font.Medium } }
        T { anchors.right: parent.right; text: gp.title; color: gp.bright; font { pixelSize: 16; weight: Font.Bold } }
      }
      HoverHandler { cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered && m.page === "") { m.sel = "element"; m.byKey = false } }
      TapHandler { onTapped: m.act("element") }
    }

    // ── плитки ──
    Repeater {
      model: m.colL.slice(1).concat(m.colR)
      Item {
        id: cell
        required property string modelData
        required property int index
        readonly property bool onLeft: index < 5
        readonly property var d: m.info[modelData] || ({})
        readonly property bool hot: m.sel === modelData && m.page === ""
        x: onLeft ? 356 : 1012; y: onLeft ? 226 + index * 96 : 100 + (index - 5) * 96
        width: 72; height: 72
        opacity: m.page === "" ? 1 : 0.4
        transform: Translate { x: (1 - m.k) * (cell.onLeft ? -36 : 36) }
        Behavior on opacity { NumberAnimation { duration: 200 } }
        GdTile {
          visible: !cell.d.empty
          pal: gp; icon: cell.d.icon || ""; level: cell.d.level === undefined ? 2 : cell.d.level; rarity: cell.d.r || "common"; badge: cell.d.badge || ""; off: !!cell.d.off; hot: cell.hot
        }
        // пустой слот: уголки
        Item {
          visible: !!cell.d.empty; anchors.fill: parent
          Repeater { model: 4; Item { required property int index; x: index % 2 ? 72 : 0; y: index > 1 ? 72 : 0; rotation: [0, 90, 270, 180][index]
            Rectangle { width: 13; height: 1; color: gp.alpha(gp.fg, cell.hot ? 0.95 : 0.45) } Rectangle { width: 1; height: 13; color: gp.alpha(gp.fg, cell.hot ? 0.95 : 0.45) } } }
          GdIcon { anchors.centerIn: parent; size: 32; kind: cell.d.icon || ""; color: cell.hot ? gp.bright : gp.dim }
        }
        // клетки: сколько всего сетей, устройств, выходов; светлые — свои
        Grid {
          visible: (cell.d.grid || 0) > 0
          anchors { left: parent.right; leftMargin: 14 }
          columns: 3; spacing: 2
          Repeater { model: Math.min(9, cell.d.grid || 0); Rectangle { required property int index; width: 14; height: 14; color: gp.alpha(gp.fg, index < (cell.d.lit || 0) ? 0.45 : 0.12) } }
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered && m.page === "") { m.sel = cell.modelData; m.byKey = false } }
        TapHandler { acceptedButtons: Qt.LeftButton; enabled: m.page === ""; onTapped: m.act(cell.modelData) }
        TapHandler { acceptedButtons: Qt.RightButton; enabled: m.page === ""; onTapped: m.alt(cell.modelData) }
        WheelHandler { enabled: ["vol", "mic", "bright"].indexOf(cell.modelData) !== -1; onWheel: e => m.level(cell.modelData, e.angleDelta.y > 0 ? 1 : -1) }
      }
    }

    // ── сила и показатели ──
    Column {
      anchors { right: parent.right; rightMargin: 456 } y: 104
      opacity: hero.opacity
      T { anchors.right: parent.right; text: gp.tr("Power", "Сила"); font.pixelSize: 16 }
      Row {
        anchors.right: parent.right; spacing: 5
        Rectangle { y: 14; width: 9; height: 9; rotation: 45; antialiasing: true; color: "transparent"; border { width: 2; color: gp.gold } }
        T { text: m.power || ""; color: gp.gold; font { pixelSize: 52; weight: Font.Bold; letterSpacing: -2 } }
      }
    }
    Item {
      x: 1440 - 456 - 90; y: 198; width: 90; height: 5 * 34
      opacity: hero.opacity
      Rectangle { x: 89; width: 1; height: parent.height - 8; color: gp.alpha(gp.fg, 0.24) }
      Repeater {
        model: [["cpu", Math.round(stat.cpu * 100)], ["mem", Math.round(stat.mem * 100)], ["temp", Math.round(stat.temp)], ["disk", Math.round(stat.disk * 100)], ["battery", stat.hasBat ? Math.round(stat.charge * 100) : ""]]
        Item { required property var modelData; required property int index; y: index * 34; width: 76; height: 26
          T { anchors { right: ig.left; rightMargin: 11; verticalCenter: parent.verticalCenter } text: modelData[1]; font.pixelSize: 16 }
          GdIcon { id: ig; anchors { right: parent.right; verticalCenter: parent.verticalCenter } size: 19; kind: modelData[0]; color: gp.alpha(gp.fg, 0.85) } }
      }
    }

    // ── подсказка ── у левых плиток слева от них, у правых — справа
    GdTip {
      id: tip
      readonly property var d: m.info[m.sel] || ({})
      readonly property bool onLeft: m.colL.indexOf(m.sel) !== -1
      readonly property int row: onLeft ? m.colL.indexOf(m.sel) : m.colR.indexOf(m.sel)
      pal: gp
      visible: opacity > 0.01
      opacity: m.page === "" && !!d.t ? m.k : 0
      width: onLeft ? 318 : 318
      x: onLeft ? 22 : 1100
      readonly property real want: onLeft ? (row === 0 ? 212 : 226 + (row - 1) * 96) : 100 + row * 96
      y: Math.min(want, 900 - 60 - implicitHeight)
      height: implicitHeight
      rarity: d.off ? "common" : d.r || "common"
      title: String(d.t || ""); kind: d.k || ""; note: d.n || ""; keys: d.keys || []
      Behavior on opacity { NumberAnimation { duration: 140 } }
      Repeater { model: tip.d.bars || []; GdBar { required property var modelData; pal: gp; width: 290; ink: tip.ink; label: modelData[0]; v: modelData[1]; value: modelData[2]; tint: gp.light ? "#f2f2f0" : modelData[3]; labelW: 92; valueW: 62 } }
      Text { visible: text !== ""; width: 290; wrapMode: Text.Wrap; text: tip.d.text || ""; color: tip.ink; font { family: gp.font; pixelSize: 14 } lineHeight: 1.15 }
    }

    // ── раздел на месте фигуры ──
    Item {
      id: panel
      readonly property bool on: m.page === "wifi" || m.page === "bt" || m.page === "audio"
      property string kept: "wifi"
      onOnChanged: if (on) kept = m.page
      Connections { target: m; function onPageChanged() { if (panel.on) panel.kept = m.page } }
      readonly property var d: m.info[kept === "audio" ? "vol" : kept] || ({})
      x: 476; y: 128 + (on ? 0 : 14); width: 490; height: 640
      opacity: on ? m.k : 0; visible: opacity > 0.01
      Behavior on opacity { NumberAnimation { duration: 200 } }
      Behavior on y { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
      MouseArea { anchors.fill: parent }
      GdTip {
        anchors.fill: parent
        pal: gp; rarity: panel.d.off ? "common" : panel.d.r || "common"
        title: String(panel.d.t || ""); kind: panel.d.k || ""; note: panel.d.n || ""
        keys: [["↑↓", gp.tr("Row", "Строка")], ["↵", gp.tr("Select", "Выбрать")], ["Esc", gp.tr("Back", "Назад")]]
      }
      SectionBody {
        id: sbody
        x: 14; y: 76; width: parent.width - 28; height: parent.height - 76 - 46
        md: m.md; page: panel.on ? m.page : ""
        ink: "#d5d7d6"; litFill: gp.mix(gp.night, gp.accent, 0.55); litInk: "#ffffff"; hoverFill: Qt.rgba(1, 1, 1, 0.08); line: Qt.rgba(1, 1, 1, 0.2)
        radius: 0; size: 14; rowH: 38; field: Qt.rgba(1, 1, 1, 0.06); font: gp.font; bar: "fill"
        words: !gp.ru ? ({}) : ({ "wi-fi": "Wi-Fi", "bluetooth": "Bluetooth", "on": "включено", "off": "выключено", "saved": "сохранена", "saved  ": "сохранена  ", "connected": "подключено", "connect": "подключить", "disconnect": "отключить", "paired": "сопряжено",
          "new · pair": "новое · сопрячь", "saved · out of range": "Сохранённые, вне зоны", "+ hidden network": "+ Скрытая сеть", "⟳ rescan": "⟳ Искать заново", "⟳ scan for devices": "⟳ Искать устройства", "network name (ssid)": "имя сети (SSID)",
          "password for ": "пароль для ", "(empty — open network)": "(пусто — открытая сеть)", "auto-connect": "подключаться самой", "dns · applies now": "DNS, применится сразу", "dns": "DNS", "auto (router)": "авто (от роутера)", "password": "Пароль", "show password": "показать пароль",
          "hidden": "скрыт", "new password  (enter — save and connect)": "новый пароль  (Enter — сохранить и подключить)", "forget network": "забыть сеть", "press again to forget": "нажмите ещё раз, чтобы забыть", "press again to forget ": "нажмите ещё раз, чтобы забыть ", "trusted (auto-connect)": "доверенное (само подключается)",
          "forget device": "забыть устройство", "microphone": "микрофон", "muted": "без звука", "output": "Выход", "input": "Вход", "volume": "Громкость", "address": "адрес", "dns in use": "действующий DNS", "security": "защита", "mic level": "Громкость микрофона", "‹ hidden network": "‹ Скрытая сеть", "gateway": "шлюз" })
      }
    }

    // ── выбор стихии ──
    Item {
      id: wheel
      readonly property bool on: m.page === "element"
      x: 470; y: 250; width: 500; height: 380
      opacity: on ? m.k : 0; visible: opacity > 0.01
      Behavior on opacity { NumberAnimation { duration: 200 } }
      MouseArea { anchors.fill: parent }
      T { anchors.horizontalCenter: parent.horizontalCenter; y: -56; text: m.elements[m.pick][1].toUpperCase(); color: gp.bright; font { pixelSize: 38; weight: Font.Bold; letterSpacing: -0.8 } }
      GdRule { pal: gp; x: 90; y: 0; width: 320 }
      Repeater {
        model: m.elements
        Item {
          id: ge
          required property var modelData
          required property int index
          readonly property bool hot: m.pick === index
          width: 104; height: 104
          x: 42 + (index % 4) * 104; y: 40 + Math.floor(index / 4) * 116 + (index % 2 ? 22 : 0)
          Rectangle {
            anchors.centerIn: parent; width: 66; height: 66; rotation: 45; antialiasing: true
            gradient: Gradient { GradientStop { position: 0; color: ge.modelData[2] } GradientStop { position: 1; color: gp.mix(Qt.color(ge.modelData[2]), gp.night, 0.6) } }
            border { width: 2; color: Qt.rgba(1, 1, 1, ge.hot ? 1 : 0.5) }
            Rectangle { anchors { fill: parent; margins: ge.hot ? -7 : -2 } opacity: ge.hot ? 1 : 0; color: "transparent"; border { width: 1; color: gp.bright } Behavior on anchors.margins { NumberAnimation { duration: 140 } } }
          }
          GdMark { anchors.centerIn: parent; width: 46; height: 46; kind: ge.modelData[0]; color: ge.index ? "#ffffff" : "#1a1e23"; hole: ge.modelData[2] }
          HoverHandler { cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered) m.pick = ge.index }
          TapHandler { onTapped: m.wear(ge.index) }
        }
      }
      T { anchors.horizontalCenter: parent.horizontalCenter; y: 330; text: m.elements[m.pick][0] === gp.emblem ? gp.tr("Worn now", "Надето сейчас") : gp.tr("Changes the theme and the wallpaper", "Сменит тему и обои"); color: gp.dim; font.pixelSize: 14 }
    }

    // ── подвал ──
    Row {
      anchors { right: parent.right; rightMargin: 44; bottom: parent.bottom; bottomMargin: 15 }
      spacing: 22
      GdKey { visible: m.page === ""; pal: gp; cap: "S"; label: gp.tr("Figure", "Фигура"); size: 13 }
      GdKey { visible: m.page === ""; pal: gp; cap: "D"; label: gp.tr("Dashboard", "Дашборд"); size: 13 }
      GdKey { visible: m.page === ""; pal: gp; cap: "I"; label: gp.tr("Settings", "Настройки"); size: 13 }
      GdKey { visible: m.page === "element"; pal: gp; cap: "↵"; label: gp.tr("Wear", "Надеть"); size: 13 }
      GdKey { pal: gp; cap: "Esc"; label: m.page === "" ? gp.tr("Close", "Закрыть") : gp.tr("Back", "Назад"); size: 13 }
    }
  }
}
