import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

// Показ клавиш Nodes (по видео u/Sturdy_Individual, код свой): внизу экрана плашки сочетаний, нажатая — белая с оранжевыми
// уголками, прежние гаснут, повтор — «×3». Набранный текст — только прямоугольники: какая это буква, мост не говорит
// (nodes/bridge.lua, «nd key …»), а под окном пароля и на блокировке молчит. Клики не перехватывает.
Scope {
  id: root
  required property var host
  readonly property int most: 4
  ListModel { id: rows }            // { kind: type | keys, parts, n, gone }
  property var until: []            // когда гаснет каждая
  function last() { return rows.count ? rows.get(rows.count - 1) : null }
  function alive() { return rows.count > 0 && !last().gone }
  function touch(ms) { var l = until.slice(); l[rows.count - 1] = Date.now() + ms; until = l }
  function add(kind, parts) {
    rows.append({ kind: kind, parts: parts, n: 1, gone: false, bare: false })
    until = until.concat([0])
    var live = 0
    for (var i = rows.count - 1; i >= 0; i--) if (!rows.get(i).gone && ++live > most) rows.setProperty(i, "gone", true)
  }
  function heard(what, keys) {
    var l = last(), typing = alive() && l.kind === "type"
    if (what === "type" || what === "gap" || what === "back") {
      if (!typing) { if (what !== "type") return; add("type", "") ; l = last() }
      var s = l.parts
      s = what === "back" ? s.slice(0, -1) : s + (what === "gap" ? " " : "x")
      rows.setProperty(rows.count - 1, "parts", s.slice(-26))
      touch(3000)
      return
    }
    var bare = what === "mod"
    if (alive() && l.kind === "keys" && l.bare) { rows.setProperty(rows.count - 1, "parts", keys); rows.setProperty(rows.count - 1, "bare", bare) }
    else if (!bare && alive() && l.kind === "keys" && l.parts === keys) rows.setProperty(rows.count - 1, "n", l.n + 1)
    else if (bare && alive() && l.kind === "keys" && l.parts.indexOf(keys + "+") === 0) { touch(4000); return }   // Super отпустили и нажали снова: то же сочетание
    else { add("keys", keys); rows.setProperty(rows.count - 1, "bare", bare) }
    touch(bare ? 1600 : 4000)
  }
  Connections {
    target: Hyprland
    function onRawEvent(e) {
      // слои одного уровня лежат в порядке появления: открылось что-то ещё — встаём поверх заново, иначе размоет и нас
      if (e.name === "openlayer" && /^(omarchy-nodes-(cross|shot|emoji|ring)|omarchy-menu)$/.test(e.data)) { win.visible = false; again.restart(); return }
      if (e.name !== "custom" || e.data.indexOf("nd key ") !== 0) return
      var f = e.data.slice(7), i = f.indexOf(" ")
      root.heard(i < 0 ? f : f.slice(0, i), i < 0 ? "" : f.slice(i + 1))
    }
  }
  Timer {
    interval: 120; repeat: true; running: rows.count > 0
    onTriggered: {
      var t = Date.now()
      for (var i = rows.count - 1; i >= 0; i--) {
        if (!rows.get(i).gone && root.until[i] < t) { rows.setProperty(i, "gone", true); var l = root.until.slice(); l[i] = t; root.until = l }
        else if (rows.get(i).gone && t - root.until[i] > 260 && root.until[i] <= t) { rows.remove(i); var m = root.until.slice(); m.splice(i, 1); root.until = m }
      }
    }
  }

  Timer { id: again; interval: 30; onTriggered: win.visible = true }

  PanelWindow {
    id: win
    screen: root.host.focusedScreen || Quickshell.screens[0]
    anchors { bottom: true; left: true; right: true }
    implicitHeight: Math.round(u(84))
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "omarchy-nodes-keys"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}
    NdPal { id: pl }
    readonly property var pal: pl
    readonly property real k: pl.scale(screen ? screen.width : 1440, screen ? screen.height : 900)
    function u(v) { return v * k }
    function fs(v) { return Math.max(11, v * k) }

    NdT { cross: win; tech: true; edge: win.width / win.k - 18; cy: 84 - 14; size: 9; gap: 2; color: pl.faint; text: "KEYS // LIVE" }

    Row {
      id: line
      anchors.horizontalCenter: parent.horizontalCenter
      height: win.u(44); y: Math.round(win.u(84 - 39 - 22))
      Repeater {
        model: rows
        Item {
          id: g
          required property int index
          required property string kind
          required property string parts
          required property int n
          required property bool gone
          readonly property bool now: index === rows.count - 1 && kind === "keys"
          readonly property bool old: !now && kind === "keys"
          property real grow: 0
          Component.onCompleted: grow = Qt.binding(() => gone ? 0 : 1)
          Behavior on grow { NumberAnimation { duration: g.gone ? 200 : 160; easing.type: Easing.OutCubic } }
          height: parent.height
          width: (body.item ? body.item.implicitWidth + win.u(18) : 0) * (gone ? grow : 1)
          opacity: grow * (old ? 0.4 : 1)
          Behavior on opacity { enabled: g.grow === 1; NumberAnimation { duration: 180 } }
          clip: gone
          Loader {
            id: body
            x: win.u(9); y: Math.round(g.gone ? 0 : win.u(14) * (1 - g.grow)); height: parent.height
            sourceComponent: g.kind === "type" ? typed : chord
          }
          Component {
            id: chord
            Row {
              spacing: win.u(9)
              Repeater {
                model: g.parts.split("+")
                Row {
                  id: one
                  required property int index
                  required property string modelData
                  readonly property int all: g.parts.split("+").length
                  readonly property bool hot: g.now && index === all - 1
                  spacing: win.u(9)
                  anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                  Text { visible: one.index > 0; anchors.verticalCenter: parent.verticalCenter; text: "+"; color: pl.sub; font { family: pl.tech; pixelSize: win.fs(12) } }
                  Item {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.round(Math.max(win.u(40), cap.implicitWidth + win.u(24))); height: Math.round(win.u(40))
                    Rectangle { anchors { fill: parent; margins: one.hot ? 1 : 0 } color: one.hot ? pl.ink : pl.alpha(pl.box, g.old ? 0.25 : 1); border { width: one.hot ? 0 : 1; color: pl.sub } }
                    Repeater {
                      model: 4
                      Item {
                        required property int index
                        readonly property bool far: index % 2 === 1
                        readonly property bool low: index > 1
                        readonly property color ink: one.hot ? pl.accent : pl.ink
                        width: win.u(7); height: width; x: far ? parent.width - width : 0; y: low ? parent.height - height : 0
                        Rectangle { width: parent.width; height: 2; y: parent.low ? parent.height - 2 : 0; color: parent.ink }
                        Rectangle { width: 2; height: parent.height; x: parent.far ? parent.width - 2 : 0; color: parent.ink }
                      }
                    }
                    Text {
                      id: cap
                      x: Math.round((parent.width - implicitWidth + font.letterSpacing) / 2); anchors.verticalCenter: parent.verticalCenter
                      text: one.modelData; color: one.hot ? pl.inv : pl.ink
                      font { family: pl.tech; pixelSize: win.fs(15); letterSpacing: win.u(1.6) }
                    }
                  }
                }
              }
              Text { visible: g.n > 1; anchors.verticalCenter: parent.verticalCenter; text: "×" + g.n; color: pl.accent; font { family: pl.tech; pixelSize: win.fs(13) } }
            }
          }
          Component {
            id: typed
            NdBox {
              pal: pl; arm: win.u(7); thick: 1.5; border.color: pl.sub
              readonly property var at: { var x = 14, out = []; for (var i = 0; i < g.parts.length; i++) { if (g.parts[i] === " ") x += 11; else { out.push(x); x += 8.8 } } return { list: out, end: x } }
              implicitWidth: Math.round(win.u(Math.max(110, at.end + 22))); implicitHeight: Math.round(win.u(43)); y: Math.round(win.u(0.5))
              NdT { cross: win; tech: !pl.ru; px: 10; cy: 9; size: 9; gap: 1.6; color: pl.sub; text: pl.tr("TYPING", "ТЕКСТ"); font.pixelSize: win.u(9.5) }
              Repeater {
                model: parent.at.list.length
                Rectangle { required property int index; x: pl.snap(win.u(parent.at.list[index] || 0)); y: Math.round(win.u(21)); width: pl.snap(win.u(6)); height: Math.round(win.u(13)); color: index === parent.at.list.length - 1 ? pl.accent : pl.ink }
              }
              Rectangle {
                x: pl.snap(win.u(parent.at.end + 0.5)); y: Math.round(win.u(21)); width: 2; height: Math.round(win.u(13)); color: pl.accent; visible: blink.on
                Timer { id: blink; property bool on: true; interval: 450; repeat: true; running: true; onTriggered: on = !on }
              }
            }
          }
        }
      }
    }
  }
}
