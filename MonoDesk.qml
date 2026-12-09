import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris

// Рабочий стол райса Mono (по мотивам agridyne/dotfiles-dt — KDE Plasma; его виджеты Kurve, YoRHa HUD, Thermal
// Monitor и часы — чужие плазмоиды без кода здесь, всё нарисовано заново по его скриншоту и настройкам):
//   слева  — Kurve: визуализатор cava «Blocks», ориентация Left (полосы растут от левого края), полоса 4 px через 5,
//            блоки 5 px через 4, цвет — белый; только пока что-то играет;
//   под ним — двоичные часы BCD: 6 столбцов (ЧЧ ММ СС) × 4 ряда (8 4 2 1), круги — белые / тусклые;
//   справа — HUD в духе YoRHa: BUNKER_LINK / SIGNAL_STR (Wi-Fi), UNIT_ID / POD_PROG / STATUS, полосы CPU_LOAD / RAM_USE /
//            VRAM_USED / GPU_LOAD «[|||.......]», бегущий лог печатной машинкой и [ ALL SYSTEMS NOMINAL ];
//            под ним — температуры CPU / GPU (его Thermal Monitor).
// Окно на нижнем слое во весь экран, без ввода (клики проходят на стол). Только у райса Mono (host.rice === "mono")
// или при monoDesk: true в widgets.json.
Scope {
  id: root
  required property var host
  readonly property bool on: host.value("monoDesk") === true || (host.value("monoDesk") !== false && host.rice === "mono")
  readonly property string font: "JetBrainsMono Nerd Font"

  // ── данные HUD: раз в 2 с, только пока стол Mono включён ──
  property real cpu: 0
  property real ram: 0
  property real gpu: -1
  property real vram: -1
  property real tCpu: -1
  property real tGpu: -1
  property int signal: -1
  property var prev: null
  Process {
    id: probe
    command: ["bash", "-c",
      "read -r _ u n s i w q sq st _ < /proc/stat; echo cpu $((u+n+s+i+w+q+sq+st)) $((i+w));" +
      "awk '/^MemTotal|^MemAvailable/{printf \"%s \", $2} END{print \"\"}' /proc/meminfo | sed 's/^/mem /';" +
      // GPU: AMD — gpu_busy_percent и VRAM; Intel (i915, xe) — доля текущей частоты от наибольшей
      "for d in /sys/class/drm/card[0-9]/device; do" +
      "  if [ -r $d/gpu_busy_percent ]; then echo gpu $(<$d/gpu_busy_percent) 100;" +
      "    [ -r $d/mem_info_vram_used ] && echo vram $(<$d/mem_info_vram_used) $(<$d/mem_info_vram_total); break; fi;" +
      "  c=${d%/device}; if [ -r $c/gt_act_freq_mhz ]; then echo gpu $(<$c/gt_act_freq_mhz) $(<$c/gt_max_freq_mhz); break; fi;" +
      "  g=$(ls -d $c/gt/gt0 2>/dev/null); if [ -n \"$g\" ] && [ -r $g/rps_act_freq_mhz ]; then echo gpu $(<$g/rps_act_freq_mhz) $(<$g/rps_max_freq_mhz); break; fi;" +
      "  f=$d/tile0/gt0/freq0; if [ -r $f/act_freq ]; then echo gpu $(<$f/act_freq) $(<$f/max_freq); break; fi;" +
      "done;" +
      "for z in /sys/class/thermal/thermal_zone*; do case $(<$z/type) in x86_pkg_temp|TCPU|k10temp) echo tcpu $(<$z/temp); break;; esac; done;" +
      "for h in /sys/class/hwmon/hwmon*; do case $(<$h/name) in amdgpu|nouveau|i915|xe) [ -r $h/temp1_input ] && { echo tgpu $(<$h/temp1_input); break; };; esac; done;" +
      "nmcli -t -f IN-USE,SIGNAL dev wifi 2>/dev/null | awk -F: '$1==\"*\"{print \"sig\", $2; exit}'"]
    stdout: StdioCollector {
      onStreamFinished: {
        var sig = -1, gpuSeen = false, tg = -1
        var lines = text.split("\n")
        for (var i = 0; i < lines.length; i++) {
          var f = lines[i].trim().split(/\s+/)
          if (f[0] === "cpu") {
            var total = Number(f[1]), idle = Number(f[2])
            if (root.prev && total > root.prev.total)
              root.cpu = Math.max(0, Math.min(1, 1 - (idle - root.prev.idle) / (total - root.prev.total)))
            root.prev = { total: total, idle: idle }
          } else if (f[0] === "mem" && Number(f[1]) > 0) root.ram = 1 - Number(f[2]) / Number(f[1])
          else if (f[0] === "gpu" && Number(f[2]) > 0) { root.gpu = Math.min(1, Number(f[1]) / Number(f[2])); gpuSeen = true }
          else if (f[0] === "vram" && Number(f[2]) > 0) root.vram = Number(f[1]) / Number(f[2])
          else if (f[0] === "tcpu") root.tCpu = Number(f[1]) / 1000
          else if (f[0] === "tgpu") tg = Number(f[1]) / 1000
          else if (f[0] === "sig") sig = Number(f[1])
        }
        if (!gpuSeen) root.gpu = -1
        root.tGpu = tg
        root.signal = sig
      }
    }
  }
  Timer { interval: 2000; repeat: true; running: root.on; triggeredOnStart: true; onTriggered: if (!probe.running) probe.running = true }

  // ── Kurve: cava, только пока что-то играет ──
  readonly property bool playing: Mpris.players.values.some(function(p) { return p.isPlaying })
  property var levels: []
  // как на его видео: полосы через каждые ~7 px по всей высоте экрана, квадратные блоки до ~17 % ширины
  readonly property int kBars: Math.max(40, Math.round((host.focusedScreen ? host.focusedScreen.height : 900) / 7))
  readonly property int kBlocks: 34
  Process {
    id: cava
    running: root.on && root.playing
    command: ["bash", "-c", "exec cava -p <(printf '%s' \"$1\")", "omarchy-mono-kurve",
      ["[general]", "bars = " + root.kBars, "framerate = 30", "[input]", "method = pipewire", "source = auto",
       "[output]", "method = raw", "raw_target = /dev/stdout", "data_format = ascii", "ascii_max_range = " + root.kBlocks,
       "bar_delimiter = 59", "frame_delimiter = 10", "[smoothing]", "noise_reduction = 70", ""].join("\n")]
    onRunningChanged: if (!running) { root.levels = []; kurve.requestPaint() }
    stdout: SplitParser {
      onRead: data => { root.levels = data.split(";").filter(function(x) { return x !== "" }).map(Number); kurve.requestPaint() }
    }
  }

  // ── двоичные часы ──
  property date now: new Date()
  Timer { interval: 1000; repeat: true; running: root.on; triggeredOnStart: true; onTriggered: root.now = new Date() }
  readonly property var digits: {
    var s = Qt.formatTime(now, "HHmmss")
    return [0, 1, 2, 3, 4, 5].map(function(i) { return Number(s.charAt(i)) })
  }

  // ── бегущий лог HUD ──
  readonly property var logLines: ["> DEPLOYING_WIDE_HUD_MATRIX...", "> MEM_STREAM: %HEX%", "> NO_ERRORS_DETECTED",
    "> SYNCING_BLACK_BOX...", "> SCANNING_SECTOR %SEC%", "> POD_LINK: STABLE", "> CACHE_FLUSH: OK"]
  property var log: ["> DEPLOYING_WIDE_HUD_MATRIX...", "> MEM_STREAM: A6 66 14 AD FC 18", "> NO_ERRORS_DETECTED"]
  property string typing: ""
  property string target: ""
  property int pick: 0
  function hex() { var o = []; for (var i = 0; i < 6; i++) o.push(("0" + Math.floor(Math.random() * 256).toString(16).toUpperCase()).slice(-2)); return o.join(" ") }
  Timer {
    interval: root.typing.length < root.target.length ? 45 : 2600
    repeat: true
    running: root.on
    onTriggered: {
      if (root.typing.length < root.target.length) { root.typing = root.target.slice(0, root.typing.length + 1); return }
      if (root.target !== "") root.log = root.log.slice(1).concat([root.target])
      root.pick = (root.pick + 1 + Math.floor(Math.random() * 3)) % root.logLines.length
      root.target = root.logLines[root.pick].replace("%HEX%", root.hex()).replace("%SEC%", String(Math.floor(Math.random() * 90) + 10))
      root.typing = ""
    }
  }
  // как у него: спиннер в [ | ] крутится, программа пода и строка статуса время от времени меняются
  readonly property var spins: ["|", "/", "-", "\\"]
  property int spinI: 0
  readonly property string spin: spins[spinI]
  Timer { interval: 250; repeat: true; running: root.on; onTriggered: root.spinI = (root.spinI + 1) % 4 }
  readonly property var pods: ["R010: LASER", "A060: P-SHIELD", "R020: MIRAGE", "A080: WIRE"]
  readonly property var statuses: ["ALL SYSTEMS NOMINAL", "CRITICAL CHECK REQUIRED", "ALL SYSTEMS NOMINAL", "SCAN IN PROGRESS"]
  property string pod: pods[0]
  property string status: statuses[1]
  Timer {
    interval: 9000; repeat: true; running: root.on
    onTriggered: {
      root.pod = root.pods[Math.floor(Math.random() * root.pods.length)]
      root.status = root.statuses[Math.floor(Math.random() * root.statuses.length)]
    }
  }
  readonly property bool alert: cpu > 0.85 || ram > 0.9 || tCpu > 90
  function bar(v) {
    if (v < 0) return "[ ---------- ]"
    var n = Math.round(Math.max(0, Math.min(1, v)) * 13)
    return "[" + "|".repeat(n) + ".".repeat(13 - n) + "]"
  }
  function pct(v) { return v < 0 ? " --" : ("  " + Math.round(v * 100)).slice(-3) }

  PanelWindow {
    id: win
    visible: root.on
    screen: root.host.focusedScreen
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "omarchy-mono-desk"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // ── Kurve: полосы горизонтальные, растут от левого края ──
    Canvas {
      id: kurve
      x: 0; y: 34
      width: win.width * 0.17; height: win.height - 34 - 34
      onPaint: {
        var c = getContext("2d")
        c.reset()
        var lv = root.levels
        if (!lv.length) return
        c.fillStyle = "#ffffff"
        var step = height / root.kBars, bw = Math.max(2, Math.round(step * 0.45))
        var blk = width / root.kBlocks, bl = bw
        for (var i = 0; i < lv.length; i++) {
          var y = Math.round(i * step + (step - bw) / 2)
          for (var b = 0; b < lv[i]; b++) {
            // квадратные точки-блоки, как у него на видео
            c.fillRect(Math.round(b * blk), y, bl, bw)
          }
        }
      }
    }

    // ── двоичные часы ──
    Grid {
      id: bcd
      readonly property real d: Math.round(win.height * 0.036)
      x: win.width * 0.045
      y: win.height * 0.762
      columns: 6
      spacing: Math.round(d * 0.1)
      Repeater {
        model: 24
        Rectangle {
          required property int index
          readonly property int col: index % 6
          readonly property int bit: 3 - Math.floor(index / 6)
          readonly property bool lit: (root.digits[col] >> bit) & 1
          width: bcd.d; height: bcd.d; radius: bcd.d / 2
          color: lit ? "#e6e6e7" : Qt.rgba(0.62, 0.62, 0.63, 0.55)
          Behavior on color { ColorAnimation { duration: 220 } }
        }
      }
    }

    // ── HUD ──
    Column {
      id: hud
      x: win.width * 0.7375
      y: win.height * 0.4
      spacing: 2
      readonly property int fs: Math.max(9, Math.round(win.height * 0.0112))
      Row {
        spacing: hud.fs * 2.5
        Column {
          Text { font.family: root.font; color: "#f2f2f3"; style: Text.Raised; styleColor: "#80000000"; font.pixelSize: hud.fs; text: "BUNKER_LINK : " + (root.signal >= 0 ? "ESTABLISHED [ " + root.spin + " ]" : "LOST [ - ]"); font.bold: true }
          Text { font.family: root.font; color: "#f2f2f3"; style: Text.Raised; styleColor: "#80000000"; font.pixelSize: hud.fs; text: "SIGNAL_STR  : " + (root.signal >= 0 ? root.signal + "." + (Math.round(root.now.getSeconds() * 1.7) % 10) + "%" : "--") }
        }
        Column {
          Text { font.family: root.font; color: "#f2f2f3"; style: Text.Raised; styleColor: "#80000000"; font.pixelSize: hud.fs; text: "UNIT_ID  : 2B_MODEL_S" }
          Text { font.family: root.font; color: "#f2f2f3"; style: Text.Raised; styleColor: "#80000000"; font.pixelSize: hud.fs; text: "POD_PROG : " + root.pod }
          Text { font.family: root.font; color: "#f2f2f3"; style: Text.Raised; styleColor: "#80000000"; font.pixelSize: hud.fs; text: "STATUS   : " + (root.alert ? "OVERLOAD" : "ANALYZING" + ".".repeat(root.now.getSeconds() % 4)); opacity: 0.45 }
        }
      }
      Item { width: 1; height: hud.fs * 0.6 }
      Text { text: "-".repeat(60); color: Qt.rgba(1, 1, 1, 0.3); font.family: root.font; font.pixelSize: hud.fs; font.letterSpacing: 1 }
      Item { width: 1; height: hud.fs * 0.6 }
      Row {
        spacing: hud.fs * 1.5
        Column {
          Text { font.family: root.font; color: "#f2f2f3"; style: Text.Raised; styleColor: "#80000000"; font.pixelSize: hud.fs; text: "CPU_LOAD : " + root.bar(root.cpu) + root.pct(root.cpu) + "%" }
          Text { font.family: root.font; color: "#f2f2f3"; style: Text.Raised; styleColor: "#80000000"; font.pixelSize: hud.fs; text: "RAM_USE  : " + root.bar(root.ram) + root.pct(root.ram) + "%" }
        }
        Column {
          Text { font.family: root.font; color: "#f2f2f3"; style: Text.Raised; styleColor: "#80000000"; font.pixelSize: hud.fs; text: "VRAM_USED: " + root.bar(root.vram) + root.pct(root.vram) }
          Text { font.family: root.font; color: "#f2f2f3"; style: Text.Raised; styleColor: "#80000000"; font.pixelSize: hud.fs; text: "GPU_LOAD : " + root.bar(root.gpu) + root.pct(root.gpu) }
        }
      }
      Item { width: 1; height: hud.fs * 0.6 }
      Text { text: "-".repeat(60); color: Qt.rgba(1, 1, 1, 0.3); font.family: root.font; font.pixelSize: hud.fs; font.letterSpacing: 1 }
      Item { width: 1; height: hud.fs * 0.4 }
      Row {
        spacing: hud.fs * 1.5
        Column {
          Repeater {
            model: root.log
            Text { font.family: root.font; color: "#f2f2f3"; style: Text.Raised; styleColor: "#80000000"; font.pixelSize: hud.fs; required property string modelData; text: modelData; opacity: 0.4 }
          }
          Text { font.family: root.font; color: "#f2f2f3"; style: Text.Raised; styleColor: "#80000000"; font.pixelSize: hud.fs; text: root.typing + (root.now.getSeconds() % 2 ? "_" : " "); opacity: 0.6 }
        }
        Column {
          Text { font.family: root.font; color: "#f2f2f3"; style: Text.Raised; styleColor: "#80000000"; font.pixelSize: hud.fs; text: "BLACK_BOX_SYNC : 99." + (root.now.getSeconds() % 10) + "%"; opacity: 0.4 }
          Text { font.family: root.font; color: "#f2f2f3"; style: Text.Raised; styleColor: "#80000000"; font.pixelSize: hud.fs; text: "LOGICAL_VIRUS  : " + (root.alert ? "DETECTED" : "CLEAR"); opacity: 0.4 }
          Text { font.family: root.font; color: "#f2f2f3"; style: Text.Raised; styleColor: "#80000000"; font.pixelSize: hud.fs; text: "RELAY_STATION  : ORBITAL"; opacity: 0.4 }
        }
      }
      Item { width: 1; height: hud.fs * 0.8 }
      Text {
        font.family: root.font; color: "#f2f2f3"; style: Text.Raised; styleColor: "#80000000"; font.pixelSize: hud.fs
        anchors.horizontalCenter: parent.horizontalCenter
        text: "[ " + (root.alert ? "WARNING: SYSTEM STRAIN" : root.status) + " ]"
        font.bold: true
      }
      Item { width: 1; height: hud.fs * 1.2 }
      // Thermal Monitor
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: hud.fs * 3
        Repeater {
          model: [{ v: root.tCpu, n: "CPU Temperature" }, { v: root.tGpu, n: "GPU Temperature" }]
          Column {
            required property var modelData
            visible: modelData.v >= 0
            Text { font.family: root.font; color: "#f2f2f3"; style: Text.Raised; styleColor: "#80000000"; anchors.horizontalCenter: parent.horizontalCenter; text: Math.round(modelData.v) + " °C"; font.pixelSize: hud.fs * 0.85 }
            Text { font.family: root.font; color: "#f2f2f3"; style: Text.Raised; styleColor: "#80000000"; anchors.horizontalCenter: parent.horizontalCenter; text: modelData.n; font.pixelSize: hud.fs * 0.6; opacity: 0.7 }
          }
        }
      }
    }
  }
}
