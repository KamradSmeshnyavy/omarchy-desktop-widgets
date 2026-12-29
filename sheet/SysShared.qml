pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Pipewire
import "sys-ru.js" as Ru

// Системные страницы панели настроек: звук, сеть, Bluetooth, экран, питание, уведомления, программы, клавиши, о системе — то, что есть в настройках Caelestia, но строками:
// каждое действие — строка, до которой доходят стрелками, поэтому мышь не нужна нигде. Облик рисует строки сам (SheetNd).
// Ничего не опрашивается, пока страница не открыта: облик пишет её имя в page и очищает при закрытии.
//
//   rows(id) → [{ k, id, t, hint, … }]; k: head | info (val; read — на неё можно встать: длинный список листают стрелками) | toggle (on) | num (v, c, press) | pick (opts, cur) | radio (on) |
//              act (label) | link (on, val, more — раскрыт ли) | secret (поле пароля)
//   go — действие, open — раскрыть строку link (стрелка вправо)
//
// Двигатель — тот же, что у панелей Omarchy: Quickshell.Networking / Bluetooth / Pipewire и команды omarchy-*. Порядок сетей,
// причины отказа и ночной свет — по сервисам Caelestia для Omarchy (omacale, GPL-3.0).
Singleton {
  id: root
  readonly property var tabs: ["sound", "network", "bluetooth", "display", "power", "notices", "programs", "keys", "about"]
  property string page: ""
  property string opened: ""          // раскрытая строка
  signal seek(string id)              // поставить выбор на строку
  onPageChanged: { opened = ""; asking = ""; needle = ""; refresh(); if (page === "keys") keysRead.running = true; if (page === "programs") appsRead.running = true; if (page === "about" && !pending.running) pending.running = true }
  function run(argv) { Quickshell.execDetached(argv); later.restart() }
  Timer { id: later; interval: 900; onTriggered: root.refresh() }
  Timer { interval: 5000; repeat: true; running: root.page !== ""; onTriggered: root.refresh() }
  function refresh() {
    if (page === "sound") readAudio()
    else if (page === "network") { link.running = true; dnsRead.running = true }
    else if (page === "display") { monRead.running = true; textRead.running = true; nightRead.running = true }
    else if (page === "power") powerRead.running = true
    else if (page === "notices") noticeRead.running = true
    else if (page === "about") aboutRead.running = true
  }
  // необратимое — со второго нажатия
  property string sure: ""
  Timer { id: unsure; interval: 3000; onTriggered: root.sure = "" }
  function twice(id, t, label, f) { return { k: "act", id: id, t: t, label: sure === id ? "SURE?" : label, sub: true, go: () => { if (sure === id) { sure = ""; f() } else { sure = id; unsure.restart() } } } }
  function toggleOpen(id) { opened = opened === id ? "" : id }
  // подписи — на языке Customizer: ниже они английские, перевод подставляется в готовые строки (sheet/sys-ru.js)
  property bool ru: Qt.locale().name.indexOf("ru") === 0
  FileView {
    path: Quickshell.env("HOME") + "/.config/omarchy/customizer.json"; watchChanges: true; printErrors: false
    onFileChanged: reload()
    onLoaded: { try { var l = String(JSON.parse(text()).lang || ""); root.ru = (l || Qt.locale().name).indexOf("ru") === 0 } catch (e) {} }
  }
  function rows(id) { var l = raw(id); return ru ? l.map(Ru.line) : l }
  function raw(id) { return id === "sound" ? sound : id === "network" ? network : id === "bluetooth" ? bluetooth : id === "display" ? display : id === "power" ? power : id === "notices" ? notices : id === "programs" ? programs : id === "keys" ? keys : id === "about" ? about : [] }

  // ── звук ──────────────────────────────────────────────────────────────
  readonly property var sink: Pipewire.defaultAudioSink
  readonly property var source: Pipewire.defaultAudioSource
  readonly property var nodes: Pipewire.nodes.values
  property var plugged: ({})          // имя → подключено ли (о чём молчат — считаем подключённым)
  // снимки, а не живые списки: пересборка строк прямо из сигнала PipeWire может уронить Quickshell
  property var outs: []
  property var ins: []
  property var streams: []
  property var away: []
  function readAudio() { if (!plugs.running) plugs.running = true }
  function real(n) { return n && !n.isStream && n.audio && !/\.monitor$|^omarchy_speaker_tuning/.test(String(n.name)) }
  // звено обработки звука чужой программы (filter-chain) — не устройство; настройка динамиков Omarchy — наоборот, его лицо
  function filter(n) { return !!props(n)["node.link-group"] && !/omarchy|easyeffects/i.test(String(n.name)) }
  // свойства звуковых узлов приходят позже самих узлов, поэтому звенья отсеиваем при показе
  function pickable() { return outs.filter(n => n === sink || !filter(n)) }
  function snapshot() {
    var all = nodes.filter(real), has = n => plugged[String(n.name)] !== false, by = (a, b) => nameOf(a).localeCompare(nameOf(b))
    outs = all.filter(n => n.isSink && (has(n) || n === sink)).sort(by)
    ins = all.filter(n => !n.isSink && n.name !== "quickshell" && (has(n) || n === source)).sort(by)
    away = all.filter(n => !has(n) && n !== sink && n !== source)
    streams = nodes.filter(n => n && n.isStream && n.isSink && n.audio && n.name !== "omarchy-sound")
  }
  onNodesChanged: settle.restart()
  onSinkChanged: settle.restart()
  onSourceChanged: settle.restart()
  Timer { id: settle; interval: 90; onTriggered: root.snapshot() }
  Process {
    id: plugs
    command: ["sh", "-c", "omarchy-audio-sink-availability; omarchy-audio-sink-availability sources"]
    stdout: StdioCollector { onStreamFinished: { var o = {}; text.split("\n").forEach(l => { var p = l.trim().split("\t"); if (p.length > 1) o[p[0]] = p[1] !== "0" }); root.plugged = o; root.snapshot() } }
  }
  property bool listening: false       // микшер центра открыт: ему нужны списки и без страницы
  readonly property bool tuned: page === "sound" || listening
  onTunedChanged: if (tuned) readAudio()
  PwObjectTracker { objects: [root.sink, root.source].concat(root.tuned ? root.nodes.filter(n => n && n.audio) : []).filter(n => n) }
  function props(n) { return n && n.ready && n.properties ? n.properties : {} }
  function friendly(s) {
    return String(s || "").trim().replace(/^sof-soundwire\s+/i, "").replace(/^.+ HD Audio\s+(?=\S)/, "").replace(/\s+Output( \(Stereo\))?$/i, "").replace(/\s+Input$/i, "").replace(/\s+/g, " ")
  }
  function nameOf(n) { return n ? friendly(n.description || props(n)["node.description"]) || friendly(n.nickname) || String(n.name) : "—" }
  function appOf(n) { return String(props(n)["application.name"] || n.description || n.nickname || n.name || "?") }
  // своё предпочтение PipeWire помнит, но с неподключённого устройства сразу уходит — поэтому предлагаем только подключённые
  function useOut(n) { Pipewire.preferredDefaultAudioSink = n; Quickshell.execDetached(["omarchy-audio-output-set-default", String(n.id), String(n.name)]); settle.restart() }
  function useIn(n) { Pipewire.preferredDefaultAudioSource = n; Quickshell.execDetached(["omarchy-audio-input-set-default", String(n.id), String(n.name)]); settle.restart() }
  readonly property var percent: ({ min: 0, max: 100, step: 1, unit: " %" })
  function level(id, t, n, hint) {
    var a = n && n.audio
    return { k: "num", id: id, t: t, hint: hint || "", c: percent, v: a ? Math.round(a.volume * 100) : 0, off: a ? a.muted : true,
      go: x => { if (n && n.audio) { n.audio.muted = false; n.audio.volume = x / 100 } }, press: () => { if (n && n.audio) n.audio.muted = !n.audio.muted } }
  }
  function gone(isSink) { var l = away.filter(n => n.isSink === isSink).map(nameOf); return l.length ? [{ k: "info", id: "gone" + isSink, t: "Not plugged in", val: l.join(", ") }] : [] }
  readonly property var sound: {
    if (page !== "sound") return []
    var out = [{ k: "head", t: "Output" }, level("vol", "Volume", sink, "Enter mutes")]
    pickable().forEach(n => out.push({ k: "radio", id: "out:" + n.name, t: nameOf(n), on: n === sink, go: () => useOut(n) }))
    out = out.concat(gone(true), [{ k: "head", t: "Input" }, level("mic", "Microphone", source, "Enter mutes")])
    ins.forEach(n => out.push({ k: "radio", id: "in:" + n.name, t: nameOf(n), on: n === source, go: () => useIn(n) }))
    out = out.concat(gone(false), [{ k: "head", t: "Programs" }])
    // у звеньев обработки звука имени программы нет: их громкость трогать незачем
    var apps = streams.filter(n => !n.ready || props(n)["application.name"])
    apps.forEach(n => out.push(level("app:" + n.id, appOf(n), n)))
    if (!apps.length) out.push({ k: "info", id: "quiet", t: "Nothing is playing" })
    var s = sounds
    out.push({ k: "head", t: "Interface sounds" }, { k: "toggle", id: "ui", t: "Interface sounds", on: s.sounds !== false, go: x => putSound("sounds", x) })
    if (s.sounds !== false) {
      out.push({ k: "num", id: "uivol", t: "Their volume", c: percent, v: Math.round((s.soundVolume ?? 0.6) * 100), go: x => putSound("soundVolume", x / 100) })
      out.push({ k: "pick", id: "pack", t: "Sound pack", opts: [{ v: "theme", l: "theme" }].concat(packs.map(x => ({ v: x, l: x }))), cur: String(s.soundPack || "theme"), go: x => { putSound("soundPack", x); hear.restart() } })
      out.push({ k: "toggle", id: "uiwin", t: "Windows and workspaces", hint: "a sound when a window opens or closes", on: s.windowSounds === true, go: x => putSound("windowSounds", x) })
    }
    return out
  }

  // ── сеть ──────────────────────────────────────────────────────────────
  readonly property bool nm: Networking.backend === NetworkBackendType.NetworkManager
  readonly property var wifi: device(DeviceType.Wifi)
  readonly property var wired: device(DeviceType.Wired)
  readonly property var nets: wifi && wifi.networks ? wifi.networks.values : []
  function device(type) { var l = (Networking.devices ? Networking.devices.values : []).filter(d => d && d.type === type); return l.find(d => d.connected) || l[0] || null }
  readonly property bool scan: page === "network" && Networking.wifiEnabled
  // привязкой, а не по событию: когда панель открывают сразу на этой странице, карта Wi-Fi появляется позже
  Binding { target: root.wifi; when: root.wifi !== null; property: "scannerEnabled"; value: root.scan }
  property var info: ({})             // адрес — самой карты Wi-Fi: через VPN общий маршрут показал бы туннель
  Process {
    id: link
    command: ["sh", "-c", "nmcli -t -g IP4.ADDRESS,IP4.GATEWAY device show \"$1\" | sed '1s/^/ip\\t/;2s/^/gateway\\t/'; nmcli -t -f ACTIVE,FREQ,RATE device wifi list --rescan no ifname \"$1\" | sed -n 's/^yes:\\([0-9]*\\) MHz:\\(.*\\)$/freq\\t\\1\\nbitrate\\t\\2/p'", "link", root.wifi ? root.wifi.name : ""]
    stdout: StdioCollector { onStreamFinished: { var o = {}; text.split("\n").forEach(l => { var i = l.indexOf("\t"); if (i > 0) o[l.slice(0, i)] = l.slice(i + 1).trim() }); root.info = o } }
  }
  property string dns: ""
  Process { id: dnsRead; command: ["omarchy-dns"]; stdout: StdioCollector { onStreamFinished: root.dns = text.trim().split("\n")[0] || "" } }

  property string busy: ""            // имя сети, с которой что-то делаем
  property string doing: ""           // connect | disconnect | forget
  property string asking: ""          // сеть, для которой ждём пароль
  property string failed: ""
  property string why: ""
  function isOpen(s) { return s === WifiSecurityType.Open || s === WifiSecurityType.Owe }
  function isWork(s) { return s === WifiSecurityType.WpaEap || s === WifiSecurityType.Wpa2Eap || s === WifiSecurityType.Wpa3SuiteB192 }
  function lock(s) { return isOpen(s) ? "open" : isWork(s) ? "enterprise" : s === WifiSecurityType.Sae ? "WPA3" : s === WifiSecurityType.Wpa2Psk ? "WPA2" : s === WifiSecurityType.WpaPsk ? "WPA" : s === WifiSecurityType.StaticWep || s === WifiSecurityType.DynamicWep ? "WEP" : "locked" }
  function start(what, n, f) { if (busy !== "") return; busy = n.name; doing = what; failed = ""; why = ""; giveUp.restart(); f() }
  function finish() { giveUp.stop(); if (doing === "connect") asking = ""; busy = ""; doing = ""; later.restart() }
  Timer { id: giveUp; interval: 25000; onTriggered: { root.failed = root.busy; root.why = "timed out"; root.busy = ""; root.doing = "" } }
  Instantiator {
    model: root.page === "network" ? root.nets : []
    delegate: Connections {
      required property var modelData
      target: modelData
      function check() { if (root.busy === modelData.name && (root.doing === "connect" ? modelData.connected : root.doing === "disconnect" ? !modelData.connected && !modelData.stateChanging : !modelData.known && !modelData.stateChanging)) root.finish() }
      function onConnectedChanged() { check() }
      function onKnownChanged() { check() }
      function onStateChangingChanged() { check() }
      function onConnectionFailed(r) {
        var key = !root.isOpen(modelData.security), bad = key && (r === ConnectionFailReason.NoSecrets || r === ConnectionFailReason.WifiAuthTimeout)
        root.failed = modelData.name; root.why = bad ? (r === ConnectionFailReason.NoSecrets ? "password required" : "wrong password") : r === ConnectionFailReason.WifiNetworkLost ? "network lost" : "could not connect"
        if (root.busy === modelData.name) { giveUp.stop(); root.busy = ""; root.doing = ""; if (bad) root.ask(modelData.name) }
      }
    }
  }
  function ask(name) { asking = name; seek("key:" + name) }
  function join(n) {
    if (n.connected) return toggleOpen("net:" + n.name)
    if (n.known || isOpen(n.security)) start("connect", n, () => n.connect())
    else if (isWork(n.security)) { failed = n.name; why = "needs a login: use the last row" }
    else if (asking === n.name) asking = ""
    else ask(n.name)
  }
  readonly property var network: {
    if (page !== "network") return []
    if (!nm) return [{ k: "info", id: "nonm", t: "NetworkManager is not running" }]
    var on = Networking.wifiEnabled, out = [{ k: "toggle", id: "wifi", t: "Wi-Fi", hint: Networking.wifiHardwareEnabled ? "" : "blocked by the hardware switch", on: on, go: x => Networking.wifiEnabled = x }]
    if (wired && wired.connected) out.push({ k: "info", id: "cable", t: "Ethernet", val: "connected" + (wired.linkSpeed > 0 ? ", " + wired.linkSpeed + " Mb/s" : "") })
    if (on) {
      out.push({ k: "head", t: "Networks" })
      var rank = n => n.connected ? 0 : n.name === busy || n.name === asking ? 1 : n.known ? 2 : 3
      var seen = {}, list = nets.filter(n => n && n.name && !seen[n.name] && (seen[n.name] = true)).sort((a, b) => rank(a) - rank(b) || Math.round(b.signalStrength * 5) - Math.round(a.signalStrength * 5) || a.name.localeCompare(b.name))
      list.slice(0, 14).forEach(n => {
        var id = "net:" + n.name, open = opened === id
        out.push({ k: "link", id: id, t: n.name, on: n.connected, more: open, hint: "",
          val: (busy === n.name ? (doing === "connect" ? "connecting…" : doing === "forget" ? "forgetting…" : "disconnecting…") : failed === n.name ? why : n.connected ? "connected" : n.known ? "saved" : lock(n.security)) + "   " + Math.round(n.signalStrength * 100) + " %",
          go: () => join(n), open: () => toggleOpen(id) })
        if (asking === n.name) out.push({ k: "secret", id: "key:" + n.name, t: "Password", hint: "Enter connects, Esc cancels", go: s => start("connect", n, () => n.connectWithPsk(s)), cancel: () => { asking = ""; seek(id) } })
        if (!open) return
        if (n.connected) {
          [["Address", String(info.ip || "").split("/")[0]], ["Gateway", info.gateway], ["Speed", info.bitrate], ["Band", info.freq ? (Number(info.freq) < 2500 ? "2.4 GHz" : Number(info.freq) < 5925 ? "5 GHz" : "6 GHz") : ""]].forEach(p => { if (p[1]) out.push({ k: "info", id: "i:" + p[0], t: p[0], val: String(p[1]), sub: true }) })
          out.push({ k: "act", id: "off:" + n.name, t: "Disconnect", label: "OFF", sub: true, go: () => start("disconnect", n, () => n.disconnect()) })
          out.push({ k: "act", id: "qr", t: "Share as a QR code", label: "SHOW", sub: true, leave: true, go: () => Quickshell.execDetached(["omarchy-shell", "shell", "summon", "omarchy.wifiqr", JSON.stringify({ iface: wifi ? wifi.name : "", ssid: n.name })]) })
        } else out.push({ k: "act", id: "join:" + n.name, t: n.known ? "Connect" : "Connect with a password", label: "ON", sub: true, go: () => join(n) })
        if (n.known) out.push(twice("forget:" + n.name, "Forget the network", "FORGET", () => start("forget", n, () => n.forget())))
      })
      if (!list.length) out.push({ k: "info", id: "none", t: "Looking for networks…" })
    }
    out.push({ k: "head", t: "Connection" })
    var ways = ["DHCP", "Cloudflare", "Google", "AliDNS"]; if (dns !== "" && ways.indexOf(dns) === -1) ways.push(dns)
    out.push({ k: "pick", id: "dns", t: "DNS", hint: "DHCP — the one of the router", steps: true, opts: ways.map(x => ({ v: x, l: x })), cur: dns, go: v => { dns = v; run(["omarchy-dns", v]) } })
    out.push({ k: "act", id: "nmtui", t: "Hidden and enterprise networks", hint: "opens nmtui in a terminal", label: "OPEN", leave: true, go: () => Quickshell.execDetached(["omarchy-launch-tui", "nmtui"]) })
    return out
  }

  // ── Bluetooth ─────────────────────────────────────────────────────────
  readonly property var radio: Bluetooth.defaultAdapter
  readonly property var devices: Bluetooth.devices ? Bluetooth.devices.values : []
  property bool looking: false
  onLookingChanged: if (radio) radio.discovering = looking
  onOpenedChanged: failed = ""
  Connections { target: root; function onPageChanged() { root.looking = false } }
  property var waiting: ({})          // адрес → что делаем
  function wait(a, what) { var o = Object.assign({}, waiting); if (what) o[a] = what; else delete o[a]; waiting = o; if (what) tired.restart() }
  Timer { id: tired; interval: 30000; onTriggered: root.waiting = ({}) }
  Timer {
    interval: 500; repeat: true; running: Object.keys(root.waiting).length > 0
    onTriggered: { for (var a in root.waiting) { var d = root.devices.find(x => x && x.address === a), w = root.waiting[a]; if ((w === "connecting…" && d && d.connected) || (w === "disconnecting…" && d && !d.connected) || (w === "forgetting…" && (!d || !root.mine(d)))) root.wait(a, "") } }
  }
  function mine(d) { return !!(d && (d.paired || d.bonded || d.trusted)) }
  function btName(d) { return String(d && (d.deviceName || d.name) || "").trim() }
  function named(d) { var n = btName(d); return n !== "" && !/^([0-9a-f]{2}[:-]){5}[0-9a-f]{2}$/i.test(n) && !/^[0-9a-f-]{32,36}$/i.test(n) }
  function bt(d, what, word) { if (waiting[d.address]) return; wait(d.address, word); Quickshell.execDetached(["omarchy-bluetooth-device", what, d.address]) }
  function link_(d) { d.connected ? bt(d, "disconnect", "disconnecting…") : bt(d, mine(d) ? "connect" : "pair", "connecting…") }
  readonly property var bluetooth: {
    if (page !== "bluetooth") return []
    if (!radio) return [{ k: "info", id: "noradio", t: "No Bluetooth adapter" }]
    var on = radio.enabled, out = [{ k: "toggle", id: "bt", t: "Bluetooth", on: on, go: x => run(["omarchy-bluetooth-power", x ? "on" : "off"]) }]
    if (!on) return out
    var by = (a, b) => (b.connected ? 1 : 0) - (a.connected ? 1 : 0) || btName(a).localeCompare(btName(b))
    out.push({ k: "head", t: "Devices" })
    var own = devices.filter(mine).sort(by)
    own.forEach(d => {
      var id = "dev:" + d.address, open = opened === id
      out.push({ k: "link", id: id, t: btName(d) || d.address, on: d.connected, more: open, val: waiting[d.address] || (d.connected ? "connected" + (d.batteryAvailable ? "   " + Math.round(d.battery * 100) + " %" : "") : "saved"), go: () => link_(d), open: () => toggleOpen(id) })
      if (!open) return
      out.push({ k: "act", id: "link:" + d.address, t: d.connected ? "Disconnect" : "Connect", label: d.connected ? "OFF" : "ON", sub: true, go: () => link_(d) })
      out.push(twice("drop:" + d.address, "Forget the device", "FORGET", () => bt(d, "forget", "forgetting…")))
    })
    if (!own.length) out.push({ k: "info", id: "nodev", t: "No saved devices" })
    out.push({ k: "head", t: "New devices" }, { k: "toggle", id: "look", t: "Look for devices", hint: "Enter on a found one pairs it", on: looking, go: x => looking = x })
    if (looking) {
      var near = devices.filter(d => d && !mine(d) && named(d)).sort(by)
      near.forEach(d => out.push({ k: "link", id: "new:" + d.address, t: btName(d), on: false, val: waiting[d.address] || "pair", go: () => bt(d, "pair", "connecting…") }))
      if (!near.length) out.push({ k: "info", id: "nonear", t: "Nothing nearby yet…" })
    }
    out.push({ k: "toggle", id: "seen", t: "Visible to others", hint: "nearby devices can find this one", on: radio.discoverable, go: x => radio.discoverable = x })
    out.push({ k: "toggle", id: "pair", t: "Others may pair", on: radio.pairable, go: x => radio.pairable = x })
    return out
  }

  // ── экран ─────────────────────────────────────────────────────────────
  property var screens: []
  Process { id: monRead; command: ["omarchy-monitor-state"]; stdout: StdioCollector { onStreamFinished: { var l = text.split("\n").find(x => x.trim()[0] === "["); try { var d = JSON.parse(l); if (!brWrite.running && !brLater.running) root.screens = d } catch (e) {} } } }
  property int textSize: 0
  Process { id: textRead; command: ["omarchy-display-text-size"]; stdout: StdioCollector { onStreamFinished: { var m = /text size:\s*(\d+)/.exec(text); if (m && !textLater.running) root.textSize = Number(m[1]) } } }
  Timer { id: textLater; interval: 500; onTriggered: root.run(["omarchy-display-text-size", String(root.textSize)]) }
  property var bright: ({})           // экран → яркость, которую ещё не записали
  Timer { id: brLater; interval: 60; onTriggered: root.writeBright() }
  Process { id: brWrite; onExited: if (Object.keys(root.bright).length) brLater.restart() }
  function writeBright() {
    var k = Object.keys(bright); if (!k.length || brWrite.running) return
    var n = k[0], v = bright[n]; bright = ({})
    brWrite.command = ["omarchy-brightness-display", "--no-osd", "--monitor", n, v + "%"]; brWrite.running = true
  }
  function setBright(n, v) { screens = screens.map(s => s.name === n ? Object.assign({}, s, { brightness: v }) : s); var o = {}; o[n] = v; bright = o; brLater.restart() }
  // Режим, масштаб и поворот: не подтвердили за 12 секунд — возвращаем (экран мог погаснуть). Живёт здесь и доработает без окна
  property var back: null             // { name, mode, scale, turn }
  property int left: 0
  function mode(m) { return m.width + "x" + m.height + "@" + Math.round(m.refreshRate) }
  function change(m, argv) { if (!back) back = { name: m.name, mode: mode(m), scale: String(m.scale), turn: String((m.transform % 4) * 90) }; left = 12; run(argv); seek("keep") }
  function keep() { back = null }
  function revert() {
    var b = back; back = null; if (!b) return
    run(["sh", "-c", "omarchy-hyprland-monitor-rotate --monitor \"$1\" \"$4\"; omarchy-hyprland-monitor-resolution --monitor \"$1\" \"$2\"; omarchy-hyprland-monitor-scaling --monitor \"$1\" \"$3\"", "revert", b.name, b.mode, b.scale, b.turn])
  }
  Timer { interval: 1000; repeat: true; running: root.back !== null; onTriggered: if (--root.left <= 0) root.revert() }
  property bool night: false
  property int warm: 4000
  Process { id: nightRead; command: ["omarchy-toggle-nightlight", "--status"]; stdout: StdioCollector { onStreamFinished: { try { var j = JSON.parse(text); root.night = !!j.enabled; if (j.enabled && j.temperature && !warmLater.running) root.warm = j.temperature } catch (e) {} } } }
  Timer { id: warmLater; interval: 250; onTriggered: root.setNight(true) }
  function setNight(x) {
    night = x
    run(["sh", "-c", "pgrep -x hyprsunset >/dev/null || { setsid uwsm-app -- hyprsunset >/dev/null 2>&1 & }; for _ in 1 2 3 4 5 6 7 8 9 10; do hyprctl hyprsunset temperature \"$1\" >/dev/null 2>&1; sleep 0.2; [ \"$(hyprctl hyprsunset temperature 2>/dev/null | grep -oE '[0-9]+' | head -n1)\" = \"$1\" ] && break; done; omarchy-shell -q nightlight refresh >/dev/null 2>&1", "night", String(x ? warm : 6500)])
  }
  readonly property var display: {
    if (page !== "display") return []
    var out = []
    if (back) out.push({ k: "act", id: "keep", t: "Keep the new mode?", hint: "goes back by itself in " + left + " s", label: "KEEP", go: () => keep() }, { k: "act", id: "undo", t: "Go back now", label: "BACK", go: () => revert() })
    var on = screens.filter(m => m.enabled)
    on.forEach(m => {
      var n = m.name, seen = {}
      out.push({ k: "head", t: n + "   " + String(m.make || "").replace(/ (Corp|Inc|Co|Ltd)\b.*$/i, "") })
      if (m.brightness !== undefined && m.brightness !== null && m.brightness !== "") out.push({ k: "num", id: "br:" + n, t: "Brightness", c: { min: 1, max: 100, step: 1, unit: " %" }, v: Number(m.brightness), go: v => setBright(n, v) })
      var modes = (m.availableModes || []).map(x => /^(\d+)x(\d+)@([\d.]+)/.exec(x)).filter(x => x).map(x => ({ v: x[1] + "x" + x[2] + "@" + Math.round(Number(x[3])), l: x[1] + " × " + x[2] + "   " + Math.round(Number(x[3])) + " Hz" })).filter(x => !seen[x.v] && (seen[x.v] = true))
      if (!seen[mode(m)]) modes.unshift({ v: mode(m), l: m.width + " × " + m.height + "   " + Math.round(m.refreshRate) + " Hz" })
      out.push({ k: "pick", id: "mode:" + n, t: "Resolution", opts: modes, cur: mode(m), go: v => { if (v !== mode(m)) change(m, ["omarchy-hyprland-monitor-resolution", "--monitor", n, v]) } })
      var sizes = [1, 1.25, 1.6, 2, 3, 4]; if (sizes.indexOf(m.scale) === -1) sizes = sizes.concat(m.scale).sort((a, b) => a - b)
      out.push({ k: "pick", id: "scale:" + n, t: "Scale", hint: "how large everything on this screen is", opts: sizes.map(x => ({ v: x, l: "× " + Number(x.toFixed(2)) })), cur: m.scale, go: v => { if (v !== m.scale) change(m, ["omarchy-hyprland-monitor-scaling", "--monitor", n, String(v)]) } })
      out.push({ k: "pick", id: "turn:" + n, t: "Rotation", opts: [0, 90, 180, 270].map(x => ({ v: x, l: x + "°" })), cur: (m.transform % 4) * 90, go: v => { if (v !== (m.transform % 4) * 90) change(m, ["omarchy-hyprland-monitor-rotate", "--monitor", n, String(v)]) } })
    })
    if (!on.length) out.push({ k: "info", id: "wait", t: "Reading the screens…" })
    out.push({ k: "head", t: "Text and light" })
    if (textSize) out.push({ k: "num", id: "text", t: "Text size", hint: "shell, GTK programs and terminals together", c: { min: 9, max: 20, step: 1, unit: " px" }, v: textSize, go: v => { textSize = v; textLater.restart() } })
    out.push({ k: "toggle", id: "night", t: "Night light", on: night, go: x => setNight(x) })
    if (night) out.push({ k: "num", id: "warm", t: "Warmth", hint: "lower is warmer", c: { min: 2500, max: 6000, step: 100, unit: " K" }, v: warm, go: v => { warm = v; warmLater.restart() } })
    return out
  }

  // ── питание ───────────────────────────────────────────────────────────
  property var pw: ({})
  Process {
    id: powerRead
    command: ["sh", "-c", "b=$(ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -1); r() { [ -r \"$b/$1\" ] && printf '%s\\t%s\\n' \"$1\" \"$(cat \"$b/$1\")\"; }; [ -n \"$b\" ] && for f in capacity status cycle_count energy_full energy_full_design charge_full charge_full_design; do r $f; done; printf 'line\\t%s\\n' \"$(omarchy-battery-status 2>/dev/null)\"; omarchy-battery-limit status --shell 2>/dev/null | sed 's/^/limit-/'; printf 'firmware\\t%s\\n' \"$(cat /sys/firmware/acpi/platform_profile 2>/dev/null)\"; systemctl is-active -q power-profiles-daemon && { printf 'profile\\t%s\\n' \"$(powerprofilesctl get)\"; printf 'profiles\\t%s\\n' \"$(omarchy-powerprofiles-list | tr '\\n' ' ')\"; }; systemctl is-active -q tlp && printf 'tlp\\t1\\n'; printf 'awake\\t%s\\n' \"$(omarchy-toggle-idle status 2>/dev/null | tr -d '\\n')\""]
    stdout: StdioCollector { onStreamFinished: { var o = {}; text.split("\n").forEach(l => { var i = l.indexOf("\t"); if (i > 0) o[l.slice(0, i)] = l.slice(i + 1).trim() }); root.pw = o } }
  }
  readonly property var power: {
    if (page !== "power") return []
    var p = pw, out = []
    if (p.capacity) {
      var full = Number(p.energy_full || p.charge_full), made = Number(p.energy_full_design || p.charge_full_design)
      out.push({ k: "head", t: "Battery" }, { k: "info", id: "cap", t: "Charge", val: p.capacity + " %   " + String(p.status || "").toLowerCase() })
      if (p.line) out.push({ k: "info", id: "line", t: "Now", val: p.line.replace(/^Battery \d+%\s*·\s*/, "").replace(/\s*·\s*/g, "   ") })
      if (full && made) out.push({ k: "info", id: "health", t: "Health", val: Math.round(full / made * 100) + " % of new" + (Number(p.cycle_count) > 0 ? "   " + p.cycle_count + " cycles" : "") })
      if (p["limit-supported"] === "1") out.push({ k: "pick", id: "limit", t: "Charge limit", hint: "stopping early makes the battery last longer", steps: true, cur: p["limit-state"],
        opts: [{ v: "on", l: p["limit-end"] && p["limit-end"] !== "100" ? "to " + p["limit-end"] + " %" : "on" }, { v: "once", l: "full once" }, { v: "off", l: "off" }], go: v => { pw = Object.assign({}, p, { "limit-state": v }); run(["omarchy-battery-limit", v]) } })
    }
    out.push({ k: "head", t: "Energy" })
    if (p.profile) out.push({ k: "pick", id: "profile", t: "Profile", steps: true, cur: p.profile, opts: (p.profiles || p.profile).split(" ").filter(x => x).map(x => ({ v: x, l: x.replace(/-/g, " ") })), go: v => { pw = Object.assign({}, p, { profile: v }); run(["powerprofilesctl", "set", v]) } })
    else if (p.firmware) out.push({ k: "info", id: "fw", t: "Profile", val: p.firmware.replace(/-/g, " ") + (p.tlp ? "   chosen by TLP" : "") })
    var awake = /"enabled"\s*:\s*true/.test(p.awake || "")
    out.push({ k: "toggle", id: "awake", t: "Stay awake", hint: "no screensaver, lock or sleep", on: awake, go: x => { pw = Object.assign({}, p, { awake: x ? "{\"enabled\":true}" : "" }); run(["omarchy-toggle-idle", x ? "stay-awake" : "allow-idle"]) } })
    out.push({ k: "act", id: "idle", t: "When the screen goes off", hint: "screensaver and lock times", label: "IDLE", tab: "idle" })
    return out
  }

  // ── звуки интерфейса: ~/.config/omarchy/sounds.json, тот же файл, что у Customizer → Звуки ──
  property var sounds: ({})
  property var packs: []
  FileView {
    id: soundFile
    path: Quickshell.env("HOME") + "/.config/omarchy/sounds.json"; watchChanges: true; printErrors: false
    onFileChanged: reload()
    onLoaded: { try { root.sounds = JSON.parse(text()) } catch (e) {} }
  }
  function putSound(k, v) { var o = Object.assign({}, sounds); o[k] = v; sounds = o; soundFile.setText(JSON.stringify(o, null, 2) + "\n") }
  Process {
    running: root.page === "sound"
    command: ["sh", "-c", "cd \"$HOME/.config/omarchy/plugins/kamradsmeshnyavy.customizer/sounds\" 2>/dev/null && ls -d */"]
    stdout: StdioCollector { onStreamFinished: root.packs = text.split("\n").map(x => x.replace("/", "")).filter(x => x !== "") }
  }
  Timer { id: hear; interval: 250; onTriggered: Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/omarchy-sound", "notify"]) }   // выбранный пакет — сразу слышно

  // ── уведомления ───────────────────────────────────────────────────────
  property bool silent: false
  property int kept: 0
  Process {
    id: noticeRead
    command: ["sh", "-c", "omarchy-shell notifications dndState; ls \"$HOME/.local/state/omarchy/notifications/history\" 2>/dev/null | grep -c json"]
    stdout: StdioCollector { onStreamFinished: { var l = text.trim().split("\n"); root.kept = Number(l.pop()) || 0; if (l.length) root.silent = l[0] === "on" } }
  }
  readonly property var notices: {
    if (page !== "notices") return []
    return [{ k: "head", t: "Notifications" },
      { k: "toggle", id: "dnd", t: "Do not disturb", hint: "nothing pops up, but the inbox keeps it", on: silent, go: x => { silent = x; run(["sh", "-c", "omarchy-shell notifications setDnd \"$1\"; omarchy-shell -q omarchy.indicators refresh", "dnd", x ? "on" : "off"]) } },
      { k: "act", id: "try", t: "Show a test one", label: "SHOW", go: () => run(["omarchy-notification-send", ru ? "Проверка" : "Test", ru ? "Так выглядят уведомления" : "This is how notifications look"]) },
      { k: "act", id: "sweep", t: "Take all off the screen", hint: "they stay in the inbox", label: "HIDE", go: () => run(["omarchy-shell", "notifications", "dismissAll"]) },
      { k: "head", t: "Inbox" }, { k: "info", id: "kept", t: "Kept", val: String(kept) }]
      .concat(kept ? [Object.assign(twice("wipe", "Clear the inbox", "CLEAR", () => { kept = 0; run(["omarchy-shell", "notifications", "clear"]) }), { sub: false, hint: "for good, they cannot be brought back" })] : [])
      .concat([{ k: "head", t: "Sounds" }, { k: "act", id: "tosound", t: "Interface sounds", hint: "volume and sound pack", label: "OPEN", tab: "sound" }])
  }

  // ── программы, клавиши, о системе: данные — sheet/system.py ───────────
  readonly property string helper: String(Qt.resolvedUrl("system.py")).replace("file://", "")
  component Ask: Process {
    id: ask
    required property string what
    signal got(var data)
    command: [root.helper, what]
    stdout: StdioCollector { onStreamFinished: { try { ask.got(JSON.parse(text)) } catch (e) {} } }
  }
  property var chosen: []
  Ask { id: appsRead; what: "programs"; onGot: data => root.chosen = data }
  Process { id: appsSet; onExited: appsRead.running = true }
  readonly property var programs: {
    if (page !== "programs") return []
    if (!chosen.length) return [{ k: "info", id: "wait", t: "Reading…" }]
    return [{ k: "head", t: "Opens by default" }].concat(chosen.map(p => ({ k: "pick", id: "prog:" + p.id, t: p.t, opts: p.opts, cur: p.cur,
      go: v => { if (appsSet.running || v === p.cur) return; chosen = chosen.map(x => x.id === p.id ? Object.assign({}, x, { cur: v }) : x); appsSet.command = [helper, "set", p.id, v]; appsSet.running = true } })),
      [{ k: "head", t: "More" }, { k: "act", id: "install", t: "Install another program", hint: "the Omarchy menu", label: "OPEN", leave: true, go: () => Quickshell.execDetached(["omarchy-menu", "summon", "install"]) }])
  }

  property string needle: ""            // страница «Клавиши»: что ищут
  property var binds: []
  Ask { id: keysRead; what: "keys"; onGot: data => root.binds = data }
  readonly property var keys: {
    if (page !== "keys") return []
    if (!binds.length) return [{ k: "info", id: "wait", t: "Reading…" }]
    // «super shift t» и «theme menu» — одинаково: каждое слово должно найтись в сочетании или в названии
    var words = needle.toLowerCase().split(/[\s+]+/).filter(x => x !== ""), groups = {}, out = []
    binds.forEach((b, i) => { var s = (b.c + " " + b.t).toLowerCase(); if (words.every(x => s.indexOf(x) !== -1)) (groups[b.g] = groups[b.g] || []).push({ k: "info", read: true, id: "key:" + i, t: b.t, val: b.c.replace(/\+(?=.)/g, " + ") }) })
    Object.keys(groups).sort((a, b) => (a === "—" ? 1 : 0) - (b === "—" ? 1 : 0) || (b.indexOf("Super") === 0 ? 1 : 0) - (a.indexOf("Super") === 0 ? 1 : 0) || a.split("+").length - b.split("+").length || a.localeCompare(b))
      .forEach(g => out = out.concat([{ k: "head", t: g === "—" ? "Without modifiers" : g.replace(/\+/g, " + ") }], groups[g]))
    return out.length ? out : [{ k: "info", id: "none", t: "Nothing found" }]
  }

  property var facts: []
  property int updates: -2              // -2 — ещё проверяем, -1 — не вышло
  Ask { id: aboutRead; what: "about"; onGot: data => root.facts = data }
  Ask { id: pending; what: "updates"; onGot: data => root.updates = data; onStarted: root.updates = -2 }
  readonly property var about: {
    if (page !== "about") return []
    var out = [{ k: "head", t: "Updates" }, { k: "info", id: "new", t: "Packages to update", val: updates === -2 ? "checking…" : updates === -1 ? "could not check" : updates === 0 ? "none" : String(updates) },
      { k: "act", id: "again", t: "Check again", label: "CHECK", go: () => { if (!pending.running) pending.running = true } },
      { k: "act", id: "update", t: "Update the system", hint: "in a terminal window, it asks before it starts", label: "UPDATE", leave: true, go: () => Quickshell.execDetached(["omarchy-launch-floating-terminal-with-presentation", "omarchy-update"]) }], sec = ""
    facts.forEach((f, i) => { if (f[0] !== sec) { sec = f[0]; out.push({ k: "head", t: sec }) } out.push({ k: "info", read: true, id: "fact:" + f[1], t: f[1], val: f[2] }) })
    return out
  }
}
