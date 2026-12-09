import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import Quickshell.Wayland

// Дашборд Mono — его HUD в духе YoRHa (agridyne/dotfiles-dt; своё, по его скриншоту), развёрнутый на весь экран:
// шапка BUNKER_LINK / UNIT_ID и время; три острова со стальными полосами — SYSTEM_CORE (машина, ядро, аптайм, CPU,
// GPU и полосы нагрузки «[|||....]» с графиками CPU / RAM), PROCESS_TABLE (шесть самых прожорливых процессов),
// RELAY / POWER / AUDIO_FEED (сеть, батарея, сейчас играет); внизу — бегущий лог и [ ALL SYSTEMS NOMINAL ].
// Клавиши: пробел — пауза, ← / → — трек, Esc и клик мимо — закрыть. Опрос — только пока открыт.
PanelWindow {
  id: win
  required property var host
  readonly property bool on: host.dashboardOpen && String(host.value("dashStyle")) === "mono"
  readonly property string mono: "JetBrainsMono Nerd Font"
  readonly property color ink: "#f2f2f3"
  readonly property color dim: Qt.rgba(0.95, 0.95, 0.95, 0.45)
  readonly property color edge: "#1f4163"

  property real t: 0
  visible: t > 0.001
  screen: host.focusedScreen
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Ignore
  color: "transparent"
  WlrLayershell.namespace: "omarchy-dashboard"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: on ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

  onOnChanged: {
    if (on) { closing.stop(); opening.restart(); sysProbe.running = true; psProbe.running = true }
    else { opening.stop(); closing.restart() }
  }
  NumberAnimation { id: opening; target: win; property: "t"; to: 1; duration: 280; easing.type: Easing.OutCubic }
  NumberAnimation { id: closing; target: win; property: "t"; to: 0; duration: 180; easing.type: Easing.InCubic }
  function close() { host.dashboardOpen = false }

  // ── данные ──
  SysStats { id: ss; live: win.on }
  property date now: new Date()
  Timer { interval: 1000; repeat: true; running: win.on; triggeredOnStart: true; onTriggered: win.now = new Date() }
  property var sys: ({})
  Process {
    id: sysProbe
    command: ["bash", "-c", "echo \"HOST=$(cat /etc/hostname 2>/dev/null || hostname)\"; . /etc/os-release 2>/dev/null; echo \"OS=$PRETTY_NAME\";" +
      "echo \"KERN=$(uname -r)\"; echo \"CPUM=$(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2- | sed 's/^ *//')\";" +
      "echo \"GPU=$(lspci 2>/dev/null | grep -m1 -E 'VGA|3D' | sed 's/.*: //; s/ (rev.*//')\";" +
      "echo \"UP=$(cut -d' ' -f1 /proc/uptime)\";" +
      "echo \"SSID=$(nmcli -t -f ACTIVE,SSID dev wifi 2>/dev/null | awk -F: '$1==\"yes\"{print $2; exit}')\";" +
      "echo \"SIG=$(nmcli -t -f IN-USE,SIGNAL dev wifi 2>/dev/null | awk -F: '$1==\"*\"{print $2; exit}')\";" +
      "dev=$(ip route show default 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i==\"dev\"){print $(i+1); exit}}'); echo \"DEV=$dev\";" +
      "echo \"IP=$(ip -4 -o addr show \"$dev\" 2>/dev/null | awk '{print $4; exit}')\";" +
      "[ -n \"$dev\" ] && echo \"RX=$(</sys/class/net/$dev/statistics/rx_bytes)\" && echo \"TX=$(</sys/class/net/$dev/statistics/tx_bytes)\""]
    stdout: StdioCollector {
      onStreamFinished: {
        var o = {}, lines = text.split("\n"), t = Date.now()
        for (var i = 0; i < lines.length; i++) { var k = lines[i].indexOf("="); if (k > 0) o[lines[i].slice(0, k)] = lines[i].slice(k + 1) }
        if (win.sys.RX && o.RX && win.lastT) {
          var dt = (t - win.lastT) / 1000
          win.rx = Math.max(0, (Number(o.RX) - Number(win.sys.RX)) / dt)
          win.tx = Math.max(0, (Number(o.TX) - Number(win.sys.TX)) / dt)
        }
        win.lastT = t
        win.sys = o
      }
    }
  }
  property real rx: 0
  property real tx: 0
  property double lastT: 0
  Timer { interval: 3000; repeat: true; running: win.on; onTriggered: if (!sysProbe.running) sysProbe.running = true }
  property var procs: []
  Process {
    id: psProbe
    // имя — последним: у процессов бывают пробелы в имени («Isolated Web Co»)
    command: ["sh", "-c", "ps -eo pcpu,pmem,comm --sort=-pcpu --no-headers | head -6"]
    stdout: StdioCollector {
      onStreamFinished: win.procs = text.trim().split("\n").filter(function(l) { return l !== "" }).map(function(l) {
        var f = l.trim().split(/\s+/); return { name: f.slice(2).join("_"), cpu: Number(f[0]), mem: Number(f[1]) }
      })
    }
  }
  Timer { interval: 3000; repeat: true; running: win.on; onTriggered: if (!psProbe.running) psProbe.running = true }

  readonly property var battery: UPower.displayDevice
  readonly property bool hasBattery: !!battery && battery.isLaptopBattery
  readonly property var player: {
    var l = Mpris.players.values
    for (var i = 0; i < l.length; i++) if (l[i].isPlaying) return l[i]
    return l.length ? l[0] : null
  }
  function bars(v, n) { var k = Math.round(Math.max(0, Math.min(1, v)) * n); return "[" + "|".repeat(k) + ".".repeat(n - k) + "]" }
  function pct(v) { return ("  " + Math.round(Math.max(0, v) * 100)).slice(-3) + "%" }
  function human(b) { return b >= 1048576 ? (b / 1048576).toFixed(1) + " MiB/s" : b >= 1024 ? Math.round(b / 1024) + " KiB/s" : Math.round(b) + " B/s" }
  function uptime(sec) { var d = Math.floor(sec / 86400), h = Math.floor(sec % 86400 / 3600), m = Math.floor(sec % 3600 / 60); return (d ? d + "D " : "") + h + "H " + m + "M" }
  function pad(s, n) { s = String(s); return s.length >= n ? s.slice(0, n) : s + " ".repeat(n - s.length) }
  readonly property bool alert: ss.cpu > 0.85 || ss.mem > 0.9 || ss.temp > 0.9

  // бегущий лог
  readonly property var logPool: ["> SCANNING_SECTOR 4A...", "> POD_LINK: STABLE", "> CACHE_FLUSH: OK", "> SYNCING_BLACK_BOX...",
    "> MEM_STREAM: VERIFIED", "> RELAY_HANDSHAKE: OK", "> NO_ERRORS_DETECTED"]
  property var log: ["> DEPLOYING_WIDE_HUD_MATRIX...", "> NO_ERRORS_DETECTED"]
  Timer {
    interval: 1800; repeat: true; running: win.on
    onTriggered: win.log = win.log.slice(-4).concat([win.logPool[Math.floor(Math.random() * win.logPool.length)]])
  }

  // ── клавиши и фон ──
  Item {
    anchors.fill: parent
    focus: win.on
    Keys.onPressed: function(e) {
      if (e.key === Qt.Key_Space && win.player) { win.player.togglePlaying(); e.accepted = true; return }
      if (e.key === Qt.Key_Right && win.player) { win.player.next(); e.accepted = true; return }
      if (e.key === Qt.Key_Left && win.player) { win.player.previous(); e.accepted = true; return }
      win.close(); e.accepted = true
    }
  }
  Rectangle { anchors.fill: parent; color: "black"; opacity: 0.72 * win.t }
  MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: win.close() }

  // остров со стальными полосами (внутренние компоненты не видят внешние id — только корневой win)
  component Island: Item {
    id: isl
    property string title: ""
    default property alias content: inner.data
    Rectangle { width: parent.width; height: 3; color: win.edge }
    Rectangle { y: parent.height - 3; width: parent.width; height: 3; color: win.edge }
    Rectangle { y: 4; width: parent.width; height: parent.height - 8; radius: 4; color: Qt.rgba(0.118, 0.118, 0.125, 0.94); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.08) }
    MouseArea { anchors.fill: parent }
    Text { x: 18; y: 16; text: isl.title; color: win.ink; font.family: win.mono; font.pixelSize: 13; font.bold: true }
    Rectangle { x: 18; y: 38; width: parent.width - 36; height: 1; color: Qt.rgba(1, 1, 1, 0.2) }
    Item { id: inner; x: 18; y: 48; width: parent.width - 36; height: parent.height - 62 }
  }
  component Line: Text {
    property bool faint: false
    color: faint ? win.dim : win.ink
    font.family: win.mono; font.pixelSize: 12
  }
  component Graph: Canvas {
    property var values: []
    height: 34
    onValuesChanged: requestPaint()
    onPaint: {
      var c = getContext("2d")
      c.reset()
      c.fillStyle = "#f2f2f3"
      var n = 30, w = width / n
      for (var i = 0; i < values.length; i++) {
        var h = Math.max(1, Math.round(values[i] * height))
        c.fillRect(Math.round((n - values.length + i) * w), height - h, Math.max(1, Math.round(w * 0.5)), h)
      }
      c.fillStyle = "rgba(242,242,243,0.3)"
      c.fillRect(0, height - 1, width, 1)
    }
  }

  Item {
    id: page
    anchors.centerIn: parent
    width: Math.min(1240, parent.width - 80)
    height: Math.min(parent.height - 60, 640)
    opacity: win.t
    scale: 0.98 + 0.02 * win.t

    // шапка
    Item {
      id: top
      width: parent.width; height: 64
      Column {
        Line { text: "BUNKER_LINK : " + (win.sys.SSID ? "ESTABLISHED [ | ]" : win.sys.DEV ? "WIRED [ = ]" : "LOST [ - ]"); font.bold: true; font.pixelSize: 15 }
        Line { text: "UNIT_ID     : " + String(win.sys.HOST || "2B_MODEL_S").toUpperCase() + "   //   POD_PROG : R010: LASER"; faint: true }
      }
      Column {
        anchors.right: parent.right
        Line { anchors.right: parent.right; text: Qt.formatTime(win.now, "HH:mm:ss"); font.pixelSize: 30; font.bold: true }
        Line { anchors.right: parent.right; text: Qt.formatDate(win.now, "yyyy.MM.dd // dddd").toUpperCase(); faint: true }
      }
    }

    Row {
      id: cols
      y: top.height + 16
      width: parent.width
      height: parent.height - y - 90
      spacing: 14
      readonly property real w3: (width - 2 * spacing) / 3

      Island {
        title: "SYSTEM_CORE"
        width: cols.w3; height: cols.height
        Column {
          width: parent.width; spacing: 3
          Line { width: parent.width; elide: Text.ElideRight; text: "OS     : " + String(win.sys.OS || "").toUpperCase() }
          Line { width: parent.width; elide: Text.ElideRight; text: "KERNEL : " + String(win.sys.KERN || "") }
          Line { text: "UPTIME : " + win.uptime(Number(win.sys.UP || 0)) }
          Line { width: parent.width; elide: Text.ElideRight; text: "CPU    : " + String(win.sys.CPUM || ""); faint: true }
          Line { width: parent.width; elide: Text.ElideRight; text: "GPU    : " + String(win.sys.GPU || ""); faint: true }
          Item { width: 1; height: 10 }
          Line { text: "CPU_LOAD : " + win.bars(ss.cpu, 14) + win.pct(ss.cpu) }
          Graph { width: parent.width; values: ss.cpuHist }
          Item { width: 1; height: 4 }
          Line { text: "RAM_USE  : " + win.bars(ss.mem, 14) + win.pct(ss.mem) }
          Graph { width: parent.width; values: ss.memHist }
          Item { width: 1; height: 4 }
          Line { text: "DISK     : " + win.bars(ss.disk, 14) + win.pct(ss.disk) }
          Line { text: "THERMAL  : " + win.bars(ss.temp, 14) + "  " + Math.round(ss.temp * 100) + " °C" }
        }
      }

      Island {
        title: "PROCESS_TABLE"
        width: cols.w3; height: cols.height
        Column {
          width: parent.width; spacing: 6
          Line { text: win.pad("NAME", 16) + win.pad("CPU", 7) + "MEM"; faint: true }
          Repeater {
            model: win.procs
            Column {
              required property var modelData
              width: parent.width
              Line { text: win.pad(String(modelData.name).toUpperCase(), 16) + win.pad(modelData.cpu.toFixed(1) + "%", 7) + modelData.mem.toFixed(1) + "%" }
              Line { text: win.bars(Math.min(1, modelData.cpu / 100), 24); faint: true; font.pixelSize: 10 }
            }
          }
          Item { width: 1; height: 10 }
          Line { text: "> TASK_MONITOR  [ ENTER: BTOP ]"; faint: true
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { win.close(); Quickshell.execDetached(["omarchy-launch-or-focus-tui", "btop"]) } } }
        }
      }

      Island {
        title: "RELAY // POWER // AUDIO_FEED"
        width: cols.w3; height: cols.height
        Column {
          width: parent.width; spacing: 3
          Line { width: parent.width; elide: Text.ElideRight; text: "LINK   : " + (win.sys.SSID || win.sys.DEV || "--") }
          Line { text: "SIGNAL : " + (win.sys.SIG ? win.bars(Number(win.sys.SIG) / 100, 10) + " " + win.sys.SIG + "%" : "--") }
          Line { text: "ADDR   : " + (win.sys.IP || "--"); faint: true }
          Line { text: "DOWN   : " + win.human(win.rx) }
          Line { text: "UP     : " + win.human(win.tx) }
          Item { width: 1; height: 10 }
          Line {
            visible: win.hasBattery
            text: "CELL   : " + win.bars(win.hasBattery ? win.battery.percentage : 0, 10) + " " + (win.hasBattery ? Math.round(win.battery.percentage * 100) : 0) + "%"
          }
          Line {
            visible: win.hasBattery
            text: "SOURCE : " + (win.hasBattery && win.battery.state === UPowerDeviceState.Charging ? "AC // CHARGING" : win.hasBattery && win.battery.state === UPowerDeviceState.Discharging ? "CELL // DISCHARGING" : "AC")
            faint: true
          }
          Item { width: 1; height: 10 }
          Line { text: "AUDIO_FEED : " + (win.player ? (win.player.isPlaying ? "STREAMING" : "PAUSED") : "SILENT"); font.bold: true }
          Line { width: parent.width; elide: Text.ElideRight; visible: !!win.player; text: "TRACK  : " + (win.player ? String(win.player.trackTitle || "--") : "") }
          Line { width: parent.width; elide: Text.ElideRight; visible: !!win.player; text: "SOURCE : " + (win.player ? String(win.player.trackArtist || win.player.identity || "--") : ""); faint: true }
          Line {
            visible: !!win.player && win.player.lengthSupported && win.player.length > 0
            text: win.player && win.player.length > 0 ? win.bars(win.player.position / win.player.length, 24) : ""
          }
          Line { visible: !!win.player; text: "[ ← PREV ]  [ SPACE " + (win.player && win.player.isPlaying ? "PAUSE" : "PLAY ") + " ]  [ NEXT → ]"; faint: true }
        }
      }
    }

    // лог и статус
    Column {
      anchors.bottom: parent.bottom
      width: parent.width
      Repeater { model: win.log; Line { required property string modelData; text: modelData; faint: true } }
      Item { width: 1; height: 6 }
      Line {
        anchors.horizontalCenter: parent.horizontalCenter
        text: win.alert ? "[ WARNING: SYSTEM STRAIN ]" : "[ ALL SYSTEMS NOMINAL ]"
        font.bold: true; font.pixelSize: 14
      }
    }
  }
}
