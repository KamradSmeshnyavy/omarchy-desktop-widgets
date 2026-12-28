import QtQuick
import Quickshell
import Quickshell.Io

// Нагрузка для дашборда Nodes: процессор, память, диск, температура, сеть. Читает /proc и /sys раз в 1,5 с, только пока live.
Item {
  id: root
  property bool live: false
  property int keep: 40
  property var cpu: []                  // доли занятого процессора, 0…1, последняя — справа
  property var ram: ({ part: 0, used: 0, all: 0 })   // ГиБ
  property var disk: ({ part: 0, used: 0, all: 0 })
  property real heat: 0
  property real down: 0                 // байт/с
  property real up: 0
  property int since: 0                 // секунд с загрузки
  visible: false
  property var was: null
  property var net: null
  FileView { id: fStat; path: "/proc/stat"; printErrors: false
    onLoaded: {
      var f = text().split("\n")[0].trim().split(/\s+/).slice(1, 9).map(Number), all = f.reduce((s, x) => s + x, 0), idle = f[3] + f[4], w = root.was
      root.was = { all: all, idle: idle }
      if (w && all > w.all) root.cpu = root.cpu.concat([1 - (idle - w.idle) / (all - w.all)]).slice(-root.keep)
    } }
  FileView { id: fMem; path: "/proc/meminfo"; printErrors: false
    onLoaded: { var t = text(), n = k => Number((t.match(new RegExp("^" + k + ":\\s+(\\d+)", "m")) || [0, 0])[1]) / 1048576, all = n("MemTotal"), free = n("MemAvailable"); root.ram = { part: all ? 1 - free / all : 0, used: all - free, all: all } } }
  FileView { id: fUp; path: "/proc/uptime"; printErrors: false; onLoaded: root.since = parseInt(text()) || 0 }
  // туннели и мосты считают тот же трафик второй раз — берём только настоящие карты
  FileView { id: fNet; path: "/proc/net/dev"; printErrors: false
    onLoaded: {
      var rx = 0, tx = 0, now = Date.now()
      text().split("\n").forEach(l => { var m = /^\s*(en|eth|wl|ww)[^:]*:\s*(.*)$/.exec(l); if (m) { var c = m[2].trim().split(/\s+/); rx += Number(c[0]); tx += Number(c[8]) } })
      var w = root.net, dt = w ? (now - w.at) / 1000 : 0
      if (w && dt > 0.2 && dt < 10) { root.down = Math.max(0, (rx - w.rx) / dt); root.up = Math.max(0, (tx - w.tx) / dt) }
      root.net = { rx: rx, tx: tx, at: now }
    } }
  Process {
    id: slow
    command: ["sh", "-c", "df -B1 --output=used,size / | tail -1; for z in /sys/class/thermal/thermal_zone*; do [ \"$(cat $z/type 2>/dev/null)\" = x86_pkg_temp ] && cat $z/temp; done; :"]
    stdout: StdioCollector { onStreamFinished: { var l = text.trim().split("\n"), d = (l[0] || "").trim().split(/\s+/).map(Number), g = 1073741824; if (d[1] > 0) root.disk = { part: d[0] / d[1], used: d[0] / g, all: d[1] / g }; root.heat = l[1] ? Number(l[1]) / 1000 : 0 } }
  }
  Timer { interval: 1500; repeat: true; triggeredOnStart: true; running: root.live; onTriggered: { fStat.reload(); fMem.reload(); fUp.reload(); fNet.reload() } }
  Timer { interval: 6000; repeat: true; triggeredOnStart: true; running: root.live; onTriggered: if (!slow.running) slow.running = true }
}
