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
  // размеры HUD — здесь, а не в hud: вложенные компоненты (L, Dash) видят только корень файла
  readonly property int hudFs: Math.max(8, Math.round(Math.min((host.focusedScreen ? host.focusedScreen.height : 900) * 0.0111, (host.focusedScreen ? host.focusedScreen.width : 1440) * 0.00625)))
  readonly property real sw: host.focusedScreen ? host.focusedScreen.width : 1440
  readonly property real sh: host.focusedScreen ? host.focusedScreen.height : 900
  readonly property real hudW: (host.focusedScreen ? host.focusedScreen.width : 1440) * 0.246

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
    // только встроенные команды bash — один процесс раз в 2 с (CPU, RAM и Wi-Fi читаются ниже из /proc без процессов)
    command: ["bash", "-c",
      // GPU: AMD — gpu_busy_percent и VRAM; Intel (i915, xe) — доля текущей частоты от наибольшей
      "shopt -s nullglob; for d in /sys/class/drm/card[0-9]/device; do" +
      "  if [ -r $d/gpu_busy_percent ]; then echo gpu $(<$d/gpu_busy_percent) 100;" +
      "    [ -r $d/mem_info_vram_used ] && echo vram $(<$d/mem_info_vram_used) $(<$d/mem_info_vram_total); break; fi;" +
      "  c=${d%/device}; if [ -r $c/gt_act_freq_mhz ]; then echo gpu $(<$c/gt_act_freq_mhz) $(<$c/gt_max_freq_mhz); break; fi;" +
      "  g=$c/gt/gt0; if [ -r $g/rps_act_freq_mhz ]; then echo gpu $(<$g/rps_act_freq_mhz) $(<$g/rps_max_freq_mhz); break; fi;" +
      "  f=$d/tile0/gt0/freq0; if [ -r $f/act_freq ]; then echo gpu $(<$f/act_freq) $(<$f/max_freq); break; fi;" +
      "done;" +
      "for z in /sys/class/thermal/thermal_zone*; do case $(<$z/type) in x86_pkg_temp|TCPU|k10temp) echo tcpu $(<$z/temp); break;; esac; done;" +
      "for h in /sys/class/hwmon/hwmon*; do case $(<$h/name) in amdgpu|nouveau|i915|xe) [ -r $h/temp1_input ] && { echo tgpu $(<$h/temp1_input); break; };; esac; done"]
    stdout: StdioCollector {
      onStreamFinished: {
        var gpuSeen = false, tg = -1
        var lines = text.split("\n")
        for (var i = 0; i < lines.length; i++) {
          var f = lines[i].trim().split(/\s+/)
          if (f[0] === "gpu" && Number(f[2]) > 0) { root.gpu = Math.min(1, Number(f[1]) / Number(f[2])); gpuSeen = true }
          else if (f[0] === "vram" && Number(f[2]) > 0) root.vram = Number(f[1]) / Number(f[2])
          else if (f[0] === "tcpu") root.tCpu = Number(f[1]) / 1000
          else if (f[0] === "tgpu") tg = Number(f[1]) / 1000
        }
        if (!gpuSeen) root.gpu = -1
        root.tGpu = tg
      }
    }
  }
  FileView {
    id: statFile; path: "/proc/stat"; printErrors: false; blockLoading: true
    onLoaded: {
      var f = text().split("\n", 1)[0].trim().split(/\s+/), total = 0
      for (var i = 1; i <= 8 && i < f.length; i++) total += Number(f[i])
      var idle = Number(f[4]) + Number(f[5])
      if (root.prev && total > root.prev.total)
        root.cpu = Math.max(0, Math.min(1, 1 - (idle - root.prev.idle) / (total - root.prev.total)))
      root.prev = { total: total, idle: idle }
    }
  }
  FileView {
    id: memFile; path: "/proc/meminfo"; printErrors: false; blockLoading: true
    onLoaded: {
      var t = text(), tot = /MemTotal:\s+(\d+)/.exec(t), av = /MemAvailable:\s+(\d+)/.exec(t)
      if (tot && av && Number(tot[1]) > 0) root.ram = 1 - Number(av[1]) / Number(tot[1])
    }
  }
  // сила Wi-Fi — nmcli раз в 30 с (/proc/net/wireless у этого драйвера пустой; сигнал меняется медленно)
  Process {
    id: wifiProbe
    command: ["nmcli", "-t", "-f", "IN-USE,SIGNAL", "dev", "wifi"]
    stdout: StdioCollector {
      onStreamFinished: {
        var l = text.split("\n").filter(function(x) { return x.indexOf("*:") === 0 })
        root.signal = l.length ? Number(l[0].split(":")[1]) : -1
      }
    }
  }
  Timer { interval: 30000; repeat: true; running: root.on; triggeredOnStart: true; onTriggered: if (!wifiProbe.running) wifiProbe.running = true }
  Timer {
    interval: 2000; repeat: true; running: root.on; triggeredOnStart: true
    onTriggered: { statFile.reload(); memFile.reload(); if (!probe.running) probe.running = true }
  }

  // ── Kurve: cava, только пока что-то играет ──
  readonly property bool playing: Mpris.players.values.some(function(p) { return p.isPlaying })
  property var levels: []
  property string lastRaw: ""
  property bool audible: false
  // как на его видео: полосы через каждые ~7 px по всей высоте экрана, квадратные блоки до ~17 % ширины
  readonly property int kBars: 2 * Math.max(20, Math.round(sh * 0.695 / 6 / 2))  // как у него: полоса через 6 px (целых — без полупикселей); cava в стерео — только чётное
  readonly property int kBlocks: 30  // шаг плитки — 6 px, ширина полосы = уровень × шаг
  Process {
    id: cava
    running: root.on && root.playing
    // source = auto у pipewire слушает не вывод (одни нули) — берём имя текущего устройства вывода
    command: ["bash", "-c", "src=$(wpctl inspect @DEFAULT_AUDIO_SINK@ 2>/dev/null | sed -n 's/.*node.name = \"\\(.*\\)\"/\\1/p' | head -1); " +
      "exec cava -p <(printf '%s' \"${1//@SINK@/${src:-auto}}\")", "omarchy-mono-kurve",
      ["[general]", "bars = " + root.kBars, "framerate = 30", "[input]", "method = pipewire", "source = @SINK@",
       "[output]", "method = raw", "raw_target = /dev/stdout", "data_format = ascii", "ascii_max_range = " + root.kBlocks,
       "bar_delimiter = 59", "frame_delimiter = 10", "[smoothing]", "noise_reduction = 70", ""].join("\n")]
    onRunningChanged: if (!running) { root.levels = []; root.lastRaw = ""; root.audible = false }
    stdout: SplitParser {
      // одинаковый кадр (в тишине cava шлёт одни нули) — не трогать: никаких пересчётов полос
      onRead: data => {
        if (data === root.lastRaw) return
        root.lastRaw = data
        var l = data.split(";").filter(function(x) { return x !== "" }).map(Number)
        root.levels = l
        root.audible = l.some(function(v) { return v > 0 })
      }
    }
  }

  // ── двоичные часы ──
  property date now: new Date()
  Timer { interval: 1000; repeat: true; running: root.on; triggeredOnStart: true; onTriggered: root.now = new Date() }
  readonly property var digits: {
    var s = Qt.formatTime(now, "HHmmss")
    return [0, 1, 2, 3, 4, 5].map(function(i) { return Number(s.charAt(i)) })
  }

  // ── HUD как на его видео: значения «живут» ~5 раз в секунду (спиннер, SIGNAL_STR, MEM_STREAM, BLACK_BOX_SYNC),
  // POD_PROG и статус иногда меняются, блок нагрузки изредка гаснет на кадр; лог из трёх строк — неподвижный ──
  readonly property var spins: ["|", "/", "-", "\\"]
  property int spinI: 0
  readonly property string spin: spins[spinI]
  property real sigJit: 0
  property string memHex: "A6 66 14 AD FC 18"
  property real boxSync: 99.3
  property bool loadDim: false
  function hex() { var o = []; for (var i = 0; i < 6; i++) o.push(("0" + Math.floor(Math.random() * 256).toString(16).toUpperCase()).slice(-2)); return o.join(" ") }
  Timer {
    interval: 200; repeat: true; running: root.on
    onTriggered: {
      root.spinI = (root.spinI + 1) % 4
      root.sigJit = Math.random()
      root.memHex = root.hex()
      root.boxSync = 98.5 + Math.random() * 1.4
      root.loadDim = Math.random() < 0.12
    }
  }
  readonly property var pods: ["R010: LASER", "A060: P-SHIELD", "R050: SPEAR", "A080: WIRE"]
  readonly property var statuses: ["CRITICAL CHECK REQUIRED", "ALL SYSTEMS NOMINAL"]
  property string pod: pods[0]
  property string status: statuses[0]
  Timer { interval: 1300; repeat: true; running: root.on; onTriggered: if (Math.random() < 0.35) root.pod = root.pods[Math.floor(Math.random() * root.pods.length)] }
  Timer { interval: 12000; repeat: true; running: root.on; onTriggered: root.status = root.statuses[Math.floor(Math.random() * root.statuses.length)] }
  readonly property bool alert: cpu > 0.85 || ram > 0.9 || tCpu > 90
  function bar(v) {
    if (v < 0) return "[.............]"
    var n = Math.round(Math.max(0, Math.min(1, v)) * 13)
    return "[" + "|".repeat(n) + ".".repeat(13 - n) + "]"
  }
  function pct(v) { return v < 0 ? " --" : ("  " + Math.round(v * 100)).slice(-3) }

  // Три маленьких окна вместо одного во весь экран: HUD обновляется 5 раз в секунду, и полноэкранный слой
  // перерисовывался и композитился целиком (~3,7 % ядра); теперь каждое окно — только свой прямоугольник,
  // а Kurve существует, только пока cava что-то слышит.
  component DeskWin: PanelWindow {
    screen: root.host.focusedScreen
    anchors { left: true; top: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "omarchy-mono-desk"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  }

  // ── Kurve: полосы горизонтальные, растут от левого края, от 3,5 % до 73 % высоты (как у него) ──
  DeskWin {
    visible: root.on && root.audible
    margins.top: Math.round(root.sh * 0.035)
    implicitWidth: Math.round(root.sw * 0.125)
    implicitHeight: root.kBars * 6
    // полосы — плиткой из точки (mono-kurve-dot.png / @2x: точка 3,5×2,5 через 6 px, как у него 4×3 через 7 на 1080p;
    // прозрачные пиксели — белые, а строки — по целым пикселям: иначе края точек темнели), а не Canvas: на кадр меняется только ширина
    // полос, рисует сцен-граф на GPU (Canvas 30 раз в секунду растеризовал ~1000 квадратов на CPU)
    Column {
      id: kurve
      anchors.fill: parent
      readonly property int step: 6
      readonly property int blk: 6
      Repeater {
        model: root.kBars
        Item {
          required property int index
          width: kurve.width; height: kurve.step
          Image {
            y: 2
            width: Math.round((root.levels[index] || 0) * kurve.blk)
            visible: width > 0
            source: "mono-kurve-dot.png"   // и @2x — Qt берёт его сам на экране 2×; плитка = шаг блока, точка 3 px
            fillMode: Image.TileHorizontally
            smooth: false
          }
        }
      }
    }
  }

  // ── двоичные часы ──
  DeskWin {
    visible: root.on
    margins.left: Math.round(root.sw * 0.045)
    margins.top: Math.round(root.sh * 0.762)
    implicitWidth: bcd.implicitWidth
    implicitHeight: bcd.implicitHeight
    Grid {
      id: bcd
      readonly property real d: Math.round(root.sh * 0.036)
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
        }
      }
    }
  }

  // ── HUD (его YoRHa HUD + Thermal Monitor): ширина ~24,5 % экрана от 73,75 %, края обрезают длинные строки ──
  DeskWin {
    visible: root.on
    margins.left: Math.round(root.sw * 0.7375)
    margins.top: Math.round(root.sh * 0.398)
    implicitWidth: hud.width
    implicitHeight: hud.height
    Item {
      id: hud
      width: root.hudW
      height: fs * 25
      clip: true
      readonly property int fs: root.hudFs
      readonly property real lh: fs * 1.25
      component L: Text {
        property bool faint: false
        font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.hudFs
        color: faint ? Qt.rgba(0.95, 0.95, 0.96, 0.42) : "#f0f0f1"
        style: Text.Raised; styleColor: "#66000000"
      }
      component Dash: Text {
        width: root.hudW
        clip: true
        text: "- ".repeat(80)
        font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.hudFs * 0.8
        color: Qt.rgba(1, 1, 1, 0.28)
      }

      // связь и под
      L { y: 0; text: "BUNKER_LINK : " + (root.signal >= 0 ? "ESTABLISHED [ " + root.spin + " ]" : "LOST [ - ]"); font.bold: true }
      L { y: hud.lh; text: "SIGNAL_STR  : " + (root.signal >= 0 ? (97.4 + root.sigJit * 2.5).toFixed(1) + "%" : "--") }
      Column {
        anchors.right: parent.right
        L { text: "UNIT_ID   : 2B_MODEL_S" }
        L { text: "POD_PROG  : " + root.pod }
        L { text: "STATUS    : " + (root.alert ? "OVERLOAD" : "ANALYZING..."); faint: true }
      }
      Dash { y: hud.lh * 3.6 }

      // нагрузка: изредка гаснет на кадр
      Item {
        y: hud.lh * 5.2
        width: hud.width; height: hud.lh * 2
        opacity: root.loadDim ? 0.35 : 1
        L { y: 0; text: "CPU_LOAD : " + root.bar(root.cpu) + root.pct(root.cpu) + "%" }
        L { y: hud.lh; text: "RAM_USE  : " + root.bar(root.ram) + root.pct(root.ram) + "%" }
        L { x: hud.width * 0.508; y: 0; text: "VRAM_USED: " + root.bar(root.vram) + root.pct(root.vram) + (root.vram >= 0 ? "%" : "") }
        L { x: hud.width * 0.508; y: hud.lh; text: "GPU_LOAD : " + root.bar(root.gpu) + root.pct(root.gpu) + (root.gpu >= 0 ? "%" : "") }
      }
      Dash { y: hud.lh * 7.6 }
      Rectangle { x: hud.width * 0.585; y: hud.lh * 7.45; width: 1; height: hud.lh * 0.55; color: Qt.rgba(1, 1, 1, 0.6) }

      // неподвижный лог и чёрный ящик (обрезается краем, как у него «ORBITA…»)
      L { y: hud.lh * 9.3; text: "> DEPLOYING_WIDE_HUD_MATRIX..."; faint: true }
      L { y: hud.lh * 10.3; text: "> MEM_STREAM: " + root.memHex; faint: true }
      L { y: hud.lh * 11.3; text: "> NO_ERRORS_DETECTED"; faint: true }
      L { x: hud.width * 0.645; y: hud.lh * 9.3; text: "BLACK_BOX_SYNC : " + root.boxSync.toFixed(1) + "%"; faint: true }
      L { x: hud.width * 0.645; y: hud.lh * 10.3; text: "LOGICAL_VIRUS  : " + (root.alert ? "DETECTED" : "CLEAR"); faint: true }
      L { x: hud.width * 0.645; y: hud.lh * 11.3; text: "RELAY_STATION  : ORBITAL"; faint: true }

      L {
        anchors.horizontalCenter: parent.horizontalCenter
        y: hud.lh * 13.1
        text: "[ " + (root.alert ? "WARNING: SYSTEM STRAIN" : root.status) + " ]"
        font.bold: true
      }

      // Thermal Monitor
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: hud.lh * 15.4
        spacing: hud.fs * 2.2
        Repeater {
          model: [{ v: root.tCpu, n: "CPU Temperature" }, { v: root.tGpu, n: "GPU Temperature" }]
          Column {
            required property var modelData
            visible: modelData.v >= 0
            L { anchors.horizontalCenter: parent.horizontalCenter; text: Math.round(modelData.v) + " °C"; font.pixelSize: hud.fs * 0.8 }
            L { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.n; font.pixelSize: hud.fs * 0.62; faint: true }
          }
        }
      }
    }
  }
}
