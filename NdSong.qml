import QtQuick
import Quickshell
import Quickshell.Wayland

// Что играет — мелкой строкой в нижнем левом углу стола, под ней тонкая линия: сколько прошло. Нижний слой: окна её
// закрывают, ввода не берёт.
Scope {
  id: root
  required property var host
  readonly property var player: host.trackPlayer || null
  readonly property bool song: player !== null && String(player.trackTitle || "") !== ""
  readonly property real len: song ? Number(player.length) || 0 : 0
  property real at: 0
  Timer { interval: 2000; repeat: true; triggeredOnStart: true; running: root.song && root.player.isPlaying; onTriggered: root.at = Number(root.player.position) || 0 }
  Variants {
    model: root.song ? root.host.layerScreens : []
    PanelWindow {
      id: win
      required property var modelData
      readonly property var pal: pl
      NdPal { id: pl }
      screen: modelData
      readonly property real k: pl.scale(modelData.width, modelData.height)
      function u(v) { return v * k }
      function fs(v) { return Math.max(11, v * k) }
      anchors { left: true; bottom: true }
      margins { left: u(70); bottom: 1 }
      implicitWidth: Math.round(u(460)); implicitHeight: Math.round(u(20))
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      mask: Region {}
      WlrLayershell.namespace: "omarchy-nodes-song"
      WlrLayershell.layer: WlrLayer.Bottom
      Item {
        anchors.fill: parent; opacity: root.player && root.player.isPlaying ? 1 : 0.5
        NdDecode { id: name; cross: win; cy: 8; size: 11; w: 280; font.weight: Font.DemiBold; say: root.song ? String(root.player.trackTitle) : "" }
        NdT { id: who; cross: win; px: name.width / win.k + 8; cy: 8; size: 11; w: 160; color: pl.sub; text: root.song ? String(root.player.trackArtist || "") : "" }
        Rectangle { y: parent.height - 2; width: who.x + who.width; height: 1; color: pl.line }
        Rectangle { y: parent.height - 2; width: Math.round((who.x + who.width) * Math.min(1, root.len > 0 ? root.at / root.len : 0)); height: 1; color: pl.ink }
      }
    }
  }
}
