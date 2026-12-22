import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Wayland

// Командная строка стола (райс HEX, работает и с другими): Super+Shift+; — строка «:» внизу экрана, как в vim.
//   :ws 3   :move 4   :go firefox   :vol 40   :vol +5   :wifi off   :profile crt   :run obs   :=0xff*2   :!htop
// Имя команды можно сокращать, пока оно однозначно. Tab — дополнить, ↑↓ — по списку, ↑ сразу — история, Esc — закрыть.
// Команды — массив defs: n — имя, a — аргументы (<нужен> / [можно без]), h — что делает, opts() — варианты аргумента
// [{ v: что вписать, t: подпись, … }], free — какие ещё значения годятся, go(v, o) — выполнить. Ввод не попадает в
// оболочку текстом: программы получают его готовыми аргументами, а значения для Hyprland проверяются (free / список).
// Исключение — «:!команда»: она для того и есть, открывается в терминале.
// Свои команды — ~/.config/omarchy/hexcmd.json: [{ "name": "git", "help": "lazygit", "run": ["kitty", "-e", "lazygit"] }],
// «{}» в run заменяется аргументом, "args": ["a", "b"] — его варианты.
Scope {
  id: cmd
  required property var host      // Widgets.qml
  property var sound: null        // HxSound.qml
  property bool on: false
  function toggle() { on = !on }
  function open(text) { on = true; start = text || "" }
  property string start: ""

  HxPal { id: pal }

  // ── окно, над которым открыли строку ── (сама она забирает фокус)
  property var win: null
  property string error: ""
  onOnChanged: {
    if (!on) { start = ""; return }
    error = ""
    Hyprland.refreshToplevels()
    var t = Hyprland.activeToplevel
    win = t && t.workspace && Hyprland.focusedWorkspace && t.workspace.id === Hyprland.focusedWorkspace.id ? t : null
    if (!profileProc.running) profileProc.running = true
    wallProc.running = true
    if (!themes.length) themeProc.running = true
  }

  function run(a) { Quickshell.execDetached(a) }
  function shell(target, fn, arg) { run(["omarchy-shell", target, fn].concat(arg === undefined ? [] : arg)) }
  // Окна и столы — только когда строка уже закрылась: иначе Hyprland вернёт фокус туда, где он был до неё
  property string todo: ""
  function hypr(lua) { todo = "hl.dispatch(" + lua + ")"; after.restart() }
  Timer { id: after; interval: 90; onTriggered: { cmd.run(["hyprctl", "eval", cmd.todo]); cmd.todo = "" } }
  function addr(t) { return "window = 'address:0x" + String(t.address).replace(/[^0-9a-f]/gi, "").replace(/^0x/, "") + "'" }
  function cls(t) { return String((t.wayland && t.wayland.appId) || (t.lastIpcObject && t.lastIpcObject.class) || "?") }
  function onWin(lua) { return function() { if (cmd.win) hypr(lua(addr(cmd.win))); else return "no window here" } }

  // ── варианты аргументов ──
  property var profiles: []
  property var themes: []
  property var walls: []
  Process {
    id: profileProc
    command: ["/usr/bin/python3", "-I", Quickshell.env("HOME") + "/.config/omarchy/plugins/kamradsmeshnyavy.customizer/scripts/rice-profile.py", "list"]
    stdout: StdioCollector {
      onStreamFinished: cmd.profiles = text.split("\n").filter(l => l.indexOf("\t") > 0).map(l => {
        var p = l.slice(2).split("\t")
        return { v: p[0].replace(/^HEX /, "").toLowerCase(), t: l[0] === "*" ? "current" : "", path: p[1] }
      })
    }
  }
  Process {
    id: themeProc
    command: ["omarchy", "theme", "list"]
    stdout: StdioCollector { onStreamFinished: cmd.themes = text.split("\n").filter(l => l).map(l => ({ v: l.trim() })) }
  }
  Process {
    id: wallProc
    command: ["bash", "-c", "cd ~/.local/state/omarchy/current/theme/backgrounds 2>/dev/null && printf '%s\\n' \"$PWD\"/*"]
    stdout: StdioCollector { onStreamFinished: cmd.walls = text.split("\n").filter(l => /\.\w+$/.test(l)).map(l => ({ v: l.split("/").pop(), path: l })) }
  }
  function wins() {
    return Hyprland.toplevels.values.filter(t => t.workspace && t.workspace.id > 0).map(t => ({ v: cls(t).split(".").pop().toLowerCase(), t: t.workspace.id + ": " + t.title, win: t }))
  }
  function spaces() {
    return Hyprland.workspaces.values.filter(w => w.id > 0).sort((a, b) => a.id - b.id)
      .map(w => ({ v: String(w.id), t: w.toplevels.values.map(t => cls(t).split(".").pop().toLowerCase()).join(" ") || "empty" }))
  }
  function apps() {
    return DesktopEntries.applications.values.filter(e => !e.noDisplay).map(e => ({ v: e.name, t: e.genericName || e.comment || "", entry: e }))
      .sort((a, b) => a.v.localeCompare(b.v))
  }
  function onOff(now) { return () => [{ v: "on", t: now && now() ? "now" : "" }, { v: "off", t: now && !now() ? "now" : "" }] }
  readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) || null
  function wifis() {
    var known = wifi ? wifi.networks.values.filter(n => n.known && n.name) : []
    return onOff(() => Networking.wifiEnabled)().concat(known.map(n => ({ v: n.name, t: n.connected ? "connected" : "saved network", net: n })))
  }
  function bts() {
    var a = Bluetooth.defaultAdapter
    return onOff(() => !!a && a.enabled)().concat(Bluetooth.devices.values.filter(d => d.paired).map(d => ({ v: d.name, t: d.connected ? "connected" : "paired", dev: d })))
  }
  readonly property var number: /^[+-]?\d{1,3}%?$/

  // настройки HEX: ~/.config/omarchy/hex.json
  function save(o) { pal.opt = Object.assign({}, pal.opt, o); pal.optFile.setText(JSON.stringify(pal.opt, null, 2) + "\n") }
  readonly property var builtin: [
    { n: "ws", a: "<n>", h: "go to workspace", opts: spaces, free: /^([1-9]\d?|[+-]\d)$/, go: v => hypr("hl.dsp.focus({ workspace = '" + (/^[+-]/.test(v) ? "r" + v : v) + "' })") },
    { n: "move", a: "<n>", h: "move this window to workspace", opts: spaces, free: /^[1-9]\d?$/, go: v => onWin(w => "hl.dsp.window.move({ workspace = '" + v + "', follow = false, " + w + " })")() },
    { n: "go", a: "<window>", h: "focus a window", opts: wins, go: (v, o) => hypr("hl.dsp.focus({ " + addr(o.win) + " })") },
    { n: "close", a: "[window]", h: "close this window or another", opts: wins, go: (v, o) => o ? hypr("hl.dsp.window.close({ " + addr(o.win) + " })") : onWin(w => "hl.dsp.window.close({ " + w + " })")() },
    { n: "kill", a: "<window>", h: "terminate the program of a window", opts: wins, pick: true, go: (v, o) => {
      var pid = o.win.lastIpcObject ? Number(o.win.lastIpcObject.pid) : 0
      if (!(pid > 1)) return "no pid"
      run(["kill", "-TERM", String(pid)])
    } },
    { n: "float", h: "float or tile this window", go: () => onWin(w => "hl.dsp.window.float({ action = 'toggle', " + w + " })")() },
    { n: "full", h: "fullscreen this window", go: () => onWin(w => "hl.dsp.window.fullscreen({ mode = 'fullscreen', action = 'toggle', " + w + " })")() },
    { n: "run", a: "<app>", h: "start an application", opts: apps, go: (v, o) => run(["uwsm-app", "--", "gtk-launch", o.entry.id + ".desktop"]) },
    { n: "vol", a: "<0-100|+5|mute>", h: "volume", opts: () => [{ v: "mute", t: "toggle" }], free: number, go: v => {
      v = v.replace("%", "")
      if (v === "mute") run(["omarchy-audio-output-volume", "mute-toggle"])
      else if (/^[+-]/.test(v)) run(["omarchy-audio-output-volume", v])
      else { v = String(Math.min(100, Number(v))); run(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", v + "%"]); run(["omarchy-osd", "-i", "volume", "-p", v]) }
    } },
    { n: "mic", h: "mute or unmute the microphone", go: () => run(["omarchy-audio-input-mute"]) },
    { n: "bright", a: "<0-100|+5>", h: "screen brightness", free: number, go: v => {
      v = v.replace("%", "")
      run(["omarchy-brightness-display", v[0] === "+" ? v + "%" : v[0] === "-" ? v.slice(1) + "%-" : Math.max(1, Math.min(100, Number(v))) + "%"])
    } },
    { n: "wifi", a: "<on|off|network>", h: "wi-fi", opts: wifis, go: (v, o) => { if (o.net) o.net.connect(); else Networking.wifiEnabled = v === "on" } },
    { n: "bt", a: "<on|off|device>", h: "bluetooth; a connected device disconnects", opts: bts, go: (v, o) => { if (!o.dev) run(["omarchy-bluetooth-power", v]); else if (o.dev.connected) o.dev.disconnect(); else o.dev.connect() } },
    { n: "dnd", a: "[on|off]", h: "do not disturb", opts: onOff(), go: v => v ? shell("notifications", "setDnd", v === "on" ? "true" : "false") : shell("notifications", "toggleDnd") },
    { n: "night", h: "night light", go: () => run(["omarchy-toggle-nightlight"]) },
    { n: "awake", h: "stay awake or allow idle", go: () => run(["omarchy-toggle-idle"]) },
    { n: "profile", a: "<name>", h: "profile of this rice", opts: () => profiles, go: (v, o) => run([Quickshell.env("HOME") + "/.config/omarchy/plugins/kamradsmeshnyavy.customizer/customizer.sh", "apply", "presets", o.path]) },
    { n: "theme", a: "<name>", h: "Omarchy theme", opts: () => themes, go: v => run(["omarchy", "theme", "set", v]) },
    { n: "decode", a: "<off|text|windows|windows++|all>", h: "decode effect", opts: () => [{ v: "off", t: "none" }, { v: "text", t: "labels" }, { v: "windows", t: "labels and new windows" }, { v: "windows++", t: "labels, new and closed windows" }, { v: "all", t: "also windows of the workspace you switch to" }]
      .map(o => ({ v: o.v, t: o.t + (pal.decode === o.v ? "  (now)" : "") })), go: v => save({ decode: v }) },
    { n: "sound", a: "<off|events|net|keys|all|0-100>", h: "activity sounds, a number is their volume", opts: () => [{ v: "off", t: "silence" }, { v: "events", t: "windows, workspaces, commands" }, { v: "net", t: "clicks of the traffic" }, { v: "keys", t: "clicks of the keyboard" }, { v: "all", t: "everything" }]
      .map(o => ({ v: o.v, t: o.t + (pal.activity === o.v ? "  (now, volume " + pal.activityVolume + ")" : "") })), free: /^(100|\d{1,2})$/, go: v => save(/^\d/.test(v) ? { activityVolume: Number(v) } : { activity: v }) },
    { n: "wall", a: "[file]", h: "next wallpaper or a chosen one", opts: () => walls, go: (v, o) => run(o ? ["omarchy", "theme", "bg", "set", o.path] : ["omarchy-theme-bg-next"]) },
    { n: "timer", a: "<minutes>", h: "start a timer", free: /^\d{1,4}$/, go: v => shell("widgets", "timerStart", v) },
    { n: "alarm", a: "<hh:mm>", h: "set the alarm", free: /^([01]?\d|2[0-3]):[0-5]\d$/, go: v => shell("widgets", "alarmSet", v) },
    { n: "dash", h: "dashboard", go: () => shell("widgets", "toggleDashboard") },
    { n: "menu", h: "quick settings (Super+M)", go: () => shell("widgets", "toggleSettings") },
    { n: "set", a: "[section]", h: "settings sheet or a section of Super+M", opts: () => ["wifi", "bt", "audio", "power", "calendar", "tray"].map(v => ({ v: v })), go: v => v ? shell("widgets", "openSettingsSection", v) : (host.prefsOpen = true, "") },
    { n: "player", h: "player, again to close it", go: () => shell("widgets", "togglePlayer") },
    { n: "overview", h: "all workspaces", go: () => shell("widgets", "toggleOverview") },
    { n: "xray", h: "x-ray of the windows, again to turn it off", go: () => shell("widgets", "xray", ["toggle", "0"]) },
    { n: "shot", h: "screenshot", go: () => shell("widgets", "shot") },
    { n: "clip", h: "clipboard history", go: () => shell("widgets", "clip") },
    { n: "log", h: "notification log", go: () => shell("notifications", "showHistory") },
    { n: "lock", h: "lock the screen", go: () => shell("lock", "lock") },
    { n: "power", h: "power menu", go: () => shell("widgets", "togglePower") },
    { n: "reload", h: "restart the shell", go: () => run(["omarchy", "restart", "shell"]) }
  ]
  property var own: []
  FileView {
    path: Quickshell.env("HOME") + "/.config/omarchy/hexcmd.json"
    watchChanges: true; printErrors: false
    onFileChanged: reload()
    onLoadFailed: cmd.own = []
    onLoaded: {
      try {
        cmd.own = JSON.parse(text()).filter(c => /^[\w-]+$/.test(c.name) && Array.isArray(c.run) && c.run.length).map(c => {
          var takes = c.run.some(x => String(x).indexOf("{}") !== -1)
          return { n: c.name, a: takes ? "<arg>" : "", h: c.help || c.run.join(" "), opts: () => (c.args || []).map(v => ({ v: String(v) })), free: takes ? /^.+$/ : null,
            go: v => run(c.run.map(x => String(x).split("{}").join(v))) }
        })
      } catch (e) { cmd.own = []; console.warn("hexcmd.json:", e) }
    }
  }
  readonly property var defs: own.concat(builtin.filter(b => !own.some(o => o.n === b.n)))

  // ── вычисления: «=» ── только числа, скобки и знаки: другого в строке для eval быть не может
  function calc(s) {
    s = s.replace(/\s+/g, "").replace(/,/g, ".")
    // вырезаем числа и знаки; осталось что-то ещё — это не выражение (одной регуляркой на всю строку нельзя: зависает)
    if (!s || /\/[\/*]/.test(s) || s.replace(/0x[0-9a-f]+|0b[01]+|\d+(?:\.\d*)?(?:e[+-]?\d+)?|\.\d+|<<|>>|[-+*\/%()&|^~]/gi, "") !== "") return null
    try { var r = eval(s) } catch (e) { return null }
    return typeof r === "number" && isFinite(r) ? r : null
  }

  // ── история ── последние 200 строк, без повторов подряд
  readonly property string histPath: Quickshell.env("HOME") + "/.local/state/omarchy/hex-history"
  property var hist: []
  FileView {
    id: histFile
    path: cmd.histPath; printErrors: false; atomicWrites: true
    onLoaded: cmd.hist = text().split("\n").filter(l => l)
  }
  function remember(s) { hist = hist.filter(x => x !== s).concat([s]).slice(-200); histFile.setText(hist.join("\n") + "\n") }

  // ── разбор ──
  function rank(list, key, q) {
    q = q.toLowerCase()
    if (!q) return list
    var by = x => { var s = String(key(x)).toLowerCase(), i = s.indexOf(q); return s === q ? 0 : i === 0 ? 1 : i > 0 && /[\s._-]/.test(s[i - 1]) ? 2 : i > 0 ? 3 : String(x.t || "").toLowerCase().indexOf(q) !== -1 ? 4 : 9 }
    return list.map((x, i) => [by(x), i, x]).filter(r => r[0] < 9).sort((a, b) => a[0] - b[0] || a[1] - b[1]).map(r => r[2])
  }
  function find(name) {
    var all = defs, hit = all.find(d => d.n === name)
    if (hit || !name) return hit || null
    var near = all.filter(d => d.n.indexOf(name) === 0)
    return near.length === 1 ? near[0] : null
  }
  // забытая русская раскладка: «цы 3» — это «ws 3»
  function lat(s) {
    var ru = "йцукенгшщзхъфывапролджэячсмитьбюё", en = "qwertyuiop[]asdfghjkl;'zxcvbnm,.`"
    return s.replace(/[а-яё]/gi, c => en[ru.indexOf(c.toLowerCase())])
  }
  // text → { kind: name | arg | calc | sh, def, arg, list: [{ v, t, a }] }
  function parse(text) {
    var s = text.replace(/^[\s:]+/, "")
    if (s[0] === "=") {
      var r = calc(lat(s.slice(1))), i = r !== null && Number.isInteger(r) && Math.abs(r) < 2147483648 ? r : null
      return { kind: "calc", list: r === null ? [] : [{ v: String(Number(r.toPrecision(12))), t: "enter copies" }]
        .concat(i === null ? [] : [{ v: (i < 0 ? "-" : "") + "0x" + Math.abs(i).toString(16), t: "hex" }, { v: (i < 0 ? "-" : "") + "0b" + Math.abs(i).toString(2), t: "binary" }]) }
    }
    if (s[0] === "!") return { kind: "sh", arg: s.slice(1).trim(), list: [] }
    var m = /^(\S*)(\s+)?(.*)$/.exec(s)
    m[1] = lat(m[1])
    if (!m[2]) return { kind: "name", arg: m[1], list: rank(defs, d => d.n, m[1]).map(d => ({ v: d.n, a: d.a || "", t: d.h, def: d })) }
    var d = find(m[1]), arg = m[3].trim()
    var list = d && d.opts ? rank(d.opts(), o => o.v, arg) : []
    if (arg && !list.length && d && d.opts && lat(arg) !== arg) { list = rank(d.opts(), o => o.v, lat(arg)); if (list.length) arg = lat(arg) }
    return { kind: "arg", def: d, name: m[1], arg: arg, list: list }
  }
  // Enter: sel — выбранная стрелками строка списка или -1. Возвращает { done } | { text } — дописать | { error }
  function exec(text, sel) {
    var p = parse(text), d, o = null, arg = ""
    if (p.kind === "calc") {
      if (!p.list.length) return { error: "bad expression" }
      run(["wl-copy", p.list[Math.max(0, sel)].v]); return { done: true }
    }
    if (p.kind === "sh") {
      if (!p.arg) return { error: "nothing to run" }
      run(["uwsm-app", "--", "xdg-terminal-exec", "--app-id=org.omarchy.terminal", "-e", "bash", "-c", "eval \"$1\"; printf '\\n[exit %s] enter' $?; read -r", "hex", p.arg])
      return { done: true }
    }
    if (p.kind === "name") {
      if (!p.arg && sel < 0) return { done: true }
      d = sel >= 0 ? p.list[sel].def : find(p.arg)
      if (!d) return { error: p.list.length > 1 && defs.some(x => x.n.indexOf(p.arg) === 0) ? "ambiguous command: " + p.arg : "not a command: " + p.arg }
      if (/^</.test(d.a || "")) return { text: d.n + " " }
    } else {
      d = p.def; arg = p.arg
      if (!d) return { error: "not a command: " + p.name }
      var exact = p.list.filter(x => x.v.toLowerCase() === arg.toLowerCase())
      if (sel >= 0) o = p.list[sel]
      else if (!arg) { if (/^</.test(d.a || "")) return { error: d.n + " needs " + d.a } }
      else if (exact.length === 1) o = exact[0]
      else if (d.free && d.free.test(arg)) o = null
      else if (d.pick && p.list.length > 1) return { error: p.list.length + " matches, choose one" }   // не угадывать, что завершать
      else if (p.list.length) o = p.list[0]
      else return { error: d.a ? "bad argument: " + arg : d.n + " takes no argument" }
      if (o) arg = o.v
    }
    var err = d.go(arg, o)
    return err ? { error: String(err) } : { done: true, line: (d.n + " " + arg).trim() }
  }

  LazyLoader {
    active: cmd.on
    PanelWindow {
      id: bar
      screen: cmd.host.focusedScreen
      anchors { left: true; right: true; top: true; bottom: true }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "omarchy-hex-cmd"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      // на весь экран: клик мимо закрывает. HyprlandFocusGrab здесь нельзя — когда гаснет чужой слой (OSD), клавиатура уходит
      MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: cmd.on = false }

      readonly property int rh: pal.size + 8
      TextMetrics { id: ch; font.family: pal.font; font.pixelSize: pal.size; text: "0" }
      readonly property real cw: ch.advanceWidth
      readonly property var p: cmd.parse(input.text)
      property int sel: -1
      property int back: 0          // сколько строк назад по истории
      onSelChanged: if (sel >= 0) view.positionViewAtIndex(sel, ListView.Contain)

      component T: Text {
        color: pal.fg
        font.family: pal.font; font.pixelSize: pal.size
        textFormat: Text.PlainText; elide: Text.ElideRight
        height: bar.rh; verticalAlignment: Text.AlignVCenter
      }

      function put(s) { input.text = s; input.cursorPosition = s.length }
      function history(d) {
        var n = Math.max(0, Math.min(cmd.hist.length, back + d))
        put(n === 0 ? "" : cmd.hist[cmd.hist.length - n]); back = n; sel = -1
      }
      function complete() {
        var it = p.list[Math.max(0, sel)]
        if (!it) return
        if (p.kind === "name") put(it.v + (it.a ? " " : ""))
        else if (p.kind === "arg") put(p.def.n + " " + it.v)
        else if (p.kind === "calc") put("=" + it.v)
      }
      function enter() {
        var r = cmd.exec(input.text, sel)
        if (r.error) { cmd.error = r.error; if (cmd.sound) cmd.sound.play("err"); return }
        if (cmd.sound) cmd.sound.play("ok")
        if (r.text) { put(r.text); return }
        var line = r.line || input.text.replace(/^[\s:]+/, "").trim()
        if (line) cmd.remember(line)
        cmd.on = false
      }

      Rectangle {
        id: menu
        visible: bar.p.list.length > 0
        anchors { left: parent.left; bottom: strip.top }
        width: Math.min(parent.width, bar.cw * 84)
        height: visible ? view.height + 2 : 0
        color: pal.bg
        border { width: 1; color: pal.accent }
        ListView {
          id: view
          x: 1; y: 1; width: parent.width - 2
          height: Math.min(10, count) * bar.rh
          clip: true
          boundsBehavior: Flickable.StopAtBounds
          model: bar.p.list.length
          delegate: Rectangle {
            id: row
            required property int index
            readonly property var r: bar.p.list[index] || ({ v: "" })
            readonly property bool lit: index === bar.sel
            width: view.width; height: bar.rh
            color: lit ? pal.accent : "transparent"
            T { x: bar.cw; width: bar.cw * 32; text: row.r.v + (row.r.a ? " " + row.r.a : ""); color: row.lit ? pal.bg : pal.fg }
            T { x: bar.cw * 34; width: parent.width - x - bar.cw; text: row.r.t || ""; color: row.lit ? pal.bg : pal.dim }
            MouseArea {
              anchors.fill: parent
              hoverEnabled: true; cursorShape: Qt.PointingHandCursor
              onPositionChanged: bar.sel = row.index
              onClicked: { bar.sel = row.index; bar.enter() }
            }
          }
        }
      }

      Rectangle {
        id: strip
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: bar.rh + 4
        color: pal.panel
        Rectangle { width: parent.width; height: 1; color: cmd.error ? pal.alert : pal.accent }
        T { id: colon; x: bar.cw; y: 2; text: ":"; color: cmd.error ? pal.alert : pal.accent; font.bold: true }
        TextInput {
          id: input
          anchors { left: colon.right; right: hint.left; rightMargin: bar.cw }
          y: 2; height: bar.rh; verticalAlignment: TextInput.AlignVCenter
          font.family: pal.font; font.pixelSize: pal.size
          color: pal.bright; selectionColor: pal.accent; selectedTextColor: pal.bg
          clip: true; focus: true
          maximumLength: 500
          cursorDelegate: Rectangle { width: bar.cw; color: pal.alpha(pal.accent, 0.7); visible: input.activeFocus }
          Component.onCompleted: { bar.put(cmd.start); forceActiveFocus() }
          onTextEdited: { bar.sel = -1; bar.back = 0; cmd.error = "" }
          Keys.priority: Keys.BeforeItem
          Keys.onPressed: e => {
            var n = bar.p.list.length, ctrl = e.modifiers & Qt.ControlModifier
            if (e.key === Qt.Key_Escape || (ctrl && (e.key === Qt.Key_C || e.key === Qt.Key_BracketLeft))) cmd.on = false
            else if (e.key === Qt.Key_Backspace && text === "") cmd.on = false   // как в vim
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) bar.enter()
            else if (e.key === Qt.Key_Tab) { bar.complete(); bar.sel = -1; cmd.error = "" }
            else if (e.key === Qt.Key_Down || (ctrl && e.key === Qt.Key_N)) { if (bar.back > 0) bar.history(-1); else if (n) bar.sel = Math.min(n - 1, bar.sel + 1) }
            else if (e.key === Qt.Key_Up || (ctrl && e.key === Qt.Key_P)) { if (bar.sel >= 0) bar.sel--; else bar.history(1) }
            else if (ctrl && e.key === Qt.Key_U) { text = ""; bar.sel = -1; bar.back = 0; cmd.error = "" }
            else return
            e.accepted = true
          }
        }
        T {
          id: hint
          anchors { right: parent.right; rightMargin: bar.cw }
          y: 2
          text: cmd.error ? "E: " + cmd.error : bar.p.kind === "sh" ? "runs in a terminal" : "tab complete  up history  = calc  ! shell"
          color: cmd.error ? pal.alert : pal.dim
        }
      }
    }
  }
}
