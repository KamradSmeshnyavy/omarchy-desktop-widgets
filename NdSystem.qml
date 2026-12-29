import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "sheet" as S

// Центр Nodes, вниз: переключатели системы. Включённая плитка белая. Enter — переключить, правая кнопка или Shift+Enter
// у больших плиток (метка в углу): у Wi-Fi и Bluetooth — меню сбоку (ещё пробел), у остальных — страница настроек.
Item {
  id: root
  required property var cross
  readonly property var pal: cross.pal
  readonly property var st: cross.st
  readonly property string first: "system:0"

  // то, чего нет в SurfState: устройство Bluetooth, DNS, предел заряда, профиль прошивки (им управляет TLP)
  property string device: ""
  property string dns: ""
  property string lastDns: "Cloudflare"
  property string limit: ""
  property string firmware: ""
  property bool game: false
  Process {
    id: read
    command: ["sh", "-c", "p() { printf '%s\\n' \"$(\"$@\" 2>/dev/null | head -1)\"; }; p sh -c 'bluetoothctl devices Connected | cut -d\" \" -f3-'; p omarchy-dns; p omarchy-battery-limit status; p cat /sys/firmware/acpi/platform_profile"]
    stdout: StdioCollector {
      onStreamFinished: {
        var l = text.split("\n")
        root.device = (l[0] || "").trim(); root.dns = (l[1] || "").trim(); root.limit = (l[2] || "").trim(); root.firmware = (l[3] || "").trim()
        if (root.dns !== "" && root.dns !== "DHCP") root.lastDns = root.dns
      }
    }
  }
  function refresh() { if (!read.running) read.running = true }
  Timer { interval: 5000; repeat: true; triggeredOnStart: true; running: root.cross.open; onTriggered: root.refresh() }
  Timer { id: later; interval: 1200; onTriggered: root.refresh() }
  function run(a) { Quickshell.execDetached(a); later.restart() }
  Connections { target: Hyprland; function onRawEvent(e) { if (e.name === "configreloaded") root.game = false; else if (e.name === "custom" && e.data.indexOf("nd game ") === 0) root.game = e.data === "nd game on" } }
  Component.onCompleted: ask()
  function ask() { Quickshell.execDetached(["hyprctl", "eval", "if NodesBridge then NodesBridge.game() end"]) }
  readonly property string energy: ({
    "power-saver": pal.tr("Power saver", "Экономия"), "low-power": pal.tr("Power saver", "Экономия"), "quiet": pal.tr("Quiet", "Тихо"),
    "balanced": pal.tr("Balanced", "Баланс"), "performance": pal.tr("Performance", "Мощность") })[st.profile || firmware] || st.profile || firmware || "—"

  readonly property var big: [
    { t: "Wi-Fi", s: !st.wifi ? pal.tr("Off", "Выключен") : st.ssid || pal.tr("Not connected", "Нет сети"), on: st.wifi, menu: "network", act: () => st.toggleWifi(), alt: () => openMenu("network") },
    { t: "Bluetooth", s: !st.bt ? pal.tr("Off", "Выключен") : device || pal.tr("On", "Включён"), on: st.bt, act: () => { st.toggleBt(); later.restart() }, menu: "bluetooth", alt: () => openMenu("bluetooth") },
    { t: pal.tr("Energy", "Питание"), s: energy + (st.profile === "" && firmware !== "" ? "  ·  TLP" : ""), on: (st.profile || firmware) === "performance", act: () => st.profile === "" ? cross.more("power") : st.cycleProfile(), alt: () => cross.more("power") },
    { t: pal.tr("Mic", "Микрофон"), s: st.micMuted ? pal.tr("Muted", "Выключен") : pal.tr("Live", "Включён"), on: !!st.source && !st.micMuted, act: () => st.toggleMic(), alt: () => cross.more("sound") }
  ]
  readonly property var small: [
    { t: pal.tr("DND", "Тишина"), on: st.dnd, act: () => st.toggleDnd() },
    { t: pal.tr("Caffeine", "Не спать"), on: st.caffeine, act: () => st.toggleCaffeine() },
    { t: pal.tr("Night", "Ночь"), on: st.night, act: () => st.toggleNight() },
    // «Игра» и показ клавиш есть только у Nodes; у остальных райсов на их местах — чтение и Customizer
    !cross.ndRice ? { t: pal.tr("Reading", "Чтение"), on: st.reading, act: () => st.toggleReading() } :
    { t: pal.tr("Game", "Игра"), on: game, act: () => Quickshell.execDetached(["hyprctl", "eval", "if NodesBridge then NodesBridge.game(" + !game + ") end"]) },
    { t: pal.tr("Full charge", "До 100 %"), on: limit === "once" || limit === "off", act: () => { var full = limit === "once" || limit === "off"; limit = full ? "on" : "once"; run(["omarchy-battery-limit", full ? "on" : "once"]) } },
    { t: "DNS", s: dns === "DHCP" ? pal.tr("router", "роутер") : dns, on: dns !== "" && dns !== "DHCP", act: () => run(["omarchy-dns", dns === "DHCP" ? lastDns : "DHCP"]) },
    !cross.ndRice ? { t: pal.tr("Look", "Облик"), on: false, act: () => { cross.close(); Quickshell.execDetached(["omarchy-shell", "shell", "toggle", "kamradsmeshnyavy.customizer"]) } } :
    { t: pal.tr("Keys", "Клавиши"), on: cross.host.flag("ndKeys"), act: () => cross.host.saveKeys({ ndKeys: !cross.host.flag("ndKeys") }) },
    { t: pal.tr("Power", "Выход"), on: false, act: () => cross.leave() }
  ]
  // от правого края, как у трея, — в меню
  function key(id, dir) { if (dir === "right" && id === "system:1") { openMenu("bluetooth"); return true } return false }

  // ── меню Wi-Fi и Bluetooth: строки — те же, что на страницах настроек (sheet/SysShared.qml) ──
  readonly property var sys: S.SysShared
  readonly property alias fly: flyer
  property string menu: ""
  function openMenu(name) { sys.page = name; menu = name }
  function closeMenu() { if (menu === "") return; menu = ""; sys.page = "" }
  Component.onDestruction: closeMenu()
  Connections { target: root.sys; enabled: root.menu !== ""; function onSeek(id) { Qt.callLater(() => flyer.seek(id)) } }
  function line(r) {
    if (r.k === "head") return { id: "head:" + r.t, head: true, t: r.t }
    if (r.k === "info") return { id: r.id, still: true, t: r.t, val: r.val, sub: r.sub }
    if (r.k === "toggle") return { id: r.id, t: r.t, val: r.on ? pal.tr("on", "включено") : pal.tr("off", "выключено"), on: r.on, go: () => { r.go(!r.on); if (r.id === "wifi" || r.id === "bt") { st.stateRead.running = true; later.restart() } } }
    if (r.k === "link") return { id: r.id, t: r.t, val: r.val, on: r.on, more: !!r.open, go: r.go, open: r.open, shut: r.more ? r.open : null }
    if (r.k === "secret") return { id: r.id, secret: true, t: r.t, go: r.go, cancel: r.cancel }
    return { id: r.id, t: r.t, val: r.label, sub: r.sub, go: () => { r.go(); if (r.leave) cross.close() } }
  }
  readonly property var lines: {
    if (menu === "") return []
    var all = sys.rows(menu), i = all.findIndex(r => r.id === "dns")
    if (i > 0) all = all.slice(0, i - 1)      // DNS — на плитке, остальное — в настройках
    var name = menu
    return all.filter(r => r.id !== "seen" && r.id !== "pair").map(line).concat([{ id: "sep", sep: true }, { id: "all", t: pal.tr("All settings", "Все настройки"), more: true, go: () => cross.more(name), open: () => cross.more(name) }])
  }
  NdFly {
    id: flyer
    cross: root.cross; part: "system"; wide: 372; open: root.menu !== ""; rows: root.lines
    title: root.menu === "network" ? "Wi-Fi" : root.menu === "bluetooth" ? "Bluetooth" : ""
    mark: 96; home: root.menu === "bluetooth" ? "system:1" : "system:0"; onShut: root.closeMenu()
  }

  readonly property var cells: big.map((b, i) => ({ id: "system:" + i, x: 18 + (i % 2) * 196, y: 55 + (i >> 1) * 94, w: 186, h: 83, pad: 6, menu: !!b.menu, alt: b.alt,
    act: (px, py) => { if (px > 148 && py < 26) b.alt(); else b.act() } }))
    .concat(small.map((b, i) => ({ id: "system:" + (i + 4), x: 18 + (i % 4) * 98, y: 249 + (i >> 2) * 73, w: 88, h: 62, pad: 5, act: b.act })))

  NdBox { anchors.fill: parent; pal: root.pal; arm: root.cross.u(17); thick: 2 }
  NdDots { x: root.cross.u(17); y: root.cross.u(17); text: root.pal.tr("SYSTEM", "СИСТЕМА"); pitch: root.pal.snap(2.85 * root.cross.k); dot: Math.max(1.5, root.pal.snap(2.1 * root.cross.k)); advance: root.pal.snap(17 * root.cross.k)
    on: root.cross.within("system") ? root.pal.accent : root.pal.ink }
  NdT { cross: root.cross; edge: 402; cy: 27; size: 10.5; color: root.pal.faint; readonly property var f: root.cross.within("system") ? root.cross.focused : null
    text: !f || f.part !== "system" ? "" : f.menu ? root.pal.tr("Space — menu", "Пробел — меню") : f.alt ? root.pal.tr("Shift+Enter — settings", "Shift+Enter — настройки") : "" }
  Repeater {
    model: 12
    Rectangle {
      id: tile
      required property int index
      readonly property bool large: index < 4
      readonly property var d: large ? root.big[index] : root.small[index - 4]
      readonly property var c: root.cells[index]
      x: root.cross.u(c.x); y: root.cross.u(c.y); width: root.cross.u(c.w); height: root.cross.u(c.h)
      color: d.on ? root.pal.ink : "transparent"
      Behavior on color { ColorAnimation { duration: 110 } }
      border { width: d.on ? 0 : 1; color: root.pal.line }
      NdT { visible: tile.large; cross: root.cross; px: 12; cy: 24; size: 16; w: 164; text: tile.large ? tile.d.t : ""; font.weight: Font.Medium; color: tile.d.on ? root.pal.inv : root.pal.ink }
      Row {   // «есть ещё»: правая кнопка или Shift+Enter
        visible: tile.large; spacing: root.cross.u(3); anchors { right: parent.right; top: parent.top; margins: root.cross.u(10) }
        Repeater { model: 3; Rectangle { width: Math.max(2, Math.round(root.cross.u(3))); height: width; color: tile.d.on ? root.pal.mix(root.pal.ink, root.pal.inv, 0.55) : root.pal.sub } }
      }
      NdT { visible: tile.large; cross: root.cross; px: 12; cy: 60; size: 12.5; w: 164; text: tile.large ? tile.d.s : ""; color: tile.d.on ? root.pal.mix(root.pal.ink, root.pal.inv, 0.55) : root.pal.sub }
      NdT { visible: !tile.large; cross: root.cross; cx: 44; cy: tile.d.s ? 22 : 31; size: 12.5; w: 82; text: tile.large ? "" : tile.d.t; font.weight: Font.Medium; color: tile.d.on ? root.pal.inv : root.pal.ink }
      NdT { visible: !tile.large && !!tile.d.s; cross: root.cross; cx: 44; cy: 41; size: 10.5; w: 82; text: tile.d.s || ""; color: tile.d.on ? root.pal.mix(root.pal.ink, root.pal.inv, 0.55) : root.pal.sub }
    }
  }
}
