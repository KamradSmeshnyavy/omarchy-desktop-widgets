import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

// Обзор столов Guardian — «Комплекты» Destiny 2 (overviewStyle: loadouts). Слева плитки столов 1…10: цвет и знак стихии у каждого
// свой, пустые — слоты с плюсом. Справа выбранный стол: имя, живое превью, окна плитками, их память и процессор; снизу лента
// занятых столов. Клавиши: стрелки / hjkl — стол, цифра — сразу перейти, Tab — окно, Enter — надеть (перейти; с выбранным
// окном — к нему), Shift+Enter — забрать окно сюда, Shift+цифра — окно на стол, X — закрыть окно, F — переименовать стол
// (имя видно и на вкладке бара), Esc — назад. Мышью: щелчок — выбрать, двойной — надеть; окно можно тащить на плитку.
PanelWindow {
  id: ov
  required property var host
  GdPal { id: gp }
  readonly property var pal: gp
  GdNames { id: names; pal: ov.pal }
  component T: Text { color: gp.fg; font { family: gp.font; pixelSize: 14; features: { "tnum": 1 } } textFormat: Text.PlainText; elide: Text.ElideRight }

  screen: host.focusedScreen
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Normal
  exclusiveZone: 0
  color: "transparent"
  WlrLayershell.namespace: "omarchy-overview"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

  readonly property var monitor: Hyprland.monitorFor(screen)
  readonly property int here: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : 1
  property int sel: 1
  property int win: -1                       // выбранное окно, −1 — стол целиком
  property bool naming: false
  property bool shown: false
  Component.onCompleted: { Hyprland.refreshToplevels(); sel = Math.max(1, Math.min(10, here)); shown = true; keysItem.forceActiveFocus() }
  property real k: shown ? 1 : 0
  Behavior on k { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

  function close() { host.overviewOpen = false }
  function run(a) { Quickshell.execDetached(a) }
  function hl(code) { run(["hyprctl", "eval", "hl.dispatch(" + code + ")"]); later.restart() }
  // фокус — после того как слой с клавиатурой закрылся, иначе Hyprland вернёт его прежнему окну
  function leave(code) { run(["sh", "-c", "sleep 0.09; exec hyprctl eval \"$1\"", "sh", "hl.dispatch(" + code + ")"]); close() }
  function addr(w) { return "window = 'address:0x" + String(w.address).replace(/^0x/, "") + "'" }
  // после переноса съёмка окна замирает — запустить её заново
  property bool moved: false
  Timer { id: recast; interval: 450; onTriggered: ov.moved = false }
  Timer { id: later; interval: 160; onTriggered: Hyprland.refreshToplevels() }
  function carry(w, ws) { if (!w) return; hl("hl.dsp.window.move({ workspace = '" + ws + "', follow = false, " + addr(w) + " })"); moved = true; recast.restart() }
  function wear(id) { leave("hl.dsp.focus({ workspace = '" + id + "' })") }
  function go() { var w = wins[win]; if (w) leave("hl.dsp.focus({ " + addr(w) + " })"); else wear(sel) }

  function ipc(w) { return w.lastIpcObject || ({}) }
  function of(id) {
    return Hyprland.toplevels.values.filter(w => w.workspace && w.workspace.id === id).sort((a, b) => { var p = ipc(a).at || [0, 0], q = ipc(b).at || [0, 0]; return p[0] - q[0] || p[1] - q[1] })
  }
  readonly property var wins: of(sel)
  readonly property var busy: { var o = []; for (var i = 1; i <= 10; i++) if (i === here || of(i).length) o.push(i); return o }
  onSelChanged: win = -1
  onWinsChanged: if (win >= wins.length) win = -1
  function top(l) { return l.find(w => w.activated) || l[0] || null }
  function name(id) { return names.of(id, top(of(id))) }
  function icon(w) {
    var c = names.appClass(w) || String(ipc(w).class || ""), e = DesktopEntries.heuristicLookup(c)
    return Quickshell.iconPath(e && e.icon ? e.icon : c, true) || Quickshell.iconPath(c.toLowerCase(), true)
  }
  function app(w) {
    var c = names.appClass(w) || String(ipc(w).class || ""), e = DesktopEntries.heuristicLookup(c)
    return e && e.name ? e.name : names.brief(c) || "?"
  }
  // стихия у стола своя и не меняется
  readonly property var kinds: [["arc", "#4fb7c4"], ["void", "#a274c4"], ["strand", "#35b767"], ["solar", "#e0702c"], ["prismatic", "#d978ae"], ["stasis", "#5f8ae0"], ["neutral", "#8f979e"], ["void", "#7a63c9"], ["solar", "#c9912e"], ["strand", "#6fa63c"]]

  // память и процессор окон стола — по их процессам вместе с потомками
  property var use: ({})
  Process {
    id: ps
    command: ["ps", "-eo", "pid=,ppid=,pcpu=,pss=,rss=,etimes="]
    stdout: StdioCollector {
      onStreamFinished: {
        var by = {}, kids = {}
        text.split("\n").forEach(l => { var f = l.trim().split(/\s+/).map(Number); if (f.length > 4) { by[f[0]] = f; (kids[f[1]] = kids[f[1]] || []).push(f[0]) } })
        ov.use = { by: by, kids: kids }
      }
    }
  }
  Timer { interval: 3000; repeat: true; running: ov.shown; triggeredOnStart: true; onTriggered: if (!ps.running) ps.running = true }
  readonly property var cost: {
    var seen = {}, mem = 0, cpu = 0, old = 0
    if (!use.by) return null
    var walk = p => { if (seen[p] || !use.by[p]) return; seen[p] = 1; mem += use.by[p][3] || use.by[p][4]; cpu += use.by[p][2]; (use.kids[p] || []).forEach(walk) }
    wins.forEach(w => { var p = Number(ipc(w).pid || 0); if (p) { walk(p); if (use.by[p]) old = Math.max(old, use.by[p][5]) } })
    return { mem: mem * 1024, cpu: cpu, old: old }
  }
  GdStat { id: fmt }
  function many(n) {
    if (!gp.ru) return n + (n === 1 ? " window" : " windows")
    var a = n % 10, b = n % 100
    return n + (a === 1 && b !== 11 ? " окно" : a >= 2 && a <= 4 && (b < 12 || b > 14) ? " окна" : " окон")
  }

  function step(dx, dy) {
    var r = Math.floor((sel - 1) / 2), c = (sel - 1) % 2
    if (dx) sel = Math.max(1, Math.min(10, sel + dx)); else { r = (r + dy + 5) % 5; sel = r * 2 + c + 1 }
  }
  Item {
    id: keysItem
    focus: true
    Keys.onPressed: e => {
      if (ov.naming) return
      var k = e.key, s = String(e.text).toLowerCase(), i = s === "" ? -1 : "ролдачй".indexOf(s), shift = e.modifiers & Qt.ShiftModifier
      if (i >= 0) s = "hjklfxq"[i]
      e.accepted = true
      var digit = k >= Qt.Key_0 && k <= Qt.Key_9 ? (k === Qt.Key_0 ? 10 : k - Qt.Key_0) : "!@#$%^&*()".indexOf(e.text) + 1
      if (k === Qt.Key_Escape || s === "q") { if (ov.win >= 0) ov.win = -1; else ov.close() }
      else if (k === Qt.Key_Return || k === Qt.Key_Enter) { if (shift && ov.wins.length) { ov.carry(ov.wins[Math.max(0, ov.win)], ov.here) } else ov.go() }
      else if (s !== "" && digit > 0) { if (shift || "!@#$%^&*()".indexOf(e.text) >= 0) { if (ov.wins.length) ov.carry(ov.wins[Math.max(0, ov.win)], digit) } else ov.wear(digit) }
      else if (k === Qt.Key_Tab) ov.win = ov.wins.length ? (ov.win + 2) % (ov.wins.length + 1) - 1 : -1
      else if (k === Qt.Key_Left || s === "h") ov.step(-1, 0)
      else if (k === Qt.Key_Right || s === "l") ov.step(1, 0)
      else if (k === Qt.Key_Up || s === "k") ov.step(0, -1)
      else if (k === Qt.Key_Down || s === "j") ov.step(0, 1)
      else if (s === "f") { field.text = names.own[ov.sel] || ""; ov.naming = true; field.forceActiveFocus(); field.selectAll() }
      else if (s === "x") { if (ov.win >= 0) ov.hl("hl.dsp.window.close({ " + ov.addr(ov.wins[ov.win]) + " })") }
      else e.accepted = false
    }
  }

  Rectangle {
    anchors.fill: parent; opacity: ov.k
    gradient: Gradient { GradientStop { position: 0; color: gp.light ? "#d3d6d7" : gp.panel } GradientStop { position: 1; color: gp.light ? "#c0c4c6" : gp.bg } }
    MouseArea { anchors.fill: parent; onClicked: ov.naming ? keysItem.forceActiveFocus() : ov.close() }
  }
  readonly property real u: Math.min(width / 1440, height / 860)
  Rectangle { width: 330 * ov.u + stage.x; height: parent.height; opacity: ov.k; color: gp.light ? Qt.rgba(1, 1, 1, 0.45) : Qt.rgba(0.04, 0.047, 0.06, 0.6); Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: gp.alpha(gp.fg, 0.5) } }

  Item {
    id: stage
    width: 1440; height: 860
    x: Math.max(0, (ov.width - 1440 * ov.u) / 2); y: (ov.height - 860 * ov.u) / 2
    scale: ov.u; transformOrigin: Item.TopLeft
    opacity: ov.k

    // ── столы плитками ──
    T { x: 60; y: 40; text: gp.tr("LOADOUTS", "КОМПЛЕКТЫ"); color: gp.bright; font { pixelSize: 28; weight: Font.Bold; letterSpacing: -0.5 } }
    GdRule { pal: gp; x: 60; y: 90; width: 210 }
    Grid {
      x: 81; y: 134; columns: 2; spacing: 16
      Repeater {
        model: 10
        Item {
          id: ld
          required property int index
          readonly property int id_: index + 1
          readonly property bool cur: ov.sel === id_
          readonly property bool full: ov.busy.indexOf(id_) !== -1
          readonly property var el: ov.kinds[index]
          width: 76; height: 76
          Rectangle {
            visible: ld.full; anchors.fill: parent
            gradient: Gradient { GradientStop { position: 0; color: ld.el[1] } GradientStop { position: 1; color: gp.mix(Qt.color(ld.el[1]), gp.night, 0.55) } }
            border { width: 2; color: "#e8eaea" }
            GdMark { anchors.centerIn: parent; width: 48; height: 48; kind: ld.el[0]; color: "#ffffff"; hole: ld.el[1] }
          }
          Item {
            visible: !ld.full; anchors.fill: parent
            Rectangle { anchors.fill: parent; color: gp.alpha(gp.fg, 0.05); border { width: 1; color: gp.alpha(gp.fg, 0.24) } }
            Rectangle { anchors.centerIn: parent; width: 16; height: 2; color: gp.dim } Rectangle { anchors.centerIn: parent; width: 2; height: 16; color: gp.dim }
          }
          T { anchors { right: parent.right; bottom: parent.bottom; margins: 5 } text: ld.id_; color: ld.full ? "#ffffff" : gp.dim; font { pixelSize: 15; weight: Font.DemiBold } }
          Rectangle { visible: ld.id_ === ov.here; x: 6; y: 6; width: 8; height: 8; rotation: 45; antialiasing: true; color: gp.gold }
          Rectangle { anchors { fill: parent; margins: ld.cur || drop.containsDrag ? -5 : -1 } opacity: ld.cur || drop.containsDrag ? 1 : lh.hovered ? 0.5 : 0; color: "transparent"; border { width: 1; color: drop.containsDrag ? gp.gold : gp.bright } Behavior on anchors.margins { NumberAnimation { duration: 140 } } }
          HoverHandler { id: lh; cursorShape: Qt.PointingHandCursor }
          TapHandler { onTapped: (p, b) => { if (tapCount === 2) ov.wear(ld.id_); else ov.sel = ld.id_ } }
          DropArea { id: drop; anchors.fill: parent; onDropped: d => { if (d.source && d.source.w) ov.carry(d.source.w, ld.id_) } }
        }
      }
    }
    GdRule { pal: gp; x: 60; y: 640; width: 210 }

    // ── стол ──
    Item {
      x: 390; y: 34; width: 990; height: 56
      T { visible: !ov.naming; width: 700; text: ov.name(ov.sel).toUpperCase(); color: gp.bright; font { pixelSize: 42; weight: Font.Bold; letterSpacing: -1 } }
      TextInput {
        id: field
        visible: ov.naming; width: 700; clip: true
        color: gp.bright; selectionColor: gp.accent; maximumLength: 18
        font { family: gp.font; pixelSize: 42; weight: Font.Bold; letterSpacing: -1; capitalization: Font.AllUppercase }
        onAccepted: { names.rename(ov.sel, text); done() }
        Keys.onEscapePressed: done()
        onActiveFocusChanged: if (!activeFocus) ov.naming = false
        function done() { ov.naming = false; keysItem.forceActiveFocus() }
      }
      T { anchors { right: parent.right; bottom: parent.bottom; bottomMargin: 8 } text: gp.tr("Loadout ", "Комплект ") + ov.sel + " · " + ov.many(ov.wins.length); color: gp.dim; font.pixelSize: 16 }
    }
    GdRule { pal: gp; x: 390; y: 96; width: 990; ink: ov.naming ? gp.gold : gp.fg }

    Rectangle {
      id: pane
      x: 390; y: 134; width: 610; height: 381; clip: true
      color: gp.bg
      Image { anchors.fill: parent; source: "file://" + Quickshell.env("HOME") + "/.local/state/omarchy/current/background"; sourceSize.width: 1220; fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false }
      readonly property real mw: ov.screen ? ov.screen.width : 1440
      readonly property real mh: ov.screen ? ov.screen.height : 900
      readonly property real s: Math.min(width / mw, height / mh)
      Repeater {
        model: ov.wins
        Item {
          id: shot
          required property var modelData
          required property int index
          readonly property var w: modelData
          readonly property var o: ov.ipc(w)
          readonly property real wx: (pane.width - pane.mw * pane.s) / 2 + ((o.at ? o.at[0] : 0) - (ov.monitor ? ov.monitor.x : 0)) * pane.s
          readonly property real wy: (pane.height - pane.mh * pane.s) / 2 + ((o.at ? o.at[1] : 0) - (ov.monitor ? ov.monitor.y : 0)) * pane.s
          x: wx; y: wy
          width: (o.size ? o.size[0] : 400) * pane.s; height: (o.size ? o.size[1] : 300) * pane.s
          z: o.floating ? 2 : 1
          Rectangle { anchors.fill: parent; color: gp.panel }
          ScreencopyView { anchors.fill: parent; captureSource: ov.shown && !ov.moved ? shot.w.wayland : null; live: true; constraintSize: Qt.size(width, height) }
          Rectangle { anchors.fill: parent; color: "transparent"; border { width: ov.win === shot.index ? 2 : 1; color: ov.win === shot.index || vh.hovered ? "#ffffff" : Qt.rgba(1, 1, 1, 0.34) } }
          HoverHandler { id: vh; cursorShape: Qt.PointingHandCursor }
          TapHandler { onTapped: (p, b) => { if (tapCount === 2) { ov.win = shot.index; ov.go() } else ov.win = shot.index } }
        }
      }
      T { visible: !ov.wins.length; anchors.centerIn: parent; text: gp.tr("Empty loadout", "Пустой комплект"); color: "#ffffff"; font { pixelSize: 18; weight: Font.DemiBold } style: Text.Outline; styleColor: Qt.rgba(0, 0, 0, 0.5) }
      Rectangle { anchors.fill: parent; color: "transparent"; border { width: 1; color: gp.alpha(gp.fg, 0.5) } z: 5 }
    }

    // ── окна ──
    T { x: 1030; y: 132; text: gp.tr("Windows", "Окна"); color: gp.bright; font { pixelSize: 18; weight: Font.DemiBold } }
    Column {
      id: list
      x: 1030; y: 166; spacing: 12
      Repeater {
        model: ov.wins.slice(0, 4)
        Item {
          id: row
          required property var modelData
          required property int index
          readonly property bool cur: ov.win === index
          width: 350; height: 56
          Item {
            id: chip
            property var w: row.modelData
            width: 56; height: 56
            Drag.active: dh.active; Drag.source: chip; Drag.hotSpot.x: 28; Drag.hotSpot.y: 28
            z: dh.active ? 10 : 0
            GdTile { pal: gp; size: 56; icon: names.glyph(row.modelData); rarity: row.modelData.activated ? "exotic" : ["legendary", "rare", "uncommon", "common"][row.index]; hot: row.cur || rh.hovered
              // настоящий значок программы вместо знака
              Rectangle { visible: ic.status === Image.Ready; anchors { fill: parent; margins: 2 } gradient: Gradient { GradientStop { position: 0; color: gp.rarity(row.modelData.activated ? "exotic" : ["legendary", "rare", "uncommon", "common"][row.index]).top } GradientStop { position: 1; color: gp.rarity(row.modelData.activated ? "exotic" : ["legendary", "rare", "uncommon", "common"][row.index]).bottom } } }
              Image { id: ic; anchors { fill: parent; margins: 10 } source: ov.icon(row.modelData); sourceSize: Qt.size(72, 72) } }
            DragHandler { id: dh; onActiveChanged: { if (!active) { chip.Drag.drop(); chip.x = 0; chip.y = 0 } } }
          }
          T { x: 70; y: 9; width: 280; text: ov.app(row.modelData).toUpperCase(); color: row.cur ? gp.accent : gp.bright; font { pixelSize: 15; weight: Font.DemiBold } }
          T { x: 70; y: 29; width: 280; text: String(row.modelData.title || ""); color: gp.dim }
          HoverHandler { id: rh; cursorShape: Qt.PointingHandCursor }
          TapHandler { onTapped: (p, b) => { ov.win = row.index; if (tapCount === 2) ov.go() } }
        }
      }
      T { visible: ov.wins.length > 4; text: gp.tr("and ", "и ещё ") + (ov.wins.length - 4) + (gp.ru ? "" : " more"); color: gp.dim }
      T { visible: !ov.wins.length; text: gp.tr("Nothing is open here", "Здесь ничего не открыто"); color: gp.dim }
    }
    GdRule { pal: gp; x: 1030; y: 452; width: 350; visible: ov.wins.length > 0 }
    Column {
      visible: ov.wins.length > 0 && !!ov.cost
      x: 1030; y: 466; spacing: 1
      Repeater {
        model: ov.cost ? [[gp.tr("Memory", "Память"), fmt.bytes(ov.cost.mem, gp.ru)], [gp.tr("Open for", "Открыт"), fmt.span(ov.cost.old, gp.ru)]] : []
        Item { required property var modelData; width: 350; height: 23; T { text: modelData[0]; color: gp.dim } T { anchors.right: parent.right; text: modelData[1] } }
      }
    }

    // ── лента занятых ──
    Row {
      x: 390; y: 552; spacing: 20
      Repeater {
        model: ov.busy.slice(0, 5)
        Item {
          id: th
          required property int modelData
          readonly property var list: ov.of(modelData)
          readonly property bool cur: ov.sel === modelData
          width: 182; height: 142
          Rectangle {
            width: 182; height: 114; color: gp.mix(Qt.color(ov.kinds[th.modelData - 1][1]), gp.night, 0.72)
            border { width: 1; color: th.cur ? gp.bright : gp.alpha(gp.fg, tm.hovered ? 0.6 : 0.24) }
            Row {
              x: 8; y: 10; spacing: 5
              Repeater {
                model: th.list.slice(0, 4)
                Rectangle { id: mini; required property var modelData; width: (166 - 5 * (Math.min(4, th.list.length) - 1)) / Math.min(4, th.list.length); height: 94; color: gp.panel; border { width: 1; color: gp.alpha(gp.fg, 0.34) }
                  Image { anchors.centerIn: parent; width: 26; height: 26; source: ov.icon(mini.modelData); sourceSize: Qt.size(52, 52); id: mi } GdIcon { visible: mi.status !== Image.Ready; anchors.centerIn: parent; size: 24; kind: names.glyph(mini.modelData); color: gp.fg } }
              }
            }
          }
          T { y: 120; width: 150; text: ov.name(th.modelData).toUpperCase(); color: th.cur ? gp.bright : gp.fg; font { pixelSize: 13; weight: Font.DemiBold } }
          T { y: 120; anchors.right: parent.right; text: th.modelData; color: gp.dim; font.pixelSize: 13 }
          HoverHandler { id: tm; cursorShape: Qt.PointingHandCursor }
          TapHandler { onTapped: (p, b) => { if (tapCount === 2) ov.wear(th.modelData); else ov.sel = th.modelData } }
        }
      }
    }

    Row {
      anchors { right: parent.right; rightMargin: 60; bottom: parent.bottom; bottomMargin: 18 } spacing: 22
      Repeater {
        model: ov.naming ? [["↵", gp.tr("Save", "Сохранить")], ["Esc", gp.tr("Cancel", "Отмена")]]
          : [["↵", ov.win >= 0 ? gp.tr("Go to window", "К окну") : gp.tr("Equip", "Надеть")], ["Tab", gp.tr("Window", "Окно")], ["⇧↵", gp.tr("Take window", "Забрать окно")], ["⇧1…9", gp.tr("Send window", "Отправить окно")], ["F", gp.tr("Rename", "Переименовать")], ["Esc", gp.tr("Close", "Закрыть")]]
        GdKey { required property var modelData; pal: gp; cap: modelData[0]; label: modelData[1]; size: 13 }
      }
    }
  }
}
