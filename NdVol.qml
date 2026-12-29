import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Wayland

// Громкость окна под курсором у Nodes: Super+Shift и прокрутка (колесо, два пальца, трекпоинт) или Super+Shift и клавиши
// громкости → «nd vol …» из моста. Звук ищется по процессу: поток принадлежит окну,
// если его процесс — процесс окна или его потомок (у браузеров звук играет отдельный процесс). Вид — как у OSD: квадрат из
// точек посреди окна, само окно темнеет. Клики не перехватывает.
Scope {
  id: root
  required property var host
  readonly property var streams: Pipewire.nodes.values.filter(n => n && n.isStream && n.isSink && n.audio && n.name !== "omarchy-sound")
  PwObjectTracker { objects: root.streams }
  function prop(n, k) { return String((n.properties || {})[k] || "") }

  // ── чьи потоки: предки каждого процесса со звуком ──
  // программы без прослойки PulseAudio пишут процесс не в поток, а в своё подключение: тогда его находит who.py
  readonly property string asks: streams.map(n => n.id + ":" + prop(n, "application.process.id") + ":" + prop(n, "client.id")).join(" ")
  property var kin: ({})             // поток → его процесс и все предки
  onAsksChanged: if (asks === "") kin = ({}); else later.restart()
  Timer { id: later; interval: 60; onTriggered: { look.running = false; look.running = true } }
  Process {
    id: look
    command: [String(Qt.resolvedUrl("nodes/who.py")).replace("file://", "")].concat(root.asks.split(" "))
    stdout: StdioCollector { onStreamFinished: { try { root.kin = JSON.parse(text) } catch (e) {} } }
  }
  function mine(pid, name) {
    var own = streams.filter(n => (kin[n.id] || []).indexOf(Number(pid)) !== -1)
    if (own.length) return own
    // процесс не назван (песочница): по имени программы
    var c = name.toLowerCase()
    return streams.filter(n => c.length > 2 && !(kin[n.id] || []).length && [prop(n, "application.process.binary"), prop(n, "application.name")].some(s => s !== "" && s.toLowerCase().replace(/[^\w.-]/g, "_") === c))
  }

  property var spot: null            // { screen, x, y, w, h }
  property bool shown: false
  property bool up: false
  onShownChanged: if (shown) up = true
  property bool none: false
  property bool muted: false
  property real frac: 0
  readonly property real step: Math.max(1, Math.min(10, Number(host.value("ndVolStep")) || 3)) / 100
  function turn(f) {
    var s = Quickshell.screens.find(s => s.name === f[2])
    if (!s) return
    spot = { screen: s, x: Math.max(0, f[3] - s.x), y: Math.max(0, f[4] - s.y), w: Number(f[5]), h: Number(f[6]) }
    var l = mine(f[1], f.slice(7).join(" ")), k = Number(f[0]) || 0
    none = l.length === 0
    if (!none) {
      var v = Math.max.apply(null, l.map(n => n.audio.muted ? 0 : n.audio.volume))
      v = Math.max(0, Math.min(1, Math.round((v + k * step) * 100) / 100))
      l.forEach(n => { if (k > 0) n.audio.muted = false; n.audio.volume = v })
      frac = v; muted = l.every(n => n.audio.muted)
    } else { frac = 0; muted = true }
    shown = true; hide.restart()
  }
  Timer { id: hide; interval: 1200; onTriggered: root.shown = false }
  Connections { target: Hyprland; function onRawEvent(e) { if (e.name === "custom" && e.data.indexOf("nd vol ") === 0) { var f = e.data.slice(7).split(" "); if (f.length > 6) root.turn(f) } } }

  // ── прокрутка, пока зажаты Super+Shift ──
  // Колесо мыши Hyprland отдаёт привязкам сам, но не чаще трёх раз в секунду; остальные его щелчки и всё, что идёт с тачпада
  // и трекпоинта, приходит сюда.
  property var pad: null             // экран, где ловить
  Connections {
    target: Hyprland
    function onRawEvent(e) {
      if (e.name !== "custom" || e.data.indexOf("nd wheel ") !== 0) return
      var f = e.data.slice(9).split(" "), s = f[0] === "on" ? Quickshell.screens.find(s => s.name === f[1]) : null
      root.pad = s || null
    }
  }
  LazyLoader {
    active: root.pad !== null
    PanelWindow {
      screen: root.pad || Quickshell.screens[0]
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      WlrLayershell.namespace: "omarchy-nodes-wheel"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      WheelHandler {
        property real sum: 0
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: e => {
          // щелчок колеса — 120, у пальцев 120 — это 15 точек пути. Громче — всегда от себя: inverted говорит, что прокрутка
          // «естественная» и знак обратный (тип устройства Qt под Wayland не различает: тачпадом он зовёт и колесо)
          sum += e.angleDelta.y / 120 * (e.inverted ? -1 : 1)
          var k = Math.trunc(sum)
          if (k === 0) return
          sum -= k
          Quickshell.execDetached(["hyprctl", "eval", "if NodesBridge then NodesBridge.vol(" + Math.max(-8, Math.min(8, k)) + ") end"])
        }
      }
    }
  }

  LazyLoader {
    active: root.up
    PanelWindow {
      id: win
      screen: root.spot ? root.spot.screen : Quickshell.screens[0]
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      WlrLayershell.namespace: "omarchy-nodes-vol"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      mask: Region {}
      NdPal { id: pl }
      property real t: 0
      Component.onCompleted: t = Qt.binding(() => root.shown ? 1 : 0)
      onTChanged: if (t === 0 && !root.shown) root.up = false
      Behavior on t { NumberAnimation { duration: root.shown ? 110 : 200; easing.type: Easing.OutCubic } }
      readonly property var s: root.spot
      readonly property real w: s ? Math.min(s.w, width - s.x) : 0
      readonly property real h: s ? Math.min(s.h, height - s.y) : 0
      Rectangle { x: win.s ? win.s.x : 0; y: win.s ? win.s.y : 0; width: win.w; height: win.h; color: "#000000"; opacity: win.t * 0.46 }
      NdSquare {
        pal: pl; k: pl.scale(win.width || 1440, win.height || 900)
        x: Math.round((win.s ? win.s.x : 0) + win.w / 2 - width / 2); y: Math.round((win.s ? win.s.y : 0) + win.h / 2 - height / 2)
        t: win.t; live: root.shown; frac: root.frac; muted: root.muted
        number: root.none ? "—" : String(Math.round(root.frac * 100))
        label: root.none ? pl.tr("NO SOUND", "НЕТ ЗВУКА") : root.muted ? pl.tr("MUTED", "БЕЗ ЗВУКА") : ""
      }
    }
  }
}
