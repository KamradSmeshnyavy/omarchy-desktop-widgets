import QtQuick
import Quickshell
import Quickshell.Io

// Заметка Nodes: «nd cross note» (Super+Alt+N; у автора Ctrl+N) — по видео u/Sturdy_Individual, код свой. Заголовок (можно без
// него) и текст; «Новая» — отдельным файлом, «Сегодня» — дописать в заметку дня. Ctrl+Enter — сохранить, Esc — уйти, черновик
// останется. Ctrl+Tab — переключить вкладку. Папка — настройка ndNotes; пишет nodes/notes.py, чужих файлов он не меняет.
Item {
  id: root
  required property var cross
  required property bool live
  readonly property var pal: cross.pal
  property string query: ""
  property string focusId: ""
  property int tab: 0
  property string where: ""
  property string bad: ""
  property bool busy: false
  readonly property string tool: String(Qt.resolvedUrl("nodes/notes.py")).replace("file://", "")
  readonly property string dir: String(cross.host.value("ndNotes") || "")
  FileView { id: draft; path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/omarchy/nodes-note.json"; printErrors: false; blockWrites: true; blockLoading: true }
  function keep() { draft.setText(JSON.stringify({ title: head.text, text: body.text, tab: tab }) + "\n") }
  function begin(text) {
    try { var o = JSON.parse(draft.text()); if (head.text === "" && body.text === "") { head.text = o.title || ""; body.text = o.text || ""; tab = o.tab === 1 ? 1 : 0 } } catch (e) {}
    if (text) body.text += text
    bad = ""; busy = false; look.running = true
    body.cursorPosition = body.length
    body.forceActiveFocus()
  }
  onLiveChanged: if (!live) { if (!busy) keep(); cross.keysBack() } else look.running = true
  Process { id: look; command: [root.tool, "where", root.dir]; stdout: StdioCollector { onStreamFinished: root.where = text.trim() } }
  Process {
    id: work
    property string job: ""
    command: [root.tool, "save", root.dir]
    onStarted: { write(job); stdinEnabled = false }
    stdout: StdioCollector { id: said }
    onExited: code => {
      stdinEnabled = true; root.busy = false
      if (code !== 0) { root.bad = said.text.trim() || root.pal.tr("could not save", "не сохранилась"); return }
      head.text = ""; body.text = ""; root.keep(); root.cross.close()
      Quickshell.execDetached(["notify-send", "-a", "Nodes", root.pal.tr("Note saved", "Заметка сохранена"), said.text.trim()])
    }
  }
  function save() {
    if (busy || body.text.trim() === "" && head.text.trim() === "") return
    keep(); busy = true; bad = ""
    work.job = JSON.stringify({ title: head.text.trim(), text: body.text.replace(/\s+$/, ""), today: tab === 1 }); work.stdinEnabled = true; work.running = true
  }
  function pickTab(i) { tab = i; body.forceActiveFocus() }
  function common(e) {
    var ctrl = e.modifiers & Qt.ControlModifier
    if (e.key === Qt.Key_Escape) { cross.goBack(); return true }
    if (ctrl && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) { save(); return true }
    if (ctrl && (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab)) { pickTab(1 - tab); return true }
    return false
  }
  function key(e) { return common(e) }
  function wheel(d) { flick.contentY = Math.max(0, Math.min(Math.max(0, flick.contentHeight - flick.height), flick.contentY - d * 48)) }
  function sway(slot) { return 0 }
  function over(p) { return p.x >= -282 && p.x <= 282 && p.y >= -285 && p.y <= 262 }
  readonly property var cells: [
    { id: "head", x: -282, y: -283, w: 562, h: 86, pad: 0, mouse: true, act: px => { head.forceActiveFocus(); head.cursorPosition = head.positionAt(cross.u(px) - head.x, 4) } },
    { id: "tab:0", x: -280, y: -184, w: 99, h: 28, pad: 3, mouse: true, act: () => pickTab(0) }, { id: "tab:1", x: -181, y: -184, w: 99, h: 28, pad: 3, mouse: true, act: () => pickTab(1) },
    { id: "body", x: -280, y: -140, w: 560, h: 400, pad: 0, mouse: true, act: (px, py) => { body.forceActiveFocus(); body.cursorPosition = body.positionAt(cross.u(px) - flick.x, cross.u(py) - flick.y + flick.contentY) } }]
  readonly property int words: body.text.split(/\s+/).filter(w => w !== "").length

  // связь заголовка с текстом
  Item {
    readonly property color wire: root.pal.sub
    Rectangle { x: root.cross.u(-303); y: Math.round(root.cross.u(-240)); width: root.cross.u(22); height: 1; color: parent.wire }
    Rectangle { x: root.cross.u(-303); y: Math.round(root.cross.u(-240)); width: 1; height: Math.round(root.cross.u(125)); color: parent.wire }
    Rectangle { x: root.cross.u(-303); y: Math.round(root.cross.u(-115)); width: root.cross.u(24); height: 1; color: parent.wire }
  }
  NdBox {
    pal: root.pal; arm: root.cross.u(16); thick: 1; border.color: root.pal.sub
    x: root.pal.snap(root.cross.u(-282)); y: root.pal.snap(root.cross.u(-283)); width: root.cross.u(562); height: root.cross.u(86)
    NdT { cross: root.cross; px: 24; cy: 43; size: 27; font.weight: Font.Light; color: root.pal.faint; visible: head.text === "" && head.preeditText === ""; text: root.pal.tr("Title (optional)", "Заголовок (не обязателен)") }
    TextInput {
      id: head
      x: root.cross.u(24); width: parent.width - root.cross.u(48); anchors.verticalCenter: parent.verticalCenter; clip: true
      color: root.pal.ink; selectionColor: root.pal.ink; selectedTextColor: root.pal.inv; maximumLength: 120
      font { family: root.pal.font; pixelSize: root.cross.fs(27); weight: Font.Light }
      Keys.onPressed: e => { if (root.common(e) || ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Tab || e.key === Qt.Key_Down) && (body.forceActiveFocus(), true))) e.accepted = true }
      cursorDelegate: Rectangle { width: 2; color: root.pal.ink; visible: head.cursorVisible }
    }
  }
  Repeater {
    model: [root.pal.tr("NEW NOTE", "НОВАЯ"), root.pal.tr("TODAY", "СЕГОДНЯ")]
    Rectangle {
      required property int index
      required property string modelData
      readonly property bool on: index === root.tab
      x: root.pal.snap(root.cross.u(-280 + index * 99)); y: root.pal.snap(root.cross.u(-184)); width: root.cross.u(99) + 1; height: root.cross.u(28)
      color: root.pal.mix(root.pal.box, root.pal.ink, on ? 1 : 0); border { width: 1; color: root.pal.line }
      Behavior on color { ColorAnimation { duration: 110 } }
      NdT { cross: root.cross; cx: 49.5; cy: 14; size: 11; gap: 1; font.weight: Font.Medium; text: parent.modelData; color: parent.on ? root.pal.inv : root.pal.sub }
    }
  }
  NdBox {
    pal: root.pal; arm: root.cross.u(17); thick: 2; border.color: root.pal.sub
    x: root.pal.snap(root.cross.u(-280)); y: root.pal.snap(root.cross.u(-140)); width: root.cross.u(560); height: root.cross.u(400)
    Flickable {
      id: flick
      x: root.cross.u(20); y: root.cross.u(16); width: root.cross.u(520); height: root.cross.u(342); clip: true; interactive: false
      contentWidth: width; contentHeight: body.height
      function follow(r) { if (r.y < contentY) contentY = r.y; else if (r.y + r.height > contentY + height) contentY = r.y + r.height - height }
      TextEdit {
        id: body
        width: flick.width; height: Math.max(flick.height, implicitHeight)
        color: root.pal.ink; selectionColor: root.pal.ink; selectedTextColor: root.pal.inv; wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText
        font { family: root.pal.code; pixelSize: root.cross.fs(14.5) }
        onCursorRectangleChanged: flick.follow(cursorRectangle)
        Keys.onPressed: e => { if (root.common(e) || ((e.key === Qt.Key_Backtab || (e.key === Qt.Key_Tab && (e.modifiers & Qt.ShiftModifier))) && (head.forceActiveFocus(), true))) e.accepted = true }
        cursorDelegate: Rectangle { width: 2; color: root.pal.ink; visible: body.cursorVisible }
      }
    }
    NdT { cross: root.cross; px: 20; cy: 26; size: 14.5; font.family: root.pal.code; color: root.pal.faint; visible: body.text === "" && body.preeditText === ""; text: root.pal.tr("  Write…", "  Пишите…") }
    Rectangle { x: root.cross.u(20); y: Math.round(root.cross.u(366)); width: root.cross.u(520); height: 1; color: root.pal.line }
    NdT { cross: root.cross; px: 20; cy: 382; size: 11.5; w: 270; color: root.bad !== "" ? root.pal.alert : root.pal.sub
          text: root.bad !== "" ? root.bad : root.busy ? root.pal.tr("Saving", "Сохраняю") : (root.tab ? root.pal.tr("Adds to today", "В заметку дня") : root.pal.tr("New file", "Новый файл")) + (root.where ? root.pal.tr(" in ", " в ") + root.where : "") + "  ·  " + root.pal.count(root.words, ["word", "words"], ["слово", "слова", "слов"]) }
    NdT { cross: root.cross; edge: 540; cy: 382; size: 11.5; color: root.pal.sub; text: root.pal.tr("CTRL + ENTER  save    ESC  keep draft", "CTRL + ENTER  сохранить    ESC  оставить черновик") }
  }
}
