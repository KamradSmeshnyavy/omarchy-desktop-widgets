import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Таймер Nodes (Super+Shift+N): страница в центре — NdTime.qml, здесь сам отсчёт. Идёт — у нижнего края экрана тает линия, в
// центре вместо пинга остаток. Кончился — от середины расходятся квадраты и звучит сигнал, пока не остановят (Super+Shift+N,
// щелчок по плашке) или не выйдет время звонка. Перезапуск оболочки отсчёт не сбивает. На видео таймера нет — облик свой.
Scope {
  id: root
  required property var host
  function set(key, def) { var v = Number(host.value(key)); return isNaN(v) ? def : v }
  property int total: 0            // секунд; 0 — таймера нет
  property int left: 0
  property real end: 0             // мс; 0 — на паузе
  property bool ringing: false
  readonly property bool going: end > 0
  readonly property bool busy: total > 0
  readonly property int start: Math.max(1, set("ndTimer", 25)) * 60

  FileView { id: memo; path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/omarchy/nodes-timer.json"; printErrors: false; blockWrites: true
    onLoaded: { try { var o = JSON.parse(text()); if (o.total > 0 && !root.busy) { root.total = o.total; root.left = o.left; root.end = o.end || 0; if (root.going && Date.now() - root.end > 60000) root.clear(); else root.tick() } } catch (e) {} } }
  function save() { memo.setText(JSON.stringify({ total: total, left: left, end: end }) + "\n") }
  function tick() { if (!going) return; left = Math.max(0, Math.ceil((end - Date.now()) / 1000)); if (left === 0) ring() }
  Timer { interval: 250; repeat: true; running: root.going; onTriggered: root.tick() }

  function begin(sec) { if (ringing) stop(); total = sec; left = sec; end = Date.now() + sec * 1000; save() }
  function pause() { if (!busy) return; if (going) { tick(); end = 0 } else end = Date.now() + left * 1000; save() }
  function shift(sec) {              // прибавить или убавить на ходу
    if (!busy) return
    var n = Math.max(1, Math.min(359999, left + sec)); total = Math.max(n, total + (n - left)); left = n
    if (going) end = Date.now() + n * 1000
    save()
  }
  function clear() { total = 0; left = 0; end = 0; save() }
  function ring() { end = 0; ringing = true; rounds.restart(); chime(); enough.restart() }
  function stop() { ringing = false; enough.stop(); clear() }
  Timer { id: enough; interval: Math.max(3, root.set("ndRingFor", 60)) * 1000; onTriggered: root.stop() }
  Timer { id: rounds; interval: 2400; repeat: true; running: root.ringing; onTriggered: root.chime() }
  function chime() { if (host.flag("ndChime")) Quickshell.execDetached(["pw-play", "--latency", "0", "--media-role", "Notification", "-P", "{ node.name=omarchy-sound state.restore-props=false }", "--volume", String(Math.max(0, Math.min(100, set("ndChimeVol", 70))) / 100), String(Qt.resolvedUrl("nodes/chime.wav")).replace("file://", "")]) }
  function clock(s) { var z = n => String(n).padStart(2, "0"), h = Math.floor(s / 3600); return (h > 0 ? h + ":" : "") + z(Math.floor(s / 60) % 60) + ":" + z(s % 60) }

  // ── линия внизу ──
  LazyLoader {
    active: root.busy && !root.ringing
    PanelWindow {
      id: bar
      screen: root.host.focusedScreen || Quickshell.screens[0]
      anchors { bottom: true; left: true; right: true }
      implicitHeight: 2
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      WlrLayershell.namespace: "omarchy-nodes-timer"
      WlrLayershell.layer: WlrLayer.Top
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      mask: Region {}
      NdPal { id: pb }
      Rectangle { width: Math.round(bar.width * root.left / Math.max(1, root.total)); height: 2; color: root.going ? pb.accent : pb.faint }
    }
  }

  // ── время вышло ──
  LazyLoader {
    active: root.ringing
    PanelWindow {
      id: win
      screen: root.host.focusedScreen || Quickshell.screens[0]
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      WlrLayershell.namespace: "omarchy-nodes-ring"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      mask: Region { item: card }
      NdPal { id: pl }
      readonly property var pal: pl
      readonly property real k: pl.scale(width || 1440, height || 900)
      function u(v) { return v * k }
      function fs(v) { return Math.max(11, v * k) }
      readonly property real thick: Math.max(1, Math.min(4, root.set("ndRipple", 1.5)))
      // круги на воде, только квадратные: от плашки к краям экрана
      Repeater {
        model: 3
        Rectangle {
          id: wave
          required property int index
          property real go: 0
          readonly property real w: card.width + (win.width * 1.1 - card.width) * go
          anchors.centerIn: parent
          width: pl.snap(w); height: pl.snap(card.height + w - card.width)
          color: "transparent"; border { width: win.thick; color: index === 0 ? pl.accent : pl.ink }
          opacity: go === 0 ? 0 : (1 - go) * 0.9
          SequentialAnimation {
            running: true; loops: Animation.Infinite
            PauseAnimation { duration: wave.index * 260 + 1 }
            NumberAnimation { target: wave; property: "go"; from: 0; to: 1; duration: 1700; easing.type: Easing.OutCubic }
            PropertyAction { target: wave; property: "go"; value: 0 }
            PauseAnimation { duration: Math.max(1, 699 - wave.index * 260) }
          }
        }
      }
      NdBox {
        id: card
        pal: pl; arm: win.u(12); thick: 2
        anchors.centerIn: parent
        width: Math.round(win.u(420)); height: Math.round(win.u(150))
        NdDots { anchors.horizontalCenter: parent.horizontalCenter; y: win.u(28); text: beat.on ? "00:00" : "     "; pitch: pl.snap(8 * win.k); dot: pl.snap(6.6 * win.k); advance: pl.snap(46 * win.k); on: pl.accent; off: pl.mix(pl.box, pl.cell, 0.75) }
        Timer { id: beat; property bool on: true; interval: 600; repeat: true; running: true; onTriggered: on = !on }
        NdT { cross: win; cx: 210; cy: 104; size: 14; gap: 2; font.weight: Font.Medium; text: pl.tr("TIME IS UP", "ВРЕМЯ ВЫШЛО") }
        NdT { cross: win; cx: 210; cy: 126; size: 12; color: pl.sub; text: root.clock(root.total) + "  ·  " + pl.tr("click or Super+Shift+N to stop", "щелчок или Super+Shift+N — остановить") }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.stop() }
      }
    }
  }
}
