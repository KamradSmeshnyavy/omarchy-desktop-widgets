import QtQuick
import Quickshell
import Quickshell.Io
import ".." as W
import "Schema.js" as Schema
import "MotionShared.js" as Motion

// Панель настроек HEX (Super+Alt+I; своё) — menuconfig ядра Linux: одно меню строк «[*] …», «(12 px) …», «… (Dwindle)  --->»,
// внизу <Select> <Exit> <Help> <Save>. Всё — с клавиатуры: ↑ ↓ / j k — строки, ← → / h l — менять значение (на разделе →
// входит, на прочих ← выходит), Enter — нажатая кнопка (Tab выбирает её), Space / y / n — флажки, / — поиск по всем
// настройкам, ? — справка о строке (описания Hyprland и Customizer), r — по умолчанию, z — скрытые условием строки,
// s — сохранить профилем, d — удалить свой профиль, Esc — назад. Значения применяются сразу. Буквы — по скан-коду.
// Кроме страниц схемы — разделы HEX (hex.json) и «Palette»: своя палитра из трёх цветов (omarchy-hex-colors) с образцом.
SkinWindow {
  id: w
  region: win
  openMs: 160
  closeMs: 110

  W.HxPal { id: pal }
  // спокойный профиль (look.variant "minimal"): тот же список и клавиши, но без рамок ncurses — переключатели, шкалы, крупные строки
  readonly property bool calm: pal.look.variant === "minimal"
  readonly property color soft: pal.mix(pal.dim, pal.fg, 0.35)
  readonly property color litFill: calm ? pal.alpha(pal.line, 0.8) : pal.accent
  readonly property color litInk: calm ? pal.bright : pal.bg
  readonly property int fs: calm ? 13 : pal.size
  readonly property int rh: calm ? 32 : pal.size + 7
  readonly property var look: pal
  TextMetrics { id: ch; font.family: pal.font; font.pixelSize: w.fs; text: "0000000000" }
  readonly property real cw: ch.advanceWidth / 10
  component T: Text {
    font.family: pal.font; font.pixelSize: w.fs
    color: pal.fg
    textFormat: Text.PlainText
    height: w.rh; verticalAlignment: Text.AlignVCenter
  }

  // ── меню ──────────────────────────────────────────────────────────────
  property string menu: "main"
  property var trail: []            // откуда пришли: [{ menu, at }]
  property int at: 0
  property int btn: 0
  property bool hidden: false       // z — показать строки, скрытые условием
  property string note: ""          // что сделано — строкой внизу
  function say(t) { note = t; noteOff.restart() }
  Timer { id: noteOff; interval: 5000; onTriggered: w.note = "" }

  readonly property var names: ({ main: "HEX Configuration", rice: "Rice and profile", hex: "HEX options", palette: "Palette editor", colors: "Theme and accent",
    fonts: "Fonts", profiles: "Profiles", screen: "Screen", windows: "Windows", effects: "Effects", animations: "Animations", input: "Input and cursor",
    system: "System", home: "Home screen", deck: "Deck", bar: "Bar", look: "Wallpaper look", idle: "Idle", shell: "Parts of the shell", search: "Search" })
  readonly property var pages: SheetCore.tabs.filter(t => ["core", "colors", "fonts", "profiles"].indexOf(t) === -1)
  readonly property bool isHex: !!StoreShared.caps.hex
  readonly property var sub: ["rice"].concat(isHex ? ["hex"] : [], ["palette", "colors", "fonts"], pages, ["profiles"])

  function enter(id) { trail = trail.concat([{ menu: menu, at: at }]); menu = id; at = 0; btn = 0; Qt.callLater(settleRow); Qt.callLater(toCurrent) }
  // темы, шрифты и профили открываются на том, что стоит сейчас
  function toCurrent() { var i = menu === "search" ? -1 : rows.findIndex(r => r.k === "radio" && r.on); if (i > 0) at = i }
  function leave() {
    if (!trail.length) { close(); return }
    var t = trail[trail.length - 1]
    trail = trail.slice(0, -1); menu = t.menu; at = t.at; btn = 0
    Qt.callLater(settleRow); Qt.callLater(refocus)
  }
  // курсор — только на строках, с которыми можно что-то сделать
  function stands(i) { var r = rows[i]; return !!r && r.k !== "sep" && r.k !== "info" }
  function settleRow() {
    if (at >= rows.length) at = Math.max(0, rows.length - 1)
    if (stands(at)) return
    for (var d = 1; d < rows.length; d++) {
      if (stands(at + d)) { at += d; return }
      if (stands(at - d)) { at -= d; return }
    }
  }
  function move(d) {
    var i = at, s = d < 0 ? -1 : 1, left = Math.abs(d), last = at
    while (left > 0) { i += s; if (i < 0 || i >= rows.length) break; if (stands(i)) { last = i; left-- } }
    if (!stands(last)) return
    at = last; btn = 0
  }

  // ── строки ──
  function num(c, v) { var s = String(c.step), n = s.indexOf(".") < 0 ? 0 : s.length - s.indexOf(".") - 1; return Number(Number(v).toFixed(n)) }
  function snap(c, v) { return num(c, Math.max(c.min, Math.min(c.max, c.min + Math.round((v - c.min) / c.step) * c.step))) }
  function able(c) { var caps = StoreShared.caps; return !(c.cap && !caps[c.cap]) && !(c.key && (caps.missing || []).indexOf(c.key) !== -1) }
  function row(c) {
    var on = SheetCore.shown(c), v = c.key ? StoreShared.values[c.key] : undefined
    if (!on && (!hidden || !able(c))) return null
    var r = { k: "", t: c.label, def: c, off: !on }
    if (c.type === "toggle") { r.k = "toggle"; r.on = v === undefined || v === null ? (c.dflt ?? true) : !!v; r.pre = r.on ? "[*]" : "[ ]" }
    else if (c.type === "slider") {
      r.k = "num"; r.v = v === undefined || v === null || v === "" ? (c.dflt ?? (c.key === "animation.speed" ? 1 : c.min)) : Number(v)
      r.pre = "(" + num(c, r.v) + c.unit + ")"
    } else if (c.type === "choice") {
      r.k = "pick"; r.opts = c.options; r.cur = SheetCore.current(c); r.steps = true
      r.go = x => StoreShared.set(c.key, x)
    } else if (c.type === "animpreset") {
      r.k = "pick"; r.t = "Preset"; r.opts = Motion.PRESET_OPTIONS; r.cur = StoreShared.values["animation.preset"] || "theme"; r.steps = true
      r.go = x => Motion.pick(StoreShared, x, StoreShared.values["animation.curve"] || Motion.CURVE)
    } else if (c.type === "bezier") {
      r.k = "act"; r.t = "Curve"; r.val = curveNow().map(x => Number(x).toFixed(2)).join(", "); r.more = true
      r.go = () => ask({ k: "curve", t: "Animation curve", c: curveNow().slice(0, 4) })
    } else return null
    return r
  }
  function curveNow() { return StoreShared.values["animation.curve"] || Motion.CURVE }
  function sections(list) {
    var out = []
    for (var i = 0; i < list.length; i++) {
      var rs = list[i].controls.map(row).filter(r => r)
      if (!rs.length) continue
      if (list.length > 1) out.push({ k: "sep", t: list[i].label })
      out = out.concat(rs)
    }
    return out
  }
  function pageSections(id) {
    var p = SheetCore.page(id), l = []
    if (p) p.columns.forEach(c => c.forEach(s => l.push(s)))
    return l
  }
  function themeLabel(id) { var r = StoreShared.lists.rice || "#"; return id.indexOf(r + "-") === 0 ? id.slice(r.length + 1) : id }
  function hintOf(id) {
    if (id === "rice") return SheetCore.riceNow
    if (id === "colors") return SheetCore.theme
    if (id === "fonts") return SheetCore.fontNow
    if (id === "profiles") { var p = SheetCore.profiles.find(x => SheetCore.profileUsed(x)); return p ? SheetCore.profileName(p) : "" }
    return ""
  }
  function rowsOf(id) {
    if (id === "main") {
      var line = s => ({ k: "menu", t: names[s] || s, id: s, val: hintOf(s) })
      if (!calm) return sub.map(line)
      var look = ["rice", "hex", "palette", "colors", "fonts", "bar", "look", "profiles"], win_ = ["windows", "effects", "animations", "screen", "input"]
      var part = (t, ids) => ids.length ? [{ k: "sep", t: t }].concat(ids.map(line)) : []
      return part("Look", look.filter(x => sub.indexOf(x) !== -1)).concat(part("Windows", win_.filter(x => sub.indexOf(x) !== -1)),
        part("System", sub.filter(x => look.indexOf(x) === -1 && win_.indexOf(x) === -1)))
    }
    if (id === "rice") return [
      { k: "pick", t: "Rice", opts: SheetCore.riceOptions, cur: SheetCore.riceNow, go: v => { SheetCore.chooseRice(v); say("applying the rice, this takes a while") } },
      { k: "pick", t: "Profile", opts: SheetCore.variantOptions, cur: SheetCore.variantNow, go: v => { SheetCore.chooseVariant(v); say("applying the profile") } },
      { k: "pick", t: "Bar", opts: SheetCore.barOptions, cur: SheetCore.barNow, go: v => { StoreShared.act("bar", [v]); say("bar changed") } },
      { k: "menu", t: names.colors, id: "colors", val: SheetCore.theme }]
    if (id === "hex") return sections(pageSections("look").filter(s => s.label === "HEX"))
    if (id === "look") return sections(pageSections("look").filter(s => s.label !== "HEX"))
    if (id === "palette") return paletteRows()
    if (id === "colors") {
      var out = [{ k: "sep", t: "Theme" }].concat(SheetCore.riceThemes.map(t => ({ k: "radio", t: themeLabel(t.id), on: SheetCore.themeUsed(t.id), sw: t.c, what: "theme " + t.id,
        go: () => { StoreShared.act("theme", [t.id]); say("omarchy theme set " + t.id) } })))
      var acc = (title, list) => { if (list.length) out = out.concat([{ k: "sep", t: title }], list.map(c => ({ k: "radio", t: c, on: String(c).toLowerCase() === SheetCore.accentNow, sw: [c], what: "accent " + c,
        go: () => { SheetCore.setAccent(c); say("rebuilding the theme with accent " + c) } }))) }
      acc("Accent from the theme", SheetCore.accentTheme)
      acc("Accent from the wallpaper", SheetCore.accentWall)
      if (SheetCore.accentCustom) out.push({ k: "act", t: "Return the accent of the theme", go: () => { SheetCore.resetAccent(); say("accent reset") } })
      return out
    }
    if (id === "fonts") return SheetCore.fonts.map(f => ({ k: "radio", t: f.label, on: !!f.cur, text: f.note || "", what: "font set",
      go: () => { StoreShared.act("font", [f.value]); say("font set " + f.label) } }))
    if (id === "profiles") return SheetCore.profiles.map(p => ({ k: "radio", t: SheetCore.profileName(p), on: SheetCore.profileUsed(p), val: p.mine ? "yours, d deletes" : "", mine: p.mine ? p.id : "", what: "profile",
      go: () => { SheetCore.applyProfile(p); say("applying " + SheetCore.profileName(p)) } })).concat([{ k: "act", t: "Save the current settings as a profile", more: true, go: save }])
    if (id === "search") {
      var q = query.trim().toLowerCase(), found = []
      if (!q) return [{ k: "info", t: "type a part of a name, an option or a value" }]
      sub.filter(s => s !== "palette").forEach(s => {
        if ((names[s] || s).toLowerCase().includes(q)) found.push({ k: "menu", t: names[s] || s, id: s, where: "main menu" })
        rowsOf(s).forEach(r => {
          if (r.k === "sep" || r.k === "info" || r.k === "menu") return
          if ((r.t + " " + (r.def && r.def.key || r.what || "")).toLowerCase().includes(q)) found.push(Object.assign(r, { where: names[s] || s }))
        })
      })
      return found.length ? found : [{ k: "info", t: "no matches" }]
    }
    return sections(pageSections(id))
  }
  readonly property var rows: rowsOf(menu)
  onRowsChanged: Qt.callLater(settleRow)
  readonly property var cur: rows[at] || ({ k: "info", t: "" })
  readonly property int preW: rows.reduce((m, r) => Math.max(m, r.k === "radio" ? 3 : (r.pre || "").length), 0)

  // ── действия над строкой ──
  function choose(r) {
    if (r.off) { say("depends on another option"); return }
    if (r.k === "menu") enter(r.id)
    else if (r.k === "toggle") StoreShared.set(r.def.key, !r.on)
    else if (r.k === "num") ask({ k: "input", t: r.t, text: String(num(r.def, r.v)), hint: "Enter a number from " + r.def.min + " to " + r.def.max + (r.def.unit ? "," : "") + r.def.unit,
      ok: s => { var n = Number(s.replace(",", ".").trim()); if (s.trim() === "" || isNaN(n)) return "not a number"; if (n < r.def.min || n > r.def.max) return "out of range"; StoreShared.set(r.def.key, snap(r.def, n)); return "" } })
    else if (r.k === "pick") ask({ k: "pick", t: r.t, opts: r.opts, cur: r.cur, go: r.go })
    else if (r.k === "color") askColor(r.role)
    else if (r.go) r.go()
  }
  // ← →: true — значение сдвинулось
  function nudge(r, d) {
    if (r.off) return r.k === "num" || r.k === "toggle" || r.k === "pick"
    if (r.k === "toggle") { if (r.on !== d > 0) StoreShared.set(r.def.key, d > 0); return true }
    if (r.k === "num") { var v = snap(r.def, r.v + d * r.def.step); if (v !== r.v) StoreShared.set(r.def.key, v); return true }
    if (r.k === "pick" && r.steps) {
      var i = r.opts.findIndex(o => o.v === r.cur), n = Math.max(0, Math.min(r.opts.length - 1, i + d))
      if (n !== i) r.go(r.opts[n].v)
      return true
    }
    return false
  }
  function restore(r) {
    var c = r.def
    if (!c) { say("nothing to reset here"); return }
    if (c.type === "bezier" || c.type === "animpreset") Motion.pick(StoreShared, "theme", Motion.CURVE)
    else if (c.key.indexOf("animation.") === 0 || c.key.indexOf("config.") === 0 || c.key.indexOf("hex.") === 0) StoreShared.reset(c.key)
    else {
      var d = c.type === "choice" ? (c.options.find(o => o.dflt) || {}).v ?? c.dflt : c.dflt
      if (d === undefined) { say("this option has no default"); return }
      StoreShared.set(c.key, d)
    }
    say(r.t + ": default value")
  }
  function save() {
    ask({ k: "input", t: "Save configuration", text: "", hint: "Enter a name for the profile with the current settings", ok: s => {
      if (!s.trim()) return "a name is needed"
      StoreShared.act("save", [s.trim()]); say("saved as " + s.trim()); return ""
    } })
  }
  readonly property var buttons: [["Select", () => choose(cur)], ["Exit", () => leave()], ["Help", () => explain(cur)], ["Save", () => save()]]

  // ── справка: описания Hyprland (hyprctl descriptions) и Customizer (settings.json) ──
  property var about: ({})
  property bool asked: false
  Process {
    id: hyDesc
    command: ["hyprctl", "descriptions", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var m = {}
          JSON.parse(text).forEach(x => { m["config." + x.name.replace(/:/g, ".")] = { t: x.description, d: x.default } })
          w.about = Object.assign({}, w.about, m)
        } catch (e) {}
      }
    }
  }
  FileView {
    id: czDesc
    printErrors: false
    onLoaded: {
      var m = {}
      function walk(o) {
        if (!o || typeof o !== "object") return
        if (o.key && o.label && !m["w." + o.key]) m["w." + o.key] = { t: o.label }
        for (var k in o) walk(o[k])
      }
      try { walk(JSON.parse(text())); w.about = Object.assign({}, m, w.about) } catch (e) {}
    }
  }
  readonly property var own: ({
    "hex.decode": "Text of the shell appears through hexadecimal digits. Labels: the bar, menus and panels. Then new windows, closing windows, and at last every window of the workspace you switch to.",
    "hex.wall": "When the network map or the rain on the wallpaper is drawn anew. Standing still it costs nothing. Works on the wallpapers netmap and rain.",
    "hex.view": "What the network map shows: by workspace (1-3 LAN, 4-6 Internet, 7-9 programs) or always the same.",
    "hex.mask": "External addresses are written as 142.250.x.x on the wallpaper and in the x-ray of the windows, so they do not get into screenshots.",
    "hex.activity": "Quiet clicks: Events are windows, workspaces and commands, Traffic is the real network traffic, Keys is every key press.",
    "hex.activityVolume": "Volume of the activity sounds." })
  function symbol(r) { return String(r.def && r.def.key || r.what || r.id || r.t).replace(/^config\./, "").replace(/[^A-Za-z0-9]+/g, "_").toUpperCase() }
  function explain(r) {
    if (!asked) { asked = true; hyDesc.running = true; czDesc.path = Quickshell.env("HOME") + "/.config/omarchy/plugins/kamradsmeshnyavy.customizer/settings.json" }
    ask({ k: "help", t: r.t, row: r })
  }
  function helpText(r) {
    var c = r.def, a = c && about[c.key], out = []
    out.push(c && own[c.key] || a && a.t || r.text || (r.k === "menu" ? "A menu with more options." : r.k === "pick" ? "Choose one of " + r.opts.length + " values." : r.k === "radio" ? "Enter applies it." : "No help available for this option."))
    if (calm) {
      if (r.k === "num") out.push("From " + c.min + " to " + c.max + (c.unit ? " " + c.unit.trim() : ""))
      if (a && a.d !== undefined) out.push("Default of Hyprland: " + a.d)
      return out.join("\n")
    }
    out.push("", "Symbol: " + symbol(r) + (r.k === "toggle" ? " [=" + (r.on ? "y" : "n") + "]" : r.k === "num" ? " [=" + num(c, r.v) + "]" : r.k === "pick" ? " [=" + pickLabel(r) + "]" : ""))
    out.push("Type  : " + ({ toggle: "bool", num: "number", pick: "choice", menu: "menu", radio: "choice", color: "color" }[r.k] || "action"))
    if (r.k === "num") out.push("Range : [" + c.min + " " + c.max + "]")
    if (a && a.d !== undefined) out.push("Default of Hyprland: " + a.d)
    out.push("Location:", "  -> HEX Configuration")
    if (menu !== "main") out.push("    -> " + (r.where || names[menu]))
    return out.join("\n")
  }
  function pickLabel(r) { var o = r.opts.find(x => x.v === r.cur); return o ? o.l : r.none ? r.none : r.cur === undefined || r.cur === "" ? "-" : String(r.cur) }

  // ── своя палитра (omarchy-hex-colors) ──────────────────────────────────
  property var profs: []            // профили HEX с ролями
  property var draft: null          // { from, bg, accent, alert, accent2 }; from — взят целиком, "" — правлен
  property var seen: null           // { roles, syntax } — что получится
  function shape(p) { return { from: p.id || "", bg: p.roles.bg, accent: p.roles.accent, alert: p.roles.alert, accent2: p.roles.accent2 } }
  onMenuChanged: if (menu === "palette" && !draft && !palList.running) palList.running = true
  Process {
    id: palList
    command: ["omarchy-hex-colors", "list"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var d = JSON.parse(text)
          w.profs = d.profiles
          w.draft = Object.assign(w.shape(d.custom), { from: d.custom.from || "" })
          w.seen = { roles: d.custom.roles, syntax: d.custom.syntax }
        } catch (e) { w.say("omarchy-hex-colors does not answer") }
      }
    }
  }
  function takeProfile(id) {
    var p = profs.find(x => x.id === id)
    if (p) { draft = shape(p); seen = { roles: p.roles, syntax: p.syntax } }
  }
  function recolor(role, hex) { var o = { from: "" }; o[role] = hex; draft = Object.assign({}, draft, o); soon.restart() }
  function colorArgs() { return [draft.bg, draft.accent, draft.alert].concat(draft.accent2 ? [draft.accent2] : []) }
  Timer { id: soon; interval: 90; onTriggered: { if (prevProc.running) restart(); else { prevProc.command = ["omarchy-hex-colors", "preview"].concat(w.colorArgs()); prevProc.running = true } } }
  Process {
    id: prevProc
    stdout: StdioCollector { onStreamFinished: { try { w.seen = JSON.parse(text) } catch (e) {} } }
  }
  function applyPalette() {
    Quickshell.execDetached(["omarchy-hex-colors"].concat(draft.from ? ["from", draft.from] : ["set"].concat(colorArgs()), ["--apply"]))
    say("building the theme hex-custom and switching to it")
  }
  function paletteRows() {
    if (!draft) return [{ k: "info", t: "reading the profiles" }]
    var c = (role, t) => ({ k: "color", t: t, role: role, pre: "(" + (draft[role] || "derived") + ")", sw: [draft[role] || (seen ? seen.roles.accent2 : "#888888")] })
    return [
      { k: "pick", t: "Start from", opts: profs.map(p => ({ v: p.id, l: p.title, sw: [p.roles.bg, p.roles.accent, p.roles.accent2, p.roles.alert, p.roles.fg] })), cur: draft.from, none: "your colors", go: takeProfile },
      { k: "sep", t: "Colors, the rest is derived" },
      c("bg", "Background"), c("accent", "Accent"), c("alert", "Alert"), c("accent2", "Second accent"),
      { k: "act", t: "Derive the second accent", off: !draft.accent2, go: () => recolor("accent2", "") },
      { k: "sep", t: "Result" },
      { k: "act", t: "Apply as theme hex-custom", go: applyPalette }]
  }

  // ── диалоги ───────────────────────────────────────────────────────────
  property var dlg: null            // { k: pick | input | help | yesno | color | curve, t, … }
  property int dAt: 0
  property string dErr: ""
  function ask(d) {
    dErr = ""
    dAt = d.k === "pick" ? Math.max(0, d.opts.findIndex(o => o.v === d.cur)) : 0
    dlg = d
    if (d.k === "input") { field.text = d.text; field.selectAll() }
    refocus()
  }
  function shut() { dlg = null; Qt.callLater(refocus) }
  function refocus() {
    if (dlg && dlg.k === "input") field.forceActiveFocus()
    else if (menu === "search" && !dlg) find.forceActiveFocus()
    else keyItem.forceActiveFocus()
  }
  Connections { target: w.keyItem; function onActiveFocusChanged() { if (w.keyItem.activeFocus && (w.dlg ? w.dlg.k === "input" : w.menu === "search")) Qt.callLater(w.refocus) } }
  function accept() {
    var d = dlg
    if (!d) return
    if (d.k === "pick") { var o = d.opts[dAt]; shut(); if (o) d.go(o.v) }
    else if (d.k === "input") { var e = d.ok(field.text); if (e) dErr = e; else if (dlg === d) shut() }
    else if (d.k === "yesno") { shut(); if (dAt === 0) d.go() }
    else if (d.k === "curve") { StoreShared.setMany({ "animation.preset": "custom", "animation.curve": d.c }); shut() }
    else shut()
  }
  function cancel() { var d = dlg; if (d && d.k === "color") { draft = d.was; soon.restart() } shut() }

  // цвет: оттенок / насыщенность / светлота или #rrggbb прямо с клавиатуры
  function askColor(role) {
    var c = Qt.color(draft[role] || seen.roles.accent2)
    ask({ k: "color", t: ({ bg: "Background", accent: "Accent", alert: "Alert", accent2: "Second accent" })[role], role: role, was: draft,
      h: Math.max(0, c.hslHue), s: c.hslSaturation, l: c.hslLightness, typed: "" })
  }
  function hexOf(d) { return String(Qt.hsla(d.h, d.s, d.l, 1)) }
  function tune(o) { dlg = Object.assign({}, dlg, o); recolor(dlg.role, hexOf(dlg)) }
  function tuneKey(d, big) {
    var g = dlg, n = big ? 10 : 1
    if (dAt === 0) tune({ h: (Math.round(g.h * 360 + d * n + 360) % 360) / 360, typed: "" })
    else if (dAt === 1) tune({ s: Math.max(0, Math.min(1, Math.round(g.s * 100 + d * n) / 100)), typed: "" })
    else tune({ l: Math.max(0, Math.min(1, Math.round(g.l * 100 + d * n) / 100)), typed: "" })
  }
  function typeHex(t) {
    t = t.slice(0, 6)
    if (t.length === 6) { var c = Qt.color("#" + t); tune({ h: Math.max(0, c.hslHue), s: c.hslSaturation, l: c.hslLightness, typed: t }); recolor(dlg.role, "#" + t) }
    else dlg = Object.assign({}, dlg, { typed: t })
  }
  function bend(d, big) {
    var c = dlg.c.slice(), x = dAt % 2 === 0
    c[dAt] = Math.round(Math.max(x ? 0 : -0.5, Math.min(x ? 1 : 1.5, c[dAt] + d * (big ? 0.1 : 0.01))) * 100) / 100
    dlg = Object.assign({}, dlg, { c: c })
  }

  // ── клавиши ───────────────────────────────────────────────────────────
  readonly property var letters: ({ 43: "h", 44: "j", 45: "k", 46: "l", 29: "y", 57: "n", 27: "r", 52: "z", 39: "s", 40: "d", 61: "/" })
  function handle(e) {
    var key = e.key, shift = (e.modifiers & Qt.ShiftModifier) !== 0, ctl = (e.modifiers & Qt.ControlModifier) !== 0
    var c = letters[e.nativeScanCode] || ""
    if (c === "/" && shift) c = "?"
    var up = key === Qt.Key_Up || c === "k", down = key === Qt.Key_Down || c === "j"
    var left = key === Qt.Key_Left || c === "h", right = key === Qt.Key_Right || c === "l"
    var ok = key === Qt.Key_Return || key === Qt.Key_Enter
    if (dlg) return inDialog(e, c, up, down, left, right, ok, shift)
    if (key === Qt.Key_Escape || key === Qt.Key_Backspace) { if (key === Qt.Key_Escape || trail.length) leave(); return true }
    if (key === Qt.Key_Tab || key === Qt.Key_Backtab) { if (calm) { move(key === Qt.Key_Backtab || shift ? -1 : 1); return true } btn = (btn + (key === Qt.Key_Backtab || shift ? 3 : 1)) % 4; return true }
    if (ok) { buttons[btn][1](); return true }
    if (up) move(-1)
    else if (down) move(1)
    else if (key === Qt.Key_PageUp) move(1 - list.lines)
    else if (key === Qt.Key_PageDown) move(list.lines - 1)
    else if (key === Qt.Key_Home) { at = 0; settleRow() }
    else if (key === Qt.Key_End) { at = rows.length - 1; settleRow() }
    else if (left || right) { if (!nudge(cur, right ? 1 : -1)) { if (right && cur.k === "menu") choose(cur); else if (left && trail.length) leave() } }
    else if (key === Qt.Key_Space) choose(cur)
    else if (c === "?") explain(cur)
    else if (ctl) return false
    else if (c === "/") { query = ""; find.text = ""; enter("search"); Qt.callLater(refocus) }
    else if (c === "y" || c === "n") { if (cur.k === "toggle") nudge(cur, c === "y" ? 1 : -1) }
    else if (c === "r") restore(cur)
    else if (c === "z") { hidden = !hidden; say(hidden ? "showing options with unmet conditions" : "hiding options with unmet conditions") }
    else if (c === "s") save()
    else if (c === "d") { if (cur.mine) { var id = cur.mine; ask({ k: "yesno", t: "Delete profile", text: "Delete your profile " + cur.t + "?", go: () => { StoreShared.act("delete", [id]); say("profile deleted") } }); dAt = 1 } }
    else return false
    return true
  }
  function inDialog(e, c, up, down, left, right, ok, shift) {
    var d = dlg, key = e.key
    if (key === Qt.Key_Escape) { cancel(); return true }
    if (ok) { accept(); return true }
    if (d.k === "help") { if (key === Qt.Key_Space || c === "?") shut(); return true }
    if (d.k === "pick") {
      var n = d.opts.length, pg = Math.max(1, picks.lines - 1)
      if (up) dAt = Math.max(0, dAt - 1)
      else if (down) dAt = Math.min(n - 1, dAt + 1)
      else if (key === Qt.Key_PageUp) dAt = Math.max(0, dAt - pg)
      else if (key === Qt.Key_PageDown) dAt = Math.min(n - 1, dAt + pg)
      else if (key === Qt.Key_Home) dAt = 0
      else if (key === Qt.Key_End) dAt = n - 1
      else if (key === Qt.Key_Space) accept()
      return true
    }
    if (d.k === "yesno") {
      if (c === "y") { dAt = 0; accept() } else if (c === "n") shut()
      else if (left || right || key === Qt.Key_Tab) dAt = 1 - dAt
      return true
    }
    var rowsN = d.k === "curve" ? 4 : 3
    if (up) dAt = (dAt + rowsN - 1) % rowsN
    else if (down || key === Qt.Key_Tab) dAt = (dAt + 1) % rowsN
    else if (left || right) { if (d.k === "curve") bend(right ? 1 : -1, shift); else tuneKey(right ? 1 : -1, shift) }
    else if (d.k === "color" && key === Qt.Key_Backspace) typeHex(d.typed.slice(0, -1))
    else if (d.k === "color" && /^[0-9a-fA-F]$/.test(e.text)) typeHex((d.typed.length >= 6 ? "" : d.typed) + e.text.toLowerCase())
    return true
  }
  // поля ввода: своё — только управляющие клавиши
  property string query: ""
  function typed(e) {
    var key = e.key
    if (dlg) {
      if (key === Qt.Key_Escape) cancel()
      else if (key === Qt.Key_Return || key === Qt.Key_Enter) accept()
      else return
      e.accepted = true
      return
    }
    if ([Qt.Key_Escape, Qt.Key_Return, Qt.Key_Enter, Qt.Key_Up, Qt.Key_Down, Qt.Key_Left, Qt.Key_Right, Qt.Key_PageUp, Qt.Key_PageDown, Qt.Key_Tab, Qt.Key_Backtab].indexOf(key) === -1) return
    if (key === Qt.Key_Left && !(cur.k === "num" || cur.k === "toggle" || cur.k === "pick")) { e.accepted = true; return }
    // стрелки не дают букв: скан-код здесь не из таблицы letters
    e.accepted = handle(e)
  }

  Component.onCompleted: {
    if (Ui.sheet !== "core" && names[Ui.sheet]) { trail = [{ menu: "main", at: Math.max(0, rowsOf("main").findIndex(r => r.id === Ui.sheet)) }]; menu = Ui.sheet }
    Ui.sheet = "core"
    Qt.callLater(settleRow)
  }

  // ── окно ──────────────────────────────────────────────────────────────
  component Frame: Rectangle {
    color: pal.panel
    radius: w.calm ? 10 : 0
    border { width: 1; color: w.calm ? pal.line : pal.dim }
  }
  component Btn: Rectangle {
    id: bt
    property string label: ""
    property bool on: false
    signal hit()
    width: tx.implicitWidth + (w.calm ? 28 : 2); height: w.rh; radius: w.calm ? 6 : 0
    color: on ? w.litFill : "transparent"
    T { id: tx; anchors.centerIn: parent; text: w.calm ? bt.label : "<" + bt.label + ">"; color: bt.on ? w.litInk : pal.fg; font.bold: bt.on && !w.calm }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: bt.hit() }
  }

  Rectangle {
    id: win
    width: Math.min(w.width - 60, w.calm ? (w.menu === "palette" ? 860 : 640) : Math.round(w.cw * 112)); height: Math.min(w.height - 90, w.calm ? 600 : w.rh * 34)
    radius: w.calm ? 10 : 0
    Behavior on width { enabled: w.calm && w.k === 1; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    anchors.centerIn: parent
    color: pal.alpha(pal.bg, 0.97)
    border { width: 1; color: w.calm ? pal.line : pal.accent }
    opacity: w.k
    MouseArea { anchors.fill: parent; onWheel: g => { if (!w.dlg) w.move(g.angleDelta.y < 0 ? 1 : -1); else if (w.dlg.k === "pick") w.dAt = Math.max(0, Math.min(w.dlg.opts.length - 1, w.dAt + (g.angleDelta.y < 0 ? 1 : -1))) } }

    // заголовок спокойного вида: где мы, клик — назад
    T {
      visible: w.calm
      x: 26; y: 16; font.pixelSize: 17; font.weight: Font.DemiBold; color: pal.bright
      text: (w.trail.length ? "‹  " : "") + (w.menu === "main" ? "Settings" : w.names[w.menu] || w.menu)
      MouseArea { anchors.fill: parent; enabled: w.trail.length > 0; cursorShape: Qt.PointingHandCursor; onClicked: w.leave() }
    }
    T { visible: !w.calm; x: w.cw * 2; y: 7; text: ".config"; color: pal.accent }
    T { visible: !w.calm; x: w.cw * 10; y: 7; text: "- HEX/" + (SheetCore.theme || "linux") + " Configuration"; color: pal.dim }
    T {
      visible: !w.calm
      anchors { right: parent.right; rightMargin: w.cw * 2 }
      y: 7
      text: w.trail.length ? "> " + w.trail.slice(1).concat([{ menu: w.menu }]).map(t => w.names[t.menu] || t.menu).join(" > ") : ""
      color: pal.dim
    }
    Rectangle { visible: !w.calm; x: w.cw * 2; y: 7 + w.rh; width: parent.width - w.cw * 4; height: 1; color: pal.line }

    // тень и диалог меню
    Rectangle { visible: !w.calm; x: box.x + 8; y: box.y + 8; width: box.width; height: box.height; color: Qt.rgba(0, 0, 0, 0.45) }
    Frame {
      id: box
      x: w.calm ? 0 : w.cw * 3; y: w.calm ? 56 : 7 + w.rh * 2
      width: parent.width - (w.calm ? 0 : w.cw * 6 + 8); height: parent.height - y - (w.calm ? 42 : w.rh * 1.5 + 12)
      color: w.calm ? "transparent" : pal.panel
      border.width: w.calm ? 0 : 1
      Rectangle {
        visible: !w.calm
        anchors.horizontalCenter: parent.horizontalCenter
        y: -w.rh / 2; width: ttl.width + w.cw * 2; height: w.rh; color: pal.panel
        W.HxDecode {
          id: ttl
          anchors.centerIn: parent
          width: implicitWidth; height: w.rh
          pal: pal
          value: w.names[w.menu] || w.menu
          key: w.menu
          color: pal.accent; font.bold: true
        }
      }
      T {
        visible: !w.calm
        x: w.cw * 2; y: w.rh * 0.6; width: parent.width - w.cw * 4; height: w.rh * 2
        wrapMode: Text.Wrap; color: pal.dim; verticalAlignment: Text.AlignTop
        text: w.menu === "search" ? "Type to search all options. Arrows choose and change, <Enter> opens the value or the menu, <Esc> goes back."
          : "Arrow keys choose a line and change its value. <Enter> selects submenus --->. <Y> includes, <N> excludes, <R> resets. Press </> to search, <?> for help, <Esc> to go back. Changes apply at once."
      }

      Rectangle {
        id: well
        x: w.calm ? 14 : w.cw * 2; y: w.calm ? 0 : w.rh * 3
        width: (w.menu === "palette" ? parent.width * (w.calm ? 0.56 : 0.52) : parent.width) - (w.calm ? 28 : w.cw * 4); height: parent.height - y - (w.calm ? 0 : w.rh * 2)
        color: w.calm ? "transparent" : pal.bg
        border { width: w.calm ? 0 : 1; color: pal.line }
        // поиск
        Item {
          visible: w.menu === "search"
          x: w.calm ? 12 : w.cw; y: w.calm ? 0 : 5; width: parent.width - x * 2; height: w.rh
          T { text: "/"; color: pal.accent; font.bold: true }
          TextInput {
            id: find
            x: w.cw * 1.5; width: parent.width - x; height: w.rh
            verticalAlignment: TextInput.AlignVCenter
            color: pal.bright; font.family: pal.font; font.pixelSize: w.fs
            selectionColor: pal.accent; selectedTextColor: pal.bg
            cursorDelegate: Rectangle { width: w.cw; color: pal.accent; visible: find.activeFocus }
            onTextEdited: { w.query = text; w.at = 0 }
            Keys.onPressed: e => w.typed(e)
          }
        }
        ListView {
          id: list
          readonly property int headed: w.menu === "search" ? 1 : 0
          readonly property int lines: Math.floor((well.height - 12) / w.rh) - headed
          x: 1; y: 6 + headed * w.rh
          width: parent.width - 2; height: lines * w.rh
          clip: true; interactive: false
          model: w.rows.length
          currentIndex: w.at
          highlightFollowsCurrentItem: false
          onCurrentIndexChanged: Qt.callLater(reveal)
          onCountChanged: Qt.callLater(reveal)
          // первый раздел — вместе со своим заголовком
          function reveal() { if (w.at <= 1) positionViewAtBeginning(); else positionViewAtIndex(w.at, ListView.Contain) }
          delegate: Rectangle {
            id: line
            required property int index
            readonly property var r: w.rows[index] || ({ k: "info", t: "" })
            readonly property bool on: index === w.at && w.stands(index)
            readonly property color ink: on ? pal.bg : r.off ? pal.dim : r.k === "radio" && r.on ? pal.okay : pal.fg
            width: list.width; height: w.rh
            color: on ? (w.calm ? w.litFill : w.dlg ? pal.dim : pal.accent) : "transparent"
            radius: w.calm ? 6 : 0
            MouseArea { anchors.fill: parent; enabled: w.stands(line.index); cursorShape: Qt.PointingHandCursor; onClicked: { var again = line.on; w.at = line.index; if (again || line.r.k !== "num") w.choose(w.cur) } }
            Loader { active: w.calm; anchors.fill: parent; sourceComponent: SheetHxRow { w: line.sheet; r: line.r; on: line.on; pal: line.sheet.look; onPull: v => { w.at = line.index; StoreShared.set(r.def.key, w.snap(r.def, r.def.min + (r.def.max - r.def.min) * v)) } } }
            readonly property var sheet: w
            Item {
            visible: !w.calm
            anchors.fill: parent
            T {
              visible: line.r.k === "sep" || line.r.k === "info"
              x: w.cw * 2
              text: line.r.k === "sep" ? "*** " + line.r.t + " ***" : line.r.t
              color: pal.dim
            }
            T {
              x: w.cw; width: w.cw * w.preW; horizontalAlignment: Text.AlignRight
              text: line.r.k === "radio" ? (line.r.on ? "(X)" : "( )") : line.r.pre || ""
              color: line.on ? pal.bg : line.r.off ? pal.dim : line.r.on === false ? pal.dim : pal.accent2
            }
            T {
              id: lbl
              visible: line.r.k !== "sep" && line.r.k !== "info"
              x: w.cw * (w.preW ? w.preW + 2 : 2)
              text: line.r.t; color: line.ink
              font.bold: line.on
            }
            T {
              visible: lbl.visible
              x: lbl.x + lbl.implicitWidth + w.cw * 2
              width: Math.min(implicitWidth, line.width - x - tail.width - w.cw * 2); elide: Text.ElideRight
              readonly property string val: line.r.k === "pick" ? "(" + w.pickLabel(line.r) + ")" : line.r.val ? "(" + line.r.val + ")" : ""
              text: val + (line.r.k === "menu" || line.r.k === "pick" || line.r.more ? (val ? "  " : "") + "--->" : "")
              color: line.on ? pal.bg : line.r.k === "pick" ? pal.accent2 : pal.dim
            }
            Row {
              id: tail
              anchors { right: parent.right; rightMargin: w.cw }
              height: w.rh
              T { visible: !!line.r.where; text: line.r.where || ""; color: line.on ? pal.bg : pal.dim }
              Repeater { model: line.r.where ? [] : line.r.sw || []; Rectangle { required property var modelData; width: Math.round(w.cw * 3); height: w.rh - 4; y: 2; color: modelData; border { width: 1; color: pal.line } } }
              T {
                visible: line.r.k === "num" && !line.r.where
                readonly property int cells: 20
                readonly property int fill: line.r.k === "num" ? Math.round((line.r.v - line.r.def.min) / (line.r.def.max - line.r.def.min) * cells) : 0
                text: "[" + "#".repeat(Math.max(0, Math.min(cells, fill))) + "-".repeat(cells - Math.max(0, Math.min(cells, fill))) + "]"
                color: line.on ? pal.bg : pal.dim
                MouseArea {
                  anchors.fill: parent
                  enabled: line.r.k === "num" && !line.r.off
                  cursorShape: Qt.PointingHandCursor
                  function pull(x) { var c = line.r.def; w.at = line.index; StoreShared.set(c.key, w.snap(c, c.min + (c.max - c.min) * Math.max(0, Math.min(1, (x / w.cw - 1) / 20)))) }
                  onPressed: m => pull(m.x)
                  onPositionChanged: m => { if (pressed) pull(m.x) }
                }
              }
            }
            }
          }
        }
        Rectangle {
          visible: w.calm && list.contentHeight > list.height + 1
          x: parent.width + 5; width: 3; radius: 1.5; color: pal.line
          y: list.y + list.contentY / list.contentHeight * list.height; height: list.height * list.height / Math.max(1, list.contentHeight)
        }
        T { visible: !w.calm && list.contentY > 1; x: w.cw * 2; y: -w.rh / 2; text: "^(-)"; color: pal.okay; Rectangle { z: -1; anchors.fill: parent; color: pal.panel } }
        T { visible: !w.calm && list.contentY + list.height < list.contentHeight - 1; x: w.cw * 2; y: parent.height - w.rh * 0.35; text: "v(+)"; color: pal.okay; Rectangle { z: -1; anchors.fill: parent; color: pal.panel } }
      }

      // образец палитры: терминал и код в её цветах
      Rectangle {
        id: sample
        visible: w.menu === "palette" && !!w.seen
        readonly property var ro: w.seen ? w.seen.roles : ({})
        readonly property var sy: w.seen ? w.seen.syntax : ({})
        function f(c, t) { return "<font color=\"" + c + "\">" + String(t).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/ /g, "&nbsp;") + "</font>" }
        x: well.x + well.width + w.cw * 2; y: well.y
        width: parent.width - x - w.cw * 2; height: well.height
        radius: w.calm ? 6 : 0
        color: ro.bg || pal.bg
        border { width: 1; color: sample.ro.line || pal.line }
        Column {
          x: w.cw * 1.5; y: w.rh * 0.5
          Text {
            font.family: pal.font; font.pixelSize: w.fs
            textFormat: Text.RichText
            lineHeightMode: Text.FixedHeight; lineHeight: w.rh
            readonly property var a: sample.ro
            readonly property var s: sample.sy
            text: {
              if (!a.bg) return ""
              var f = sample.f
              return [f(a.ok, "$ ") + f(a.bright, "nmap -sV gateway"),
                f(a.dim, "PORT     STATE   SERVICE"),
                f(a.accent, "22/tcp") + f(a.ok, "   open") + f(a.fg, "    ssh"),
                f(a.accent, "80/tcp") + f(a.warn, "   filter") + f(a.fg, "  http"),
                f(a.accent, "443/tcp") + f(a.alert, "  closed") + f(a.fg, "  https"),
                f(a.accent2, "[*]") + f(a.fg, " 3 ports scanned"),
                f(a.alert, "[!]") + f(a.fg, " 1 host does not answer"),
                "&nbsp;",
                f(s.keyword, "def ") + f(s["function"], "scan") + f(a.fg, "(") + f(s.param, "host") + f(a.fg, ": ") + f(s.type, "str") + f(a.fg, "):"),
                f(a.dim, "    # one host, all ports"),
                f(a.fg, "    ") + f(s.keyword, "for ") + f(a.fg, "p ") + f(s.keyword, "in ") + f(s.builtin, "range") + f(a.fg, "(") + f(s.number, "0xffff") + f(a.fg, "):"),
                f(a.fg, "        log.") + f(s.property, "level") + f(a.fg, " = ") + f(s.string, "\"info\""),
                f(a.fg, "    ") + f(s.keyword, "return ") + f(s.special, "None")].join("<br>")
            }
          }
          Item { width: 1; height: w.rh * 0.5 }
          Row { Repeater { model: ["bg", "panel", "line", "dim", "fg", "bright"]; Rectangle { required property string modelData; width: Math.round(w.cw * 5); height: w.rh; color: sample.ro[modelData] || "transparent" } } }
          Row { Repeater { model: ["accent", "accent2", "alert", "warn", "ok"]; Rectangle { required property string modelData; width: Math.round(w.cw * 6); height: w.rh; color: sample.ro[modelData] || "transparent" } } }
          // слишком близкий к фону акцент генератор сдвигает сам
          Text {
            visible: !!w.draft && !w.draft.from && !!sample.ro.accent && (sample.ro.accent !== w.draft.accent.toLowerCase() || sample.ro.alert !== w.draft.alert.toLowerCase())
            width: sample.width - w.cw * 3; topPadding: w.rh * 0.5
            wrapMode: Text.Wrap; font.family: pal.font; font.pixelSize: w.fs; color: sample.ro.warn || pal.warn
            text: "accent and alert are moved away from the background to stay readable"
          }
        }
      }

      Row {
        visible: !w.calm
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - w.rh * 1.45
        spacing: w.cw * 3
        Repeater {
          model: w.buttons.length
          Btn { required property int index; label: w.buttons[index][0]; on: w.btn === index && !w.dlg; onHit: { w.btn = index; w.buttons[index][1]() } }
        }
      }
    }

    T {
      x: w.calm ? 26 : w.cw * 3; y: parent.height - w.rh - 7
      text: w.note ? (w.calm ? "" : "* ") + w.note : !StoreShared.loaded ? "reading the options" : w.menu === "search" ? (w.stands(0) ? w.rows.length + " found" : "") : w.calm ? "/ search   ? help   s save" : "tab button   / search   ? help   z hidden   s save   esc back"
      color: w.note ? pal.okay : pal.dim
    }

    // ── диалог поверх ──
    Rectangle { visible: w.calm && dbox.visible && dbox.d.k !== "color"; anchors.fill: parent; radius: 10; color: pal.alpha(pal.bg, 0.6) }
    Rectangle { visible: !w.calm && dbox.visible; x: dbox.x + 8; y: dbox.y + 8; width: dbox.width; height: dbox.height; color: Qt.rgba(0, 0, 0, 0.5) }
    Frame {
      id: dbox
      readonly property var d: w.dlg || ({ k: "", t: "" })
      visible: !!w.dlg
      border.color: w.calm ? pal.line : pal.accent
      width: Math.round(w.cw * (d.k === "help" ? 76 : d.k === "color" ? 50 : 60))
      height: w.rh * 4 + (d.k === "pick" ? picks.lines * w.rh + 8 : d.k === "input" ? w.rh * 2.6 : d.k === "help" ? helpT.implicitHeight : d.k === "yesno" ? w.rh : d.k === "color" ? w.rh * 5.5 : w.rh * 10)
      // у палитры — над списком, чтобы образец справа был виден
      x: d.k === "color" ? box.x + well.x : Math.round((parent.width - width) / 2)
      y: Math.round((parent.height - height) / 2)
      MouseArea { anchors.fill: parent }
      Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: w.calm ? 4 : -w.rh / 2; width: dt.implicitWidth + w.cw * 2; height: w.rh; color: w.calm ? "transparent" : pal.panel
        T { id: dt; anchors.centerIn: parent; text: dbox.d.t; color: w.calm ? pal.bright : pal.accent; font.weight: w.calm ? Font.DemiBold : Font.Bold }
      }

      // один из списка
      Rectangle {
        visible: dbox.d.k === "pick"
        x: w.calm ? 12 : w.cw * 2; y: w.calm ? w.rh + 8 : w.rh; width: parent.width - x * 2; height: picks.height + 8
        color: w.calm ? "transparent" : pal.bg; border { width: w.calm ? 0 : 1; color: pal.line }
        ListView {
          id: picks
          readonly property var opts: dbox.d.k === "pick" ? dbox.d.opts : []
          readonly property int lines: Math.max(1, Math.min(opts.length, Math.floor(win.height / w.rh) - 9))
          x: 1; y: 4; width: parent.width - 2; height: lines * w.rh
          clip: true; interactive: false
          model: opts.length
          currentIndex: w.dAt
          highlightFollowsCurrentItem: false
          onCurrentIndexChanged: positionViewAtIndex(Math.max(0, currentIndex), ListView.Contain)
          onCountChanged: Qt.callLater(() => positionViewAtIndex(Math.max(0, w.dAt), ListView.Contain))
          delegate: Rectangle {
            id: pk
            required property int index
            readonly property var o: picks.opts[index] || ({ l: "" })
            readonly property bool on: index === w.dAt
            width: picks.width; height: w.rh
            color: on ? w.litFill : "transparent"
            radius: w.calm ? 6 : 0
            T { x: w.cw; text: w.calm ? (pk.o.v === dbox.d.cur ? "󰄬" : "") : pk.o.v === dbox.d.cur ? "(X)" : "( )"; color: w.calm ? pal.accent : pk.on ? pal.bg : pk.o.v === dbox.d.cur ? pal.okay : pal.dim }
            T { x: w.cw * 5; width: parent.width - x - psw.width - w.cw * 2; elide: Text.ElideRight; text: pk.o.l; color: pk.on ? w.litInk : pal.fg; font.bold: pk.on && !w.calm }
            Row { id: psw; anchors { right: parent.right; rightMargin: w.cw; verticalCenter: parent.verticalCenter } Repeater { model: pk.o.sw || []; Rectangle { required property var modelData; width: Math.round(w.cw * 2.5); height: w.rh - 4; color: modelData; border { width: 1; color: pal.line } } } }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { w.dAt = pk.index; w.accept() } }
          }
        }
      }

      // ввод
      Item {
        visible: dbox.d.k === "input"
        x: w.cw * 2; y: w.rh * 0.8; width: parent.width - w.cw * 4
        T { text: dbox.d.hint || ""; color: pal.dim }
        Rectangle {
          y: w.rh * 1.2; width: parent.width; height: w.rh + 6
          radius: w.calm ? 6 : 0
          color: pal.bg; border { width: 1; color: w.dErr ? pal.alert : pal.line }
          TextInput {
            id: field
            x: w.cw; width: parent.width - w.cw * 2; height: parent.height
            verticalAlignment: TextInput.AlignVCenter; clip: true
            color: pal.bright; font.family: pal.font; font.pixelSize: w.fs
            selectionColor: pal.accent; selectedTextColor: pal.bg
            onTextEdited: w.dErr = ""
            Keys.onPressed: e => w.typed(e)
          }
        }
        T { y: w.rh * 2.6; text: w.dErr; color: pal.alert }
      }

      // справка
      Text {
        id: helpT
        visible: dbox.d.k === "help"
        x: w.cw * 2; y: w.calm ? w.rh + 12 : w.rh; width: parent.width - w.cw * 4
        wrapMode: Text.Wrap; textFormat: Text.PlainText
        color: pal.fg; font.family: pal.font; font.pixelSize: w.fs
        lineHeightMode: Text.FixedHeight; lineHeight: w.calm ? 22 : w.rh
        text: visible ? w.helpText(dbox.d.row) : ""
      }

      T { visible: dbox.d.k === "yesno"; x: w.cw * 2; y: w.rh; width: parent.width - w.cw * 4; elide: Text.ElideMiddle; text: dbox.d.text || "" }

      // цвет
      Column {
        visible: dbox.d.k === "color"
        x: w.cw * 2; y: w.rh
        Row {
          spacing: w.cw
          Rectangle { width: Math.round(w.cw * 6); height: w.rh; color: visible && w.draft ? w.draft[dbox.d.role] || "transparent" : "transparent"; border { width: 1; color: pal.line } }
          T { text: "#" + (dbox.d.typed && dbox.d.typed.length < 6 ? (dbox.d.typed + "______").slice(0, 6) : w.draft && dbox.d.k === "color" ? String(w.draft[dbox.d.role]).replace("#", "") : ""); color: pal.bright; font.bold: true }
          T { text: "type six digits"; color: pal.dim }
        }
        Item { width: 1; height: w.rh * 0.5 }
        Repeater {
          model: ["hue", "saturation", "lightness"]
          Rectangle {
            id: hr
            required property string modelData
            required property int index
            readonly property real v: dbox.d.k !== "color" ? 0 : [dbox.d.h, dbox.d.s, dbox.d.l][index]
            readonly property bool on: w.dAt === index
            width: Math.round(w.cw * 46); height: w.rh
            color: on ? w.litFill : "transparent"; radius: w.calm ? 6 : 0
            T { x: w.cw; text: hr.modelData; color: hr.on ? w.litInk : pal.fg }
            T { x: w.cw * 13; text: (w.calm ? " " : "[") + (w.calm ? "━" : "#").repeat(Math.round(hr.v * 24)) + (w.calm ? "─" : "-").repeat(24 - Math.round(hr.v * 24)) + (w.calm ? " " : "]"); color: hr.on ? w.litInk : pal.dim
              MouseArea {
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                function pull(x) { w.dAt = hr.index; var v = Math.max(0, Math.min(1, (x / w.cw - 1) / 24)); w.tune(hr.index === 0 ? { h: Math.min(v, 0.999), typed: "" } : hr.index === 1 ? { s: v, typed: "" } : { l: v, typed: "" }) }
                onPressed: m => pull(m.x)
                onPositionChanged: m => { if (pressed) pull(m.x) }
              }
            }
            T { x: w.cw * 40; width: w.cw * 5; horizontalAlignment: Text.AlignRight; text: Math.round(hr.v * (hr.index ? 100 : 360)); color: hr.on ? w.litInk : pal.accent2 }
          }
        }
      }

      // кривая анимаций
      Item {
        visible: dbox.d.k === "curve"
        x: w.cw * 2; y: w.rh; width: parent.width - w.cw * 4; height: w.rh * 9.6
        Repeater {
          model: ["x1", "y1", "x2", "y2"]
          Rectangle {
            id: cr
            required property string modelData
            required property int index
            readonly property bool on: w.dAt === index
            y: w.rh * (index + 1); width: Math.round(w.cw * 20); height: w.rh
            color: on ? w.litFill : "transparent"; radius: w.calm ? 6 : 0
            T { x: w.cw; text: cr.modelData; color: cr.on ? w.litInk : pal.fg }
            T { anchors { right: parent.right; rightMargin: w.cw } text: dbox.d.k === "curve" ? "(" + Number(dbox.d.c[cr.index]).toFixed(2) + ")" : ""; color: cr.on ? w.litInk : pal.accent2 }
            MouseArea { anchors.fill: parent; onClicked: w.dAt = cr.index; onWheel: g => { w.dAt = cr.index; w.bend(g.angleDelta.y > 0 ? 1 : -1, false) } }
          }
        }
        T { y: w.rh * 6; text: "left / right  0.01"; color: pal.dim }
        T { y: w.rh * 7; text: "with shift    0.1"; color: pal.dim }
        Canvas {
          id: plot
          x: w.cw * 24; width: parent.width - x; height: w.rh * 8.4
          readonly property var c: dbox.d.k === "curve" ? dbox.d.c : [0, 0, 1, 1]
          onCChanged: requestPaint()
          onPaint: {
            var g = getContext("2d"), X = v => 6 + v * (width - 12), Y = v => height * 0.8 - v * height * 0.6
            g.reset()
            g.strokeStyle = pal.line; g.lineWidth = 1
            g.beginPath(); g.moveTo(X(0), Y(0)); g.lineTo(X(1), Y(0)); g.moveTo(X(0), Y(1)); g.lineTo(X(1), Y(1)); g.stroke()
            g.strokeStyle = pal.dim
            g.beginPath(); g.moveTo(X(0), Y(0)); g.lineTo(X(c[0]), Y(c[1])); g.moveTo(X(1), Y(1)); g.lineTo(X(c[2]), Y(c[3])); g.stroke()
            g.strokeStyle = pal.accent; g.lineWidth = 2
            g.beginPath(); g.moveTo(X(0), Y(0)); g.bezierCurveTo(X(c[0]), Y(c[1]), X(c[2]), Y(c[3]), X(1), Y(1)); g.stroke()
          }
        }
        Item {
          x: plot.x + 6; y: w.rh * 8.6; width: plot.width - 12; height: w.rh
          Rectangle {
            width: w.cw; height: pal.size; color: pal.accent2
            SequentialAnimation on x {
              running: dbox.d.k === "curve"; loops: Animation.Infinite
              NumberAnimation { from: 0; to: plot.width - 12 - w.cw; duration: 700; easing.type: Easing.Bezier; easing.bezierCurve: plot.c.concat([1, 1]) }
              PauseAnimation { duration: 500 }
            }
          }
        }
      }

      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - w.rh * 1.6
        spacing: w.cw * 3
        Btn { label: dbox.d.k === "help" ? (w.calm ? "Close" : "Exit") : dbox.d.k === "yesno" ? "Yes" : dbox.d.k === "pick" ? "Select" : "Ok"; on: dbox.d.k !== "yesno" || w.dAt === 0; onHit: { if (dbox.d.k === "yesno") w.dAt = 0; w.accept() } }
        Btn { visible: dbox.d.k !== "help"; label: dbox.d.k === "yesno" ? "No" : "Cancel"; on: dbox.d.k === "yesno" && w.dAt === 1; onHit: w.cancel() }
      }
    }
  }
}
