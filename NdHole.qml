import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

// «Чёрная дыра» Nodes (по видео u/Sturdy_Individual, код свой): правый верхний угол принимает файлы, которые в него тащат, и
// отдаёт их все разом, когда тащат из него. Пустая — не видна: у самого угла ждёт полоска в 6 точек. С файлами — маленький
// квадрат, по белой точке на файл; под мышью раскрывается, задержаться — список (строку можно вытащить отдельно).
// Приняли ли файлы, Hyprland не сообщает: отпустили над окном — считаем отданными, а квадраты ещё несколько секунд стоят
// пустыми — щелчок вернёт файлы.
// Правая кнопка — выбросить (сами файлы на месте: хранятся только пути). Картинку со страницы качает nodes/hole.py.
Scope {
  id: root
  required property var host
  property var files: []
  readonly property string state_: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/omarchy/nodes-hole.json"
  readonly property string tool: String(Qt.resolvedUrl("nodes/hole.py")).replace("file://", "")
  FileView { id: memo; path: root.state_; printErrors: false; blockWrites: true; onLoaded: { try { var l = JSON.parse(text()); if (Array.isArray(l)) root.files = l.filter(p => typeof p === "string") } catch (e) {} root.check() } }
  function keep(l) { files = l; memo.setText(JSON.stringify(l) + "\n") }
  function put(paths) { var l = files.slice(); paths.forEach(p => { if (p && l.indexOf(p) === -1) l.push(p) }); keep(l.slice(-99)) }
  // ── отдали ──
  property var gave: []               // отданные только что: можно вернуть
  property var going: []
  function ended(list, action) { if (action !== Qt.IgnoreAction) given(list); else { going = list; Quickshell.execDetached(["hyprctl", "eval", "if NodesBridge then NodesBridge.over() end"]) } }
  function given(list) { gave = list; keep(files.filter(f => list.indexOf(f) === -1)); forget.restart() }
  Connections { target: Hyprland; function onRawEvent(e) { if (e.name === "custom" && e.data.indexOf("nd over ") === 0 && root.going.length) { if (e.data === "nd over 1") root.given(root.going); root.going = [] } } }
  Timer { id: forget; interval: 7000; onTriggered: root.gave = [] }
  function back() { var l = gave; gave = []; put(l) }
  readonly property bool hollow: files.length === 0 && gave.length > 0
  function drop(p) { keep(files.filter(f => f !== p)) }
  // файлы, которых уже нет
  Process { id: look; stdout: StdioCollector { onStreamFinished: { try { var l = JSON.parse(text); if (l.length !== root.files.length) root.keep(l) } catch (e) {} } } }
  function check() { if (!files.length || look.running) return; look.command = [tool, "check"].concat(files); look.running = true }
  property int loading: 0
  property bool failed: false
  Timer { id: calm; interval: 2500; onTriggered: root.failed = false }
  Component { id: fetcher; Process {
    id: job
    property string job_: ""
    stdinEnabled: true
    command: [root.tool, "fetch"]
    onStarted: { write(job_ + "\n"); stdinEnabled = false }
    stdout: StdioCollector { onStreamFinished: { root.loading--; var l = []; try { l = JSON.parse(text) } catch (e) {} if (l.length) root.put(l); else { root.failed = true; calm.restart() } job.destroy() } }
  } }
  function take(d) {
    var urls = d.hasUrls ? d.urls.map(String) : [], here = urls.filter(u => u.indexOf("file://") === 0).map(u => { try { return decodeURIComponent(u.replace(/^file:\/\/[^\/]*/, "")) } catch (e) { return "" } })
    if (here.length) { put(here); return true }
    if (!host.flag("ndHoleWeb")) return false
    var html = d.hasHtml ? d.html : ""
    if (!urls.length && d.hasText && /^https?:\/\/\S+$/.test(d.text.trim())) urls = [d.text.trim()]
    if (!urls.length && html === "") return false
    loading++; failed = false
    fetcher.createObject(root, { job_: JSON.stringify({ urls: urls, html: html.slice(0, 200000) }) }).running = true
    return true
  }
  function uris(l) { return l.map(p => "file://" + p.split("/").map(encodeURIComponent).join("/")).join("\r\n") + "\r\n" }

  PanelWindow {
    id: win
    screen: root.host.focusedScreen || Quickshell.screens[0]
    anchors { top: true; right: true }
    implicitWidth: Math.round(Math.max(size, u(300)) + 4); implicitHeight: Math.round(size + u(330))
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "omarchy-nodes-hole"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region { Region { item: edgeTop } Region { item: edgeSide } Region { item: pad } Region { item: list.visible ? list : null } }
    NdPal { id: pl }
    readonly property var pal: pl
    readonly property real k: pl.scale(screen ? screen.width : 1440, screen ? screen.height : 900)
    function u(v) { return v * k }
    function fs(v) { return Math.max(11, v * k) }
    readonly property real size: Math.round(u(Math.max(60, Math.min(160, Number(root.host.value("ndHoleSize")) || 90))))
    Item { id: edgeTop; x: win.width - win.size; width: win.size; height: 6 }
    Item { id: edgeSide; x: win.width - 6; width: 6; height: win.size }
    // раскрывается сразу во весь квадрат, не дожидаясь анимации: рука уже идёт дальше
    Item { id: pad; width: win.wide ? win.size : hole.width; height: width; x: win.width - width }

    property bool out: false          // тащат от нас
    readonly property bool near: over.hovered || rowsOver.hovered
    property bool lists: false
    Timer { interval: 450; running: win.near && !win.out && root.files.length > 0 && !win.lists; onTriggered: { root.check(); win.lists = true } }
    Timer { interval: 260; running: !win.near && win.lists && !win.out; onTriggered: win.lists = false }

    DropArea {
      id: gate
      // весь слой: при входе Hyprland называет его середину, а не место курсора; лишнего не поймает — ввод ограничен маской
      anchors.fill: parent
      onEntered: d => { if (win.out) d.accepted = false }
      onDropped: d => { if (!win.out && root.take(d)) { d.acceptProposedAction(); pop.restart() } }
    }
    readonly property bool wide: gate.containsDrag || near || out || lists || root.loading > 0 || root.failed
    readonly property bool there: wide || root.files.length > 0 || root.hollow
    readonly property bool lit: gate.containsDrag && !out

    Item {
      id: hole
      property real s: !win.there ? 0 : win.wide ? win.size : Math.round(win.size * 0.47)
      Behavior on s { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
      width: Math.round(s); height: width; x: win.width - width
      visible: s > 1; clip: true
      Rectangle { x: 0; y: -1; width: parent.width + 1; height: parent.height + 1; color: pl.box; border { width: 1; color: root.failed ? pl.alert : win.lit ? pl.accent : pl.sub } Behavior on border.color { ColorAnimation { duration: 120 } } }
      Grid {
        id: squares
        anchors.centerIn: parent
        readonly property int n: Math.min(9, root.hollow ? root.gave.length : root.files.length)
        columns: n <= 3 ? Math.max(1, n) : n === 4 ? 2 : 3
        spacing: hole.s * 0.067
        property real puff: 1
        SequentialAnimation { id: pop; NumberAnimation { target: squares; property: "puff"; to: 1.25; duration: 90 } NumberAnimation { target: squares; property: "puff"; to: 1; duration: 160 } }
        Repeater { model: squares.n; Rectangle { width: hole.s * 0.155 * squares.puff; height: width; color: root.hollow ? "transparent" : pl.ink; border { width: root.hollow ? 1 : 0; color: pl.sub } } }
      }
      // качается картинка — квадрат бежит по углам
      Rectangle {
        id: run
        visible: root.loading > 0
        property int at: 0
        readonly property real d: hole.s * 0.1
        width: d; height: d; color: pl.accent
        x: at === 0 || at === 3 ? d : hole.s - d * 2; y: at < 2 ? d : hole.s - d * 2
        Timer { interval: 130; repeat: true; running: run.visible; onTriggered: run.at = (run.at + 1) % 4 }
      }
      HoverHandler { id: over }
      Item { id: ghost; Drag.active: grab.drag.active; Drag.dragType: Drag.Automatic; Drag.supportedActions: Qt.CopyAction; Drag.proposedAction: Qt.CopyAction
        Drag.mimeData: ({ "text/uri-list": root.uris(root.files) })
        Drag.onDragStarted: win.out = true
        Drag.onDragFinished: a => { win.out = false; win.lists = false; root.ended(root.files, a) } }
      MouseArea {
        id: grab
        anchors.fill: parent
        enabled: root.files.length > 0 || root.hollow
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        drag.target: pressedButtons & Qt.LeftButton && !root.hollow ? ghost : null; drag.threshold: 6
        onClicked: e => { if (root.hollow) root.back(); else if (e.button === Qt.RightButton) { root.keep([]); win.lists = false } }
      }
    }

    Rectangle {
      id: tag
      visible: hole.s > win.size * 0.7 && (root.files.length > 0 || root.failed || root.loading > 0 || root.hollow)
      anchors { right: parent.right; rightMargin: Math.round(win.u(18)) } y: Math.round(hole.height + win.u(7))
      width: Math.round(word.implicitWidth + win.u(12)); height: Math.round(win.u(19)); color: pl.box
      Text { id: word; anchors.centerIn: parent; color: root.failed ? pl.alert : pl.sub; font { family: pl.font; pixelSize: win.fs(11) }
        text: root.failed ? pl.tr("not a picture", "не картинка") : root.loading > 0 ? pl.tr("loading", "качаю") : root.hollow ? pl.tr("click to bring back", "щелчок — вернуть") : pl.count(root.files.length, ["file", "files"], ["файл", "файла", "файлов"]) }
    }

    NdBox {
      id: list
      readonly property var shown: root.files.slice(-9)
      visible: win.lists && root.files.length > 0
      pal: pl; arm: win.u(8); thick: 1.5
      width: Math.round(win.u(280)); height: Math.round(win.u(shown.length * 28 + 12))
      x: win.width - width - Math.round(win.u(18)); y: Math.round(win.size + win.u(34))
      HoverHandler { id: rowsOver; margin: win.u(40) }
      Repeater {
        model: list.shown
        Item {
          id: line
          required property int index
          required property string modelData
          x: win.u(6); y: win.u(6 + index * 28); width: list.width - win.u(12); height: win.u(28)
          Rectangle { anchors.fill: parent; color: pl.ink; visible: pick.containsMouse }
          NdT { cross: win; px: 10; cy: 14; size: 12.5; w: 248; elide: Text.ElideMiddle; text: line.modelData.replace(/\/$/, "").split("/").pop(); color: pick.containsMouse ? pl.inv : pl.ink }
          Item { id: one; Drag.active: pick.drag.active; Drag.dragType: Drag.Automatic; Drag.supportedActions: Qt.CopyAction; Drag.proposedAction: Qt.CopyAction
            Drag.mimeData: ({ "text/uri-list": root.uris([line.modelData]) })
            Drag.onDragStarted: win.out = true
            Drag.onDragFinished: a => { win.out = false; root.ended([line.modelData], a) } }
          MouseArea { id: pick; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; drag.target: pressedButtons & Qt.LeftButton ? one : null; drag.threshold: 6
            onClicked: e => { if (e.button === Qt.RightButton) root.drop(line.modelData) } }
        }
      }
    }
  }
}
