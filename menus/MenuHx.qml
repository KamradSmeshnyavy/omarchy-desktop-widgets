import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import ".." as Parts

// Меню Super+M райса HEX — консоль в духе msfconsole: слева дерево модулей с живым состоянием, справа «Module options»
// выбранного (имя, значение, что делает), внизу журнал и приглашение «hex auxiliary(network/wifi) > ».
// Два способа сразу: стрелки / hjkl и Enter, как в других меню, — или печатать: любая другая буква начинает команду.
//   use network/wifi · set volume 40 · set dnd on · run · back · search blue · help · exit;  Tab — дополнить, ↑ — история.
// Имена можно сокращать, set работает из любого места. wifi, bluetooth и звук — общий SectionBody (списки, пароли, DNS).
// Модуль: { id, group, path, info, value, sec — раздел SectionBody, opts() — настройки, go() — что делает run }.
// Настройка: { n, v, d — описание, act() — Enter, adj(±1) — ←→, set(строка) → ошибка или "", vals — варианты для Tab }.
MenuBase {
  id: m
  body: sbody
  // HEX Minimal: без шапки, баннера и заголовков — список модулей, настройки, приглашение
  readonly property bool calm: pal.look.variant === "minimal"

  Parts.HxPal { id: pal }
  readonly property var look: pal
  TextMetrics { id: ch; font.family: pal.font; font.pixelSize: pal.size; text: "0" }
  readonly property real cw: ch.advanceWidth
  readonly property int rh: pal.size + 9
  component T: Text {
    color: pal.fg
    font.family: pal.font; font.pixelSize: pal.size
    textFormat: Text.PlainText; elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
    height: m.rh
  }

  // ── данные сверх MenuData ──
  readonly property string home: Quickshell.env("HOME")
  property var vpn: ({})
  property var profiles: []        // [{ name, path, now }]
  property var tlp: ({})
  property var timer: ({})
  readonly property var battery: UPower.displayDevice
  readonly property bool hasBat: !!battery && battery.isLaptopBattery
  Process {
    id: vpnProbe
    command: ["sh", "-c", "command -v omarchy-wired-vpn >/dev/null && omarchy-wired-vpn"]
    stdout: StdioCollector { onStreamFinished: { try { m.vpn = JSON.parse(text) } catch (e) {} } }
  }
  Process {
    id: profileProbe
    command: ["/usr/bin/python3", "-I", m.home + "/.config/omarchy/plugins/kamradsmeshnyavy.customizer/scripts/rice-profile.py", "list"]
    stdout: StdioCollector {
      onStreamFinished: m.profiles = text.split("\n").filter(l => l.indexOf("\t") > 0).map(l => {
        var p = l.slice(2).split("\t")
        return { name: p[0].replace(/^HEX /, "").toLowerCase(), path: p[1], now: l[0] === "*" }
      })
    }
  }
  Process {
    id: tlpProbe
    command: ["sh", "-c", "head -n1 /run/tlp/last_pwr 2>/dev/null || echo; cat /sys/class/power_supply/BAT*/charge_control_end_threshold 2>/dev/null | head -n1"]
    stdout: StdioCollector { onStreamFinished: { var l = text.split("\n"); m.tlp = { mode: ["performance", "balanced", "power-saver"][parseInt(l[0])] || "", limit: (l[1] || "").trim() } } }
  }
  FileView {
    id: timerFile
    path: m.home + "/.local/state/omarchy/timer.json"
    watchChanges: true; printErrors: false
    onFileChanged: reload()
    onLoaded: { try { m.timer = JSON.parse(text()) } catch (e) { m.timer = {} } }
  }
  function probe() { if (!vpnProbe.running) vpnProbe.running = true; if (!tlpProbe.running) tlpProbe.running = true }
  Timer { interval: 8000; repeat: true; running: m.open; onTriggered: m.probe() }
  Timer { id: soon; interval: 2500; onTriggered: m.probe() }

  function save(o) { pal.opt = Object.assign({}, pal.opt, o); pal.optFile.setText(JSON.stringify(pal.opt, null, 2) + "\n") }
  function shell(target, fn, arg) { run(["omarchy-shell", target, fn].concat(arg === undefined ? [] : [arg])) }
  function pct(v) { return Math.round(v * 100) + "%" }
  function gauge(v) { var n = 10, k = Math.round(Math.max(0, Math.min(1, v)) * n); return "[" + "#".repeat(k) + "-".repeat(n - k) + "] " + pct(v) }
  function yes(b) { return b ? "true" : "false" }

  // ── виды настроек ──
  function flag(n, on, d, flip) {
    return { n: n, v: yes(on), on: on, d: d, vals: ["on", "off"], act: flip, adj: x => { if ((x > 0) !== on) flip() },
      set: s => { var w = /^(on|true|1|yes)$/i.test(s) ? true : /^(off|false|0|no)$/i.test(s) ? false : null
        if (w === null) return "expected on or off"
        if (w !== on) flip()
        return "" } }
  }
  function level(n, v, d, put, step) {
    return { n: n, v: v < 0 ? "-" : gauge(v), d: d, vals: [], adj: x => put(Math.max(0, Math.min(1, v + x * (step || 0.05)))),
      set: s => { var k = /^([+-]?)(\d{1,3})%?$/.exec(s)
        if (!k || Number(k[2]) > 100) return "expected 0-100"
        var x = Number(k[2]) / 100
        put(Math.max(0, Math.min(1, k[1] === "+" ? v + x : k[1] === "-" ? v - x : x)))
        return "" } }
  }
  function pick(n, now, all, d, put) {
    return { n: n, v: now, d: d, vals: all, act: () => put(all[(all.indexOf(now) + 1) % all.length]),
      adj: x => put(all[(all.indexOf(now) + x + all.length) % all.length]),
      set: s => { var hit = match(all, s); if (!hit) return "expected " + all.join(" | "); put(hit); return "" } }
  }
  function info(n, v, d) { return { n: n, v: v, d: d, dead: true } }
  function match(list, s) {
    s = s.toLowerCase()
    return list.find(x => x.toLowerCase() === s) || list.find(x => x.toLowerCase().indexOf(s) === 0) || list.find(x => x.toLowerCase().indexOf(s) !== -1) || ""
  }

  // ── модули ──
  readonly property var mods: [
    { id: "wifi", group: "auxiliary", path: "network/wifi", sec: "wifi", info: "scan, join and tune wireless networks",
      value: !st ? "" : !st.wifi ? "off" : st.ssid || "on", bad: !!st && !st.wifi,
      opts: () => [flag("WIFI", st.wifi, "radio", () => st.toggleWifi()),
        { n: "SSID", v: st.ssid, d: "join a saved network", vals: md.savedList.map(s => s.ssid),
          set: s => { var hit = match(md.savedList.map(x => x.ssid), s); if (!hit) return "no saved network: " + s; md.connectWifi(hit, ""); return "" } }],
      go: () => { md.rescan(); return "scanning for networks" } },
    { id: "bt", group: "auxiliary", path: "network/bluetooth", sec: "bt", info: "pair and connect devices",
      value: !st ? "" : !st.bt ? "off" : md.devices.filter(d => d.connected).length + " up", bad: !!st && !st.bt,
      opts: () => [flag("BLUETOOTH", st.bt, "radio", () => st.toggleBt()),
        { n: "DEVICE", v: md.devices.filter(d => d.connected).map(d => d.name).join(", "), d: "connect or disconnect a paired device", vals: md.devices.filter(d => d.paired).map(d => d.name),
          set: s => { var hit = match(md.devices.filter(d => d.paired).map(d => d.name), s); if (!hit) return "no paired device: " + s; md.toggleDevice(md.devices.find(d => d.name === hit)); return "" } }],
      go: () => { md.scanBt(); return "scanning for devices" } },
    { id: "vpn", group: "auxiliary", path: "network/vpn", info: "where your traffic leaves from",
      value: vpn.active ? String(vpn.place || vpn.country || vpn.label || "up").toLowerCase() : "exposed", bad: !vpn.active,
      opts: () => { var ts = vpn.tailscale || {}, x = vpn.v2rayn || {}
        return [info("EXIT", vpn.active ? String(vpn.place || vpn.country || vpn.label || vpn.active) : "none, your own address", "exit point"),
          ts.present ? flag("TAILSCALE", !!ts.up, ts.exit ? "exit node " + (ts.city || ts.name) : "no exit node", () => { run(["omarchy-wired-vpn", "tailscale"]); soon.restart() }) : info("TAILSCALE", "absent", "not installed"),
          info("V2RAYN", x.present ? (x.up ? x.name || "up" : "down") : "absent", "driven by its own window")] },
      go: () => { probe(); return "probing the exit" } },
    { id: "audio", group: "encoder", path: "audio/mixer", sec: "audio", info: "volume, microphone, inputs and outputs",
      value: !st ? "" : st.muted ? "mute" : pct(st.vol), bad: !!st && st.muted,
      opts: () => [level("VOLUME", st.vol, "output level", v => st.setVol(v)),
        flag("MUTE", st.muted, "output muted", () => { if (st.sink && st.sink.audio) st.sink.audio.muted = !st.sink.audio.muted }),
        flag("MIC", !st.micMuted, "microphone", () => st.toggleMic()), level("MICLEVEL", st.micVol, "microphone level", v => st.setMic(v)),
        { n: "OUTPUT", v: md.sinkName(md.defaultSink), d: "output device", vals: md.sinks.map(s => md.sinkName(s)),
          set: s => { var hit = match(md.sinks.map(x => md.sinkName(x)), s); if (!hit) return "no output: " + s; md.setSink(md.sinks.find(x => md.sinkName(x) === hit)); return "" } }],
      go: () => { if (st.sink && st.sink.audio) st.sink.audio.muted = !st.sink.audio.muted; return "output " + (st.muted ? "muted" : "live") } },
    { id: "display", group: "encoder", path: "video/display", info: "brightness and colour temperature",
      value: !st || st.bright < 0 ? "" : pct(st.bright) + (st.night ? " night" : ""),
      opts: () => [level("BRIGHTNESS", st.bright, "panel backlight", v => st.setBright(v)),
        flag("NIGHT", st.night, "warm colours", () => st.toggleNight()), flag("READING", st.reading, "reading mode", () => st.toggleReading())],
      go: () => { st.toggleNight(); return "night light " + (st.night ? "on" : "off") } },
    { id: "hex", group: "payload", path: "hex/profile", info: "the look and the behaviour of the rice",
      value: pal.profile,
      opts: () => { var names = profiles.map(p => p.name), now = (profiles.find(p => p.now) || { name: pal.profile }).name
        return [{ n: "PROFILE", v: now, d: "enter: next profile", vals: names, act: () => step(1), adj: x => step(x),
            set: s => { var hit = match(names, s); if (!hit) return "no profile: " + s
              run([home + "/.config/omarchy/plugins/kamradsmeshnyavy.customizer/customizer.sh", "apply", "presets", profiles.find(p => p.name === hit).path]); return "" } },
          pick("DECODE", pal.decode, ["off", "text", "windows", "windows++", "all"], "decode effect", v => save({ decode: v })),
          pick("ACTIVITY", pal.activity, ["off", "events", "net", "keys", "all"], "activity sounds", v => save({ activity: v })),
          level("ACTVOLUME", pal.activityVolume / 100, "their volume", v => save({ activityVolume: Math.round(v * 100) }), 0.1),
          pick("WALL", String(pal.opt.wall || "empty"), ["empty", "always", "ac", "empty-ac", "off"], "when the live wallpaper moves", v => save({ wall: v })),
          flag("MASK", pal.opt.mask !== false, "hide outside addresses", () => save({ mask: pal.opt.mask === false }))] },
      go: () => { step(1); return "next profile" } },
    { id: "alerts", group: "post", path: "session/alerts", info: "notifications",
      value: !st ? "" : st.dnd ? "dnd" : st.notes.length + " new", bad: !!st && st.dnd,
      opts: () => [flag("DND", st.dnd, "do not disturb", () => st.toggleDnd()),
        { n: "LOG", v: "open", d: "show the recent ones on screen", act: () => { close(); shell("notifications", "showHistory") } }]
        .concat(st.notes.slice(0, 6).map((n, i) => info(i ? "" : "RECENT", String(n.app || "").toLowerCase(), String(n.summary || n.body || "").replace(/\s+/g, " ")))),
      go: () => { close(); shell("notifications", "showHistory"); return "" } },
    { id: "clock", group: "post", path: "session/clock", info: "timer and alarm",
      value: Number(timer.timerEnd) > 0 ? "timer" : timer.alarmOn ? String(timer.alarm) : "idle",
      opts: () => [{ n: "TIMER", v: Number(timer.timerEnd) > 0 ? "until " + Qt.formatTime(new Date(Number(timer.timerEnd)), "HH:mm") : "off", d: "minutes; enter: 25 min or stop", vals: ["5", "10", "25", "45"],
          act: () => Number(timer.timerEnd) > 0 ? shell("widgets", "timerCancel") : shell("widgets", "timerStart", "25"),
          set: s => { if (s === "off") { shell("widgets", "timerCancel"); return "" } if (!/^\d{1,4}$/.test(s) || !Number(s)) return "expected minutes"; shell("widgets", "timerStart", s); return "" } },
        { n: "ALARM", v: String(timer.alarm || "07:00") + (timer.alarmOn ? "" : " off"), on: !!timer.alarmOn, d: "hh:mm; enter: on or off", vals: ["off"], act: () => shell("widgets", "alarmToggle"),
          set: s => { if (s === "off") { if (timer.alarmOn) shell("widgets", "alarmToggle"); return "" }
            if (!/^([01]?\d|2[0-3]):[0-5]\d$/.test(s)) return "expected hh:mm"; shell("widgets", "alarmSet", s); return "" } },
        { n: "DASHBOARD", v: "open", d: "calendar and weather", act: () => { close(); host.dashboardOpen = true } }],
      go: () => { shell("widgets", "timerStart", "25"); return "timer started, 25 min" } },
    { id: "tray", group: "post", path: "session/tray", info: "programs in the background",
      value: String(SystemTray.items.values.length),
      opts: () => SystemTray.items.values.map((it, i) => ({ n: i ? "" : "ITEMS", v: String(it.title || it.id), d: "enter: open  (menu: in the bar)", act: () => { close(); it.activate() } })),
      go: () => SystemTray.items.values.length + " programs" },
    { id: "power", group: "post", path: "session/power", info: "battery, sleep and the way out",
      value: hasBat ? pct(battery.percentage) : "ac", bad: hasBat && battery.percentage < 0.15,
      opts: () => [info("BATTERY", hasBat ? gauge(battery.percentage) : "none", !hasBat ? "on mains" : battery.state === UPowerDeviceState.Charging ? "charging" : Math.abs(battery.changeRate).toFixed(1) + " W"),
        st.profile ? { n: "POLICY", v: st.profile, d: "enter: next power profile", act: () => st.cycleProfile() } : info("POLICY", tlp.mode || "-", tlp.limit ? "tlp, charge limit " + tlp.limit + "%" : "tlp"),
        flag("AWAKE", st.caffeine, "never sleep", () => st.toggleCaffeine()),
        { n: "LOCK", v: "run", d: "lock the screen", act: () => { close(); run(["omarchy-system-lock"]) } },
        { n: "POWERMENU", v: "open", d: "shut down, reboot, log out", act: () => { close(); host.powerOpen = true } }],
      go: () => { close(); host.powerOpen = true; return "" } }
  ]
  function step(d) { run(["/usr/bin/python3", "-I", home + "/.config/omarchy/plugins/kamradsmeshnyavy.customizer/scripts/rice-profile.py", d > 0 ? "next" : "prev"]); again.restart() }
  Timer { id: again; interval: 1800; onTriggered: if (!profileProbe.running) profileProbe.running = true }

  property int sel: 0
  property int row: 0
  readonly property var cur: mods[Math.max(0, Math.min(mods.length - 1, sel))]
  readonly property var rows: st && md && !cur.sec ? cur.opts() : []
  onOpenChanged: {
    if (open) { line = ""; row = 0; log = []; probe(); if (!profileProbe.running) profileProbe.running = true; timerFile.reload() }
    else { page = ""; line = "" }
  }
  onSelChanged: row = 0
  function use(i) { sel = i; row = 0; page = mods[i].id; if (rows.length && rows[0].dead) row = Math.max(0, rows.findIndex(r => !r.dead)) }
  function section(name) {
    var i = mods.findIndex(x => x.id === (({ bluetooth: "bt", calendar: "clock", notifications: "alerts" })[name] || name))
    if (i >= 0) use(i)
  }
  function moveRow(d) { for (var i = row + d; i >= 0 && i < rows.length; i += d) if (!rows[i].dead) { row = i; return } }
  function act(r) { if (r && r.act) r.act() }

  // ── консоль ──
  property string line: ""
  property var hist: []
  property int back_: 0
  property var log: []             // [[значок, текст]] — последние строки ответа
  function say(mark, s) { log = log.concat([[mark, s]]).slice(-3) }
  readonly property var verbs: ["use", "set", "run", "back", "show", "search", "help", "exit"]
  function full(x) { return x.group + "/" + x.path }
  function lat(s) {                // забытая русская раскладка
    var ru = "йцукенгшщзхъфывапролджэячсмитьбюё", en = "qwertyuiop[]asdfghjkl;'zxcvbnm,.`"
    return s.replace(/[а-яё]/gi, c => en[ru.indexOf(c.toLowerCase())])
  }
  function allOpts() { return !st || !md ? [] : mods.reduce((a, x) => a.concat(x.opts().filter(o => o.set).map(o => ({ o: o, mod: x }))), []) }
  function findOpt(s) {
    var all = allOpts(), u = s.toUpperCase(), hit = all.find(x => x.o.n === u)
    if (hit) return hit
    var near = all.filter(x => x.o.n.indexOf(u) === 0)
    return near.length === 1 ? near[0] : null
  }
  function findMod(s) {
    s = s.toLowerCase()
    var i = mods.findIndex(x => full(x) === s || x.path === s || x.id === s)
    return i >= 0 ? i : mods.findIndex(x => full(x).indexOf(s) !== -1)
  }
  // продолжения набранного — целыми строками
  function complete(s) {
    var p = /^(\S+)\s+(.*)$/.exec(s), begins = (list, q, head) => list.filter(x => x.toLowerCase().indexOf(q.toLowerCase()) === 0).map(x => head + x)
    if (!p) return begins(verbs, s, "")
    if (p[1] === "use" || p[1] === "search") return begins(mods.map(x => x.path), p[2], "use ").concat(begins(mods.map(x => full(x)), p[2], "use "))
    if (p[1] === "show") return begins(["options", "modules"], p[2], "show ")
    if (p[1] !== "set") return []
    var q = /^(\S+)\s+(.*)$/.exec(p[2])
    if (!q) return begins(allOpts().map(x => x.o.n.toLowerCase()), p[2], "set ")
    var hit = findOpt(q[1])
    return hit ? begins(hit.o.vals || [], q[2], "set " + q[1] + " ") : []
  }
  readonly property string ghost: { if (line === "") return ""; var c = complete(line)[0] || ""; return c.toLowerCase().indexOf(line.toLowerCase()) === 0 ? c.slice(line.length) : "" }
  function exec(s) {
    s = s.trim()
    if (!s) return
    hist = hist.filter(x => x !== s).concat([s]).slice(-50)
    var p = /^(\S+)\s*(.*)$/.exec(s), verb = lat(p[1]).toLowerCase(), arg = p[2].trim()
    verb = ({ "?": "help", quit: "exit", exploit: "run", options: "show", info: "show" })[verb] || verbs.find(v => v === verb) || verbs.find(v => v.indexOf(verb) === 0) || ""
    if (verb === "use") {
      var i = arg ? findMod(findMod(arg) >= 0 ? arg : lat(arg)) : -1
      if (i < 0) { say("-", arg ? "no module: " + arg : "use what? show modules"); return }
      use(i); say("*", "using " + full(mods[i]))
    } else if (verb === "set") {
      var q = /^(\S+)\s*(.*)$/.exec(arg), hit = q ? findOpt(q[1]) || findOpt(lat(q[1])) : null
      if (!hit) { say("-", q ? "no option: " + q[1] : "set what? for example: set volume 40"); return }
      if (!q[2]) { say("*", hit.o.n + " => " + hit.o.v); return }
      var e = hit.o.set(q[2])
      if (e && lat(q[2]) !== q[2]) { var e2 = hit.o.set(lat(q[2])); if (!e2) { q[2] = lat(q[2]); e = "" } }
      say(e ? "-" : "+", e ? hit.o.n + ": " + e : hit.o.n + " => " + q[2])
    } else if (verb === "run") { var r = cur.go(); if (r) say("*", r) }
    else if (verb === "back") page = ""
    else if (verb === "exit") close()
    else if (verb === "show") { if (/^m/.test(arg)) say("*", mods.map(x => x.path).join("  ")); else if (page === "") use(sel) }
    else if (verb === "search") {
      var f = mods.filter(x => (full(x) + " " + x.info).toLowerCase().indexOf(arg.toLowerCase()) !== -1)
      if (f.length) sel = mods.indexOf(f[0])
      say(f.length ? "+" : "-", f.length ? f.map(x => x.path).join("  ") : "nothing about " + arg)
    } else if (verb === "help") { say("*", "use <module>   set <option> <value>   run   back   search <word>   exit"); say("*", "names can be shortened, tab completes, up brings back history") }
    else say("-", "unknown command: " + p[1])
  }

  function keys(e) {
    var k = e.key, ctrl = (e.modifiers & Qt.ControlModifier) !== 0, enter = k === Qt.Key_Return || k === Qt.Key_Enter
    if (line !== "") {
      if (enter) { var s = line; line = ""; back_ = 0; exec(s) }
      else if (k === Qt.Key_Escape || (ctrl && (k === Qt.Key_U || k === Qt.Key_C))) { line = ""; back_ = 0 }
      else if (k === Qt.Key_Backspace) line = ctrl ? line.replace(/\S*\s*$/, "") : line.slice(0, -1)
      else if (ctrl && k === Qt.Key_W) line = line.replace(/\S*\s*$/, "")
      else if (k === Qt.Key_Tab || (k === Qt.Key_Right && ghost !== "")) { var c = complete(line)[0]; if (c) line = c + (verbs.indexOf(c) !== -1 && /^(use|set|search|show)$/.test(c) || /^set \S+$/.test(c) ? " " : "") }
      else if (k === Qt.Key_Up) recall(1)
      else if (k === Qt.Key_Down) recall(-1)
      else if (e.text && e.text >= " " && !ctrl) line += e.text
      return true
    }
    // строка пуста: движение — как в других меню, остальные буквы начинают команду
    if (e.text && e.text > " " && !ctrl && !(e.modifiers & (Qt.AltModifier | Qt.MetaModifier)) && [Qt.Key_H, Qt.Key_J, Qt.Key_K, Qt.Key_L].indexOf(k) === -1 && !enter && k !== Qt.Key_Escape && k !== Qt.Key_Backspace && k !== Qt.Key_Delete) {
      if (e.text === "?") exec("help"); else line = e.text === "/" ? "search " : e.text === ":" ? "" : e.text
      return true
    }
    var down = k === Qt.Key_J || k === Qt.Key_Down, up = k === Qt.Key_K || k === Qt.Key_Up, right = k === Qt.Key_L || k === Qt.Key_Right, left = k === Qt.Key_H || k === Qt.Key_Left
    if (page === "") {
      if (k === Qt.Key_Escape) return false
      if (down || k === Qt.Key_Tab) sel = (sel + 1) % mods.length
      else if (up || k === Qt.Key_Backtab) sel = (sel + mods.length - 1) % mods.length
      else if (enter || right || k === Qt.Key_Space) use(sel)
      return true
    }
    if (cur.sec) return false       // списки SectionBody — KeyNav
    if (down || k === Qt.Key_Tab) { moveRow(1); return true }
    if (up || k === Qt.Key_Backtab) { moveRow(-1); return true }
    var r = rows[row]
    if (left && !(r && r.adj)) { page = ""; return true }
    if (left || right) { if (r && r.adj) r.adj(left ? -1 : 1); else if (right) act(r); return true }
    if (enter || k === Qt.Key_Space) { act(r); return true }
    return false
  }
  function recall(d) { back_ = Math.max(0, Math.min(hist.length, back_ + d)); if (back_ > 0) line = hist[hist.length - back_] }

  // ── вид ──
  Rectangle {
    id: con
    anchors.centerIn: parent
    width: Math.min(parent.width - 60, Math.round(m.cw * (m.calm ? 94 : 116))); height: Math.min(parent.height - 90, m.rh * (m.calm ? 17 : 25))
    color: pal.alpha(pal.bg, 0.96)
    border { width: 1; color: pal.accent }
    opacity: m.k
    MouseArea { anchors.fill: parent; onWheel: {} }

    Rectangle {
      id: head
      visible: !m.calm
      width: parent.width; height: m.calm ? 0 : m.rh + 2
      color: pal.accent
      Parts.HxDecode { pal: m.look; shown: m.open; x: m.cw; height: parent.height; value: "hex console"; color: pal.bg; font.bold: true }
      T { anchors { right: parent.right; rightMargin: m.cw } height: parent.height; text: m.st && m.st.uptime ? "up " + m.st.uptime : ""; color: pal.bg }
    }
    // название — в рамке, как у панелей tmux
    Rectangle {
      visible: m.calm
      x: m.cw * 2; y: -Math.round(m.rh / 2); width: cap.implicitWidth + m.cw * 2; height: m.rh; color: pal.bg
      Parts.HxDecode { id: cap; pal: m.look; shown: m.open; x: m.cw; height: parent.height; value: "hex console"; color: pal.accent; font.bold: true }
    }
    Column {
      id: banner
      visible: !m.calm
      x: m.cw * 2; y: head.height + 6
      Parts.HxDecode { pal: m.look; shown: m.open; height: m.rh - 4; color: pal.accent2; value: "       =[ hex, profile " + pal.profile + " ]" }
      Parts.HxDecode { pal: m.look; shown: m.open; height: m.rh - 4; color: pal.dim
        value: "+ -- --=[ " + m.mods.length + " modules - " + m.profiles.length + " profiles - " + (m.md ? m.md.networks.length : 0) + " networks - " + (m.md ? m.md.devices.length : 0) + " devices ]" }
    }

    // дерево
    Column {
      id: tree
      property bool kbdNav: false       // дерево ведут keys(), рамка KeyNav — только для списков справа
      x: m.cw; y: m.calm ? m.rh - 4 : banner.y + banner.height + 8
      width: m.cw * (m.calm ? 30 : 38)
      Repeater {
        model: m.mods.length
        Column {
          id: node
          required property int index
          readonly property var d: m.mods[index]
          readonly property bool lit: index === m.sel
          width: tree.width
          T { visible: !m.calm && (node.index === 0 || m.mods[node.index - 1].group !== node.d.group); x: m.cw; text: node.d.group + "/"; color: pal.accent2 }
          Rectangle {
            width: tree.width; height: m.rh
            color: node.lit ? (m.page === "" ? pal.accent : pal.line) : nh.hovered ? pal.panel : "transparent"
            readonly property color ink: node.lit && m.page === "" ? pal.bg : pal.fg
            T { x: m.cw * (m.calm ? 1 : 3); width: m.cw * 20; text: m.calm ? node.d.path.split("/").pop() : node.d.path; color: parent.ink }
            T { anchors { right: parent.right; rightMargin: m.cw } width: Math.min(implicitWidth, m.cw * 15); text: node.d.value
              color: node.lit && m.page === "" ? pal.bg : node.d.bad ? pal.alert : pal.dim }
            HoverHandler { id: nh; cursorShape: Qt.PointingHandCursor }
            MouseArea { anchors.fill: parent; onClicked: m.use(node.index) }
          }
        }
      }
    }
    Rectangle { x: tree.x + tree.width + m.cw; y: tree.y; width: 1; height: foot.y - y - 6; color: pal.line }

    // настройки
    Item {
      id: pane
      property bool kbdNav: m.page !== ""
      x: tree.x + tree.width + m.cw * 2.5; y: tree.y
      width: parent.width - x - m.cw * 2; height: foot.y - y - 8
      clip: true
      Parts.HxDecode { visible: !m.calm; pal: m.look; key: m.sel; shown: m.open; height: m.rh; value: "Module options (" + m.full(m.cur) + "):"; color: pal.bright }
      readonly property int off: m.calm ? 0 : m.rh * 2 + 8
      T { visible: !m.calm; y: m.rh; width: parent.width; text: m.cur.info; color: pal.dim }
      SectionBody {
        id: sbody
        visible: !!m.cur.sec
        y: pane.off; width: parent.width; height: parent.height - y
        md: m.md; page: m.open && m.cur.sec ? m.cur.sec : ""
        ink: pal.fg; dim: pal.dim; line: pal.line; hoverFill: pal.panel; litFill: pal.accent; litInk: pal.bg; field: pal.panel
        radius: 0; font: pal.font; size: pal.size; rowH: m.rh + 3
        textOn: "[x] "; textOff: "[ ] "; bar: "pipes"
      }
      Column {
        visible: !m.cur.sec
        y: pane.off; width: parent.width
        Row {
          visible: !m.calm
          T { width: m.cw * 13; text: " Name"; color: pal.accent2 }
          T { width: m.cw * 27; text: "Current setting"; color: pal.accent2 }
          T { text: "Description"; color: pal.accent2 }
        }
        Row {
          visible: !m.calm
          T { width: m.cw * 13; height: m.rh - 6; text: " ----"; color: pal.line }
          T { width: m.cw * 27; height: m.rh - 6; text: "---------------"; color: pal.line }
          T { height: m.rh - 6; text: "-----------"; color: pal.line }
        }
        Repeater {
          model: m.rows.length
          Rectangle {
            id: opt
            required property int index
            readonly property var r: m.rows[index] || ({ n: "", v: "", d: "" })
            readonly property bool lit: m.page !== "" && index === m.row && !r.dead
            width: pane.width; height: m.rh
            color: lit ? pal.accent : oh.hovered && !r.dead ? pal.panel : "transparent"
            T { width: m.cw * 13; text: " " + opt.r.n; color: opt.lit ? pal.bg : pal.fg }
            T { x: m.cw * 13; width: m.cw * 26; text: opt.r.v; color: opt.lit ? pal.bg : opt.r.on ? pal.okay : opt.r.dead ? pal.dim : pal.bright }
            T { x: m.cw * 40; width: parent.width - x; text: opt.r.d; color: opt.lit ? pal.bg : pal.dim }
            HoverHandler { id: oh; enabled: !opt.r.dead; cursorShape: Qt.PointingHandCursor }
            MouseArea {
              anchors.fill: parent; enabled: !opt.r.dead
              onClicked: { m.page = m.cur.id; m.row = opt.index; m.act(opt.r) }
              onWheel: w => { if (opt.r.adj) opt.r.adj(w.angleDelta.y > 0 ? 1 : -1) }
            }
          }
        }
        T { visible: m.rows.length === 0; text: " empty"; color: pal.dim }
      }
    }

    // журнал и приглашение
    Item {
      id: foot
      anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: m.cw * 2; rightMargin: m.cw * 2; bottomMargin: 6 }
      height: m.rh * (m.calm ? m.log.length ? 2 : 1 : 4) + 4
      Rectangle { width: parent.width; height: 1; color: pal.line }
      Column {
        anchors { bottom: prompt.top; left: parent.left; right: parent.right }
        Repeater {
          model: m.calm ? m.log.slice(-1) : m.log
          Row {
            required property var modelData
            T { text: "[" + modelData[0] + "] "; color: modelData[0] === "+" ? pal.okay : modelData[0] === "-" ? pal.alert : pal.accent }
            T { width: foot.width - m.cw * 4; text: modelData[1]; color: pal.fg }
          }
        }
      }
      Row {
        id: prompt
        anchors.bottom: parent.bottom
        T { text: "hex"; font.underline: true }
        T { text: m.page === "" ? "" : " " + m.cur.group + "("; }
        T { visible: m.page !== ""; text: m.cur.path; color: pal.alert; font.bold: true }
        T { text: m.page === "" ? " > " : ") > " }
        T { text: m.line; color: pal.bright }
        Rectangle { width: m.cw; height: m.rh - 6; y: 3; color: pal.alpha(pal.accent, 0.75) }
        T { text: m.ghost; color: pal.dim }
      }
      T {
        visible: m.line === ""
        anchors { right: parent.right; bottom: parent.bottom }
        text: m.calm ? "? help" : m.page === "" ? "j/k module  enter use  or type: set volume 40" : "enter change  h/l adjust  esc back  ? help"
        color: pal.dim
      }
    }
  }
}
