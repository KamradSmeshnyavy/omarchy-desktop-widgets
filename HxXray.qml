import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

// Рентген окон (райс HEX, работает и с другими): пока зажата Super+Alt+X, экран темнеет, у каждого видимого окна —
// контур и плашка: PID, процессор, память, процессы, программа на переднем плане терминала (и сквозь tmux), соединения,
// открытые порты. Отпустили — исчезло. Мышь и клавиатуру слой не берёт. Данные — omarchy-hex-recon xray, раз в секунду
// и только пока рентген включён. Внешние адреса — «142.250.x.x»; "mask": false в ~/.config/omarchy/hex.json — целиком.
Scope {
  id: ray
  property bool on: false
  property bool full: false
  property var wins: []
  property var total: null     // расход всего ноутбука, Вт
  property string lastOff: ""

  // «отпустили» может прийти раньше своего «нажали» — такое нажатие уже закончилось
  function command(how, n) {
    if (how === "off") { lastOff = n; on = false }
    else if (how === "toggle") on = !on
    else if (how === "on" && (n === "" || n !== lastOff)) on = true
  }
  onOnChanged: { if (on) { wins = []; guard.restart() } else guard.stop() }
  // клавишу отпустили, а Hyprland этого не увидел (экран заблокировался) — не висеть вечно
  Timer { id: guard; interval: 120000; onTriggered: ray.on = false }

  HxPal { id: pal }
  readonly property var palette_: pal
  FileView {
    path: Quickshell.env("HOME") + "/.config/omarchy/hex.json"
    watchChanges: true; printErrors: false
    onFileChanged: reload()
    onLoaded: { try { ray.full = JSON.parse(text()).mask === false } catch (e) { ray.full = false } }
    onLoadFailed: ray.full = false
  }
  Process {
    running: ray.on
    command: [Quickshell.env("HOME") + "/.local/bin/omarchy-hex-recon", "xray", "--watch", "1"].concat(ray.full ? ["--full"] : [])
    stdout: SplitParser { onRead: line => { try { var d = JSON.parse(line); ray.total = d.total === undefined ? null : d.total; ray.wins = d.wins } catch (e) {} } }
  }

  function size(b) { return b >= 1073741824 ? (b / 1073741824).toFixed(1) + "G" : Math.round(b / 1048576) + "M" }
  function span(s) { return s >= 86400 ? Math.floor(s / 86400) + "d " + Math.floor(s % 86400 / 3600) + "h" : s >= 3600 ? Math.floor(s / 3600) + "h " + Math.floor(s % 3600 / 60) + "m" : s >= 60 ? Math.floor(s / 60) + "m" : s + "s" }
  // строки плашки: [подпись, значение, роль цвета]
  function lines(w) {
    var out = [], bar = w.cpu === null ? "" : "[" + "#".repeat(Math.min(16, Math.ceil(w.cpu / 100 * 16))).padEnd(16, "-") + "]"
    out.push(["cpu", w.cpu === null ? "..." : bar + " " + w.cpu.toFixed(0) + "%", w.cpu >= 90 ? "alert" : "fg"])
    // ватты окна — оценка (доля времени процессора и графики), поэтому «~»
    var known = w.watt !== null && w.watt !== undefined
    if (known || total !== null) out.push(["pwr", (known ? "~" + w.watt.toFixed(1) + " W" : "") + (known && total !== null ? " of " : "") + (total !== null ? total.toFixed(1) + " W" + (known ? "" : " whole laptop") : ""), known && w.watt >= 10 ? "warn" : "fg"])
    out.push(["mem", size(w.mem), w.mem > 4294967296 ? "warn" : "fg"])
    out.push(["proc", w.procs + (w.procs > 1 ? " processes, " : " process, ") + w.threads + " threads", "fg"])
    out.push(["up", span(w.up) + (w.x11 ? "   xwayland" : ""), "fg"])
    if (w.shared > 1) out.push(["note", "shared by " + w.shared + " windows", "warn"])
    if (w.run) out.push([w.tmux ? "tmux" : "run", w.run, "ok"])
    if (w.cwd) out.push(["cwd", w.cwd, "fg"])
    if (w.listen.length) out.push(["open", w.listen.map(p => ":" + p).join(" "), "warn"])
    w.conns.forEach((c, i) => out.push([i ? "" : "net", c[0] + (c[1] > 1 ? " x" + c[1] : ""), "accent2"]))
    if (w.more) out.push(["", "+" + w.more + " more", "dim"])
    if (w.local) out.push([w.conns.length ? "" : "net", w.local + " local", "dim"])
    if (!w.conns.length && !w.local) out.push(["net", "silent", "dim"])
    return out
  }
  function role(k) { return k === "ok" ? pal.okay : pal[k] }

  Variants {
    model: ray.on ? Quickshell.screens : []
    delegate: Component {
      PanelWindow {
        id: glass
        required property var modelData
        screen: modelData
        anchors { top: true; bottom: true; left: true; right: true }
        color: pal.alpha(pal.bg, 0.55)
        exclusionMode: ExclusionMode.Ignore
        mask: Region {}
        WlrLayershell.namespace: "omarchy-hex-xray"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        TextMetrics { id: ch; font.family: pal.font; font.pixelSize: pal.size; text: "0" }
        readonly property real cw: ch.advanceWidth
        readonly property int rh: pal.size + 5
        readonly property var mine: ray.wins.filter(w => w.x < modelData.x + modelData.width && w.x + w.w > modelData.x && w.y < modelData.y + modelData.height && w.y + w.h > modelData.y)

        component T: Text {
          font.family: pal.font; font.pixelSize: pal.size
          textFormat: Text.PlainText; elide: Text.ElideRight
          height: glass.rh; verticalAlignment: Text.AlignVCenter
        }

        T {
          visible: ray.wins.length > 0 && glass.mine.length === 0
          anchors.centerIn: parent
          text: "x-ray: no windows here"; color: pal.dim
        }

        Repeater {
          model: glass.mine.length
          delegate: Item {
            id: win
            required property int index
            readonly property var w: glass.mine[index] || ({ x: 0, y: 0, w: 0, h: 0, cpu: null, mem: 0, conns: [], listen: [] })
            x: w.x - glass.modelData.x; y: w.y - glass.modelData.y; width: w.w; height: w.h
            Rectangle { anchors.fill: parent; color: "transparent"; border { width: 1; color: pal.accent } }

            // мало места — меньше строк: первые важнее
            readonly property int room: Math.max(0, Math.floor((height - 24 - glass.rh - 12) / glass.rh))
            readonly property var rows: w.pid ? ray.lines(w).slice(0, room) : []
            Rectangle {
              x: Math.min(12, win.width / 20); y: x
              width: Math.min(win.width - x * 2, glass.cw * 50); height: head.height + body.height + (win.rows.length ? 10 : 0)
              color: pal.alpha(pal.bg, 0.94)
              border { width: 1; color: pal.accent }
              visible: !!win.w.pid
              Rectangle {
                id: head
                width: parent.width; height: glass.rh + 4
                color: pal.accent
                HxDecode {
                  pal: ray.palette_
                  x: glass.cw; anchors.verticalCenter: parent.verticalCenter
                  value: String(win.w.class || "?"); color: pal.bg; font.bold: true
                }
                T { anchors { right: parent.right; rightMargin: glass.cw; verticalCenter: parent.verticalCenter } text: "pid " + win.w.pid; color: pal.bg }
              }
              Column {
                id: body
                x: glass.cw; y: head.height + 5
                Repeater {
                  model: win.rows.length
                  Row {
                    id: line
                    required property int index
                    readonly property var r: win.rows[index] || ["", "", "fg"]
                    T { width: glass.cw * 6; text: line.r[0]; color: pal.dim }
                    HxDecode { pal: ray.palette_; height: glass.rh; elide: Text.ElideRight; width: head.width - glass.cw * 8; value: line.r[1]; color: ray.role(line.r[2]) }
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
