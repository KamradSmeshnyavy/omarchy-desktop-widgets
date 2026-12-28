import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

// Разметка окон райса Nodes поверх стола (как на видео):
//   уголки — два тонких, справа вверху и слева внизу, у активного окна; к следующему окну перелетают;
//   линии — пока окно тащат или растягивают: его края продолжены до краёв экрана, у кромок координаты, у левого
//     верхнего угла X и Y, в центре плашка с размером; уголки на это время спрятаны;
//   квадрат — вокруг курсора, пока зажат Super (по умолчанию выключен, как у автора).
// Координаты присылает nodes/bridge.lua событиями Hyprland. В покое на экране только два окошка размером с уголок;
// окно во весь экран открыто лишь на время перелёта, перетаскивания и квадрата.
Scope {
  id: root
  required property var host
  readonly property bool on: host.rice === "nodes"
  readonly property bool marks: host.flag("ndCorners")
  readonly property bool lines: host.flag("ndLines")
  readonly property bool centres: host.flag("ndCentre")
  readonly property bool ringOn: host.flag("ndRing")
  readonly property bool lone: host.flag("ndLone")
  function num(key, or) { var v = Number(host.value(key)); return isNaN(v) ? or : v }
  NdPal { id: ndPal }

  // ── мост ──
  readonly property string bridge: decodeURIComponent(String(Qt.resolvedUrl("nodes/bridge.lua")).replace("file://", ""))
  readonly property string want: on ? "dofile('" + bridge + "'); NodesBridge.start({ wheel = true, ring = " + ringOn + ", hide = " + (host.value("ndRingHide") !== false) + ", lone = " + lone
    + ", swipe = " + num("ndSwipeVol", 1) + ", dodge = " + host.flag("ndDodge")
    + ", mark = " + marks + ", lines = " + lines + ", ticks = " + host.flag("ndTicks") + ", keys = " + host.flag("ndKeys") + " })" : ""
  readonly property string off: "if NodesBridge then NodesBridge.stop() end"
  onWantChanged: Qt.callLater(load)
  Component.onCompleted: Qt.callLater(load)
  Component.onDestruction: Quickshell.execDetached(["hyprctl", "eval", off])
  function load() { win = null; drag = null; ring = null; Quickshell.execDetached(["hyprctl", "eval", want !== "" ? want : off]) }

  property var win: null    // активное окно: { mon, x, y, w, h }
  property var drag: null   // то же и kind
  property var ring: null   // { x, y }
  Connections {
    target: Hyprland
    function onRawEvent(e) {
      if (e.name === "configreloaded") { if (root.on) Qt.callLater(root.load); return }
      if (e.name !== "custom" || e.data.indexOf("nd ") !== 0) return
      var f = e.data.split(" ")
      function rect(i) { return { mon: f[i], x: Number(f[i + 1]), y: Number(f[i + 2]), w: Number(f[i + 3]), h: Number(f[i + 4]) } }
      if (f[1] === "win") root.win = f[2] === "none" ? null : rect(2)
      else if (f[1] === "drag") { if (f[2] === "end") root.drag = null; else { var d = rect(3); d.kind = f[2]; root.drag = d } }
      else if (f[1] === "ring") root.ring = f[2] === "end" ? null : { x: Number(f[2]), y: Number(f[3]) }
    }
  }

  Variants {
    model: root.on ? root.host.layerScreens : []
    Scope {
      id: desk
      required property var modelData
      readonly property string name: String(modelData.name)
      readonly property real k: ndPal.scale(modelData.width, modelData.height)
      readonly property real ox: modelData.x
      readonly property real oy: modelData.y
      readonly property real sw: modelData.width
      readonly property real sh: modelData.height

      // ── уголки ──
      readonly property int arm: Math.round(48 * k)
      readonly property int gap: 4
      readonly property bool here: root.marks && root.win !== null && root.win.mon === name && root.drag === null
      // tx, ty — верхний правый угол, bx, by — нижний левый (в координатах экрана, с зазором от окна)
      property real tx: 0
      property real ty: 0
      property real bx: 0
      property real by: 0
      property bool flying: false
      property bool landed: false
      property bool placed: false
      // большое окно уже показало первый кадр и рисует уголки само; до этого и после посадки их держат окошки — без пустых кадров
      property bool drawn: false
      readonly property bool up: flying && drawn
      function aim() {
        var w = root.win
        if (!here) { placed = false; fly.stop(); flying = false; return }
        var a = [w.x - ox + w.w + gap, w.y - oy - gap, w.x - ox - gap, w.y - oy + w.h + gap]
        if (!placed) { fly.stop(); flying = false; tx = a[0]; ty = a[1]; bx = a[2]; by = a[3]; placed = true; appear.restart(); return }
        if (a[0] === tx && a[1] === ty && a[2] === bx && a[3] === by) return
        goal = a
        landed = false
        settle.stop()
        flying = true
        // большое окно появляется через кадр-другой: лететь начинаем с его первого кадра (begin — если он потерялся)
        if (drawn) start(); else begin.restart()
      }
      property var goal: [0, 0, 0, 0]
      function start() {
        begin.stop()
        ftx.to = goal[0]; fty.to = goal[1]; fbx.to = goal[2]; fby.to = goal[3]
        fly.restart()
      }
      Timer { id: begin; interval: 90; onTriggered: { desk.drawn = true; desk.start() } }
      onDrawnChanged: if (drawn && begin.running) start()
      ParallelAnimation {
        id: fly
        NumberAnimation { id: ftx; target: desk; property: "tx"; duration: 180; easing.type: Easing.OutCubic }
        NumberAnimation { id: fty; target: desk; property: "ty"; duration: 180; easing.type: Easing.OutCubic }
        NumberAnimation { id: fbx; target: desk; property: "bx"; duration: 180; easing.type: Easing.OutCubic }
        NumberAnimation { id: fby; target: desk; property: "by"; duration: 180; easing.type: Easing.OutCubic }
        onFinished: { desk.landed = true; settle.restart() }
      }
      // окошки встают на новое место, и только потом гаснет большое окно: уголки непрозрачные, наложения не видно
      Timer { id: settle; interval: 60; onTriggered: if (!fly.running && !begin.running) desk.flying = false }
      property real glow: 0
      NumberAnimation { id: appear; target: desk; property: "glow"; from: 0; to: 1; duration: 130; easing.type: Easing.OutQuad }
      Connections {
        target: root
        function onWinChanged() { desk.aim() }
        function onDragChanged() { if ((root.drag === null) !== desk.idle) { desk.idle = root.drag === null; desk.aim() } }
        function onMarksChanged() { desk.aim() }
      }
      property bool idle: true
      // место окошек на время полёта — уже конечное: переставлять их каждый кадр не нужно
      readonly property var rest: up ? goal : [tx, ty, bx, by]
      readonly property color ink: ndPal.mix(ndPal.bg, ndPal.ink, 0.9)

      component Nib: PanelWindow {
        id: nib
        property bool low: false
        screen: desk.modelData
        anchors { top: true; left: true }
        margins {
          left: Math.max(0, Math.min(desk.sw - desk.arm, low ? desk.rest[2] : desk.rest[0] - desk.arm))
          top: Math.max(0, Math.min(desk.sh - desk.arm, low ? desk.rest[3] - desk.arm : desk.rest[1]))
        }
        implicitWidth: desk.arm; implicitHeight: desk.arm
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region {}
        visible: desk.here && desk.placed && (!desk.up || desk.landed)
        WlrLayershell.namespace: "omarchy-nodes-corner"
        WlrLayershell.layer: WlrLayer.Top
        NdCorner { anchors.fill: parent; low: nib.low; color: desk.ink; opacity: desk.glow }
      }
      Nib { }
      Nib { low: true }

      // ── окно во весь экран: перелёт, линии, квадрат ──
      readonly property var held: root.drag !== null && root.drag.mon === name ? root.drag : null
      property var shown: null            // последнее место: линии гаснут там, где окно отпустили
      onHeldChanged: if (held) shown = held
      property real lit: held ? 1 : 0
      Behavior on lit { NumberAnimation { duration: desk.held ? 70 : 110 } }
      readonly property bool ringHere: root.ring !== null && root.ring.x >= ox && root.ring.x < ox + sw && root.ring.y >= oy && root.ring.y < oy + sh
      property real pop: ringHere ? 1 : 0
      Behavior on pop { NumberAnimation { duration: root.num("ndRingPop", 140); easing.type: Easing.OutCubic } }
      property point ringAt: Qt.point(0, 0)
      Connections { target: root; function onRingChanged() { if (root.ring) desk.ringAt = Qt.point(root.ring.x - desk.ox, root.ring.y - desk.oy) } }

      PanelWindow {
        id: over
        screen: desk.modelData
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region {}
        visible: desk.flying || desk.lit > 0.01 || desk.pop > 0.01
        WlrLayershell.namespace: "omarchy-nodes-over"
        WlrLayershell.layer: WlrLayer.Top
        onVisibleChanged: if (!visible) desk.drawn = false
        Item {
          id: probe
          Connections { target: probe.Window.window; enabled: over.visible && !desk.drawn; function onFrameSwapped() { desk.drawn = true } }
        }

        NdCorner { visible: desk.flying; x: desk.tx - desk.arm; y: desk.ty; width: desk.arm; height: desk.arm; color: desk.ink }
        NdCorner { visible: desk.flying; low: true; x: desk.bx; y: desk.by - desk.arm; width: desk.arm; height: desk.arm; color: desk.ink }

        Item {
          id: lines
          anchors.fill: parent
          visible: desk.lit > 0.01 && desk.shown !== null
          opacity: desk.lit
          readonly property var d: desk.shown || ({ x: 0, y: 0, w: 0, h: 0, kind: "move" })
          readonly property int x1: d.x - desk.ox
          readonly property int y1: d.y - desk.oy
          readonly property int x2: x1 + d.w
          readonly property int y2: y1 + d.h
          readonly property int cx: Math.round((x1 + x2) / 2)
          readonly property int cy: Math.round((y1 + y2) / 2)
          readonly property real fs: Math.max(11, 10.5 * desk.k)
          component Ln: Rectangle { color: ndPal.ink; opacity: 0.36 }
          // центр — тише всего, края до кромки экрана — ярче, сама граница окна — ярче их
          Ln { visible: root.centres; opacity: 0.2; x: lines.cx; width: 1; height: parent.height }
          Ln { visible: root.centres; opacity: 0.2; y: lines.cy; height: 1; width: parent.width }
          Ln { x: lines.x1; width: 1; height: parent.height }
          Ln { x: lines.x2; width: 1; height: parent.height }
          Ln { y: lines.y1; height: 1; width: parent.width }
          Ln { y: lines.y2; height: 1; width: parent.width }
          Rectangle { x: lines.x1; y: lines.y1; width: lines.d.w + 1; height: lines.d.h + 1; color: "transparent"; border { width: 1; color: ndPal.alpha(ndPal.ink, 0.42) } }
          Repeater {
            model: 4
            Rectangle { required property int index; width: 5; height: 5; x: (index % 2 ? lines.x2 : lines.x1) - 2; y: (index > 1 ? lines.y2 : lines.y1) - 2; color: ndPal.mix(ndPal.bg, ndPal.ink, 0.55) }
          }

          component Tag: NdBox {
            property alias text: label.text
            pal: ndPal
            arm: 7; thick: 2
            width: Math.ceil(label.implicitWidth + 18 * desk.k)
            height: Math.ceil(lines.fs + 13 * desk.k)
            Text { id: label; anchors.centerIn: parent; color: ndPal.ink; font { family: ndPal.font; pixelSize: lines.fs; letterSpacing: 0.8; features: { "tnum": 1 } } textFormat: Text.PlainText }
          }
          function fit(v, size, full) { return Math.round(Math.max(5, Math.min(full - size - 5, v))) }
          Tag { text: lines.x1; x: lines.fit(lines.x1 - width / 2, width, lines.width); y: 5 }
          Tag { text: lines.x2; x: lines.fit(lines.x2 - width / 2, width, lines.width); y: 5 }
          Tag { text: lines.y1; x: 5; y: lines.fit(lines.y1 - height / 2, height, lines.height) }
          Tag { text: lines.y2; x: 5; y: lines.fit(lines.y2 - height / 2, height, lines.height) }
          Tag { text: "X " + lines.x1 + "   Y " + lines.y1; x: lines.fit(lines.x1 - 1, width, lines.width); 
            // окно прижато к верху экрана: над ним уже стоят координаты по x — метка уходит под них, внутрь окна
            y: lines.y1 - height - 9 * desk.k < 5 + height ? Math.max(5 + height, lines.y1) + 9 * desk.k : lines.y1 - height - 9 * desk.k }

          NdBox {
            pal: ndPal
            arm: Math.round(12 * desk.k); thick: 2
            width: Math.max(Math.ceil(big.implicitWidth + 62 * desk.k), Math.round(142 * desk.k))
            height: Math.round(50 * desk.k)
            x: Math.round(lines.cx - width / 2); y: Math.round(lines.cy - height / 2)
            Column {
              anchors.centerIn: parent
              spacing: 1
              Text { anchors.horizontalCenter: parent.horizontalCenter; text: lines.d.kind === "resize" ? ndPal.tr("RESIZE", "РАЗМЕР") : ndPal.tr("MOVE", "ПЕРЕНОС"); color: ndPal.sub; font { family: ndPal.font; pixelSize: Math.max(10, 10 * desk.k); letterSpacing: 2 } }
              Text { id: big; anchors.horizontalCenter: parent.horizontalCenter; text: lines.d.w + " × " + lines.d.h; color: ndPal.ink; font { family: ndPal.font; pixelSize: Math.max(13, 14.5 * desk.k); weight: Font.Medium; features: { "tnum": 1 } } }
            }
          }
        }

        Rectangle {
          visible: desk.pop > 0.01
          width: Math.round(root.num("ndRingSize", 68) * desk.k); height: width
          x: Math.round(desk.ringAt.x - width / 2); y: Math.round(desk.ringAt.y - height / 2)
          scale: 0.6 + 0.4 * desk.pop
          opacity: desk.pop
          color: "transparent"
          border { width: root.num("ndRingLine", 2); color: ndPal.ink }
        }
      }
    }
  }
}
