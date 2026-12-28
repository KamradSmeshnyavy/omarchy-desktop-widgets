import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Qt.labs.folderlistmodel

// Отметки столов райса Nodes у самого края экрана (размеры и цвета — с видео):
//   сверху — столы: текущий выступает на 12, с окнами — на 5, пустой — на 3; стол с прокруткой — треугольник;
//     выбрано плавающее окно — отметка полая;
//     идёт запись экрана — текущая отметка красная; уведомление — отметка стола его приложения мигает оранжевым;
//   снизу — scratchpad A, S, D (и другие, если в них есть окна);
//   справа — окна стола с прокруткой, белая — активное.
// Щелчок по отметке открывает её стол. Состояние присылает nodes/bridge.lua, список мигающих —
// kamradsmeshnyavy.notifications/NdNotes.qml; опроса нет, таймер работает, лишь пока есть что мигать.
Scope {
  id: root
  required property var host
  NdPal { id: ndPal }

  property var mons: ({})       // экран → { cur, pad, n, at }
  property var spaces: ({})     // стол или «@scratchpad» → { n, scroll }
  property var notes: []        // отметки, у которых есть уведомление
  readonly property var names: Object.keys(spaces)
  Connections {
    target: Hyprland
    function onRawEvent(e) {
      if (e.name !== "custom") return
      if (e.data.indexOf("nd tabs ") === 0) {
        var f = e.data.split(" "), all = {}, m = Object.assign({}, root.mons)
        if (f[7] !== "-") f[7].split("|").forEach(function(s) { var p = s.split(","); all[p[0]] = { n: Number(p[1]), scroll: p[2][0] === "s", loose: p[2].indexOf("f") > 0 } })
        m[f[2]] = { cur: f[3], pad: f[4], n: Number(f[5]), at: Number(f[6]) }
        root.spaces = all
        root.mons = m
      } else if (e.data.indexOf("nd notes") === 0) root.notes = e.data.split(" ").slice(2)
    }
  }
  Component.onCompleted: Hyprland.dispatch("function() if NodesBridge and NodesBridge.again then NodesBridge.again() end end")

  // идёт запись — есть файл с её номером процесса (omarchy-capture-screenrecording, nodes/story.py)
  FolderListModel { id: rec; folder: "file://" + (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"); nameFilters: ["omarchy-screenrecord-pid", "omarchy-nodes-story-pid"]; showDirs: false }
  readonly property bool recording: rec.count > 0

  property bool lit: true
  onNotesChanged: lit = true
  Timer { interval: 420; repeat: true; running: root.notes.length > 0; onTriggered: root.lit = !root.lit }

  function go(tab) {
    Hyprland.dispatch(tab[0] === "@" ? "hl.dsp.workspace.toggle_special(\"" + tab.slice(1) + "\")" : "hl.dsp.focus({ workspace = " + Number(tab) + " })")
  }

  // side: 0 — сверху, 1 — снизу, 2 — справа; out — на сколько выступает
  component Tick: Item {
    id: tick
    required property real k
    property int side: 0
    property bool current: false
    property bool busy: false
    property bool scroll: false
    property bool noted: false
    property bool loose: false
    readonly property real rim: Math.max(1, ndPal.snap((current ? 2.4 : 1.2) * k))
    readonly property real out: ndPal.snap((current ? 12 : scroll ? 7 : busy ? 5 : 3) * k)
    readonly property real wide: ndPal.snap(14 * k)
    property color tone: current ? (root.recording && side === 0 ? ndPal.alert : ndPal.ink) : busy || scroll ? ndPal.seg : ndPal.mix(ndPal.bg, ndPal.seg, 0.45)
    Behavior on tone { enabled: tick.current; ColorAnimation { duration: 200 } }
    readonly property color shown: noted && root.lit ? ndPal.accent : tone
    Rectangle {
      visible: !tick.scroll
      color: tick.loose ? "transparent" : tick.shown
      border { width: tick.loose ? tick.rim : 0; color: tick.shown }
      width: tick.side === 2 ? tick.out : tick.wide
      height: tick.side === 2 ? tick.wide : tick.out
      x: tick.side === 2 ? tick.width - width : (tick.width - width) / 2
      y: tick.side === 1 ? tick.height - height : tick.side === 2 ? (tick.height - height) / 2 : 0
    }
    Shape {
      visible: tick.scroll
      x: (tick.width - tick.wide) / 2
      y: tick.side === 1 ? tick.height - tick.out : 0
      width: tick.wide; height: tick.out
      preferredRendererType: Shape.CurveRenderer
      ShapePath {
        strokeWidth: tick.loose ? tick.rim : -1
        strokeColor: tick.shown
        fillColor: tick.loose ? "transparent" : tick.shown
        startX: 0; startY: tick.side === 1 ? tick.out : 0
        PathLine { x: tick.wide; y: tick.side === 1 ? tick.out : 0 }
        PathLine { x: tick.wide / 2; y: tick.side === 1 ? 0 : tick.out }
      }
    }
  }

  Variants {
    model: root.host.layerScreens
    Scope {
      id: desk
      required property var modelData
      readonly property real k: ndPal.scale(modelData.width, modelData.height)
      readonly property real pitch: ndPal.snap(ndPal.tickPitch * k)
      readonly property int deep: Math.ceil(12 * k)
      readonly property var at: root.mons[String(modelData.name)] || ({ cur: "", pad: "-", n: 0, at: 0 })

      // ряд столов (low — scratchpad): Top — под окном во весь экран; Normal — если бар показан, ряд встаёт под него
      component Row0: PanelWindow {
        id: row
        property bool low: false
        readonly property var tabs: low ? ndPal.tickPads(root.names)
          : Array.from({ length: Math.max(ndPal.tickCount(root.names), Number(desk.at.cur) || 0) }, (_, i) => String(i + 1))
        screen: desk.modelData
        anchors { top: !low; bottom: low }
        implicitWidth: Math.ceil(tabs.length * desk.pitch)
        implicitHeight: desk.deep
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.namespace: "omarchy-nodes-ticks"
        WlrLayershell.layer: WlrLayer.Top
        Repeater {
          model: row.tabs.length
          Tick {
            id: tab
            required property int index
            readonly property string name: row.tabs[index] || ""
            readonly property var info: root.spaces[name] || null
            k: desk.k
            side: row.low ? 1 : 0
            x: index * desk.pitch
            width: desk.pitch; height: row.height
            current: name === (row.low ? desk.at.pad : desk.at.cur)
            busy: info !== null && info.n > 0
            scroll: !row.low && info !== null && info.scroll
            noted: root.notes.indexOf(name) !== -1
            loose: info !== null && info.loose === true
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.go(tab.name) }
          }
        }
      }
      Row0 { }
      Row0 { low: true }

      // окна прокрутки у правого края: только показывают
      PanelWindow {
        id: col
        screen: desk.modelData
        visible: desk.at.n > 0
        anchors.right: true
        implicitWidth: desk.deep
        implicitHeight: Math.max(1, Math.ceil(desk.at.n * desk.pitch))
        exclusiveZone: 0
        color: "transparent"
        mask: Region {}
        WlrLayershell.namespace: "omarchy-nodes-ticks"
        WlrLayershell.layer: WlrLayer.Top
        Repeater {
          model: desk.at.n
          Tick {
            required property int index
            k: desk.k; side: 2; busy: true
            y: index * desk.pitch
            width: col.width; height: desk.pitch
            current: index + 1 === desk.at.at
          }
        }
      }
    }
  }
}
