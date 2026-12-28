import QtQuick
import Quickshell
import Quickshell.Io

// Текст песни для плеера райса (карточка — LyricsStrip, полный экран — PlayerFull). Порт LyricsService из Bruteon
// (Darkkal44/Bruteon, GPL-3.0, services/LyricsService.qml): lrclib.net — сначала api/get по исполнителю, названию и
// длине, иначе api/search (синхронный текст ближе всего по длине). Ищет, только пока текст кому-то нужен (wanted),
// через 450 мс после смены трека; найденное — в кэше на сессию. widgets.json playerLyrics: false — в сеть не ходит.
//   lines — [{ t: секунды, text }] синхронного текста, plain — простой текст, state — idle | loading | ok | none | off.
//   now() — позиция трека сейчас (MPRIS отдаёт её рывками: между тиками досчитываем по часам).
QtObject {
  id: root
  required property var host
  readonly property var player: host.trackPlayer
  property bool wanted: false
  readonly property bool enabled: host.value("playerLyrics") !== false

  property string state: "idle"
  property var lines: []
  property string plain: ""
  readonly property bool synced: lines.length > 0
  readonly property real lead: 0.3   // строка загорается чуть раньше, как у него (lyricsLead)

  readonly property string title: player && player.trackTitle ? String(player.trackTitle) : ""
  readonly property string artist: player && player.trackArtist ? String(player.trackArtist) : ""
  readonly property real length: player && player.length > 0 ? player.length : 0
  readonly property string key: artist + "|" + title
  property string loadedKey: ""
  property string pendingKey: ""
  property var plainOnly: null
  property var cache: ({})

  // позиция: последний отсчёт MPRIS + время с тех пор, пока играет
  property real basePos: 0
  property real baseAt: Date.now()
  property Connections tick: Connections {
    target: root.player
    ignoreUnknownSignals: true
    function onPositionChanged() { root.basePos = root.player.position; root.baseAt = Date.now() }
    function onIsPlayingChanged() { root.basePos = root.player.position; root.baseAt = Date.now() }
  }
  onPlayerChanged: { basePos = player ? player.position : 0; baseAt = Date.now() }
  function now() {
    if (!player) return 0
    return basePos + (player.isPlaying ? Math.min(1.5, (Date.now() - baseAt) / 1000) : 0)
  }
  function seek(secs) {
    if (player && player.canSeek) { player.position = secs; basePos = secs; baseAt = Date.now() }
  }

  onKeyChanged: if (wanted) restart()
  onWantedChanged: if (wanted && loadedKey !== key) restart()
  onEnabledChanged: if (wanted) restart()

  function restart() {
    pendingKey = ""
    getProc.running = false
    searchProc.running = false
    lines = []; plain = ""
    state = !enabled ? "off" : title !== "" ? "loading" : "idle"
    if (enabled) settle.restart()
  }

  property Timer settle: Timer { interval: 450; onTriggered: root.fetch() }

  function fetch() {
    if (!enabled) { state = "off"; return }
    if (title === "") { state = "idle"; return }
    var k = key
    if (cache[k]) { apply(cache[k], k); return }
    pendingKey = k
    getProc.command = ["/usr/bin/curl", "-s", "-m", "10", "-G", "https://lrclib.net/api/get",
      "--data-urlencode", "artist_name=" + artist,
      "--data-urlencode", "track_name=" + title,
      "--data-urlencode", "duration=" + Math.max(1, Math.round(length))]
    getProc.running = true
  }

  function parseLrc(text) {
    var out = []
    var rows = text.split("\n")
    for (var i = 0; i < rows.length; i++) {
      var re = /\[(\d+):(\d+(?:\.\d+)?)\]/g
      var m, times = [], last = 0
      while ((m = re.exec(rows[i])) !== null) { times.push(parseInt(m[1]) * 60 + parseFloat(m[2])); last = re.lastIndex }
      if (!times.length) continue
      var t = rows[i].substring(last).trim()
      for (var j = 0; j < times.length; j++) out.push({ t: times[j], text: t })
    }
    out.sort(function(a, b) { return a.t - b.t })
    return out
  }

  function apply(rec, k) {
    if (k !== key) return
    loadedKey = k
    lines = rec.lines
    plain = rec.plain
    state = rec.lines.length || rec.plain !== "" ? "ok" : "none"
  }
  function stale() { return pendingKey === "" || pendingKey !== key }
  // keep: ответ сервера (даже пустой) — в кэш; без сети — «нет текста», но в кэш не кладём
  function handle(data, k, keep) {
    var rec = { lines: [], plain: "" }
    if (data) {
      if (data.syncedLyrics) rec.lines = parseLrc(data.syncedLyrics)
      if (data.plainLyrics) rec.plain = data.plainLyrics
    }
    if (keep) { var c = cache; c[k] = rec; cache = c }
    apply(rec, k)
  }

  // индекс текущей строки синхронного текста (двоичный поиск), -1 — до первой
  function lineAt(pos) {
    var L = lines, lo = 0, hi = L.length - 1, r = -1, p = pos + lead
    while (lo <= hi) { var mid = (lo + hi) >> 1; if (L[mid].t <= p) { r = mid; lo = mid + 1 } else hi = mid - 1 }
    return r
  }

  property Process getProc: Process {
    stdout: StdioCollector {
      onStreamFinished: {
        if (root.stale()) return
        var data = null
        try { data = JSON.parse(text) } catch (e) {}
        if (data && data.syncedLyrics) { root.handle(data, root.pendingKey, true); return }
        // нашёлся только простой текст: вдруг в поиске есть со временем
        root.plainOnly = data && data.plainLyrics ? data : null
        root.searchProc.command = ["/usr/bin/curl", "-s", "-m", "10", "-G", "https://lrclib.net/api/search",
          "--data-urlencode", "q=" + root.artist + " " + root.title]
        root.searchProc.running = true
      }
    }
  }
  property Process searchProc: Process {
    stdout: StdioCollector {
      onStreamFinished: {
        if (root.stale()) return
        var list = [], online = true
        try { list = JSON.parse(text) } catch (e) { online = false }
        if (!Array.isArray(list)) list = []
        var best = null, bestDiff = 1e9
        for (var i = 0; i < list.length; i++) {
          if (!list[i].syncedLyrics) continue
          var diff = root.length > 0 ? Math.abs((list[i].duration || 0) - root.length) : 0
          if (diff < bestDiff) { best = list[i]; bestDiff = diff }
        }
        if (best && bestDiff > 12 && root.plainOnly) best = null   // другая запись: строки разойдутся с песней
        if (!best) best = root.plainOnly || (list.length ? list[0] : null)
        root.handle(best, root.pendingKey, online || root.plainOnly !== null)
      }
    }
  }
}
