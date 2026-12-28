import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Wayland

// Громкость у левого края экрана в райсе Nodes: курсор к самому краю — вдоль него тонкая линия с уровнем и подписью VOL,
// прокрутка там же её меняет (линия на это время толще). Super + четыре пальца вверх и вниз — то же с любого места (мост: nd edge). Размеры — с видео 1920×1080. Под полноэкранным окном не мешает.
Scope {
  id: root
  required property var host
  readonly property var sink: Pipewire.defaultAudioSink
  readonly property var audio: sink ? sink.audio : null
  PwObjectTracker { objects: root.sink ? [root.sink] : [] }
  function turn(k) {
    if (!audio) return
    if (k > 0) audio.muted = false
    audio.volume = Math.max(0, Math.min(Math.max(1, audio.volume), Math.round((audio.volume + k * 0.02) * 100) / 100))
  }
  signal swiped()
  Connections {
    target: Hyprland
    function onRawEvent(e) {
      if (e.name !== "custom" || e.data.indexOf("nd edge ") !== 0) return
      root.turn(Math.max(-10, Math.min(10, Number(e.data.slice(8)) || 0))); root.swiped()
    }
  }
  Variants {
    model: Quickshell.screens
    PanelWindow {
      id: win
      required property var modelData
      screen: modelData
      anchors { left: true; top: true; bottom: true }
      implicitWidth: 60
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      WlrLayershell.namespace: "omarchy-nodes-edge"
      WlrLayershell.layer: WlrLayer.Top
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      mask: Region { item: root.host.flag("ndEdgeVol") ? hot : null }
      Connections { target: root; function onSwiped() { if (Hyprland.focusedMonitor && Hyprland.focusedMonitor.name === String(win.modelData.name)) { win.busy = true; calm.restart() } } }
      NdPal { id: pl }
      readonly property real k: pl.scale(modelData.width, modelData.height)
      function u(v) { return v * k }
      property bool busy: false
      Timer { id: calm; interval: 700; onTriggered: win.busy = false }
      Item {
        id: hot
        width: mouse.hovered ? 16 : 3; height: win.height
        HoverHandler { id: mouse }
        WheelHandler {
          property real sum: 0
          acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
          onWheel: e => {
            // громче — всегда от себя: см. NdVol.qml
            sum += e.angleDelta.y / 120 * (e.inverted ? -1 : 1)
            var n = Math.trunc(sum)
            if (n === 0) return
            sum -= n; win.busy = true; calm.restart()
            root.turn(Math.max(-5, Math.min(5, n)))
          }
        }
      }
      Item {
        id: bar
        x: win.u(6); y: win.u(44); width: win.u(6); height: win.height - y * 2
        opacity: mouse.hovered || win.busy ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 140 } }
        readonly property real level: root.audio && !root.audio.muted ? Math.min(1, root.audio.volume) : 0
        Rectangle { width: Math.max(1, win.u(2)); height: parent.height; color: pl.ink; opacity: 0.28 }
        Rectangle {
          width: win.busy ? win.u(6) : Math.max(1, win.u(2)); height: parent.height * bar.level; anchors.bottom: parent.bottom; color: pl.ink
          Behavior on width { NumberAnimation { duration: 110 } }
          Behavior on height { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
        }
        Rectangle {
          y: win.u(-20); width: tag.implicitWidth + win.u(10); height: tag.implicitHeight + win.u(3); color: pl.box
          Text { id: tag; anchors.centerIn: parent; color: root.audio && root.audio.muted ? pl.accent : pl.sub
            text: root.audio && root.audio.muted ? "MUTE" : win.busy && root.audio ? String(Math.round(root.audio.volume * 100)) : "VOL"
            font { family: pl.tech; pixelSize: Math.max(10, win.u(10)) } }
        }
      }
    }
  }
}
