import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

// Обзор режима niri (overviewStyle: niri; сам включается с режимом — hypr/niri.lua в Customizer): стол отдаляется, видны
// соседние столы стопкой и вся лента каждого, вместе с окнами за краем экрана. Выбор — стрелками или мышью, окно
// перетаскивают в другое место ленты или на другой стол, пустой стол внизу — новый. Закрытие приближает выбранный стол.
// Живые превью — только у видимых окон; пока обзор закрыт, его нет в памяти (Widgets.qml, niriUp).
Scope {
  id: root
  required property var host
  readonly property bool open: host.overviewOpen
  property bool up: false                 // слой живёт, пока не доиграет приближение
  readonly property bool nodes: host.rice === "nodes"
  readonly property real small: { var v = Number(host.value("niriZoom")); return isNaN(v) ? 0.5 : Math.max(0.25, Math.min(0.75, v)) }
  function hl(lua) { Quickshell.execDetached(["hyprctl", "eval", lua]) }

  onOpenChanged: open ? start() : finish()
  Component.onCompleted: if (open) start()
  function start() { Hyprland.refreshToplevels(); Hyprland.refreshWorkspaces(); up = true }
  function finish() { if (up && win.item) win.item.leave(); else up = false }

  LazyLoader {
    id: win
    active: root.up
    PanelWindow {
      id: view
      screen: root.host.focusedScreen
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      WlrLayershell.namespace: "omarchy-overview"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: !root.open ? WlrKeyboardFocus.None : view.lent ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive

      readonly property var monitor: Hyprland.monitorFor(screen)
      readonly property int active: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : 1
      readonly property var wins: Hyprland.toplevels.values.filter(t => t.workspace && t.workspace.id > 0 && t.lastIpcObject && t.lastIpcObject.at
        && (!t.workspace.monitor || !monitor || t.workspace.monitor.name === monitor.name))
      // занятые столы, текущий и один новый внизу
      readonly property var desks: {
        var ids = [], add = n => { if (ids.indexOf(n) < 0) ids.push(n) }
        wins.forEach(t => add(t.workspace.id)); add(active)
        ids.sort((a, b) => a - b)
        var last = ids[ids.length - 1]
        if (wins.some(t => t.workspace.id === last)) { var n = last + 1; while (Hyprland.workspaces.values.some(w => w.id === n)) n++; ids.push(n) }
        return ids
      }
      // выбранный стол и окно
      property int desk: active
      property string pick: ""
      readonly property int row: Math.max(0, desks.indexOf(desk))
      function on(id) {
        return wins.filter(t => t.workspace.id === id).sort((a, b) => { var p = a.lastIpcObject, q = b.lastIpcObject
          return (p.floating ? 1 : 0) - (q.floating ? 1 : 0) || (Math.abs(p.at[0] - q.at[0]) > 2 ? p.at[0] - q.at[0] : p.at[1] - q.at[1]) })
      }
      function addr(t) { return t ? String(t.lastIpcObject.address) : "" }
      readonly property var chosen: wins.find(t => addr(t) === pick) || null
      function enter(id) {   // выбрать стол: окно — последнее активное на нём
        desk = id
        var list = on(id), best = list.slice().sort((a, b) => a.lastIpcObject.focusHistoryID - b.lastIpcObject.focusHistoryID)[0]
        pick = addr(best)
      }
      function step(dx, dy) {
        if (dy) {
          var c = chosen, col = c ? on(desk).filter(t => Math.abs(t.lastIpcObject.at[0] - c.lastIpcObject.at[0]) < 3 && !t.lastIpcObject.floating) : []
          var i = col.indexOf(c)
          if (c && i >= 0 && col[i + dy]) { pick = addr(col[i + dy]); return }
          var r = desks[row + dy]; if (r !== undefined) enter(r)
          return
        }
        var l = on(desk); if (!l.length) return
        var at = l.indexOf(chosen), x0 = chosen ? chosen.lastIpcObject.at[0] : 0
        // вбок — к соседней колонке, а не к окну под этим
        for (var j = at + dx; j >= 0 && j < l.length; j += dx) if (Math.abs(l[j].lastIpcObject.at[0] - x0) > 2) { pick = addr(l[j]); return }
      }

      // ── отдаление ──
      property real zoom: 1
      property real pos: 0                 // какой стол посередине
      property bool ready: false
      Behavior on pos { enabled: view.ready; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
      onRowChanged: pos = row
      NumberAnimation { id: out; target: view; property: "zoom"; to: root.small; duration: 260; easing.type: Easing.OutCubic }
      SequentialAnimation {
        id: back
        NumberAnimation { target: view; property: "zoom"; to: 1; duration: 220; easing.type: Easing.OutCubic }
        ScriptAction { script: root.up = false }
      }
      Timer { interval: 50; running: true; onTriggered: { view.enter(view.active); view.pos = view.row; view.ready = true; if (root.open) out.start(); keys.forceActiveFocus() } }
      function leave() { if (desk !== active) desk = active; out.stop(); back.start() }
      function go(id, address) {
        desk = id
        root.hl(address ? "hl.dispatch(hl.dsp.focus({ window = 'address:" + address + "' }))" : "hl.dispatch(hl.dsp.focus({ workspace = '" + id + "' }))")
        // приближаем выбранный стол: Hyprland к этому времени уже на нём
        shut.restart()
      }
      Timer { id: shut; interval: 60; onTriggered: root.host.overviewOpen = false }
      Timer { id: again; interval: 90; property int n: 0; onTriggered: { Hyprland.refreshToplevels(); Hyprland.refreshWorkspaces(); if (n-- > 0) restart() } }
      function later() { again.n = 2; again.restart() }
// Команды ленты действуют на окно с фокусом, а исключительный слой фокус не отдаёт: на миг команды клавиатуру отпускаем.
      // Пока команда идёт, новые не принимаем
      property bool lent: false
      function lend(lua) { if (lent) return false; lent = true; let_.left = 6; run.command = ["hyprctl", "eval", lua]; let_.start(); return true }
      Timer { id: let_; property int left: 0; interval: 25; onTriggered: run.running = true }
      Process { id: run; onExited: code => { if (code !== 0 && let_.left-- > 0) { let_.start(); return } view.lent = false; view.later() } }
      function put(address, id, at) { lend("if Niri and Niri.put then Niri.put('" + address + "', " + id + ", " + at + ") else hl.dispatch(hl.dsp.window.move({ workspace = '" + id + "', follow = false, window = 'address:" + address + "' })) end") }

      readonly property color ink: root.host.foreground
      readonly property color back_: Qt.darker(root.host.background, 1.35)
      Rectangle { anchors.fill: parent; color: view.back_ }

      Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: e => {
          var sh = (e.modifiers & Qt.ShiftModifier) !== 0, t = e.text.toLowerCase()
          var d = e.key === Qt.Key_Left || t === "h" ? "l" : e.key === Qt.Key_Right || t === "l" ? "r" : e.key === Qt.Key_Up || t === "k" ? "u" : e.key === Qt.Key_Down || t === "j" ? "d" : ""
          if (d && sh) {
            if (view.pick && view.lend("if Niri and Niri.push then Niri.push('" + view.pick + "', '" + d + "') else hl.dispatch(hl.dsp.window.move({ direction = '" + d + "', window = 'address:" + view.pick + "' })) end") && (d === "u" || d === "d")) follow.restart()
          } else if (d) view.step(d === "l" ? -1 : d === "r" ? 1 : 0, d === "u" ? -1 : d === "d" ? 1 : 0)
          else if (e.key === Qt.Key_Escape || e.key === Qt.Key_QuoteLeft) root.host.overviewOpen = false
          else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) view.go(view.desk, view.pick)
          else if (e.key === Qt.Key_PageUp || e.key === Qt.Key_PageDown) { var r = view.desks[view.row + (e.key === Qt.Key_PageUp ? -1 : 1)]; if (r !== undefined) view.enter(r) }
          else if (e.key === Qt.Key_Home || e.key === Qt.Key_End) { var l = view.on(view.desk); if (l.length) view.pick = view.addr(l[e.key === Qt.Key_Home ? 0 : l.length - 1]) }
          else if (e.key === Qt.Key_Delete || e.key === Qt.Key_Backspace) { if (view.pick) { root.hl("hl.dispatch(hl.dsp.window.close({ window = 'address:" + view.pick + "' }))"); view.later() } }
          else if (t >= "1" && t <= "9") view.go(Number(t), "")
          else return
          e.accepted = true
        }
        WheelHandler {
          acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
          orientation: Qt.Vertical
          property real sum: 0
          onWheel: e => {
            if (e.modifiers & Qt.ShiftModifier) { view.step(e.angleDelta.y + e.angleDelta.x > 0 ? -1 : 1, 0); return }
            sum += e.angleDelta.y
            if (Math.abs(sum) < 100) return
            var r = view.desks[view.row + (sum > 0 ? -1 : 1)]; sum = 0
            if (r !== undefined) view.enter(r)
          }
        }
        TapHandler { onTapped: root.host.overviewOpen = false }
      }
      // окно ушло на другой стол — выбор идёт за ним
      Timer { id: follow; interval: 260; onTriggered: if (view.chosen) view.desk = view.chosen.workspace.id }

      // ── столы ──
      property var held: null              // окно в руке: { address, x, y, w, h, desk }
      property int overDesk: -1
      property int overAt: -1
      property real overX: 0
      readonly property real gap: height * 0.12
      Repeater {
        id: stack
        model: view.desks
        Item {
          id: tile
          required property var modelData
          required property int index
          readonly property int id_: modelData
          readonly property bool here: id_ === view.desk
          readonly property var list: view.on(id_)
          readonly property bool blank: list.length === 0
          width: view.width; height: view.height
          scale: view.zoom; transformOrigin: Item.TopLeft
          x: (view.width - width * view.zoom) / 2
          y: (view.height - height * view.zoom) / 2 + (index - view.pos) * (height + view.gap) * view.zoom
          visible: y < view.height && y + height * view.zoom > 0
          z: view.held && view.held.desk === id_ ? 5 : 1
          // лента сдвигается, чтобы выбранное окно было видно целиком
          property real pan: {
            var c = view.chosen
            if (!here || !c || c.workspace.id !== id_) return 0
            var o = c.lastIpcObject, side = (width / view.zoom - width) / 2 - 40, l = o.at[0] - (view.monitor ? view.monitor.x : 0), r = l + o.size[0]
            return l < -side ? -side - l : r > width + side ? width + side - r : 0
          }
          Behavior on pan { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

          Rectangle {
            anchors.fill: parent
            color: root.host.background
            border { width: 0 }
            Image { anchors.fill: parent; source: "file://" + root.host.home + "/.local/state/omarchy/current/background"; sourceSize.width: 1440; fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: tile.blank ? 0.35 : 1 }
            TapHandler { onTapped: view.go(tile.id_, "") }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
          }
          Rectangle {   // рамка стола: выбранный — цветом темы
            anchors { fill: parent; margins: -width_ }
            readonly property real width_: 2 / view.zoom
            color: "transparent"; border { width: width_; color: tile.here ? root.host.accent : Qt.rgba(view.ink.r, view.ink.g, view.ink.b, 0.18) }
            opacity: Math.min(1, (1 - view.zoom) * 4)
          }
          Text {
            x: -width - 26 / view.zoom; anchors.verticalCenter: parent.verticalCenter
            visible: view.zoom < 0.98; opacity: Math.min(1, (1 - view.zoom) * 3) * (tile.here ? 1 : 0.5)
            text: tile.blank && tile.id_ !== view.active ? "+" : tile.id_
            color: tile.here ? root.host.accent : view.ink
            font { family: root.host.fontFamily; pixelSize: 22 / view.zoom; bold: tile.here }
          }

          Repeater {
            model: tile.list
            Item {
              id: w
              required property var modelData
              readonly property var o: modelData.lastIpcObject
              readonly property string address: String(o.address)
              readonly property bool sel: mine || view.pick === address && tile.here && view.held === null
              readonly property bool mine: view.held !== null && view.held.address === address
              readonly property real hx: o.at[0] - (view.monitor ? view.monitor.x : 0) + tile.pan
              readonly property real hy: o.at[1] - (view.monitor ? view.monitor.y : 0)
              x: mine ? view.held.x : hx; y: mine ? view.held.y : hy
              Behavior on x { enabled: view.ready && !w.mine; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
              Behavior on y { enabled: view.ready && !w.mine; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
              width: o.size[0]; height: o.size[1]
              z: mine ? 100 : o.floating ? 2 : 1
              opacity: mine ? 0.8 : 1
              readonly property real sx: tile.x + x * view.zoom
              readonly property bool seen: tile.visible && sx < view.width && sx + width * view.zoom > 0
              Rectangle { anchors.fill: parent; color: root.host.background }
              ScreencopyView {
                id: snap
                anchors.fill: parent
                captureSource: w.seen && !again_.off ? w.modelData.wayland : null; live: w.seen; paintCursor: false
                // окно меняло размер — съёмка могла сорваться: начинаем её заново
                Timer { id: again_; property bool off: false; property int left: 6; interval: off ? 20 : 350; repeat: true; running: off || w.seen && !snap.hasContent && left > 0; onTriggered: { if (!off) left--; off = !off } }
              }
              Rectangle {
                anchors { fill: parent; margins: -border.width }
                color: "transparent"; border { width: (w.sel ? 3 : 1) / view.zoom; color: w.sel ? root.host.accent : Qt.rgba(view.ink.r, view.ink.g, view.ink.b, grip.containsMouse ? 0.6 : 0.16) }
                opacity: Math.min(1, (1 - view.zoom) * 4)
              }
              MouseArea {
                id: grip
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                cursorShape: w.mine ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                property point from
                // стол выбираем только после: иначе обзор прокрутился бы под рукой
                onPressed: e => from = Qt.point(e.x, e.y)
                onPositionChanged: e => {
                  if (!pressed || !(pressedButtons & Qt.LeftButton)) return
                  if (!view.held && Math.abs(e.x - from.x) + Math.abs(e.y - from.y) < 14 / view.zoom) return
                  var p = mapToItem(tile, e.x, e.y); view.aim(tile, w, p.x - from.x, p.y - from.y, mapToItem(null, e.x, e.y))
                }
                onReleased: e => {
                  if (view.held) view.drop()
                  else if (e.button === Qt.MiddleButton) { root.hl("hl.dispatch(hl.dsp.window.close({ window = 'address:" + w.address + "' }))"); view.later() }
                  else view.go(tile.id_, w.address)
                }
                onCanceled: view.held = null
              }
            }
          }
          Rectangle {   // куда встанет окно
            visible: view.held !== null && view.overDesk === tile.id_ && view.overAt >= 0
            x: view.overX - width / 2; y: 0; z: 90; width: 5 / view.zoom; height: parent.height; color: root.host.accent
          }
        }
      }
      // колонки стола (плавающие не в счёт): x и ширина, без окна в руке
      function columns(id, skip) {
        var out = []
        on(id).forEach(t => { var o = t.lastIpcObject; if (o.floating || addr(t) === skip) return
          if (!out.length || Math.abs(out[out.length - 1].x - o.at[0]) > 2) out.push({ x: o.at[0], w: o.size[0] }) })
        return out
      }
      function aim(tile, w, x, y, p) {
        held = { address: w.address, x: x, y: y, desk: tile.id_ }
        var step = (height + gap) * zoom, i = Math.round(pos + (p.y - height / 2) / step)
        var id = desks[i]
        if (id === undefined) { overDesk = -1; overAt = -1; return }
        overDesk = id
        if (w.o.floating) { overAt = -1; return }
        var there = stack.itemAt(i), pan = there ? there.pan : 0, ox = monitor ? monitor.x : 0
        var px = (p.x - (width - width * zoom) / 2) / zoom - pan, cols = columns(id, w.address), n = 0
        cols.forEach(c => { if (px > c.x - ox + c.w / 2) n++ })
        overAt = n
        overX = (!cols.length ? width / 2 : n < cols.length ? cols[n].x - ox - 6 : cols[n - 1].x - ox + cols[n - 1].w + 6) + pan
      }
      function drop() {
        var h = held; held = null
        if (overDesk < 0) return
        if (overDesk !== h.desk || overAt >= 0) { put(h.address, overDesk, overAt); desk = overDesk; pick = h.address }
        overDesk = -1; overAt = -1
      }

      Rectangle { anchors { fill: hint; margins: -8; leftMargin: -14; rightMargin: -14 } z: 20; color: view.back_; opacity: Math.min(0.85, (1 - view.zoom) * 2) }
      Text {
        id: hint
        z: 21
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 18 }
        opacity: Math.min(0.7, (1 - view.zoom) * 1.6)
        text: root.host.tr("↑↓←→ choose · Enter go · Shift+arrows move · drag a window · Del close · Esc", "↑↓←→ выбрать · Enter перейти · Shift+стрелки перенести · окно можно тащить · Del закрыть · Esc")
        color: view.ink; font { family: root.host.fontFamily; pixelSize: 12 }
      }
    }
  }
}
