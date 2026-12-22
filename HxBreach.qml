import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

// Окна HEX «расшифровываются»: поверх нового окна сетка шестнадцатеричных цифр, она открывается волной за 0.4 с; на месте
// закрытого окна цифры разлетаются (shaders/hxdecode.frag). Режим — pal.decode: windows — новые окна, windows++ — и
// закрытые, all — ещё и окна стола, на который перешли. Место закрытого окна присылает hypr/windows.lua событием custom
// «hexclose x y w h стол». Только с темой HEX. Слой живёт, пока идёт эффект, мышь и клавиатуру не берёт; он без анимации —
// правило там же.
Scope {
  id: root
  HxPal { id: pal }
  property var fresh: []          // адреса окон, открывшихся, пока ждём hyprctl
  property bool desk: false
  property bool again: false
  readonly property bool wanted: pal.ok && ["windows", "windows++", "all"].indexOf(pal.decode) !== -1

  ListModel { id: jobs }          // { x, y, w, h, seed, away }
  function add(x, y, w, h, away) {
    if (w <= 80 || h <= 60) return
    jobs.append({ x: x, y: y, w: w, h: h, seed: Math.floor(Math.random() * 90), away: away })
    done.restart()
  }
  Timer { id: done; interval: 520; onTriggered: jobs.clear() }
  function visibleIds() { return Hyprland.monitors.values.map(m => m.activeWorkspace ? m.activeWorkspace.id : 0) }

  Connections {
    target: Hyprland
    enabled: root.wanted
    function onRawEvent(e) {
      if (e.name === "custom") {
        var m = /^hexclose (-?\d+) (-?\d+) (\d+) (\d+) (-?\d+)$/.exec(String(e.data))
        if (!m || pal.decode === "windows") return
        var id = Number(m[5])
        if (id < 0 || root.visibleIds().indexOf(id) !== -1) root.add(Number(m[1]), Number(m[2]), Number(m[3]), Number(m[4]), 1)
        return
      }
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
        var all = [], fresh = root.fresh, desk = root.desk, on = root.visibleIds()
        root.fresh = []; root.desk = false
        try { all = JSON.parse(text) } catch (e) {}
        var here = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 0
        all.filter(c => c.mapped && !c.hidden && (fresh.indexOf(c.address) !== -1 || (desk && c.workspace.id === here)) && (on.indexOf(c.workspace.id) !== -1 || c.workspace.id < 0))
          .forEach(c => root.add(c.at[0], c.at[1], c.size[0], c.size[1], 0))
      }
    }
    onRunningChanged: if (!running && root.again) { root.again = false; running = true }
  }

  Variants {
    model: jobs.count > 0 ? Quickshell.screens : []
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
          model: jobs
          ShaderEffect {
            id: fx
            required property var model
            x: model.x - glass.modelData.x; y: model.y - glass.modelData.y
            width: model.w; height: model.h
            property size size: Qt.size(width, height)
            property size cell: Qt.size(16, 20)
            property real k: 0
            property real seed: model.seed
            property real away: model.away
            property color bg: pal.bg
            property color ink: pal.accent
            property color hot: pal.bright
            property variant atlas: digits
            fragmentShader: Qt.resolvedUrl("shaders/hxdecode.frag.qsb")
            NumberAnimation { target: fx; property: "k"; from: 0; to: 1; duration: 420; running: true }
          }
        }
      }
    }
  }
}
