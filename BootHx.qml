import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Заставка HEX при входе в сеанс: бежит журнал этой самой загрузки — строки ядра и «[  OK  ] Started …» от systemd с их
// настоящим временем (omarchy-hex-recon boot), затем «HEX» из шестнадцатеричных цифр, профиль и время загрузки, и всё
// рассыпается в цифры, открывая стол. Раз за вход, если bootIntro не выключен (зовёт BootModern); повтор — IPC widgets
// bootIntro. Клики не перехватывает, клавиатуру не берёт; нет журнала — ничего не показывает. ~3,6 с.
Scope {
  id: boot
  HxPal { id: pal }
  readonly property var look: pal

  property bool shown: false
  property var log: ({ lines: [] })
  property real run: 0        // 0…1 — журнал бежит
  property real logo: 0       // 0…1 — проступает надпись
  property real gone: 0       // 0…1 — рассыпается
  property int tick: 0        // кадр рассыпания (30 в секунду)

  function play() { if (!shown && !probe.running) probe.running = true }
  Process {
    id: probe
    command: [Quickshell.env("HOME") + "/.local/bin/omarchy-hex-recon", "boot"]
    stdout: StdioCollector {
      onStreamFinished: {
        try { boot.log = JSON.parse(text) } catch (e) { return }
        if (!boot.log.lines.length) return
        boot.run = 0; boot.logo = 0; boot.gone = 0
        boot.shown = true
        show.restart()
      }
    }
  }
  SequentialAnimation {
    id: show
    // с заминками, как настоящая загрузка: ядро — рывком, службы — ровнее
    NumberAnimation { target: boot; property: "run"; to: 0.38; duration: 420; easing.type: Easing.OutQuad }
    PauseAnimation { duration: 130 }
    NumberAnimation { target: boot; property: "run"; to: 0.62; duration: 500; easing.type: Easing.InQuad }
    PauseAnimation { duration: 90 }
    NumberAnimation { target: boot; property: "run"; to: 1; duration: 750; easing.type: Easing.OutCubic }
    NumberAnimation { target: boot; property: "logo"; to: 1; duration: 450 }
    PauseAnimation { duration: 750 }
    NumberAnimation { target: boot; property: "gone"; to: 1; duration: 480; easing.type: Easing.InQuad }
    ScriptAction { script: { boot.shown = false; boot.log = { lines: [] } } }
  }
  Timer { interval: 33; repeat: true; running: boot.shown && (boot.gone > 0 || (boot.logo > 0 && boot.logo < 1)); onTriggered: boot.tick++ }

  // буквы H E X 5×7, клетка — две цифры
  readonly property var letters: [["10001", "10001", "10001", "11111", "10001", "10001", "10001"], ["11111", "10000", "10000", "11110", "10000", "10000", "11111"], ["10001", "10001", "01010", "00100", "01010", "10001", "10001"]]
  function digit() { return "0123456789abcdef"[Math.floor(Math.random() * 16)] }
  function banner(y) {
    var out = "", n = tick, on = logo * 1.4
    for (var l = 0; l < 3; l++) {
      for (var x = 0; x < 5; x++) out += letters[l][y][x] === "1" && Math.random() < on ? digit() + digit() : "  "
      out += l < 2 ? "    " : ""
    }
    return out
  }
  // рассыпание: всё больше знаков становятся цифрами, потом пропадают
  function decay(s) {
    if (gone <= 0 || pal.decode === "off") return s
    var out = "", n = tick
    for (var i = 0; i < s.length; i++) { var r = Math.random(); out += s[i] === " " || r < gone * 1.5 - 0.5 ? " " : r < gone * 2 ? digit() : s[i] }
    return out
  }

  Variants {
    model: Quickshell.screens
    PanelWindow {
      id: win
      required property var modelData
      screen: modelData
      visible: boot.shown
      anchors { top: true; bottom: true; left: true; right: true }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "omarchy-boot"
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      mask: Region {}

      TextMetrics { id: ch; font.family: pal.font; font.pixelSize: pal.size; text: "0" }
      readonly property real cw: ch.advanceWidth
      readonly property int rh: pal.size + 4
      component T: Text {
        color: pal.fg
        font.family: pal.font; font.pixelSize: pal.size
        textFormat: Text.PlainText; elide: Text.ElideRight
      }

      Rectangle { anchors.fill: parent; color: pal.bg; opacity: 1 - Math.max(0, boot.gone * 1.6 - 0.6) }

      Item {
        id: tty
        anchors { fill: parent; margins: 10 }
        clip: true
        readonly property int fit: Math.floor(height / win.rh)
        readonly property int upto: Math.ceil(boot.log.lines.length * boot.run)
        readonly property int first: Math.max(0, upto - fit)
        opacity: 1 - 0.65 * boot.logo
        Repeater {
          model: Math.min(tty.fit, boot.log.lines.length)
          Row {
            id: ln
            required property int index
            readonly property var r: boot.log.lines[tty.first + index] || [0, "", ""]
            visible: tty.first + index < tty.upto
            y: index * win.rh
            T { width: win.cw * 9; visible: ln.r[1] !== ""; text: boot.decay(ln.r[1] === "ok" ? "[  OK  ]" : "[FAILED]"); color: ln.r[1] === "ok" ? pal.okay : pal.alert; font.bold: true }
            T { width: win.cw * 16; visible: ln.r[1] === ""; text: boot.decay("[" + " ".repeat(Math.max(0, 12 - ln.r[0].toFixed(6).length)) + ln.r[0].toFixed(6) + "]"); color: pal.accent2 }
            T { width: tty.width - x; text: boot.decay(ln.r[2]); color: ln.r[1] === "fail" ? pal.alert : ln.r[1] === "ok" ? pal.fg : pal.dim }
          }
        }
      }

      Rectangle {
        visible: boot.logo > 0
        anchors.centerIn: parent
        width: Math.round(win.cw * 50); height: win.rh * 13
        color: pal.bg
        border { width: 1; color: pal.accent }
        opacity: Math.min(1, boot.logo * 3) * (1 - boot.gone)
        Column {
          anchors.centerIn: parent
          Repeater {
            model: 7
            T { required property int index; text: boot.banner(index); color: pal.accent; font.bold: true; height: win.rh - 2 }
          }
          Item { width: 1; height: win.rh }
          T { anchors.horizontalCenter: parent.horizontalCenter; text: boot.decay(boot.log.user + "@" + boot.log.host + "  " + pal.profile); color: pal.bright }
          T { anchors.horizontalCenter: parent.horizontalCenter; text: boot.decay("linux " + boot.log.kernel + (boot.log.took ? ", booted in " + boot.log.took.replace(/(\d+\.\d)\d*s/, "$1 s") : "")); color: pal.dim }
        }
      }
    }
  }
}
