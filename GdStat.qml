import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Показатели ноутбука для частей Guardian (HUD, Super+M, Директор, обзор): процессор, память, температура, диск, сеть, батарея.
// Читаются из /proc без процессов раз в every мс, пока live; диск и датчик температуры — одним процессом раз в минуту.
Item {
  id: s
  property bool live: false
  property int every: 2000
  property real cpu: 0
  property real mem: 0
  property real memUsed: 0         // ГБ
  property real memTotal: 0
  property real temp: 0
  property real disk: 0            // доля занятого на /
  property real diskFree: 0        // ГБ
  property real diskTotal: 0
  property real rx: 0              // Б/с
  property real tx: 0
  property string dev: ""
  property real up: 0              // с
  property int cores: 0
  property real load: 0
  readonly property var bat: UPower.displayDevice
  readonly property bool hasBat: !!bat && bat.isLaptopBattery
  readonly property real charge: hasBat ? bat.percentage : 1
  readonly property bool charging: hasBat && (bat.state === UPowerDeviceState.Charging || bat.state === UPowerDeviceState.FullyCharged || bat.state === UPowerDeviceState.PendingCharge)
  readonly property real batTime: !hasBat ? 0 : bat.state === UPowerDeviceState.Charging ? bat.timeToFull : bat.timeToEmpty
  property var was: null
  property var net: null

  FileView {
    id: fStat; path: "/proc/stat"; printErrors: false; blockLoading: true
    onLoaded: {
      var t = text(), f = t.split("\n", 1)[0].trim().split(/\s+/), total = 0
      for (var i = 1; i <= 8; i++) total += Number(f[i]) || 0
      var idle = Number(f[4]) + Number(f[5])
      if (s.was && total > s.was.total) s.cpu = Math.max(0, Math.min(1, 1 - (idle - s.was.idle) / (total - s.was.total)))
      s.was = { total: total, idle: idle }
      if (!s.cores) s.cores = (t.match(/^cpu\d/gm) || []).length
    }
  }
  FileView {
    id: fMem; path: "/proc/meminfo"; printErrors: false; blockLoading: true
    onLoaded: {
      var t = text(), a = /MemTotal:\s+(\d+)/.exec(t), b = /MemAvailable:\s+(\d+)/.exec(t)
      if (!a || !b) return
      s.memTotal = Number(a[1]) / 1048576; s.memUsed = (Number(a[1]) - Number(b[1])) / 1048576; s.mem = s.memUsed / s.memTotal
    }
  }
  FileView {
    id: fNet; path: "/proc/net/dev"; printErrors: false; blockLoading: true
    onLoaded: {
      var rx = 0, tx = 0, now = Date.now(), top = 0
      text().split("\n").forEach(l => {
        // только настоящие интерфейсы: туннели VPN посчитали бы тот же трафик второй раз
        var m = l.trim().split(/[:\s]+/)
        if (m.length < 10 || !/^(en|eth|wl|ww|usb)/.test(m[0])) return
        rx += Number(m[1]); tx += Number(m[9])
        if (Number(m[1]) > top) { top = Number(m[1]); s.dev = m[0] }
      })
      if (s.net && now > s.net.t) { s.rx = Math.max(0, (rx - s.net.rx) / (now - s.net.t) * 1000); s.tx = Math.max(0, (tx - s.net.tx) / (now - s.net.t) * 1000) }
      s.net = { rx: rx, tx: tx, t: now }
    }
  }
  FileView { id: fUp; path: "/proc/uptime"; printErrors: false; blockLoading: true; onLoaded: s.up = Number(text().split(" ")[0]) || 0 }
  FileView { id: fLoad; path: "/proc/loadavg"; printErrors: false; blockLoading: true; onLoaded: s.load = Number(text().split(" ")[0]) || 0 }
  property string zone: ""
  FileView { id: fTemp; path: s.zone; printErrors: false; blockLoading: true; onLoaded: s.temp = Number(text()) / 1000 }
  Process {
    id: slow
    command: ["bash", "-c", "df -PB1 / | awk 'NR==2{print $2, $3, $4}'; for z in /sys/class/thermal/thermal_zone*; do case $(<$z/type) in x86_pkg_temp|TCPU|k10temp|cpu*) echo $z/temp; exit;; esac; done; echo /sys/class/thermal/thermal_zone0/temp"]
    stdout: StdioCollector {
      onStreamFinished: {
        var l = text.trim().split("\n"), d = (l[0] || "").split(" ").map(Number)
        if (d[0] > 0) { s.diskTotal = d[0] / 1e9; s.diskFree = d[2] / 1e9; s.disk = d[1] / (d[1] + d[2]) }
        s.zone = l[1] || ""
      }
    }
  }
  function read() { fStat.reload(); fMem.reload(); fNet.reload(); fUp.reload(); fLoad.reload(); if (zone !== "") fTemp.reload() }
  onLiveChanged: if (!live) { was = null; net = null; rx = 0; tx = 0 }
  Timer { interval: s.every; repeat: true; running: s.live; triggeredOnStart: true; onTriggered: s.read() }
  // первые цифры — сразу, а не через every: процессор и сеть считаются по двум точкам
  Timer { interval: 350; running: s.live; onTriggered: s.read() }
  Timer { interval: 60000; repeat: true; running: s.live; triggeredOnStart: true; onTriggered: if (!slow.running) slow.running = true }

  function bytes(b, ru) {
    var u = ru ? ["Б", "КБ", "МБ", "ГБ"] : ["B", "KB", "MB", "GB"], i = 0
    while (b >= 1000 && i < 3) { b /= 1000; i++ }
    return (i > 1 && b < 10 ? b.toFixed(1).replace(".", ru ? "," : ".") : Math.round(b)) + " " + u[i]
  }
  function rate(b, ru) { return bytes(b, ru) + (ru ? "/с" : "/s") }
  function span(sec, ru) {
    var m = Math.round(sec / 60), h = Math.floor(m / 60), d = Math.floor(h / 24)
    return d > 0 ? d + (ru ? " д " : " d ") + h % 24 + (ru ? " ч" : " h") : h > 0 ? h + (ru ? " ч " : " h ") + m % 60 + (ru ? " мин" : " min") : m + (ru ? " мин" : " min")
  }
}
