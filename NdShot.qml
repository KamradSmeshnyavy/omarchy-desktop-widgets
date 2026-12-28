import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

// Снимок с подписью Nodes (по видео u/Sturdy_Individual, код свой): обвести область, под ней написать, о чём снимок, Enter —
// картинка с подписью внизу в буфере и в папке снимков. Щелчок без обводки — окно под курсором. Открывает «nd shot» моста.
// Снимает nodes/shot.py уже после того, как рамка ушла с экрана; подпись он получает через stdin.
Scope {
  id: root
  required property var host
  property bool open: false
  property var screen: null
  property var clients: []
  readonly property string tool: String(Qt.resolvedUrl("nodes/shot.py")).replace("file://", "")
  function show(name) {
    if (open) { open = false; return }
    screen = Quickshell.screens.find(s => s.name === name) || host.focusedScreen
    clients = []; ask.running = true; open = true
  }
  Process { id: ask; command: ["sh", "-c", "hyprctl -j clients | jq -c .; hyprctl -j monitors | jq -c ."]
    stdout: StdioCollector { onStreamFinished: { try {
      var p = text.split("\n"), c = JSON.parse(p[0]), m = JSON.parse(p[1])
      var on = {}; m.forEach(x => { on[x.activeWorkspace.id] = true; if (x.specialWorkspace.id) on[x.specialWorkspace.id] = true })
      root.clients = c.filter(w => w.mapped && !w.hidden && on[w.workspace.id]).sort((a, b) => a.focusHistoryID - b.focusHistoryID)
    } catch (e) { root.clients = [] } } } }
  Connections { target: Hyprland; function onRawEvent(e) { if (e.name === "custom" && e.data.indexOf("nd shot ") === 0) root.show(e.data.split(" ")[2]) } }

  property string caption: ""
  Process { id: work; stdinEnabled: true; onStarted: { write(root.caption); stdinEnabled = false } onExited: { stdinEnabled = true; root.caption = "" } }
  property var pending: null
  Timer { id: soon; interval: 70; onTriggered: { work.command = root.pending; work.running = true } }

  LazyLoader {
    active: root.open
    PanelWindow {
      id: win
      screen: root.screen || Quickshell.screens[0]
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      WlrLayershell.namespace: "omarchy-nodes-shot"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      NdPal { id: pl }
      readonly property var pal: pl
      readonly property real k: pl.scale(width || 1440, height || 900)
      function u(v) { return v * k }
      function fs(v) { return Math.max(11, v * k) }
      property var a: null            // начало обводки
      property rect r: Qt.rect(0, 0, 0, 0)
      property bool typing: false
      readonly property bool any: r.width > 0
      property real t: 0
      Component.onCompleted: { t = 1; input.forceActiveFocus() }
      Behavior on t { NumberAnimation { duration: 120 } }
      function done() {
        var s = win.screen
        root.caption = input.text.trim()
        root.pending = [root.tool, (s.x + Math.round(r.x)) + "," + (s.y + Math.round(r.y)) + " " + Math.round(r.width) + "x" + Math.round(r.height), String(s.devicePixelRatio || 1), pl.ru ? "ru" : "en", String(pl.win), String(pl.ink)]
        root.open = false; soon.start()
      }

      component Shade: Rectangle { color: "#000000"; opacity: 0.46 * win.t }
      Shade { width: parent.width; height: win.any ? win.r.y : parent.height }
      Shade { visible: win.any; y: win.r.y + win.r.height; width: parent.width; height: parent.height - y }
      Shade { visible: win.any; y: win.r.y; height: win.r.height; width: win.r.x }
      Shade { visible: win.any; y: win.r.y; height: win.r.height; x: win.r.x + win.r.width; width: parent.width - x }

      MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: win.typing ? Qt.ArrowCursor : Qt.CrossCursor
        function box(x, y) { var x1 = Math.max(0, Math.min(win.a.x, x)), y1 = Math.max(0, Math.min(win.a.y, y)); return Qt.rect(Math.round(x1), Math.round(y1), Math.round(Math.min(width, Math.max(win.a.x, x)) - x1), Math.round(Math.min(height, Math.max(win.a.y, y)) - y1)) }
        onPressed: e => { if (e.button === Qt.RightButton) { root.open = false; return } win.a = Qt.point(e.x, e.y); win.typing = false; win.r = Qt.rect(0, 0, 0, 0) }
        onPositionChanged: e => { if (win.a && pressed) win.r = box(e.x, e.y) }
        onReleased: e => {
          if (!win.a) return
          if (win.r.width < 8 || win.r.height < 8) {          // щелчок — окно, а мимо окон — весь экран
            var s = win.screen, w = root.clients.find(c => e.x + s.x >= c.at[0] && e.x + s.x < c.at[0] + c.size[0] && e.y + s.y >= c.at[1] && e.y + s.y < c.at[1] + c.size[1])
            var x = w ? Math.max(0, w.at[0] - s.x) : 0, y = w ? Math.max(0, w.at[1] - s.y) : 0
            win.r = w ? Qt.rect(x, y, Math.min(width, w.at[0] - s.x + w.size[0]) - x, Math.min(height, w.at[1] - s.y + w.size[1]) - y) : Qt.rect(0, 0, width, height)
          }
          win.a = null; win.typing = true; input.forceActiveFocus()
        }
      }

      Item {
        visible: win.any
        x: win.r.x; y: win.r.y; width: win.r.width; height: win.r.height
        Rectangle { anchors { fill: parent; margins: -1 } color: "transparent"; border { width: 1; color: pl.light ? pl.box : pl.alpha(pl.ink, 0.75) } }
        Repeater {
          model: 4
          Item {
            required property int index
            readonly property bool far: index % 2 === 1
            readonly property bool low: index > 1
            width: win.u(11); height: width; x: far ? parent.width - width + 1 : -1; y: low ? parent.height - height + 1 : -1
            readonly property color ink: pl.light ? pl.box : pl.ink
            Rectangle { width: parent.width; height: 2; y: parent.low ? parent.height - 2 : 0; color: parent.ink }
            Rectangle { width: 2; height: parent.height; x: parent.far ? parent.width - 2 : 0; color: parent.ink }
          }
        }
        Text {
          y: win.r.y > win.u(24) ? -height - 4 : 6; x: win.r.y > win.u(24) ? 0 : 8; visible: !win.typing
          readonly property real d: win.screen.devicePixelRatio || 1
          text: Math.round(win.r.width * d) + " × " + Math.round(win.r.height * d); color: pl.light ? pl.box : pl.ink
          font { family: pl.tech; pixelSize: win.fs(11); letterSpacing: win.u(1) }
        }
      }

      NdBox {
        id: note
        pal: pl; arm: win.u(9); thick: 2
        color: pl.win
        visible: win.typing
        width: Math.round(Math.max(win.u(340), Math.min(win.r.width + 2, win.width - 16))); height: Math.round(win.u(56))
        x: Math.round(Math.max(8, Math.min(win.width - width - 8, win.r.x - 1)))
        // под рамкой; не хватает места — над ней, нет и там — внутри снизу
        readonly property real below: win.r.y + win.r.height + win.u(9)
        y: Math.round(below + height + 4 <= win.height ? below : win.r.y - height - win.u(9) >= 4 ? win.r.y - height - win.u(9) : win.height - height - 12)
        NdT { cross: win; px: 14; cy: 15; size: 10; gap: 1.2; tech: true; color: pl.accent; text: pl.tr("CONTEXT · ENTER = COPY · ESC = CANCEL", "ПОДПИСЬ · ENTER — КОПИРОВАТЬ · ESC — ОТМЕНА") }
        NdT { cross: win; px: 14; cy: 38; size: 13.5; color: pl.sub; visible: input.text === "" && input.preeditText === ""; text: pl.tr("type what this is about…", "о чём этот снимок…") }
      }
      TextInput {
        id: input
        parent: note
        x: win.u(14); y: win.u(38) - height / 2; width: note.width - win.u(28); clip: true
        color: pl.ink; selectionColor: pl.ink; selectedTextColor: pl.inv; maximumLength: 600
        font { family: pl.font; pixelSize: win.fs(13.5) }
        readOnly: !win.typing
        cursorDelegate: Rectangle { width: 1.5; color: pl.ink; visible: input.cursorVisible }
        onAccepted: if (win.typing) win.done()
        Keys.onEscapePressed: root.open = false
      }
      // пока область не обвели, поля ещё нет на экране: Esc ловит окно
      Item { anchors.fill: parent; focus: !win.typing; Keys.onEscapePressed: root.open = false }
    }
  }
}
