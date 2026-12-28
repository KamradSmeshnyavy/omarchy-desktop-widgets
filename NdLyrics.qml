import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

// Текст песни Nodes (Super+Y): узкая плашка у края экрана — строка, которую поют, под ней ромадзи (если песня японская) и
// следующая. Щелчки проходят насквозь. Сам текст и его время — Lyrics.qml (lrclib.net, настройка playerLyrics),
// чтения — nodes/romaji.py. На видео текста нет, облик свой. Открывают «nd lyrics» и IPC `widgets lyrics`.
Scope {
  id: root
  required property var host
  readonly property bool on: host.rice === "nodes"
  property bool up: false
  function command(what) { if (on) up = what === "open" ? true : what === "close" ? false : !up }
  onOnChanged: if (!on) up = false
  Connections { target: Hyprland; function onRawEvent(e) { if (e.name === "custom" && e.data.indexOf("nd lyrics") === 0) root.command(e.data.slice(10).trim()) } }

  Lyrics { id: lyr; host: root.host; wanted: root.up }
  NdRomaji { id: rom; wanted: root.up && root.host.flag("ndRomaji"); lines: lyr.lines }
  property int idx: -1
  property real part: 0
  property real sec: 0
  function step() {
    var now = lyr.now(), L = lyr.lines
    sec = now; idx = lyr.synced ? lyr.lineAt(now) : -1
    var a = idx >= 0 ? L[idx].t : 0, b = idx + 1 < L.length ? L[idx + 1].t : lyr.length || a + 5
    part = L.length && b > a ? Math.max(0, Math.min(1, (now + lyr.lead - a) / (b - a))) : 0
  }
  Timer { interval: 100; repeat: true; triggeredOnStart: true; running: root.up && lyr.player !== null && lyr.player.isPlaying; onTriggered: root.step() }
  Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: root.up && lyr.player !== null; onTriggered: { lyr.player.positionChanged(); if (!lyr.player.isPlaying) root.step() } }
  Connections { target: lyr; function onLinesChanged() { root.step() } }

  LazyLoader {
    active: root.up
    PanelWindow {
      id: win
      readonly property var pal: pl
      NdPal { id: pl }
      screen: root.host.focusedScreen || Quickshell.screens[0]
      readonly property real k: screen ? pl.scale(screen.width, screen.height) : 0.88
      function u(v) { return v * k }
      function fs(v) { return Math.max(11, v * k) }
      readonly property bool low: String(root.host.value("ndLyricsSide")) !== "top"
      anchors { bottom: low; top: !low }
      margins { bottom: u(16); top: u(16) }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      mask: Region {}
      WlrLayershell.namespace: "omarchy-nodes-lyrics"
      WlrLayershell.layer: WlrLayer.Top
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      implicitWidth: Math.round(u(900)); implicitHeight: Math.round(u(124))

      readonly property string line: lyr.synced ? (root.idx < 0 ? "· · ·" : lyr.lines[root.idx].text || "♪") : ""
      readonly property string kana: rom.at(root.idx)
      readonly property string next: lyr.synced && root.idx + 1 < lyr.lines.length ? lyr.lines[root.idx + 1].text || "♪" : ""
      readonly property string note: lyr.synced ? "" : lyr.state === "loading" ? pl.tr("Looking for the lyrics", "Ищу текст")
        : lyr.state === "off" ? pl.tr("Lyrics are switched off (Player lyrics)", "Поиск текста выключен (Player lyrics)")
        : lyr.state === "idle" ? pl.tr("Nothing playing", "Ничего не играет") : lyr.plain !== "" ? pl.tr("Only plain lyrics, without timing", "Текст есть, но без времени строк") : pl.tr("No lyrics for this song", "Текста этой песни нет")
      NdBox {
        id: box
        pal: pl; arm: win.u(12); thick: 2
        // ширина — по самой длинной из строк, меняется плавно
        readonly property real want: Math.max(win.u(420), Math.min(win.u(900), Math.max(cur.need, sub.need, nxt.need, head.implicitWidth + time.implicitWidth + win.u(40)) + win.u(56)))
        width: Math.round(want / 2) * 2; height: Math.round(win.u(rom.some ? 122 : 100))
        anchors.horizontalCenter: parent.horizontalCenter
        y: win.low ? parent.height - height : 0
        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Rectangle { x: win.u(14); y: win.u(13); width: win.u(6); height: width; color: pl.accent; opacity: lyr.player && lyr.player.isPlaying && Math.floor(root.sec) % 2 ? 0.3 : 1 }
        NdT { id: head; cross: win; tech: true; px: 28; cy: 16; size: 11; gap: 1; color: pl.sub; w: 640; text: lyr.title === "" ? pl.tr("LYRICS", "ТЕКСТ ПЕСНИ") : lyr.title + "  //  " + lyr.artist }
        NdT { id: time; cross: win; tech: true; edge: box.width / win.k - 16; cy: 16; size: 11; gap: 1; color: pl.faint; visible: lyr.title !== ""; text: Math.floor(root.sec / 60) + ":" + String(Math.floor(root.sec % 60)).padStart(2, "0") }
        readonly property real mid: box.width / win.k / 2
        NdDecode { id: cur; readonly property real need: metric.width; cross: win; cx: box.mid; cy: 46; size: win.note !== "" ? 16 : win.line.length > 46 ? 19 : 24; w: 850; ms: 260; font.weight: Font.Medium; color: win.note !== "" ? pl.sub : pl.ink; say: win.note || win.line }
        TextMetrics { id: metric; font: cur.font; text: win.note || win.line }
        NdT { id: sub; readonly property real need: visible ? implicitWidth : 0; cross: win; cx: box.mid; cy: 72; size: 14; gap: 0.6; w: 850; visible: rom.some; color: pl.accent; text: win.kana }
        NdT { id: nxt; readonly property real need: implicitWidth; cross: win; cx: box.mid; cy: rom.some ? 97 : 74; size: 13; w: 850; color: pl.faint; text: win.next }
        // сколько осталось до следующей строки
        Row {
          x: win.u(14); y: box.height - win.u(9); spacing: win.u(3)
          Repeater { model: lyr.synced ? 40 : 0; Rectangle { required property int index; width: (box.width - win.u(28) - 39 * win.u(3)) / 40; height: Math.max(1, Math.round(win.u(2))); color: index < Math.round(root.part * 40) ? pl.accent : pl.line } }
        }
      }
    }
  }
}
