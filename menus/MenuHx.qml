import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import ".." as Parts

// Меню Super+M райса HEX — консоль в духе msfconsole: слева дерево модулей с живым состоянием, справа «Module options»
// выбранного (имя, значение, что делает), внизу журнал и приглашение «hex auxiliary(network/wifi) > ».
// Два способа сразу: стрелки / hjkl и Enter, как в других меню, — или печатать: любая другая буква начинает команду.
//   use network/wifi · set volume 40 · set dnd on · open telegram · menu telegram · run · back · search blue · man volume · exit;  Tab — дополнить, ↑ — история.
// Имена можно сокращать, set работает из любого места. wifi, bluetooth и звук — общий SectionBody (списки, пароли, DNS).
// Модуль: { id, group, path, info, value, sec — раздел SectionBody, opts() — настройки, go() — что делает run }.
// Настройка: { n, v, d — описание, act() — Enter, adj(±1) — ←→, set(строка) → ошибка или "", vals — варианты для Tab,
//   accept — что принимает set, для справки }. Широкая строка (wide: true): v во всю ширину, d — метка справа, more() — →.
// Трей: → открывает меню программы прямо здесь, с вложенными. Уведомления: Enter — весь текст, → — к окну программы.
// Справка (? или man [модуль | настройка | команда]; «help» с буквы h не набрать — это «назад») — страница на месте настроек: клавиши, команды и всё о текущем модуле.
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
  // подсветка клавиатуры: [сейчас, всего ступеней]
  property var keylight: [0, 0]
  Process {
    id: keyProbe
    command: ["sh", "-c", "for d in /sys/class/leds/*kbd_backlight; do cat \"$d/brightness\" \"$d/max_brightness\" 2>/dev/null; break; done"]
    stdout: StdioCollector { onStreamFinished: { var l = text.trim().split("\n").map(Number); m.keylight = l.length > 1 && l[1] > 0 ? l : [0, 0] } }
  }
  function setKeylight(n) { keylight = [n, keylight[1]]; run(["brightnessctl", "-q", "-d", "*kbd_backlight", "set", String(n)]) }
  property string lan: ""
  Process {
    id: lanProbe
    command: ["sh", "-c", "ip -4 -o addr show scope global 2>/dev/null | awk '$2 ~ /^(en|eth|wl|ww|usb)/ {split($4, a, \"/\"); print a[1]; exit}'"]
    stdout: StdioCollector { onStreamFinished: m.lan = text.trim() }
  }

  // ── трей: меню программ прямо в консоли ──
  property var trayItem: null
  property var stack: []           // [{ opener, title }] — открытые вложенные меню
  QsMenuOpener { id: rootMenu; menu: m.trayItem ? m.trayItem.menu : null }
  Component { id: subMenu; QsMenuOpener {} }
  function trayName(it) { return String(it.title || it.tooltipTitle || it.id) }
  function dropStack() { var l = stack; stack = []; for (var i = l.length - 1; i >= 0; i--) l[i].opener.destroy() }
  function openTray(it) {
    if (!it.hasMenu) { say("-", trayName(it) + " has no menu"); return }
    var i = mods.findIndex(x => x.id === "tray")
    if (page !== "tray") use(i)
    dropStack(); trayItem = it; row = 0
  }
  function startTray(it) { if (it.onlyMenu) openTray(it); else { close(); it.activate() } }
  function deeper(e) { var o = subMenu.createObject(m, { menu: e }); if (o) { stack = stack.concat([{ opener: o, title: String(e.text || "") }]); row = 0 } }
  function findTray(q) { var all = SystemTray.items.values, hit = match(all.map(trayName), q); return hit ? all.find(it => trayName(it) === hit) : null }
  function trayRows() {
    if (!trayItem) {
      var all = SystemTray.items.values
      return all.length ? all.map(it => ({ n: "", wide: true, v: trayName(it), d: it.hasMenu ? "menu >" : "", hot: it.status === Status.NeedsAttention, act: () => startTray(it), more: it.hasMenu ? () => openTray(it) : null })) : []
    }
    var kids = (stack.length ? stack[stack.length - 1].opener : rootMenu).children, out = []
    var list = kids && kids.values ? kids.values : []
    list.forEach(e => {
      if (e.isSeparator) return
      // первая строка многих меню — имя самой программы
      if (!stack.length && !out.length && e.hasChildren && String(e.text).toLowerCase() === trayName(trayItem).toLowerCase()) return
      var on = e.checkState === Qt.Checked, box = e.buttonType === QsMenuButtonType.CheckBox, dot = e.buttonType === QsMenuButtonType.RadioButton
      out.push({ n: "", wide: true, dead: !e.enabled, d: e.hasChildren ? ">" : "",
        v: (box ? on ? "[x] " : "[ ] " : dot ? on ? "(x) " : "( ) " : "") + String(e.text || "").replace(/_(?=\S)/, ""),
        act: () => { if (e.hasChildren) deeper(e); else { e.triggered(); close() } }, more: e.hasChildren ? () => deeper(e) : null })
    })
    var path = [trayName(trayItem)].concat(stack.map(x => x.title)).join(" > ")
    return [{ head: true, dead: true, n: "", wide: true, v: path, d: "< back" }].concat(out.length ? out : [{ dead: true, n: "", wide: true, v: "empty menu", d: "" }])
  }

  // ── уведомления: журнал на диске ──
  property var msgs: []
  property int opened: -1
  property bool armed: false       // «clear» ждёт второго Enter
  Process {
    id: msgProc
    command: ["bash", "-c", "cd ~/.local/state/omarchy/notifications/history 2>/dev/null || exit 0; command ls -t -- *.json 2>/dev/null | head -n 40 | xargs -r -d '\\n' jq -c '{app, summary, body, timestamp, urgency}' 2>/dev/null"]
    stdout: StdioCollector {
      onStreamFinished: {
        var out = []
        text.split("\n").forEach(l => { if (l) try { out.push(JSON.parse(l)) } catch (e) {} })
        m.msgs = out.sort((a, b) => Number(b.timestamp) - Number(a.timestamp))
      }
    }
  }
  function winOf(app) {
    var plain = x => String(x || "").toLowerCase().replace(/[^a-z0-9а-я]/g, ""), a = plain(app)
    return a === "" ? null : Hyprland.toplevels.values.find(t => {
      var c = plain((t.wayland && t.wayland.appId) || (t.lastIpcObject && t.lastIpcObject.class))
      return c !== "" && (c.indexOf(a) !== -1 || a.indexOf(c) !== -1)
    }) || null
  }
  // к окну — когда меню уже отдало клавиатуру, иначе фокус вернётся к прежнему
  function jump(w) {
    close()
    run(["sh", "-c", "sleep 0.25; hyprctl eval \"$1\"", "sh", "hl.dispatch(hl.dsp.focus({ window = 'address:0x" + String(w.address).replace(/^0x/, "") + "' }))"])
  }
  function wrap(t, n) {
    var out = []
    String(t).split("\n").forEach(l => {
      var cur = ""
      l.split(/\s+/).forEach(x => {
        while (x.length > n) { if (cur) { out.push(cur); cur = "" } out.push(x.slice(0, n)); x = x.slice(n) }
        if (cur && cur.length + x.length + 1 > n) { out.push(cur); cur = x } else cur = cur ? cur + " " + x : x
      })
      if (cur) out.push(cur)
    })
    return out
  }
  function msgRows() {
    var out = [], today = new Date().toDateString()
    msgs.forEach((n, i) => {
      var d = new Date(Number(n.timestamp)), w = winOf(n.app)
      out.push({ n: "", wide: true, hot: n.urgency >= 2, d: w ? "window >" : "",
        v: (n.urgency >= 2 ? "[!] " : n.urgency < 1 ? "[*] " : "[+] ") + Qt.formatDateTime(d, d.toDateString() === today ? "HH:mm" : "dd.MM") + "  " + ((n.app ? n.app + ": " : "") + (n.summary || n.body)).replace(/\s+/g, " "),
        act: () => { opened = opened === i ? -1 : i }, more: w ? () => jump(w) : null })
      if (opened === i) wrap([n.summary, String(n.body || "").replace(/<[^>]+>/g, "")].filter(x => x).join("\n"), Math.max(20, Math.floor(pane.width / cw) - 6))
        .slice(0, 14).forEach(l => out.push({ dead: true, n: "", wide: true, v: "    " + l, d: "" }))
    })
    return out
  }
  function clearLog() {
    if (!armed) { armed = true; say("*", "clear the whole log? enter again"); return }
    armed = false; msgs = []; shell("notifications", "clear"); say("+", "log cleared")
  }
  onRowChanged: armed = false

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
      opts: () => { var ts = vpn.tailscale || {}, x = vpn.v2rayn || {}, icon = SystemTray.items.values.find(i => /v2rayn/i.test(i.id + i.title))
        return [info("EXIT", vpn.active ? String(vpn.place || vpn.country || vpn.label || vpn.active) : "none, your own address", "exit point"),
          ts.present ? flag("TAILSCALE", !!ts.up, ts.exit ? "exit node " + (ts.city || ts.name) : "no exit node", () => { run(["omarchy-wired-vpn", "tailscale"]); soon.restart() }) : info("TAILSCALE", "absent", "not installed"),
          icon ? { n: "V2RAYN", v: x.up ? x.name || "up" : "down", d: "enter: its menu", act: () => openTray(icon), more: () => openTray(icon) }
            : info("V2RAYN", x.present ? (x.up ? x.name || "up" : "down") : "absent", "not running"),
          lan ? { n: "ADDRESS", v: lan, d: "enter: copy", act: () => { run(["wl-copy", lan]); say("+", "copied " + lan) } } : info("ADDRESS", "none", "no local network"),
          { n: "RECHECK", v: "run", d: "check the exit again", act: () => { probe(); say("*", "probing the exit") } }] },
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
        flag("NIGHT", st.night, "warm colours", () => st.toggleNight()), flag("READING", st.reading, "reading mode", () => st.toggleReading())]
        .concat(keylight[1] > 0 ? [Object.assign(pick("KEYLIGHT", keyNames[Math.min(keylight[0], keyNames.length - 1)], keyNames, "keyboard backlight", v => setKeylight(keyNames.indexOf(v))))] : [],
        [{ n: "SHOT", v: "run", d: "screenshot of a region", act: () => { close(); later("omarchy-capture-screenshot") } },
        { n: "TEXT", v: "run", d: "copy text from the screen", act: () => { close(); later("omarchy-capture-text") } }]),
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
          pick("WALL", String(pal.opt.wall || "empty"), ["empty", "always", "ac", "empty-ac", "off"], "when the wallpaper moves", v => save({ wall: v })),
          flag("MASK", pal.opt.mask !== false, "hide outside addresses", () => save({ mask: pal.opt.mask === false }))] },
      go: () => { step(1); return "next profile" } },
    { id: "alerts", group: "post", path: "session/alerts", info: "notifications",
      value: !st ? "" : st.dnd ? "dnd" : st.notes.length + " new", bad: !!st && st.dnd,
      opts: () => [flag("DND", st.dnd, "do not disturb", () => st.toggleDnd()),
        { n: "REPLAY", v: "run", d: "recent ones on screen", act: () => { close(); shell("notifications", "showHistory") } },
        { n: "DISMISS", v: "run", d: "hide those on screen", act: () => { shell("notifications", "dismissAll"); say("+", "dismissed") } },
        { n: "CLEAR", v: String(msgs.length), d: "delete the log; enter twice", act: () => clearLog() }]
        .concat(msgs.length ? [{ head: true, dead: true, n: "", wide: true, v: "log", d: "" }] : [], msgRows()),
      go: () => { close(); shell("notifications", "showHistory"); return "" } },
    { id: "clock", group: "post", path: "session/clock", info: "timer and alarm",
      value: Number(timer.timerEnd) > 0 ? "timer" : timer.alarmOn ? String(timer.alarm) : "idle",
      opts: () => [{ n: "TIMER", v: Number(timer.timerEnd) > 0 ? "until " + Qt.formatTime(new Date(Number(timer.timerEnd)), "HH:mm") : "off", d: "minutes; enter: 25 or stop", vals: ["off", "5", "10", "25", "45"], accept: "minutes, off",
          act: () => Number(timer.timerEnd) > 0 ? shell("widgets", "timerCancel") : shell("widgets", "timerStart", "25"),
          set: s => { if (s === "off") { shell("widgets", "timerCancel"); return "" } if (!/^\d{1,4}$/.test(s) || !Number(s)) return "expected minutes"; shell("widgets", "timerStart", s); return "" } },
        { n: "ALARM", v: String(timer.alarm || "07:00") + (timer.alarmOn ? "" : " off"), on: !!timer.alarmOn, d: "hh:mm; enter: on or off", vals: ["off"], accept: "hh:mm, off", act: () => shell("widgets", "alarmToggle"),
          set: s => { if (s === "off") { if (timer.alarmOn) shell("widgets", "alarmToggle"); return "" }
            if (!/^([01]?\d|2[0-3]):[0-5]\d$/.test(s)) return "expected hh:mm"; shell("widgets", "alarmSet", s); return "" } },
        { n: "DASHBOARD", v: "open", d: "calendar and weather", act: () => { close(); host.dashboardOpen = true } }],
      go: () => { shell("widgets", "timerStart", "25"); return "timer started, 25 min" } },
    { id: "tray", group: "post", path: "session/tray", info: "programs in the background",
      value: String(SystemTray.items.values.length),
      opts: () => trayRows(),
      go: () => SystemTray.items.values.length + " programs" },
    { id: "power", group: "post", path: "session/power", info: "battery, sleep and the way out",
      value: hasBat ? pct(battery.percentage) : "ac", bad: hasBat && battery.percentage < 0.15,
      opts: () => [info("BATTERY", hasBat ? gauge(battery.percentage) : "none", !hasBat ? "on mains" : battery.state === UPowerDeviceState.Charging ? "charging" : Math.abs(battery.changeRate).toFixed(1) + " W"),
      ].concat(hasBat ? [info(battery.state === UPowerDeviceState.Charging ? "FULL IN" : "LEFT", span(battery.state === UPowerDeviceState.Charging ? battery.timeToFull : battery.timeToEmpty), battery.energy.toFixed(1) + " of " + battery.energyCapacity.toFixed(1) + " Wh")] : [], [
        st.profile ? { n: "POLICY", v: st.profile, d: "enter: next power profile", act: () => st.cycleProfile() } : info("POLICY", tlp.mode || "-", tlp.limit ? "tlp, charge limit " + tlp.limit + "%" : "tlp"),
        flag("AWAKE", st.caffeine, "never sleep", () => st.toggleCaffeine()),
        { n: "LOCK", v: "run", d: "lock the screen", act: () => { close(); run(["omarchy-system-lock"]) } },
        { n: "POWERMENU", v: "open", d: "shut down, reboot, log out", act: () => { close(); host.powerOpen = true } }]),
      go: () => { close(); host.powerOpen = true; return "" } }
  ]
  readonly property var keyNames: keylight[1] === 2 ? ["off", "low", "high"] : Array.from({ length: keylight[1] + 1 }, (x, i) => i ? String(i) : "off")
  function span(sec) { return sec > 0 ? Math.floor(sec / 3600) + ":" + String(Math.floor(sec / 60) % 60).padStart(2, "0") : "-" }
  function later(cmd) { run(["sh", "-c", "sleep 0.4; exec " + cmd]) }   // только свои команды, без ввода
  readonly property var runs: ({ wifi: "scan for networks", bt: "scan for devices", vpn: "check the exit again", audio: "mute or unmute the output", display: "night light on or off",
    hex: "next profile", alerts: "show the recent ones on screen", clock: "timer for 25 minutes", tray: "count the programs", power: "power menu" })
  function step(d) { run(["/usr/bin/python3", "-I", home + "/.config/omarchy/plugins/kamradsmeshnyavy.customizer/scripts/rice-profile.py", d > 0 ? "next" : "prev"]); again.restart() }
  Timer { id: again; interval: 1800; onTriggered: if (!profileProbe.running) profileProbe.running = true }

  property int sel: 0
  property int row: 0
  readonly property var cur: mods[Math.max(0, Math.min(mods.length - 1, sel))]
  readonly property var rows: !st || !md ? [] : helping ? helpRows(topic) : cur.sec ? [] : cur.opts()
  // список сменился под курсором (меню трея догрузилось, уведомление свернулось) — курсор на живой строке
  onRowsChanged: Qt.callLater(settle)
  function settle() {
    if (helping || !rows.length || (rows[row] && !rows[row].dead)) return
    for (var d = 1; d < rows.length; d++) {
      if (rows[row + d] && !rows[row + d].dead) { row += d; return }
      if (rows[row - d] && !rows[row - d].dead) { row -= d; return }
    }
  }
  onOpenChanged: {
    helping = false; dropStack(); trayItem = null; opened = -1; armed = false
    if (open) { line = ""; row = 0; log = []; probe(); keyProbe.running = true; lanProbe.running = true; msgProc.running = true; if (!profileProbe.running) profileProbe.running = true; timerFile.reload() }
    else { page = ""; line = "" }
  }
  onSelChanged: { row = 0; helping = false; dropStack(); trayItem = null; opened = -1 }
  function use(i) { helping = false; sel = i; row = 0; page = mods[i].id; if (rows.length && rows[0].dead) row = Math.max(0, rows.findIndex(r => !r.dead)) }
  function section(name) {
    var i = mods.findIndex(x => x.id === (({ bluetooth: "bt", calendar: "clock", notifications: "alerts" })[name] || name))
    if (i >= 0) use(i)
  }
  function moveRow(d) { for (var i = row + d; i >= 0 && i < rows.length; i += d) if (!rows[i].dead) { row = i; return } }
  function act(r) { if (r && r.act) r.act() }
  // шаг назад внутри раздела: справка → меню программы → раскрытое уведомление
  function inner() {
    if (helping) { helping = false; row = 0; return true }
    if (page === "tray" && trayItem) {
      if (stack.length) { var l = stack.slice(), last = l.pop(); stack = l; last.opener.destroy() } else trayItem = null
      row = 0
      return true
    }
    if (page === "alerts" && opened >= 0) { opened = -1; return true }
    return false
  }

  // ── справка ──
  property bool helping: false
  property string topic: ""        // "" — всё о текущем разделе, иначе модуль, настройка или команда
  readonly property var verbHelp: [
    ["use", "use <module>", "open a module: use wifi"],
    ["set", "set <option> <value>", "from anywhere: set volume 40"],
    ["run", "run", "main action of the open module"],
    ["open", "open <program>", "a program from the tray"],
    ["menu", "menu <program>", "its tray menu, right here"],
    ["search", "search <word>", "find a module"],
    ["show", "show modules", "list the modules"],
    ["back", "back", "to the list of modules"],
    ["man", "man <word>", "help on a module, option, command"],
    ["exit", "exit", "close the console"]]
  function accepts(o) { return o.accept || (o.vals && o.vals.length && o.vals.length < 9 ? o.vals.join(", ") : o.vals && o.vals.length ? "a name, tab completes" : "0-100, +5, -5") }
  function optHelp(o) { return { n: o.n, v: String(o.d || "").replace(/^enter: /, "") + (o.set ? "  (" + accepts(o) + ")" : "") } }
  function helpRows(t) {
    var head = x => ({ head: true, dead: true, n: "", wide: true, v: x, d: "" }), line = (a, b, wide) => ({ dead: true, help: wide ? 22 : 13, n: a, v: b, d: "" })
    var modHelp = x => [head(x.path + " - " + x.info)].concat(x.opts().filter(o => o.n && !o.head).map(o => { var h = optHelp(o); return line(h.n, h.v) }), [line("run", runs[x.id])])
    var out = []
    if (t !== "") {
      var v = verbHelp.find(x => x[0] === t), o = findOpt(t), i = findMod(t)
      if (v) return [head(v[1]), line("", v[2])].concat(v[0] === "set" ? [head("options")].concat(allOpts().map(x => line(x.o.n, accepts(x.o) + "  now " + x.o.v))) : v[0] === "use" ? [head("modules")].concat(mods.map(x => line(x.path.split("/").pop(), x.info))) : [])
      if (o) return [head(o.o.n + " - " + o.mod.path), line("", o.o.d), line("now", String(o.o.v)), line("accepts", accepts(o.o)), line("example", "set " + o.o.n.toLowerCase() + " " + ((o.o.vals || [])[0] || "40"))]
      if (i >= 0) return modHelp(mods[i])
    }
    if (page !== "") out = modHelp(cur)
    if (page === "tray") out = out.concat([line("enter", "open the program or press the menu item"), line("l", "menu of the program, h goes back")])
    if (page === "alerts") out = out.concat([line("enter", "read the whole message"), line("l", "go to the window of the program")])
    return out.concat([head("keys"), line("j k", "move, also arrows and tab"), line("enter", "open a module, change an option"), line("h l", "change a value; h goes back"), line("esc", "back, then close"),
      line("/", "search"), line("?", "this page"), line("letters", "start a command, except h j k l"), line("tab", "complete it"), line("up", "previous commands"),
      head("commands, can be shortened")], verbHelp.map(x => line(x[1], x[2], true)))
  }

  // ── консоль ──
  property string line: ""
  property var hist: []
  property int back_: 0
  property var log: []             // [[значок, текст]] — последние строки ответа
  function say(mark, s) { log = log.concat([[mark, s]]).slice(-3) }
  readonly property var verbs: ["use", "set", "run", "open", "menu", "back", "show", "search", "man", "exit"]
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
    if (p[1] === "open" || p[1] === "menu") return begins(SystemTray.items.values.map(trayName), p[2], p[1] + " ")
    if (p[1] === "man") return begins(mods.map(x => x.path.split("/").pop()).concat(allOpts().map(x => x.o.n.toLowerCase()), verbs), p[2], "man ")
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
    verb = ({ "?": "man", help: "man", quit: "exit", exploit: "run", options: "show", info: "show" })[verb] || verbs.find(v => v === verb) || verbs.find(v => v.indexOf(verb) === 0) || ""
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
    else if (verb === "back") { if (!inner()) page = "" }
    else if (verb === "exit") close()
    else if (verb === "show") { if (/^m/.test(arg)) say("*", mods.map(x => x.path).join("  ")); else if (page === "") use(sel) }
    else if (verb === "search") {
      var f = mods.filter(x => (full(x) + " " + x.info).toLowerCase().indexOf(arg.toLowerCase()) !== -1)
      if (f.length) sel = mods.indexOf(f[0])
      say(f.length ? "+" : "-", f.length ? f.map(x => x.path).join("  ") : "nothing about " + arg)
    } else if (verb === "open" || verb === "menu") {
      var it = arg ? findTray(arg) || findTray(lat(arg)) : null
      if (!it) say("-", arg ? "not in the tray: " + arg : verb + " what? programs: " + SystemTray.items.values.map(trayName).join(", "))
      else if (verb === "open") startTray(it); else openTray(it)
    } else if (verb === "man") {
      var a = lat(arg).toLowerCase()
      if (a !== "" && !verbHelp.some(x => x[0] === a) && !findOpt(a) && findMod(a) < 0) { say("-", "no help about " + arg); return }
      topic = a; row = 0; helping = true
    }
    else say("-", "unknown command: " + p[1])
  }

  function keys(e) {
    var k = e.key, ctrl = (e.modifiers & Qt.ControlModifier) !== 0, enter = k === Qt.Key_Return || k === Qt.Key_Enter
    if (line !== "") {
      if (enter) { var s = line; line = ""; back_ = 0; exec(s) }
      else if (k === Qt.Key_Escape || (ctrl && (k === Qt.Key_U || k === Qt.Key_C))) { line = ""; back_ = 0 }
      else if (k === Qt.Key_Backspace) line = ctrl ? line.replace(/\S*\s*$/, "") : line.slice(0, -1)
      else if (ctrl && k === Qt.Key_W) line = line.replace(/\S*\s*$/, "")
      else if (k === Qt.Key_Tab || (k === Qt.Key_Right && ghost !== "")) { var c = complete(line)[0]; if (c) line = c + (verbs.indexOf(c) !== -1 && /^(use|set|search|show|open|menu|man)$/.test(c) || /^set \S+$/.test(c) ? " " : "") }
      else if (k === Qt.Key_Up) recall(1)
      else if (k === Qt.Key_Down) recall(-1)
      else if (e.text && e.text >= " " && !ctrl) line += e.text
      return true
    }
    // строка пуста: движение — как в других меню, остальные буквы начинают команду
    if (e.text && e.text > " " && !ctrl && !(e.modifiers & (Qt.AltModifier | Qt.MetaModifier)) && [Qt.Key_H, Qt.Key_J, Qt.Key_K, Qt.Key_L].indexOf(k) === -1 && !enter && k !== Qt.Key_Escape && k !== Qt.Key_Backspace && k !== Qt.Key_Delete) {
      if (e.text === "?") { if (helping) inner(); else { topic = ""; row = 0; helping = true } } else line = e.text === "/" ? "search " : e.text === ":" ? "" : e.text
      return true
    }
    var down = k === Qt.Key_J || k === Qt.Key_Down, up = k === Qt.Key_K || k === Qt.Key_Up, right = k === Qt.Key_L || k === Qt.Key_Right, left = k === Qt.Key_H || k === Qt.Key_Left
    if (helping) {
      if (down) list.roll(1); else if (up) list.roll(-1)
      else if (k === Qt.Key_PageDown || k === Qt.Key_Space) list.roll(8); else if (k === Qt.Key_PageUp) list.roll(-8)
      else inner()
      return true
    }
    if ((k === Qt.Key_Escape || k === Qt.Key_Backspace) && inner()) return true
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
    if (left && !(r && r.adj)) { if (!inner()) page = ""; return true }
    if (left || right) { if (r && r.adj) r.adj(left ? -1 : 1); else if (r && r.more) r.more(); else if (right) act(r); return true }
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
      Parts.HxDecode { visible: !m.calm; pal: m.look; key: m.sel; shown: m.open; height: m.rh; value: m.helping ? "Help" + (m.topic ? " (" + m.topic + ")" : "") + ":" : "Module options (" + m.full(m.cur) + "):"; color: pal.bright }
      readonly property int off: m.calm ? 0 : m.rh * 2 + 8
      T { visible: !m.calm; y: m.rh; width: parent.width; text: m.helping ? "esc or ? closes it, j / k scroll" : m.cur.info; color: pal.dim }
      SectionBody {
        id: sbody
        visible: !!m.cur.sec && !m.helping
        y: pane.off; width: parent.width; height: parent.height - y
        md: m.md; page: m.open && m.cur.sec ? m.cur.sec : ""
        ink: pal.fg; dim: pal.dim; line: pal.line; hoverFill: pal.panel; litFill: pal.accent; litInk: pal.bg; field: pal.panel
        radius: 0; font: pal.font; size: pal.size; rowH: m.rh + 3
        textOn: "[x] "; textOff: "[ ] "; bar: "pipes"
      }
      Column {
        visible: !m.cur.sec || m.helping
        y: pane.off; width: parent.width
        Row {
          id: names
          visible: !m.calm && !m.helping && m.cur.id !== "tray"
          T { width: m.cw * 13; text: " Name"; color: pal.accent2 }
          T { width: m.cw * 27; text: "Current setting"; color: pal.accent2 }
          T { text: "Description"; color: pal.accent2 }
        }
        Row {
          visible: names.visible
          T { width: m.cw * 13; height: m.rh - 6; text: " ----"; color: pal.line }
          T { width: m.cw * 27; height: m.rh - 6; text: "---------------"; color: pal.line }
          T { height: m.rh - 6; text: "-----------"; color: pal.line }
        }
        ListView {
          id: list
          width: parent.width; height: Math.max(m.rh, Math.floor((pane.height - pane.off - (names.visible ? m.rh * 2 - 6 : 0)) / m.rh) * m.rh)
          clip: true; interactive: false
          function roll(n) { contentY = Math.max(0, Math.min(Math.max(0, contentHeight - height), contentY + n * m.rh)) }
          // первая живая строка — вместе с заголовком над ней
          function show() { if (m.helping || m.row <= 1) contentY = 0; else positionViewAtIndex(m.row, ListView.Contain) }
          Connections { target: m; function onRowChanged() { Qt.callLater(list.show) } function onHelpingChanged() { Qt.callLater(list.show) } function onTrayItemChanged() { Qt.callLater(list.show) } }
          model: m.rows.length
          delegate: Rectangle {
            id: opt
            required property int index
            readonly property var r: m.rows[index] || ({ n: "", v: "", d: "" })
            readonly property bool lit: m.page !== "" && index === m.row && !r.dead
            // у команд в справке первый столбец шире
            readonly property int note: Math.round(m.cw * (m.calm ? 31 : 40))
            readonly property int col: Math.round(m.cw * (r.help || 13))
            width: list.width; height: m.rh
            color: lit ? pal.accent : oh.hovered && !r.dead ? pal.panel : "transparent"
            T { visible: !opt.r.wide; width: opt.col; text: " " + opt.r.n; color: opt.lit ? pal.bg : opt.r.help ? pal.accent : pal.fg }
            T {
              x: opt.r.wide ? m.cw : opt.col; width: opt.r.wide ? parent.width - m.cw * 2 - (tag.text ? tag.implicitWidth + m.cw * 2 : 0) : opt.r.help ? parent.width - x : opt.note - m.cw * 14
              text: opt.r.v
              color: opt.lit ? pal.bg : opt.r.head ? pal.accent2 : opt.r.hot ? pal.alert : opt.r.on ? pal.okay : opt.r.help ? pal.fg : opt.r.dead ? pal.dim : opt.r.wide ? pal.fg : pal.bright
            }
            T { id: tag; visible: !!opt.r.wide; anchors { right: parent.right; rightMargin: m.cw } text: opt.r.wide ? opt.r.d : ""; color: opt.lit ? pal.bg : pal.dim }
            T { visible: !opt.r.wide; x: opt.note; width: parent.width - x; text: opt.r.d; color: opt.lit ? pal.bg : pal.dim }
            HoverHandler { id: oh; enabled: !opt.r.dead; cursorShape: Qt.PointingHandCursor }
            MouseArea {
              anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton
              onClicked: e => {
                if (opt.r.head && m.trayItem) { m.inner(); return }
                if (opt.r.dead) return
                m.page = m.cur.id; m.row = opt.index
                if (e.button === Qt.RightButton && opt.r.more) opt.r.more(); else m.act(opt.r)
              }
              onWheel: w => { if (opt.r.adj) opt.r.adj(w.angleDelta.y > 0 ? 1 : -1); else list.roll(w.angleDelta.y > 0 ? -2 : 2) }
            }
          }
        }
        T { visible: m.rows.length === 0; y: 0; text: " empty"; color: pal.dim }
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
