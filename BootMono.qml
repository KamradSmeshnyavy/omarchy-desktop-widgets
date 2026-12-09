import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Заставка Mono при входе в сеанс — в духе его загрузочной темы Plymouth dotLock (vrag; у неё нет лицензии, картинки
// не взяты — всё нарисовано здесь): чёрный экран, в центре загорается точка в кольце, от неё расходится и гаснет
// большой круг, сверху проносятся дуги, затем собирается эмблема — дуги сверху и снизу, линии с боков к крайним
// точкам, три точки снизу; под ней печатается «BUNKER_LINK : ESTABLISHED», и всё растворяется в рабочий стол.
// Раз за вход (метка $XDG_RUNTIME_DIR/omarchy-mono-boot) у райса Mono, если bootIntro не выключен; повтор — IPC
// widgets bootIntro. Клики не перехватывает, клавиатуру не берёт. ~2,6 с, рисует только пока идёт.
Scope {
  id: boot
  required property var host

  readonly property bool enabled: host.rice === "mono" && host.value("bootIntro") !== false
  readonly property string marker: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/omarchy-mono-boot"

  property bool shown: false
  property real t: 0          // 0…1 — ход заставки
  property real fade: 0       // 0…1 — растворение в стол
  property string typed: ""
  readonly property string line: "BUNKER_LINK : ESTABLISHED"
  function ph(a, b) { return Math.max(0, Math.min(1, (t - a) / (b - a))) }
  function ease(x) { return 1 - Math.pow(1 - x, 3) }

  Process {
    id: check
    command: ["sh", "-c", "test -e \"$1\" && echo seen || { touch \"$1\"; echo new; }", "sh", boot.marker]
    stdout: StdioCollector { onStreamFinished: if (text.trim() === "new") boot.play() }
  }
  Timer { interval: 1200; running: true; onTriggered: if (boot.enabled) check.running = true }

  function play() {
    t = 0; fade = 0; typed = ""
    shown = true
    run.restart()
  }
  SequentialAnimation {
    id: run
    NumberAnimation { target: boot; property: "t"; from: 0; to: 1; duration: 2200; easing.type: Easing.Linear }
    PauseAnimation { duration: 250 }
    NumberAnimation { target: boot; property: "fade"; from: 0; to: 1; duration: 450; easing.type: Easing.InOutCubic }
    ScriptAction { script: boot.shown = false }
  }
  // печать строки во второй половине
  onTChanged: {
    var n = Math.floor(line.length * ph(0.62, 0.92))
    if (n !== typed.length) typed = line.slice(0, n)
    for (var i = 0; i < canvases.length; i++) canvases[i].requestPaint()
  }
  property var canvases: []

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

      Rectangle { anchors.fill: parent; color: "black"; opacity: 1 - boot.fade }

      Canvas {
        id: cv
        anchors.fill: parent
        opacity: 1 - boot.fade
        Component.onCompleted: boot.canvases = boot.canvases.concat([cv])
        Component.onDestruction: boot.canvases = boot.canvases.filter(function(c) { return c !== cv })
        onPaint: {
          var c = getContext("2d")
          c.reset()
          var cx = width / 2, cy = height / 2 - 20, u = Math.min(width, height) / 1080
          c.strokeStyle = "#ffffff"; c.fillStyle = "#ffffff"; c.lineCap = "round"
          // 1. точка в кольце загорается (0…0.12)
          var a = boot.ease(boot.ph(0.0, 0.12))
          c.globalAlpha = a
          c.lineWidth = 2 * u
          c.beginPath(); c.arc(cx, cy, 11 * u, 0, 2 * Math.PI); c.stroke()
          var core = 5 * u + 3 * u * boot.ph(0.35, 0.5)
          c.beginPath(); c.arc(cx, cy, core, 0, 2 * Math.PI); c.fill()
          // 2. большой круг расходится и гаснет (0.08…0.35)
          var e = boot.ph(0.08, 0.35)
          if (e > 0 && e < 1) {
            c.globalAlpha = 1 - e
            c.lineWidth = 2 * u
            c.beginPath(); c.arc(cx, cy, (20 + 150 * boot.ease(e)) * u, -Math.PI / 2 + 0.05, 1.5 * Math.PI - 0.05); c.stroke()
          }
          // 3. дуги проносятся сверху (0.3…0.5)
          var s = boot.ph(0.3, 0.5)
          if (s > 0 && s < 1) {
            c.globalAlpha = Math.sin(s * Math.PI)
            c.lineWidth = 3 * u
            var rot = -Math.PI * 0.85 + s * Math.PI * 0.7
            c.beginPath(); c.arc(cx, cy, 80 * u, rot, rot + 0.6); c.stroke()
            c.lineWidth = 2 * u
            c.beginPath(); c.arc(cx, cy, 55 * u, rot + 0.3, rot + 0.8); c.stroke()
          }
          // 4. эмблема собирается (0.48…0.75)
          var g = boot.ease(boot.ph(0.48, 0.75))
          if (g > 0) {
            c.globalAlpha = g
            c.lineWidth = 3 * u
            var r = 56 * u, sp = 0.62 * g
            c.beginPath(); c.arc(cx, cy, r, -Math.PI / 2 - sp, -Math.PI / 2 + sp); c.stroke()        // дуга сверху
            c.beginPath(); c.arc(cx, cy, r, Math.PI / 2 - sp, Math.PI / 2 + sp); c.stroke()          // дуга снизу
            c.beginPath(); c.arc(cx, cy, r, Math.PI - sp * 0.5, Math.PI + sp * 0.5); c.stroke()      // слева
            c.beginPath(); c.arc(cx, cy, r, -sp * 0.5, sp * 0.5); c.stroke()                          // справа
            c.lineWidth = 2 * u
            c.beginPath(); c.arc(cx, cy, 86 * u, Math.PI / 2 - 0.55 * g, Math.PI / 2 + 0.55 * g); c.stroke()
            c.beginPath(); c.arc(cx, cy, 100 * u, -Math.PI / 2 - 0.25 * g, -Math.PI / 2 + 0.25 * g); c.stroke()
            // линии с боков к крайним точкам
            var L = 150 * u * g
            for (var k = -1; k <= 1; k += 2) {
              c.lineWidth = 1.6 * u
              c.beginPath(); c.moveTo(cx + k * 22 * u, cy - 4 * u); c.lineTo(cx + k * (22 * u + L), cy - 4 * u); c.stroke()
              c.beginPath(); c.moveTo(cx + k * 30 * u, cy + 4 * u); c.lineTo(cx + k * (30 * u + L * 0.8), cy + 4 * u); c.stroke()
              c.beginPath(); c.arc(cx + k * (34 * u + L * 1.05), cy, 4 * u, 0, 2 * Math.PI); c.fill()
            }
            // три точки снизу
            for (var d = -1; d <= 1; d++) {
              c.globalAlpha = g * boot.ph(0.6 + (d + 1) * 0.04, 0.7 + (d + 1) * 0.04)
              c.beginPath(); c.arc(cx + d * 14 * u, cy + 40 * u, 2.6 * u, 0, 2 * Math.PI); c.fill()
            }
          }
        }
      }

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height / 2 + Math.min(parent.width, parent.height) * 0.15
        opacity: 1 - boot.fade
        text: boot.typed + (boot.typed.length > 0 && boot.typed.length < boot.line.length ? "_" : "")
        color: "#e8e8e9"
        font.family: Qt.fontFamilies().indexOf("JetBrainsMono Nerd Font") !== -1 ? "JetBrainsMono Nerd Font" : "monospace"
        font.pixelSize: Math.round(Math.min(parent.width, parent.height) * 0.016)
        font.letterSpacing: 2
      }
    }
  }
}
