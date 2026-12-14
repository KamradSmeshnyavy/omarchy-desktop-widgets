import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Меню Super+M райса Wired — «layers» (своё; карточки как у дашборда Wired): разделы лежат стопкой карточек
// «[ node NN ] раздел ······ состояние» со сдвигом вглубь. j / k, ↑ / ↓ или колесо «погружают» на слой ниже — верхние
// карточки уезжают вверх и тускнеют; Enter / l раскрывает слой в полную карточку: wifi, bluetooth, audio — общий
// SectionBody (списки сетей и устройств, пароли, выходы звука), display — яркость и ночник, uplink — v2rayN и Tailscale
// (omarchy-wired-vpn), power — профиль питания, «не засыпать», меню выключения. Внутри карточки: j / k — строка,
// h / l — ползунок, Enter — переключить; Esc / h на пустом месте — назад. Цвета — роли палитры темы (wired.json).
MenuBase {
  id: m
  body: sbody
  readonly property string font: "CaskaydiaCove Nerd Font"

  // ── роли палитры ──
  property var roles: ({})
  FileView {
    path: Quickshell.env("HOME") + "/.local/state/omarchy/current/theme/wired.json"
    watchChanges: true; printErrors: false
    onFileChanged: reload()
    onLoaded: { try { m.roles = JSON.parse(text()).roles || {} } catch (e) { m.roles = {} } }
  }
  function role(n) {
    var fb = { base: "#191724", love: "#eb6f92", pine: "#31748f", gold: "#f6c177", foam: "#9ccfd8", iris: "#c4a7e7",
               rose: "#ebbcba", text: "#e0def4", muted: "#6e6a86", surface: "#1f1d2e", overlay: "#26233a",
               highlight_med: "#403d52", highlight_high: "#524f67", subtle: "#908caa" }
    return roles[n] || fb[n] || "#ffffff"
  }
  function alpha(c, a) { var q = Qt.color(c); return Qt.rgba(q.r, q.g, q.b, a) }

  // ── данные сверх SurfState: VPN, батарея ──
  property var vpn: ({})
  Process {
    id: vpnProbe
    running: m.open
    command: ["sh", "-c", "command -v omarchy-wired-vpn >/dev/null && omarchy-wired-vpn"]
    stdout: StdioCollector { onStreamFinished: { try { m.vpn = JSON.parse(text) } catch (e) {} } }
  }
  Timer { interval: 8000; repeat: true; running: m.open; onTriggered: if (!vpnProbe.running) vpnProbe.running = true }
  Timer { id: vpnAgain; interval: 2500; onTriggered: if (!vpnProbe.running) vpnProbe.running = true }
  readonly property var battery: UPower.displayDevice
  readonly property int batPct: battery && battery.ready ? Math.round(battery.percentage * 100) : -1

  function bar(v, n) {
    var k = Math.round(Math.max(0, Math.min(1, v)) * n)
    return "▮".repeat(k) + "▯".repeat(n - k)
  }

  // ── слои ──
  readonly property var layers: [
    { id: "wifi", title: "wifi", page: "wifi",
      value: !st ? "" : !st.wifi ? "off" : (st.ssid || "on") },
    { id: "bt", title: "bluetooth", page: "bt",
      value: !st ? "" : st.bt ? ((md && md.devices ? md.devices.filter(function(d) { return d.connected }).length : 0) + " linked") : "off" },
    { id: "audio", title: "audio", page: "audio",
      value: !st ? "" : st.muted ? "mute" : Math.round(st.vol * 100) + " " + bar(st.vol, 6) },
    { id: "display", title: "display", page: "display",
      value: !st ? "" : (st.bright >= 0 ? Math.round(st.bright * 100) + "%" : "—") + (st.night ? " · night" : "") },
    { id: "uplink", title: "uplink", page: "uplink",
      value: vpn.active ? (vpn.country || "") + " · " + (vpn.active === "v2rayn" ? "v2rayN" : "tailscale") : "exposed" },
    { id: "power", title: "power", page: "power",
      value: (batPct >= 0 ? batPct + "%" : "ac") + (st && st.profile ? " · " + st.profile : "") }
  ]
  property int sel: 0
  property real depth: sel
  Behavior on depth { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
  onOpenChanged: if (open) { sel = 0; row = 0 }

  // строки собственных страниц (display / uplink / power)
  property int row: 0
  readonly property var rows: page === "display" ? ["bright", "night", "reading"]
    : page === "uplink" ? ["tailscale", "refresh"]
    : page === "power" ? ["profile", "awake", "lock", "menu"] : []
  function act(r, dir) {
    if (!st) return
    if (r === "bright") st.setBright(Math.max(0.02, Math.min(1, (st.bright < 0 ? 0.5 : st.bright) + (dir || 0) * 0.05)))
    else if (r === "night") st.toggleNight()
    else if (r === "reading") st.toggleReading()
    else if (r === "tailscale") { run(["omarchy-wired-vpn", "tailscale"]); vpnAgain.restart() }
    else if (r === "refresh") { if (!vpnProbe.running) vpnProbe.running = true }
    else if (r === "profile") st.cycleProfile()
    else if (r === "awake") st.toggleCaffeine()
    else if (r === "lock") { close(); run(["omarchy-system-lock"]) }
    else if (r === "menu") { close(); run(["omarchy-shell", "widgets", "togglePower"]) }
  }

  function enter() { page = layers[sel].page; row = 0 }
  function keys(e) {
    var k = e.key
    if (page === "") {
      if (k === Qt.Key_J || k === Qt.Key_Down || k === Qt.Key_Tab) { sel = Math.min(layers.length - 1, sel + 1); return true }
      if (k === Qt.Key_K || k === Qt.Key_Up || k === Qt.Key_Backtab) { sel = Math.max(0, sel - 1); return true }
      if (k === Qt.Key_G) { sel = (e.modifiers & Qt.ShiftModifier) ? layers.length - 1 : 0; return true }
      if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_L || k === Qt.Key_Right) { enter(); return true }
      if (k === Qt.Key_Q) { close(); return true }
      return true   // главный вид — только свои клавиши (KeyNav здесь не нужен)
    }
    if (rows.length === 0) return false   // wifi / bt / audio — SectionBody через KeyNav
    if (k === Qt.Key_J || k === Qt.Key_Down) { row = Math.min(rows.length - 1, row + 1); return true }
    if (k === Qt.Key_K || k === Qt.Key_Up) { row = Math.max(0, row - 1); return true }
    if (k === Qt.Key_L || k === Qt.Key_Right) { act(rows[row], 1); return true }
    if (k === Qt.Key_H || k === Qt.Key_Left) { if (rows[row] === "bright") act("bright", -1); else page = ""; return true }
    if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) { act(rows[row], 0); return true }
    return false
  }
  function section(name) {
    var p = ({ wifi: "wifi", bt: "bt", bluetooth: "bt", audio: "audio" })[name] || ""
    if (p) { page = p; sel = Math.max(0, layers.findIndex(function(l) { return l.page === p })) }
  }

  // ── стопка слоёв ──
  Item {
    id: stack
    anchors.centerIn: parent
    width: 560; height: 520
    opacity: m.k * (m.page === "" ? 1 : 0)
    visible: opacity > 0.01
    Behavior on opacity { NumberAnimation { duration: 180 } }
    MouseArea {
      anchors.fill: parent
      onWheel: function(w) { m.sel = Math.max(0, Math.min(m.layers.length - 1, m.sel + (w.angleDelta.y < 0 ? 1 : -1))) }
    }
    Repeater {
      model: m.layers
      delegate: Rectangle {
        id: layer
        required property var modelData
        required property int index
        readonly property real rel: index - m.depth          // < 0 — уже пройденные, 0 — текущий, > 0 — глубже
        readonly property bool cur: index === m.sel
        z: 100 - Math.abs(rel) * 10
        width: stack.width - Math.max(0, rel) * 36
        height: cur ? 92 : 54
        x: (stack.width - width) / 2
        y: stack.height / 2 - 46 + (rel < 0 ? rel * 70 - 30 : rel * 58) + (cur ? 0 : 20)
        // пройденные слои уходят вверх и гаснут целиком; глубокие — с плотным фоном, тускнеет только содержимое
        opacity: rel < 0 ? Math.max(0, 1 + rel * 0.8) * 0.6 : 1
        readonly property real fade: rel <= 0 ? 1 : Math.max(0.3, 1 - rel * 0.16)
        color: m.alpha(m.role("base"), 0.98)
        border.width: 1
        border.color: cur ? m.role("rose") : m.alpha(m.role("highlight_med"), fade)
        radius: 6
        Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Text {
          x: 16; y: 16
          text: (layer.cur ? "> " : "  ") + "[ node " + (layer.index < 9 ? "0" : "") + (layer.index + 1) + " ]"
          color: m.role("love"); font.family: m.font; font.pixelSize: 14
          opacity: layer.fade
        }
        Text {
          x: 150; y: 16
          opacity: layer.fade
          text: layer.modelData.title
          color: layer.cur ? m.role("text") : m.role("subtle"); font.family: m.font; font.pixelSize: 14
          font.weight: layer.cur ? Font.Bold : Font.Normal
        }
        // точки-заполнитель до значения
        Text {
          x: 260; y: 16
          width: layer.width - 260 - valText.implicitWidth - 28
          clip: true
          text: "·".repeat(80)
          opacity: layer.fade
          color: m.role("highlight_high"); font.family: m.font; font.pixelSize: 14
        }
        Text {
          id: valText
          anchors.right: parent.right; anchors.rightMargin: 16; y: 16
          opacity: layer.fade
          text: layer.modelData.value
          color: layer.cur ? m.role("foam") : m.role("muted"); font.family: m.font; font.pixelSize: 14
        }
        Text {
          visible: layer.cur
          x: 34; y: 56
          text: "enter: open    j/k: dive    esc: close"
          color: m.role("muted"); font.family: m.font; font.pixelSize: 12
        }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: { if (layer.cur) m.enter(); else m.sel = layer.index }
        }
      }
    }
    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      text: "layer " + (m.sel + 1) + " / " + m.layers.length
      color: m.role("muted"); font.family: m.font; font.pixelSize: 12
    }
  }

  // ── раскрытый слой ──
  Rectangle {
    id: card
    anchors.centerIn: parent
    width: 560
    height: m.page === "wifi" || m.page === "bt" || m.page === "audio" ? 520 : own.implicitHeight + 76
    visible: m.page !== ""
    opacity: m.k
    scale: visible ? 1 : 0.96
    Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    color: m.alpha(m.role("base"), 0.97)
    border.width: 1; border.color: m.role("highlight_med")
    radius: 6
    MouseArea { anchors.fill: parent }

    Text {
      x: 16; y: 14
      text: "‹ " + (m.page === "" ? "" : m.layers[m.sel].title)
      color: m.role("subtle"); font.family: m.font; font.pixelSize: 14
      MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: m.page = "" }
    }
    Text {
      anchors.right: parent.right; anchors.rightMargin: 16; y: 14
      text: "[ node " + (m.sel < 9 ? "0" : "") + (m.sel + 1) + " ]"
      color: m.role("love"); font.family: m.font; font.pixelSize: 14
    }

    SectionBody {
      id: sbody
      visible: m.page === "wifi" || m.page === "bt" || m.page === "audio"
      x: 16; y: 46; width: parent.width - 32; height: parent.height - 62
      md: m.md; page: visible ? m.page : ""
      ink: m.role("text"); dim: m.role("subtle"); line: m.role("highlight_med"); hoverFill: m.role("surface")
      litFill: m.role("overlay"); litInk: m.role("rose"); field: m.role("surface")
      radius: 4; font: m.font; size: 13; rowH: 32
      textOn: "[ ■ ] "; textOff: "[ □ ] "; bar: "blocks"
    }

    // свои страницы: строки «ключ ······ значение», текущая подсвечена
    Column {
      id: own
      visible: m.rows.length > 0
      x: 16; y: 50; width: parent.width - 32
      spacing: 6
      Repeater {
        model: m.rows
        delegate: Rectangle {
          id: r
          required property string modelData
          required property int index
          readonly property bool cur: m.row === index
          width: own.width; height: 34; radius: 4
          color: cur ? m.role("overlay") : rh.hovered ? m.role("surface") : "transparent"
          readonly property var spec: {
            var st = m.st, v = m.vpn || {}, ts = v.tailscale || {}, vr = v.v2rayn || {}
            switch (modelData) {
            case "bright": return ["brightness", st && st.bright >= 0 ? Math.round(st.bright * 100) + " " + m.bar(st.bright, 10) : "—", m.role("gold")]
            case "night": return ["night light", st && st.night ? "[ ■ on ]" : "[ off □ ]", st && st.night ? m.role("gold") : m.role("muted")]
            case "reading": return ["reading mode", st && st.reading ? "[ ■ on ]" : "[ off □ ]", st && st.reading ? m.role("gold") : m.role("muted")]
            case "tailscale": return ["tailscale", !ts.present ? "absent" : !ts.up ? "down" : ts.exit ? "exit · " + (ts.city || ts.name) : "up, no exit", ts.up ? m.role("foam") : m.role("muted")]
            case "refresh": return ["v2rayN", vr.present ? (vr.up ? (vr.country || "") + " · " + (vr.name || "") : "down") : "absent", vr.up ? m.role("foam") : m.role("muted")]
            case "profile": return ["power profile", st && st.profile ? st.profile : "—", m.role("iris")]
            case "awake": return ["keep on", st && st.caffeine ? "[ ■ on ]" : "[ off □ ]", st && st.caffeine ? m.role("gold") : m.role("muted")]
            case "lock": return ["lock now", "↵", m.role("subtle")]
            case "menu": return ["shutdown · reboot · …", "↵", m.role("love")]
            }
            return ["", "", m.role("text")]
          }
          Text {
            x: 10; anchors.verticalCenter: parent.verticalCenter
            text: (r.cur ? "> " : "  ") + r.spec[0]
            color: m.role("text"); font.family: m.font; font.pixelSize: 14
          }
          Text {
            anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
            text: r.spec[1]; color: r.spec[2]; font.family: m.font; font.pixelSize: 14
          }
          HoverHandler { id: rh; cursorShape: Qt.PointingHandCursor }
          MouseArea {
            anchors.fill: parent
            onClicked: { m.row = r.index; m.act(r.modelData, r.modelData === "bright" ? 1 : 0) }
            onWheel: function(w) { if (r.modelData === "bright") m.act("bright", w.angleDelta.y > 0 ? 1 : -1) }
          }
        }
      }
      Text {
        topPadding: 8
        text: m.page === "display" ? "h/l: brightness   enter: toggle   esc: back"
          : m.page === "uplink" ? "enter on tailscale: up / down   v2rayN is driven by its own window"
          : "enter: run   esc: back"
        color: m.role("muted"); font.family: m.font; font.pixelSize: 12
      }
    }
  }
}
