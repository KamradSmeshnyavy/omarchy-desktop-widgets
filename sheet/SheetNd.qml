import QtQuick
import ".." as W
import "MotionShared.js" as Motion
import "sheet-ru.js" as Ru

// Панель настроек Nodes (по видео u/Sturdy_Individual, код свой): тёмное окно без рамки, у него два тонких уголка снаружи;
// слева разделы (выбранный — светлая плашка с оранжевой чертой) и подсказка по клавишам, справа строки настроек, выбранная —
// в плашке с оранжевыми уголками. Оранжевый квадратик слева — значение не по умолчанию. Всё применяется сразу.
// Клавиши: ↑ ↓ / j k — строки, ← → / h l — значение (с Shift — крупный шаг), Enter / Space — переключить, открыть список,
// → на сети или устройстве раскрывает действия, ← убирает; R — по умолчанию, Tab / [ ] / 1–9 — раздел, / — поиск (в «Клавишах» — по ним, иначе — по шрифтам), PgUp / PgDn / Home / End, Esc — закрыть.
SkinWindow {
  id: w
  region: frame
  extra: SysShared.tabs
  readonly property bool sys: SysShared.tabs.indexOf(tab) !== -1
  Binding { target: SysShared; property: "page"; value: w.sys && !w.leaving ? w.tab : "" }
  Component.onDestruction: { born = false; SysShared.page = "" }
  Connections { target: SysShared; function onSeek(id) { w.want = id; Qt.callLater(w.follow) } }
  openMs: 190
  closeMs: 130

  W.NdPal { id: pl }
  readonly property var pal: pl
  readonly property real k1: pl.scale(width || 1440, height || 900)
  function u(v) { return v * k1 }
  function fs(v) { return Math.max(11, v * k1) }
  readonly property color bright: pl.mix(pl.win, pl.ink, 0.78)
  Binding {
    target: Sk
    property: "t"
    value: ({ bg: pl.win, card: pl.box, ink: pl.ink, dim: pl.sub, accent: pl.accent, onAccent: pl.inv, line: pl.line, sel: pl.mix(pl.win, pl.ink, 0.1),
              font: pl.font, head: pl.tech, size: 13, caps: false, spacing: 0, radius: 0, border: 1, shadow: 0, toggle: "check", slider: "line", knobRadius: 0,
              title: "plain", chip: "invert", popup: "list", swatch: "square", swap: "fade", colW: 340, gap: 18, rowH: 30, labelW: 170, ring: "transparent", ringWidth: 0 })
  }

  // подписи — на языке Customizer (SysShared.ru): схема английская, перевод — sheet-ru.js
  function tr(s) { return SysShared.ru ? Ru.t(s) : s }

  // ── строки ────────────────────────────────────────────────────────────
  // k: head | info | toggle | num | pick | radio | act | sw (образцы цвета) | name (ввод имени профиля) | text (строка; на раздел — одна, поле ввода общее) |
  // link (сеть, устройство) | secret (пароль) — последние два и строки с id — из SysShared
  property int at: 0
  property int spot: -1             // образец под курсором в строке sw
  property bool naming: false
  function able(c) { var caps = StoreShared.caps; return !(c.cap && !caps[c.cap]) && !(c.key && (caps.missing || []).indexOf(c.key) !== -1) }
  function digits(c) { var s = String(c.step), n = s.indexOf("."); return n < 0 ? 0 : s.length - n - 1 }
  function snap(c, v) { return Number(Math.max(c.min, Math.min(c.max, c.min + Math.round((v - c.min) / c.step) * c.step)).toFixed(digits(c))) }
  function curveNow() { return StoreShared.values["animation.curve"] || Motion.CURVE }
  function rowsFor(c) {
    if (!SheetCore.shown(c)) return []
    var v = c.key ? StoreShared.values[c.key] : undefined, none = v === undefined || v === null || v === ""
    var r = { k: "", t: c.label, hint: c.hint || "", def: c }
    if (c.type === "toggle") {
      r.k = "toggle"; r.on = none ? (c.dflt ?? true) : !!v
      r.own = !none && c.dflt !== undefined && r.on !== !!c.dflt
      r.go = x => StoreShared.set(c.key, x)
    } else if (c.type === "slider") {
      r.k = "num"; r.c = c; r.v = none ? Number(c.dflt ?? (c.key === "animation.speed" ? 1 : c.min)) : Number(v)
      r.own = !none && c.dflt !== undefined && Math.abs(r.v - c.dflt) > c.step / 2
      r.go = x => StoreShared.set(c.key, x)
    } else if (c.type === "choice") {
      r.k = "pick"; r.opts = c.options; r.cur = SheetCore.current(c) ?? (c.options.some(o => o.v === "auto") ? "auto" : undefined); r.steps = true
      var d = (c.options.find(o => o.dflt) || {}).v ?? c.dflt
      r.own = !none && d !== undefined && r.cur !== d
      r.go = x => StoreShared.set(c.key, x)
    } else if (c.type === "text") {
      r.k = "text"; r.v = none ? c.dflt || "" : String(v)
      r.own = !none && r.v !== (c.dflt || "")
      r.go = x => StoreShared.set(c.key, x)
    } else if (c.type === "animpreset") {
      r.k = "pick"; r.t = "Preset"; r.opts = Motion.PRESET_OPTIONS; r.cur = StoreShared.values["animation.preset"] || "theme"; r.steps = true
      r.own = r.cur !== "theme"
      r.go = x => Motion.pick(StoreShared, x, curveNow())
    } else if (c.type === "bezier") {
      return ["X1", "Y1", "X2", "Y2"].map((n, i) => ({ k: "num", t: "Curve " + n, hint: i ? "" : "the Bezier curve of the animations", def: c, v: Number(curveNow()[i]),
        c: { min: i % 2 ? -0.5 : 0, max: i % 2 ? 1.5 : 1, step: 0.01, unit: "" },
        go: x => { var l = curveNow().slice(0, 4); l[i] = x; StoreShared.setMany({ "animation.preset": "custom", "animation.curve": l }) } }))
    } else return []
    return [r]
  }
  function rowsOf(id) {
    var out = []
    if (SysShared.tabs.indexOf(id) !== -1) return SysShared.rows(id)
    if (id === "core") return [
      { k: "pick", t: "Rice", hint: "applying takes a while", opts: SheetCore.riceOptions, cur: SheetCore.riceNow, go: v => SheetCore.chooseRice(v) },
      { k: "pick", t: "Profile", hint: "a theme with its bar, windows and animations", opts: SheetCore.variantOptions, cur: SheetCore.variantNow, go: v => SheetCore.chooseVariant(v) },
      { k: "pick", t: "Bar", opts: SheetCore.barOptions, cur: SheetCore.barNow, go: v => StoreShared.act("bar", [v]) },
      { k: "act", t: "Theme", hint: SheetCore.theme, label: "CHOOSE", go: () => w.go("colors") },
      { k: "act", t: "Font", hint: SheetCore.fontNow, label: "CHOOSE", go: () => w.go("fonts") }]
    if (id === "colors") {
      out = SheetCore.riceThemes.map(t => ({ k: "radio", t: t.id, on: SheetCore.themeUsed(t.id), sw: t.c, go: () => StoreShared.act("theme", [t.id]) }))
      if (SheetCore.accentTheme.length) out.push({ k: "sw", t: "Accent", hint: "colours of the theme, it is rebuilt with the chosen one", list: SheetCore.accentTheme })
      if (SheetCore.accentWall.length) out.push({ k: "sw", t: "Accent", hint: "colours of the wallpaper", list: SheetCore.accentWall })
      if (SheetCore.accentCustom) out.push({ k: "act", t: "Accent of the theme", hint: "take the changed one back", label: "RESET", go: () => SheetCore.resetAccent() })
      return out
    }
    if (id === "fonts") return SheetCore.fonts.map(f => ({ k: "radio", t: f.label, hint: f.note || "", on: !!f.cur, go: () => StoreShared.act("font", [f.value]) }))
    if (id === "profiles") return SheetCore.profiles.map(p => ({ k: "radio", t: SheetCore.profileName(p), hint: p.mine ? "yours, Del deletes it" : "", mine: p.mine ? p.id : "", on: SheetCore.profileUsed(p), go: () => SheetCore.applyProfile(p) }))
      .concat([{ k: "name", t: "Save the current settings", hint: "as a profile of your own" }])
    var p = SheetCore.page(id)
    if (!p) return []
    p.columns.forEach(col => col.forEach(sec => {
      var rs = []
      sec.controls.forEach(c => { rs = rs.concat(rowsFor(c)) })
      if (rs.length) out = out.concat([{ k: "head", t: sec.label }], rs)
    }))
    return out
  }
  readonly property var rows: { var l = rowsOf(tab); if (!l.length) l = [{ k: "info", t: tr("Nothing to set here") }]; return SysShared.ru && !sys ? l.map(Ru.line) : l }
  readonly property var cur: rows[at] || rows[0]
  // список живой (сети, программы): выбор держится за строку, а не за номер
  property string curId: ""
  property string want: ""
  property bool born: false
  property bool moved: false         // пока страницу не трогали, выбор — на первой строке: данные приходят не сразу
  Component.onCompleted: { born = true; first() }
  onRowsChanged: { if (!born) return; if (sys) { if (!moved && want === "") { at = 0; curId = "" } follow() } if (!stands(at)) Qt.callLater(first) }
  function follow() {
    var i = want !== "" ? rows.findIndex(r => r.id === want) : -1
    if (i >= 0) { want = ""; stand(i); if (rows[i].k === "secret") Qt.callLater(() => { if (w.cur.k === "secret" && !w.naming) w.press(w.cur) }); return }
    if (curId === "" || (rows[at] || {}).id === curId) return
    i = rows.findIndex(r => r.id === curId)
    if (i >= 0) { at = i; if (naming && rows[i].k !== "secret") stopNaming() }
    else if (naming) stopNaming()
  }
  function stopNaming() { naming = false; name.text = ""; keyItem.forceActiveFocus() }
  onTabChanged: { naming = false; find.text = ""; name.text = ""; curId = ""; want = ""; moved = false; spot = -1; at = 0; list.contentY = list.originY; Qt.callLater(first) }
  // темы, шрифты и профили — сразу на выбранном
  function first() {
    if (["colors", "fonts", "profiles"].indexOf(tab) !== -1) { var i = rows.findIndex(r => r.k === "radio" && r.on); if (i >= 0) { stand(i); return } }
    if (stands(at)) return
    for (var j = Math.min(at, rows.length - 1); j < rows.length; j++) if (stands(j)) { var lead = !rows.slice(0, j).some((r, n) => stands(n)); stand(j); if (lead) Qt.callLater(list.positionViewAtBeginning); return }
    for (j = rows.length - 1; j >= 0; j--) if (stands(j)) { stand(j); return }
  }
  function stands(i) { var r = rows[i]; return !!r && r.k !== "head" && (r.k !== "info" || !!r.read) }
  W.NdSnd { id: snd; wanted: StoreShared.values["w.ndSounds"] !== false }
  function stand(i) { if (!rows[i]) return; if (i !== at) snd.play("tick"); at = i; curId = rows[i].id || ""; spot = -1; list.positionViewAtIndex(i > 0 && rows[i - 1].k === "head" ? i - 1 : i, ListView.Contain); list.positionViewAtIndex(i, ListView.Contain) }
  function move(d) {
    moved = true
    var i = at, last = at, s = d < 0 ? -1 : 1
    for (var left = Math.abs(d); left > 0;) { i += s; if (i < 0 || i >= rows.length) break; if (stands(i)) { last = i; left-- } }
    stand(last)
    if (last === rows.findIndex((r, n) => stands(n))) list.positionViewAtBeginning()
  }

  // ── действия ──
  function nudge(r, d, big) {
    moved = true
    if (r.k === "toggle") { if (r.on !== d > 0) r.go(d > 0) }
    else if (r.k === "num") {
      var span = (r.c.max - r.c.min) / r.c.step, v = snap(r.c, r.v + d * r.c.step * (big ? Math.max(5, Math.round(span / 10)) : 1))
      if (v !== r.v) r.go(v)
    } else if (r.k === "link") { if (r.open && !!r.more !== d > 0) r.open() }
    else if (r.k === "pick" && r.steps) {
      var i = r.opts.findIndex(o => o.v === r.cur), n = Math.max(0, Math.min(r.opts.length - 1, i + d))
      if (n !== i) r.go(r.opts[n].v)
    } else if (r.k === "sw") spot = Math.max(0, Math.min(r.list.length - 1, (spot < 0 ? r.list.findIndex(c => String(c).toLowerCase() === SheetCore.accentNow) : spot) + d))
  }
  function press(r) {
    moved = true
    snd.play("toggle")
    if (r.k === "toggle") r.go(!r.on)
    else if (r.k === "num") { if (r.press) r.press() }
    else if (r.tab) go(r.tab)
    else if (r.k === "secret") { naming = true; name.text = ""; name.forceActiveFocus() }
    else if (r.k === "pick") { var a = list.currentItem ? list.currentItem.anchor : null; if (a) pickList.open(a, r.opts, r.cur, r.go) }
    else if (r.k === "sw") { if (spot >= 0) SheetCore.setAccent(r.list[spot]) }
    else if (r.k === "name" || r.k === "text") { naming = true; name.text = r.v || ""; name.selectAll(); name.forceActiveFocus() }
    else if (r.go) { r.go(); if (r.leave) close() }
  }
  function restore(r) {
    var c = r.def
    if (!c) return
    if (c.type === "bezier" || c.type === "animpreset") Motion.pick(StoreShared, "theme", Motion.CURVE)
    else if (/^(animation|config|w|cz)\./.test(c.key)) StoreShared.reset(c.key)
    else { var d = c.type === "choice" ? (c.options.find(o => o.dflt) || {}).v ?? c.dflt : c.dflt; if (d !== undefined) StoreShared.set(c.key, d) }
  }
  function named() {
    var n = cur.k === "secret" ? name.text : name.text.trim(), r = cur; stopNaming()
    if (r.k === "secret") { if (n) r.go(n); return }
    if (r.k === "text") { if (!n) restore(r); else if (n !== r.v) r.go(n) }
    else if (n) StoreShared.act("save", [n])
  }

  onSearch: { naming = false; find.forceActiveFocus() }
  readonly property var letters: ({ 43: "h", 44: "j", 45: "k", 46: "l", 27: "r", 34: "[", 35: "]", 61: "/", 10: "1", 11: "2", 12: "3", 13: "4", 14: "5", 15: "6", 16: "7", 17: "8", 18: "9" })
  function handle(e) {
    var key = e.key, shift = (e.modifiers & Qt.ShiftModifier) !== 0, c = letters[e.nativeScanCode] || ""
    if (pickList.opened) { pickList.keys(c === "j" ? { key: Qt.Key_J, text: "" } : c === "k" ? { key: Qt.Key_K, text: "" } : e); return true }
    if (key === Qt.Key_Escape) { close(); return true }
    if (key === Qt.Key_Backtab || key === Qt.Key_Tab) { step(key === Qt.Key_Backtab || shift ? -1 : 1); return true }
    if (key === Qt.Key_Up || c === "k") move(-1)
    else if (key === Qt.Key_Down || c === "j") move(1)
    else if (key === Qt.Key_Left || c === "h") nudge(cur, -1, shift)
    else if (key === Qt.Key_Right || c === "l") nudge(cur, 1, shift)
    else if (key === Qt.Key_PageUp) move(-8)
    else if (key === Qt.Key_PageDown) move(8)
    else if (key === Qt.Key_Home) move(-rows.length)
    else if (key === Qt.Key_End) move(rows.length)
    else if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space) press(cur)
    else if (key === Qt.Key_Delete) { if (cur.mine) StoreShared.act("delete", [cur.mine]) }
    else if (e.modifiers & Qt.ControlModifier) return false
    else if (c === "[") step(-1)
    else if (c === "]") step(1)
    else if (c === "r") restore(cur)
    else if (c === "/") { if (tab !== "keys") go("fonts"); Qt.callLater(search) }
    else if (/^[1-9]$/.test(c)) { if (tabs[Number(c) - 1]) go(tabs[Number(c) - 1]) }
    else return false
    return true
  }

  // ── окно ──────────────────────────────────────────────────────────────
  component Tag: Text { font { family: pl.tech; pixelSize: w.fs(13); letterSpacing: w.u(2.2) } textFormat: Text.PlainText; color: pl.sub }
  component Say: Text { font { family: pl.font; pixelSize: w.fs(14.5) } textFormat: Text.PlainText; color: pl.ink; elide: Text.ElideRight; maximumLineCount: 1 }

  Item {
    id: frame
    readonly property int parts: SysShared.tabs.length             // сверху — системные, ниже через черту — облик
    readonly property real pitch: Math.min(40, 580 / Math.max(1, w.tabs.length))      // разделов бывает много — теснее
    width: Math.round(w.u(981)); height: Math.round(Math.min(w.height - 40, w.u(Math.max(679, 90 + w.tabs.length * pitch + 110))))
    x: Math.round((w.width - width) / 2); y: Math.round((w.height - height) / 2)
    opacity: w.k
    scale: 0.97 + 0.03 * w.k

    Rectangle { anchors.fill: parent; color: pl.win }
    W.NdCorner { width: w.u(48); height: width; x: frame.width - width + 4; y: -4; color: pl.ink }
    W.NdCorner { low: true; width: w.u(48); height: width; x: -4; y: frame.height - height + 4; color: pl.ink }

    // слева: разделы
    Tag { x: w.u(28); y: w.u(28); text: w.tr("SETTINGS"); color: w.bright; font.pixelSize: w.fs(19); font.letterSpacing: w.u(4) }
    Tag { x: w.u(28); y: w.u(52); text: w.tr("EVERYTHING APPLIES LIVE"); color: pl.faint; font.pixelSize: w.fs(9.5); font.letterSpacing: w.u(1.2) }
    Repeater {
      model: w.tabs
      Rectangle {
        required property string modelData
        required property int index
        readonly property bool on: modelData === w.tab
        x: Math.round(w.u(28)); y: Math.round(w.u(84 + index * frame.pitch + (index >= frame.parts ? 14 : 0))); width: Math.round(w.u(210)); height: Math.round(w.u(Math.min(36, frame.pitch - 2)))
        color: on ? w.bright : hit.containsMouse ? pl.mix(pl.win, pl.ink, 0.06) : "transparent"
        Rectangle { visible: parent.on; width: Math.round(w.u(3)); height: parent.height; color: pl.accent }
        Tag { x: w.u(16); anchors.verticalCenter: parent.verticalCenter; text: w.tr(SheetCore.title(parent.modelData)).toUpperCase(); color: parent.on ? pl.inv : hit.containsMouse ? pl.ink : pl.sub }
        MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: w.go(parent.modelData) }
      }
    }
    Rectangle { x: Math.round(w.u(28)); y: Math.round(w.u(84 + frame.parts * frame.pitch + 6)); width: Math.round(w.u(210)); height: 1; color: pl.mix(pl.win, pl.ink, 0.12) }
    Column {
      x: w.u(28); y: frame.height - height - w.u(24); spacing: w.u(3)
      Repeater {
        model: ["↑↓ ROW   ←→ CHANGE", "SHIFT ←→ BIG STEP", w.sys ? "ENTER DO IT   → MORE" : "ENTER TOGGLE   R RESET ROW", "TAB SECTION   ESC CLOSE"]
        Tag { required property string modelData; text: w.tr(modelData); color: pl.faint; font { pixelSize: w.fs(9.5); letterSpacing: w.u(1) } }
      }
    }
    Rectangle { x: Math.round(w.u(263)); y: w.u(28); width: 1; height: frame.height - w.u(56); color: pl.mix(pl.win, pl.ink, 0.12) }

    // справа: название раздела и строки
    Tag { x: w.u(290); y: w.u(28); text: w.tr(SheetCore.title(w.tab)).toUpperCase(); color: pl.accent; font.letterSpacing: w.u(3.4) }
    // шрифты: поиск ставит выбор на подходящий; клавиши: оставляет только подходящие
    Item {
      visible: w.tab === "fonts" || w.tab === "keys"
      x: w.u(700); y: w.u(22); width: w.u(245); height: w.u(26)
      Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: find.activeFocus ? pl.accent : pl.line }
      TextInput {
        id: find
        anchors.fill: parent; verticalAlignment: TextInput.AlignVCenter; clip: true
        color: pl.ink; selectionColor: pl.accent; font { family: pl.font; pixelSize: w.fs(13) }
        onTextEdited: { if (w.tab === "keys") { SysShared.needle = text; w.at = 0; w.curId = ""; Qt.callLater(w.first); return } var q = text.trim().toLowerCase(), i = q ? w.rows.findIndex(r => r.k === "radio" && r.t.toLowerCase().indexOf(q) !== -1) : -1; if (i >= 0) w.stand(i) }
        Keys.onPressed: e => {
          if ([Qt.Key_Escape, Qt.Key_Return, Qt.Key_Enter, Qt.Key_Up, Qt.Key_Down, Qt.Key_Tab].indexOf(e.key) === -1) return
          w.keyItem.forceActiveFocus(); e.accepted = true
          if (w.tab === "keys") { if (e.key === Qt.Key_Escape) { text = ""; SysShared.needle = "" } else if (e.key === Qt.Key_Down) w.move(1); return }
          if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) w.press(w.cur)
        }
      }
      Say { visible: find.text === "" && !find.activeFocus; anchors.verticalCenter: parent.verticalCenter; text: w.tr("/ search"); color: pl.faint; font.pixelSize: w.fs(13) }
    }

    ListView {
      id: list
      x: Math.round(w.u(290)); y: Math.round(w.u(62)); width: Math.round(w.u(665)); height: frame.height - y - w.u(24)
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      model: w.rows.length
      currentIndex: w.at
      highlightFollowsCurrentItem: false
      cacheBuffer: 400
      Behavior on contentY { enabled: !list.moving && w.k === 1; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
      delegate: Item {
        id: line
        required property int index
        readonly property var r: w.rows[index] || ({ k: "info", t: "" })
        readonly property bool on: index === w.at && w.stands(index)
        readonly property Item anchor: value
        width: list.width - Math.round(w.u(10))
        height: Math.round(w.u(r.k === "head" ? (index ? 44 : 30) : r.hint ? 62 : w.sys && r.k === "info" ? 32 : r.k === "radio" || w.sys ? 40 : 48))
        readonly property real inset: r.sub ? 26 : 0

        Tag { visible: line.r.k === "head"; x: w.u(18); anchors { bottom: parent.bottom; bottomMargin: w.u(7) } text: line.r.t.toUpperCase(); color: pl.faint; font.pixelSize: w.fs(11) }
        W.NdBox { anchors.fill: parent; visible: line.on; pal: pl; arm: w.u(7); thick: 1; corner: pl.accent; color: pl.mix(pl.win, pl.ink, 0.05); border.color: pl.mix(pl.win, pl.ink, 0.17) }
        Rectangle { visible: !!line.r.own; x: w.u(6 + line.inset); y: Math.round(label.y + label.height / 2 - height / 2); width: Math.round(w.u(4)); height: width; color: pl.accent }
        MouseArea {
          anchors.fill: parent
          enabled: w.stands(line.index)
          acceptedButtons: Qt.LeftButton | Qt.RightButton
          onClicked: m => { w.at = line.index; w.moved = true; w.curId = line.r.id || ""; w.spot = -1; if (m.button === Qt.RightButton) { if (line.r.open) line.r.open(); else w.restore(line.r) } else if (["toggle", "radio", "act", "name", "text", "link", "secret"].indexOf(line.r.k) !== -1) w.press(line.r) }
        }
        Say {
          id: label
          visible: line.r.k !== "head"
          x: w.u(18 + line.inset); width: Math.min(implicitWidth, value.x - x - w.u(14))
          y: line.r.hint ? w.u(20) - height / 2 : (line.height - height) / 2
          text: line.r.t; color: line.r.k === "info" && !(line.r.read && line.on) ? pl.sub : pl.ink
        }
        Say { visible: !!line.r.hint; x: w.u(18); width: value.x - x - w.u(14); y: w.u(41) - height / 2; text: line.r.hint || ""; color: pl.faint; font.pixelSize: w.fs(11.5) }

        // справа — значение; ширина — своя у каждого вида
        Item {
          id: value
          height: parent.height
          x: line.width - width - w.u(16)
          width: kind.item ? kind.item.width : 0
          Loader {
            id: kind
            anchors.verticalCenter: parent.verticalCenter
            sourceComponent: ({ toggle: flip, num: slide, pick: line.r.opts && line.r.steps && line.r.opts.length <= 3 && line.r.opts.map(o => o.l).join("").length <= 24 ? choices : drop,
                                radio: mark, act: button, sw: colours, name: saver, text: saver, secret: saver, info: told, link: tied })[line.r.k] || null
          }
        }
        Component {
          id: flip
          Rectangle {
            readonly property bool on: !!line.r.on
            width: Math.round(w.u(64)); height: Math.round(w.u(26))
            color: on ? w.bright : "transparent"; border { width: 1; color: on ? w.bright : pl.line }
            Tag { anchors.centerIn: parent; text: w.tr(parent.on ? "ON" : "OFF"); color: parent.on ? pl.inv : pl.sub; font.pixelSize: w.fs(12) }
          }
        }
        Component {
          id: slide
          Item {
            readonly property var c: line.r.c || ({ min: 0, max: 1, step: 1, unit: "" })
            readonly property real f: Math.max(0, Math.min(1, (line.r.v - c.min) / (c.max - c.min)))
            readonly property color tone: line.r.off ? pl.sub : line.on ? pl.accent : w.bright
            width: w.u(275); height: Math.round(w.u(30))
            Rectangle { y: Math.round(parent.height / 2); width: w.u(191); height: 1.5; color: pl.line }
            Rectangle { y: Math.round(parent.height / 2); width: w.u(191) * parent.f; height: 1.5; color: parent.tone }
            Rectangle { x: Math.round((w.u(191) - width) * parent.f); y: Math.round(parent.height / 2 + 0.75 - height / 2); width: Math.round(w.u(10)); height: Math.round(w.u(14)); color: parent.tone }
            Tag { anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: line.r.off ? w.tr("MUTED") : Number(line.r.v).toFixed(w.digits(parent.c)) + (parent.c.unit || ""); color: parent.tone; font { pixelSize: w.fs(12.5); letterSpacing: 0 } }
            MouseArea {
              width: w.u(200); height: parent.height; preventStealing: true; cursorShape: Qt.PointingHandCursor
              function to(x) { var v = w.snap(parent.c, parent.c.min + Math.max(0, Math.min(1, x / w.u(191))) * (parent.c.max - parent.c.min)); if (v !== line.r.v) line.r.go(v) }
              onPressed: m => { w.at = line.index; w.moved = true; w.curId = line.r.id || ""; to(m.x) }
              onPositionChanged: m => to(m.x)
            }
          }
        }
        // значение словами: у сведений — просто, у сети и устройства — с меткой подключения и стрелкой «есть ещё»
        Component { id: told; Say { text: line.r.val || ""; width: Math.min(implicitWidth, w.u(420)); color: line.r.read ? pl.ink : pl.sub; font.pixelSize: w.fs(13) } }
        Component {
          id: tied
          Row {
            spacing: w.u(12)
            Say { anchors.verticalCenter: parent.verticalCenter; text: line.r.val || ""; color: line.r.on ? pl.ink : pl.sub; font.pixelSize: w.fs(13) }
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.round(w.u(10)); height: width; color: line.r.on ? pl.accent : "transparent"; border { width: 1; color: line.r.on ? pl.accent : pl.line } }
            Item {
              visible: !!line.r.open; width: w.u(12); height: Math.round(w.u(26)); anchors.verticalCenter: parent.verticalCenter
              Say { anchors.centerIn: parent; text: line.r.more ? "▾" : "▸"; color: line.on ? pl.accent : pl.sub; font.pixelSize: w.fs(12) }
              MouseArea { anchors { fill: parent; margins: -w.u(6) } cursorShape: Qt.PointingHandCursor; onClicked: { w.at = line.index; w.moved = true; w.curId = line.r.id; line.r.open() } }
            }
          }
        }
        Component {
          id: choices
          Row {
            spacing: -1
            Repeater {
              model: line.r.opts || []
              Rectangle {
                required property var modelData
                readonly property bool on: modelData.v === line.r.cur
                width: Math.max(Math.round(w.u(56)), Math.round(tx.implicitWidth + w.u(22))); height: Math.round(w.u(26))
                color: on ? w.bright : "transparent"; border { width: 1; color: on ? w.bright : pl.line }
                Tag { id: tx; anchors.centerIn: parent; text: String(parent.modelData.l).toUpperCase(); color: parent.on ? pl.inv : pl.sub; font { pixelSize: w.fs(11.5); letterSpacing: w.u(1) } }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { w.at = line.index; w.moved = true; w.curId = line.r.id || ""; line.r.go(parent.modelData.v) } }
              }
            }
          }
        }
        Component {
          id: drop
          Rectangle {
            readonly property var now: (line.r.opts || []).find(o => o.v === line.r.cur)
            width: Math.round(w.u(220)); height: Math.round(w.u(28)); color: "transparent"; border { width: 1; color: line.on ? pl.accent : pl.line }
            Say { x: w.u(12); width: parent.width - w.u(40); anchors.verticalCenter: parent.verticalCenter; text: parent.now ? parent.now.l : line.r.cur ? String(line.r.cur) : "—"; font.pixelSize: w.fs(13) }
            Say { anchors { right: parent.right; rightMargin: w.u(10); verticalCenter: parent.verticalCenter } text: "▾"; color: pl.sub; font.pixelSize: w.fs(12) }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { w.at = line.index; w.moved = true; w.curId = line.r.id || ""; w.pickList.open(line.anchor, line.r.opts, line.r.cur, line.r.go) } }
          }
        }
        Component {
          id: mark
          Row {
            spacing: w.u(12)
            Row {
              anchors.verticalCenter: parent.verticalCenter
              Repeater { model: line.r.sw || []; Rectangle { required property var modelData; width: Math.round(w.u(15)); height: width; color: modelData } }
            }
            Rectangle {
              anchors.verticalCenter: parent.verticalCenter
              width: Math.round(w.u(12)); height: width; color: "transparent"; border { width: 1; color: line.r.on ? pl.accent : pl.line }
              Rectangle { visible: !!line.r.on; anchors.centerIn: parent; width: Math.round(w.u(6)); height: width; color: pl.accent }
            }
          }
        }
        Component {
          id: button
          Rectangle {
            width: Math.round(bt.implicitWidth + w.u(28)); height: Math.round(w.u(26)); color: "transparent"; border { width: 1; color: line.on ? pl.accent : pl.line }
            Tag { id: bt; anchors.centerIn: parent; text: line.r.label || w.tr("OPEN"); color: line.on ? pl.accent : pl.sub; font.pixelSize: w.fs(12) }
          }
        }
        Component {
          id: colours
          Row {
            spacing: w.u(6)
            Repeater {
              model: line.r.list || []
              Rectangle {
                required property var modelData
                required property int index
                readonly property bool used: String(modelData).toLowerCase() === SheetCore.accentNow
                width: Math.round(w.u(22)); height: width; color: modelData
                border { width: used || (line.on && w.spot === index) ? 2 : 0; color: line.on && w.spot === index ? pl.accent : pl.ink }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { w.at = line.index; w.spot = parent.index; SheetCore.setAccent(parent.modelData) } }
              }
            }
          }
        }
        Component {
          id: saver
          Rectangle {
            width: Math.round(w.u(220)); height: Math.round(w.u(28)); color: "transparent"; border { width: 1; color: line.on ? pl.accent : pl.line }
            Tag { anchors.centerIn: parent; visible: !w.naming && line.r.k === "name"; text: w.tr("SAVE"); color: line.on ? pl.accent : pl.sub; font.pixelSize: w.fs(12) }
            Say { visible: !w.naming && line.r.k === "secret"; anchors.centerIn: parent; text: w.tr("Enter — type it"); color: pl.faint; font.pixelSize: w.fs(12) }
            Say { visible: !w.naming && line.r.k === "text"; x: w.u(12); width: parent.width - w.u(24); anchors.verticalCenter: parent.verticalCenter; text: line.r.v || ""; font.pixelSize: w.fs(13); elide: Text.ElideMiddle }
            Component.onCompleted: name.parent = this
            Component.onDestruction: name.parent = attic
          }
        }
      }
    }
    // поле имени живёт отдельно от строк: их пересобирают при каждом обновлении
    Item { id: attic; visible: false }
    TextInput {
      id: name
      parent: attic
      visible: w.naming && parent !== attic
      x: w.u(12); width: w.u(196); height: Math.round(w.u(28)); verticalAlignment: TextInput.AlignVCenter; clip: true
      color: pl.ink; selectionColor: pl.accent; echoMode: w.cur.k === "secret" ? TextInput.Password : TextInput.Normal
      maximumLength: w.cur.k === "text" || w.cur.k === "secret" ? 200 : 40; font { family: pl.font; pixelSize: w.fs(13) }
      Keys.onPressed: e => {
        if (e.key === Qt.Key_Escape) { var s = w.cur; w.stopNaming(); if (s.cancel) s.cancel(); e.accepted = true }
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { w.named(); e.accepted = true }
      }
    }
    Rectangle {
      visible: list.contentHeight > list.height + 1
      x: frame.width - w.u(12); width: 2; color: pl.line
      height: Math.max(20, list.height * list.height / Math.max(1, list.contentHeight))
      y: list.y + (list.height - height) * Math.max(0, Math.min(1, (list.contentY - list.originY) / Math.max(1, list.contentHeight - list.height)))
    }
  }
}
