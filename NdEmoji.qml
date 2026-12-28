import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

// Эмодзи Nodes (по видео u/Sturdy_Individual, код свой): Super+. → «nd emoji» моста, окошко у курсора. Печатать — искать (по-русски
// тоже: nodes/emoji-ru.json переводит начала слов), стрелки — выбрать, Enter — вставить, Tab — раздел, Ctrl+P — закрепить.
// Список и вставка — стоковые: emojis.json и omarchy-menu-emoji-insert.
Scope {
  id: root
  required property var host
  property bool open: false
  property bool up: false            // окно живёт, пока не погаснет
  onOpenChanged: if (open) up = true
  property var screen: null
  property real cx: 0
  property real cy: 0
  property var all: []               // { e, k, g }
  property var names: ({})
  property var words: ({})
  property var pins: []
  property var recent: []
  readonly property string omarchy: Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy"
  function show(f) {
    if (open) { open = false; return }
    screen = Quickshell.screens.find(s => s.name === f[0]) || host.focusedScreen
    cx = Number(f[1]); cy = Number(f[2]); open = true
  }
  Connections { target: Hyprland; function onRawEvent(e) { if (e.name === "custom" && e.data.indexOf("nd emoji ") === 0) root.show(e.data.split(" ").slice(2)) } }
  // разделы в файле идут подряд; первый значок каждого
  readonly property var heads: ["\u{1F600}", "\u{1F44B}", "\u{1F435}", "\u{1F347}", "\u{1F30D}", "\u{1F383}", "\u{1F453}", "\u{1F3E7}", "\u{1F3C1}"]
  FileView { path: root.open || root.all.length ? root.omarchy + "/shell/plugins/emojis/emojis.json" : ""; printErrors: false
    onLoaded: { try {
      var g = -1, l = JSON.parse(text()), out = []
      for (var i = 0; i < l.length; i++) { var h = root.heads.indexOf(l[i].e.replace(/\ufe0f/g, "")); if (h > g) g = h; out.push({ e: l[i].e, k: " " + l[i].k.toLowerCase().replace(/_/g, " "), g: Math.max(0, g) }) }
      root.all = out
    } catch (e) {} } }
  FileView { path: root.open || root.all.length ? Qt.resolvedUrl("nodes/emoji-ru.json") : ""; printErrors: false; onLoaded: { try { root.words = JSON.parse(text()) } catch (e) {} } }
  FileView { path: root.open || root.all.length ? Qt.resolvedUrl("nodes/emoji-names.json") : ""; printErrors: false; onLoaded: { try { root.names = JSON.parse(text()) } catch (e) {} } }
  FileView { id: memo; path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/omarchy/nodes-emoji.json"; printErrors: false; blockWrites: true
    onLoaded: { try { var o = JSON.parse(text()); root.pins = o.pins || []; root.recent = o.recent || [] } catch (e) {} } }
  function keep() { memo.setText(JSON.stringify({ pins: pins, recent: recent }) + "\n") }
  function pin(e) { if (!e) return; pins = pins.indexOf(e) !== -1 ? pins.filter(x => x !== e) : pins.concat([e]); keep() }
  function put(e) { if (!e) return; recent = [e].concat(recent.filter(x => x !== e)).slice(0, 54); keep(); open = false; Quickshell.execDetached([omarchy + "/bin/omarchy-menu-emoji-insert", e]) }
  // каждое слово запроса должно найтись; русское — любым из своих переводов
  function find(q) {
    var sets = q.toLowerCase().split(/\s+/).filter(w => w !== "").map(w => {
      if (!/[а-яё]/.test(w)) return [w]   // по-английски можно и с середины слова, перевод — только с начала
      var out = []
      for (var r in words) if (w.indexOf(r) === 0 || (w.length > 1 && r.indexOf(w) === 0)) out = out.concat(words[r])
      return out.length ? out : ["\0"]
    })
    var score = z => sets.reduce((s, l) => { var b = 0; l.forEach(w => { if (z.k.indexOf(" " + w + " ") !== -1 || z.k.endsWith(" " + w)) b = Math.max(b, 3); else if (z.k.indexOf(" " + w) !== -1) b = Math.max(b, 2); else if (l.length === 1 && l[0] === w && /^[a-z]{4,}$/.test(w) && q.toLowerCase().indexOf(w) !== -1 && z.k.indexOf(w) !== -1) b = Math.max(b, 1) }); return s < 0 || !b ? -1 : s + b }, 0)
    return all.map((z, i) => ({ z: z, s: score(z), i: i })).filter(x => x.s > 0).sort((a, b) => b.s - a.s || a.i - b.i).map(x => x.z)
  }

  LazyLoader {
    active: root.up
    PanelWindow {
      id: win
      screen: root.screen || Quickshell.screens[0]
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      WlrLayershell.namespace: "omarchy-nodes-emoji"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
      NdPal { id: pl }
      readonly property var pal: pl
      readonly property real k: pl.scale(width || 1440, height || 900)
      function u(v) { return v * k }
      function fs(v) { return Math.max(11, v * k) }
      property real t: 0
      Component.onCompleted: { t = Qt.binding(() => root.open ? 1 : 0); find.forceActiveFocus() }
      onTChanged: if (t === 0 && !root.open) root.up = false
      Behavior on t { NumberAnimation { duration: root.open ? 120 : 90; easing.type: Easing.OutCubic } }

      property int tab: 2
      property int sel: 0
      readonly property string q: find.text.trim()
      readonly property var by: { var o = {}; root.all.forEach(z => o[z.e] = z); return o }
      readonly property var found: q !== "" ? root.find(q) : tab === 0 ? root.pins.map(e => by[e]).filter(z => z) : tab === 1 ? root.recent.map(e => by[e]).filter(z => z) : root.all.filter(z => z.g === tab - 2)
      onFoundChanged: sel = Math.max(0, Math.min(sel, found.length - 1))
      onQChanged: { sel = 0; grid.contentY = 0 }
      readonly property var cur: found[sel] || null
      function turn(d) { find.text = ""; tab = (tab + d + 11) % 11; sel = 0; grid.contentY = 0 }
      function go(d) { if (!found.length) return; sel = Math.max(0, Math.min(found.length - 1, sel + d)); grid.positionViewAtIndex(sel, GridView.Contain) }

      MouseArea { anchors.fill: parent; onClicked: root.open = false }
      NdBox {
        id: box
        pal: pl; arm: win.u(11); thick: 2
        width: Math.round(win.u(465)); height: Math.round(win.u(464))
        // под курсором, правее; внизу нет места — над ним
        x: Math.round(Math.max(10, Math.min(win.width - width - win.u(11), root.cx + win.u(12))))
        readonly property real below: root.cy + win.u(26)
        readonly property bool up: below + height > win.height - 8 && root.cy - win.u(26) - height > 8
        y: Math.round((up ? root.cy - win.u(26) - height : Math.min(below, win.height - height - 8)) + (up ? 8 : -8) * (1 - win.t))
        opacity: win.t
        MouseArea { anchors.fill: parent }

        Rectangle {
          x: win.u(16); y: win.u(11); width: win.u(433); height: win.u(40); color: "transparent"; border { width: 1; color: pl.sub }
          NdT { cross: win; px: 13; cy: 20; size: 12.5; gap: 1; color: pl.sub; visible: find.text === "" && find.preeditText === ""; text: pl.tr("SEARCH EMOJI", "НАЙТИ ЭМОДЗИ") }
          TextInput {
            id: find
            x: win.u(13); width: parent.width - win.u(26); anchors.verticalCenter: parent.verticalCenter; clip: true
            color: pl.ink; selectionColor: pl.ink; selectedTextColor: pl.inv
            font { family: pl.font; pixelSize: win.fs(14) }
            cursorDelegate: Rectangle { width: 2; color: pl.ink; visible: find.cursorVisible }
            Keys.onPressed: e => {
              var ctrl = e.modifiers & Qt.ControlModifier
              if (e.key === Qt.Key_Escape) { if (text !== "") text = ""; else root.open = false }
              else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (win.cur) root.put(win.cur.e) }
              else if (e.key === Qt.Key_Tab) win.turn(e.modifiers & Qt.ShiftModifier ? -1 : 1)
              else if (e.key === Qt.Key_Backtab) win.turn(-1)
              else if (ctrl && (e.key === Qt.Key_P || e.key === 0x417)) { if (win.cur) root.pin(win.cur.e) }
              else if (e.key === Qt.Key_Left && !ctrl) win.go(-1)
              else if (e.key === Qt.Key_Right && !ctrl) win.go(1)
              else if (e.key === Qt.Key_Up) win.go(-9)
              else if (e.key === Qt.Key_Down) win.go(9)
              else if (e.key === Qt.Key_PageUp) win.go(-54)
              else if (e.key === Qt.Key_PageDown) win.go(54)
              else return
              e.accepted = true
            }
          }
        }
        Row {
          x: win.u(16); y: win.u(59)
          Repeater {
            model: ["⭐", "\u{1F558}", "\u{1F600}", "\u{1F44B}", "\u{1F43B}", "\u{1F354}", "✈️", "⚽", "\u{1F4A1}", "❤️", "\u{1F3C1}"]
            Rectangle {
              required property int index
              required property string modelData
              readonly property bool on: win.q === "" && win.tab === index
              width: win.u(433 / 11); height: win.u(36); color: "transparent"; border { width: on ? 2 : 1; color: on ? pl.ink : pl.line } z: on ? 1 : 0
              Text { anchors.centerIn: parent; text: parent.modelData; font { family: "Noto Color Emoji"; pixelSize: win.u(17) } }
              MouseArea { anchors.fill: parent; onClicked: win.turn(parent.index - win.tab) }
            }
          }
        }
        GridView {
          id: grid
          x: win.u(16); y: win.u(103); width: cellWidth * 9 + 1; height: cellHeight * 6
          cellWidth: Math.floor(win.u(48)); cellHeight: cellWidth
          clip: true; boundsBehavior: Flickable.StopAtBounds; reuseItems: true
          model: win.found
          delegate: Item {
            id: one
            required property int index
            required property var modelData
            width: grid.cellWidth; height: grid.cellHeight
            Rectangle { x: 2; y: 2; width: parent.width - win.u(4) - 1; height: width; color: "transparent"; border { width: 2; color: pl.ink } visible: one.index === win.sel }
            Text { x: (win.u(48) - implicitWidth) / 2 - 1; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: -1; text: one.modelData ? one.modelData.e : ""; font { family: "Noto Color Emoji"; pixelSize: win.u(26) } }
            Text { visible: one.modelData ? root.pins.indexOf(one.modelData.e) !== -1 : false; anchors { right: parent.right; rightMargin: 2 } y: 0; text: "★"; color: pl.ink; font.pixelSize: win.u(11) }
            MouseArea { anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; onPositionChanged: win.sel = one.index
              onClicked: e => { if (e.button === Qt.RightButton) root.pin(one.modelData.e); else root.put(one.modelData.e) } }
          }
        }
        Rectangle {
          visible: grid.contentHeight > grid.height + 1
          x: win.u(456); width: 2; color: pl.sub
          height: Math.max(win.u(24), grid.height * grid.height / Math.max(1, grid.contentHeight)); y: grid.y + (grid.height - height) * Math.max(0, Math.min(1, grid.contentY / Math.max(1, grid.contentHeight - grid.height)))
        }
        NdT { cross: win; cx: 232; cy: 240; size: 13; color: pl.sub; visible: win.found.length === 0
              text: win.q !== "" ? pl.tr("Nothing found", "Ничего не нашлось") : win.tab === 0 ? pl.tr("Ctrl+P pins an emoji here", "Ctrl+P закрепит эмодзи здесь") : pl.tr("Nothing yet", "Пока пусто") }
        Rectangle { x: win.u(16); y: Math.round(win.u(400)); width: win.u(433); height: 1; color: pl.line }
        Text { x: win.u(38) - implicitWidth / 2; y: win.u(425) - implicitHeight / 2; text: win.cur ? win.cur.e : ""; font { family: "Noto Color Emoji"; pixelSize: win.u(30) } }
        NdT { cross: win; px: 70; cy: 417; size: 13; w: 370; font.weight: Font.Medium; text: win.cur ? root.names[win.cur.e] || win.cur.k.trim() : "" }
        NdT { cross: win; px: 70; cy: 437; size: 11; gap: 0.3; w: 380; color: pl.sub; text: pl.tr("ENTER INSERT   CTRL+P PIN   TAB CATEGORY", "ENTER — ВСТАВИТЬ   CTRL+P — ЗАКРЕПИТЬ   TAB — РАЗДЕЛ") }
      }
    }
  }
}
