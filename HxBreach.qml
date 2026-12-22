import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

// Новое окно «расшифровывается»: поверх него сетка шестнадцатеричных цифр, она открывается волной за 0.4 с
// (shaders/hxdecode.frag). Режим — pal.decode: windows — открытые окна, all — ещё и окна стола, на который перешли.
// Только с темой HEX. Слой живёт, пока идёт эффект, мышь и клавиатуру не берёт. Имя слоя без анимации — в hypr/windows.lua.
Scope {
  id: root
  HxPal { id: pal }
  property var wins: []           // [{ x, y, w, h, seed }]
  property var fresh: []          // адреса окон, открывшихся, пока ждём hyprctl
  property bool desk: false
  property bool again: false
  property real k: 1
  readonly property bool wanted: pal.ok && (pal.decode === "windows" || pal.decode === "all")

  Connections {
    target: Hyprland
    enabled: root.wanted
    function onRawEvent(e) {
      if (e.name === "openwindow") root.fresh = root.fresh.concat(["0x" + String(e.data).split(",")[0]])
      else if (e.name === "workspace" && pal.decode === "all") root.desk = true
      else return
      if (ask.running) root.again = true; else ask.running = true
    }
  }
  Process {
    id: ask
    command: ["hyprctl", "clients", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        var all = [], fresh = root.fresh, desk = root.desk
        root.fresh = []; root.desk = false
        try { all = JSON.parse(text) } catch (e) {}
        var on = Hyprland.monitors.values.map(m => m.activeWorkspace ? m.activeWorkspace.id : 0)
        var hit = all.filter(c => c.mapped && !c.hidden && (fresh.indexOf(c.address) !== -1 || (desk && Hyprland.focusedWorkspace && c.workspace.id === Hyprland.focusedWorkspace.id))
          && (on.indexOf(c.workspace.id) !== -1 || c.workspace.id < 0) && c.size[0] > 80 && c.size[1] > 60)
        if (hit.length) { root.wins = hit.map(c => ({ x: c.at[0], y: c.at[1], w: c.size[0], h: c.size[1], seed: Math.floor(Math.random() * 90) })); wave.restart() }
      }
    }
    onRunningChanged: if (!running && root.again) { root.again = false; running = true }
  }
  NumberAnimation { id: wave; target: root; property: "k"; from: 0; to: 1; duration: 420 }

  Variants {
    model: root.k < 1 ? Quickshell.screens.filter(s => root.wins.some(w => w.x < s.x + s.width && w.x + w.w > s.x && w.y < s.y + s.height && w.y + w.h > s.y)) : []
    delegate: Component {
      PanelWindow {
        id: glass
        required property var modelData
        screen: modelData
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        mask: Region {}
        WlrLayershell.namespace: "omarchy-hex-decode"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        Image { id: digits; visible: false; source: Qt.resolvedUrl("shaders/hex-atlas.png"); smooth: false }
        Repeater {
          model: root.wins
          ShaderEffect {
            required property var modelData
            x: modelData.x - glass.modelData.x; y: modelData.y - glass.modelData.y
            width: modelData.w; height: modelData.h
            property size size: Qt.size(width, height)
            property size cell: Qt.size(16, 20)
            property real k: root.k
            property real seed: modelData.seed
            property color bg: pal.bg
            property color ink: pal.accent
            property color hot: pal.bright
            property variant atlas: digits
            fragmentShader: Qt.resolvedUrl("shaders/hxdecode.frag.qsb")
          }
        }
      }
    }
  }
}
