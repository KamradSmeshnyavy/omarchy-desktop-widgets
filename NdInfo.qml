import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

// Рентген окон в виде Nodes: пока зажата Super+Alt+X, на каждом видимом окне — плашка: процессор, память, время работы,
// программа на переднем плане терминала, соединения и порты. Та же команда и те же данные, что у HxXray.qml (Widgets.qml
// выбирает по райсу): omarchy-hex-recon xray, раз в секунду и только пока плашки на экране. В посте автора об этом есть
// лишь строка, на видео окна нет — облик свой.
Scope {
  id: root
  required property var host
  property bool open: false
  property bool up: false            // слой живёт, пока не погаснет
  property bool full: false          // адреса целиком ("mask": false в hex.json)
  property var wins: []
  property var total: null
  property string lastOff: ""
  // «отпустили» может прийти раньше своего «нажали» — такое нажатие уже закончилось
  function command(how, n) {
    if (how === "off") { lastOff = n; open = false }
    else if (how === "toggle") open = !open
    else if (how === "on" && (n === "" || n !== lastOff)) open = true
  }
  onOpenChanged: { if (open) { wins = []; up = true; guard.restart() } else guard.stop() }
  Timer { id: guard; interval: 120000; onTriggered: root.open = false }
  FileView {
    path: Quickshell.env("HOME") + "/.config/omarchy/hex.json"
    printErrors: false
    onLoaded: { try { root.full = JSON.parse(text()).mask === false } catch (e) { root.full = false } }
  }
  readonly property int cores: Math.max(1, (cpus.text().match(/^processor/gm) || []).length)
  FileView { id: cpus; path: "/proc/cpuinfo"; blockLoading: true; printErrors: false }
  Process {
    running: root.open
    command: [Quickshell.env("HOME") + "/.local/bin/omarchy-hex-recon", "xray", "--watch", "1"].concat(root.full ? ["--full"] : [])
    stdout: SplitParser { onRead: line => { try { var d = JSON.parse(line); root.total = d.total ?? null; root.wins = d.wins } catch (e) {} } }
  }

  NdPal { id: pl }
  function mem(b) { return b < 1073741824 ? Math.round(b / 1048576) + pl.tr(" MB", " МБ") : (b / 1073741824).toFixed(1) + pl.tr(" GB", " ГБ") }
  function span(s) { var z = n => String(n).padStart(2, "0"), h = Math.floor(s / 3600); return (h >= 24 ? Math.floor(h / 24) + pl.tr("d ", " д ") : "") + z(h % 24) + ":" + z(Math.floor(s / 60) % 60) + ":" + z(s % 60) }
  // строки под шкалами: [подпись, значение]
  function lines(w) {
    var out = [[pl.tr("UPTIME", "РАБОТАЕТ"), span(w.up)]]
    if (w.watt !== null && w.watt !== undefined) out.push([pl.tr("POWER", "РАСХОД"), "≈ " + w.watt.toFixed(1) + pl.tr(" W", " Вт") + (total === null ? "" : pl.tr(" of ", " из ") + total.toFixed(1))])
    if (w.shared > 1) out.push([pl.tr("SHARED BY", "ОБЩЕЕ НА"), pl.count(w.shared, ["window", "windows"], ["окно", "окна", "окон"])])
    if (w.run) out.push([w.tmux ? "TMUX" : pl.tr("RUNS", "ЗАПУЩЕНО"), w.run])
    if (w.cwd) out.push([pl.tr("FOLDER", "ПАПКА"), w.cwd])
    if (w.listen.length) out.push([pl.tr("PORTS", "ПОРТЫ"), w.listen.map(p => ":" + p).join(" ")])
    w.conns.forEach((c, i) => out.push([i ? "" : pl.tr("NETWORK", "СЕТЬ"), c[0] + (c[1] > 1 ? " ×" + c[1] : "")]))
    if (w.more || w.local) out.push([w.conns.length ? "" : pl.tr("NETWORK", "СЕТЬ"), [w.more ? pl.tr("+" + w.more + " more", "ещё " + w.more) : "", w.local ? w.local + pl.tr(" local", " внутри системы") : ""].filter(x => x).join(" · ")])
    return out
  }

  Variants {
    model: root.up ? Quickshell.screens : []
    delegate: Component {
      PanelWindow {
        id: win
        required property var modelData
        screen: modelData
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.namespace: "omarchy-nodes-info"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {}
        readonly property var pal: pl
        readonly property real k: pl.scale(width || 1440, height || 900)
        function u(v) { return v * k }
        function fs(v) { return Math.max(11, v * k) }
        property real t: 0
        Component.onCompleted: t = Qt.binding(() => root.open ? 1 : 0)
        onTChanged: if (t === 0 && !root.open) root.up = false
        Behavior on t { NumberAnimation { duration: root.open ? 110 : 130; easing.type: Easing.OutCubic } }
        Rectangle { anchors.fill: parent; color: "#000000"; opacity: win.t * 0.46 }
        readonly property var mine: root.wins.filter(w => w.pid && w.x < modelData.x + modelData.width && w.x + w.w > modelData.x && w.y < modelData.y + modelData.height && w.y + w.h > modelData.y)

        Repeater {
          model: win.mine.length
          NdBox {
            id: box
            required property int index
            readonly property var w: win.mine[index] || ({ x: 0, y: 0, w: 0, h: 0, cpu: null, mem: 0, up: 0, procs: 0, conns: [], listen: [] })
            // место в пикселях видео: в узком окне плашка уже, в низком — без последних строк
            readonly property real span: Math.max(200, Math.min(400, (w.w - 16) / win.k))
            readonly property var rows: root.lines(w).slice(0, Math.max(0, Math.floor(((w.h - 16) / win.k - 188) / 23)))
            readonly property bool tight: span < 300
            pal: pl; arm: win.u(12); thick: 2
            width: Math.round(win.u(span)); height: Math.round(win.u(rows.length ? 188 + rows.length * 23 : 178))
            x: Math.round(Math.max(8, Math.min(win.width - width - 8, w.x - win.modelData.x + w.w / 2 - width / 2)))
            y: Math.round(Math.max(8, Math.min(win.height - height - 8, w.y - win.modelData.y + w.h / 2 - height / 2)) + 8 * (1 - win.t))
            opacity: win.t
            NdT { cross: win; px: 22; cy: 27; size: 16; w: box.span - 44; font.weight: Font.Medium; text: box.w.class || "—" }
            NdT { cross: win; px: 22; cy: 48; size: 12; w: box.span - 44; color: pl.sub
                  text: ["PID " + box.w.pid, pl.count(box.w.procs, ["process", "processes"], ["процесс", "процесса", "процессов"]), box.w.w + "×" + box.w.h].slice(0, box.tight ? 2 : 3).join("  ·  ") }
            Rectangle { x: win.u(22); y: Math.round(win.u(66)); width: box.width - x * 2; height: 1; color: pl.line }

            component Meter: Item {
              id: m
              property string name: ""
              property string value: ""
              property real part: 0
              width: box.width; height: win.u(48)
              NdT { cross: win; tech: true; px: 22; cy: 12; size: 12; gap: 1.4; color: pl.sub; text: m.name }
              NdT { cross: win; edge: box.span - 22; cy: 11; size: 15; text: m.value }
              Repeater {
                model: 40
                Rectangle {
                  required property int index
                  readonly property real step: (box.span - 44) / 40
                  x: pl.snap(win.u(22 + index * step)); y: Math.round(win.u(25)); width: pl.snap(win.u(step * 0.7)); height: Math.round(win.u(7))
                  color: index < Math.ceil(m.part * 40 - 0.01) ? pl.ink : pl.line
                }
              }
            }
            // процессор: крупно — доля одного ядра (как в btop и htop), рядом и на шкале — доля всех ядер вместе
            readonly property real whole: (w.cpu || 0) / root.cores
            Meter { y: win.u(76); name: pl.tr("CPU", "ПРОЦЕССОР"); part: box.whole / 100
                    value: box.w.cpu === null ? "—" : Math.round(box.w.cpu) + (box.tight ? " %" : pl.tr(" % of a core  ·  ", " % ядра  ·  ") + box.whole.toFixed(1) + pl.tr(" % of all", " % всего")) }
            Meter { y: win.u(126); name: pl.tr("MEMORY", "ПАМЯТЬ"); part: box.w.mem / root.ram; value: root.mem(box.w.mem) }
            Repeater {
              model: box.rows.length
              Item {
                id: row
                required property int index
                readonly property var r: box.rows[index] || ["", ""]
                y: win.u(178 + index * 23)
                NdT { cross: win; tech: true; px: 22; cy: 11; size: 12; gap: 1.2; color: pl.sub; text: row.r[0] }
                NdT { cross: win; edge: box.span - 22; cy: 11; size: 13; w: box.span - 140; elide: Text.ElideMiddle; text: row.r[1] }
              }
            }
          }
        }
      }
    }
  }
  readonly property real ram: Number((info.text().match(/MemTotal:\s+(\d+)/) || [0, 1])[1]) * 1024
  FileView { id: info; path: "/proc/meminfo"; blockLoading: true; printErrors: false }
}
