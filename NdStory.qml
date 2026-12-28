import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Spotify Story райса Nodes (Super+Ctrl+Y или «Spotify Story» в лаунчере): окно 9:16 с мозаикой из обложки, чтобы записать
// отрывок песни в историю. Столбцы мозаики загораются по спектру, удар — вспышка; под полосой ромб из точек или текст песни.
// S — настройки, B — вспышки в такт, L — текст, [ и ] (или мышью) — начало и конец отрывка, R — записать его в видео
// (nodes/story.py: gpu-screen-recorder → ~/Videos), пробел — пауза, стрелки — перемотка. Открывают «nd story» и IPC `widgets story`.
// Размеры — пиксели видео: картинка 576×1024, по окну растягивается целиком.
Scope {
  id: root
  required property var host
  readonly property bool on: host.rice === "nodes"
  property bool up: false
  function command(what) { if (on) up = what === "open" ? true : what === "close" ? false : !up }
  onOnChanged: if (!on) up = false
  onUpChanged: if (!up) { stop(); menu = false }
  Connections { target: Hyprland; function onRawEvent(e) { if (e.name === "custom" && e.data.indexOf("nd story") === 0) root.command(e.data.slice(9).trim()) } }

  readonly property var player: host.trackPlayer || null
  readonly property bool song: player !== null && String(player.trackTitle || "") !== ""
  readonly property bool playing: song && player.isPlaying
  readonly property string key: song ? player.trackTitle + "|" + player.trackArtist : ""
  readonly property real len: song ? Number(player.length) || 0 : 0
  function flag(k) { return host.flag(k) }
  function put(k, v) { var o = {}; o[k] = v; host.saveKeys(o) }
  readonly property int clip: Math.max(5, Math.min(60, Number(host.value("ndStoryLen")) || 15))

  NdSound { id: sound; wanted: root.up && root.playing; bars: 20; caps: true }
  Lyrics { id: lyr; host: root.host; wanted: root.up && root.flag("ndStoryLyrics") }
  NdRomaji { id: rom; wanted: root.up && root.flag("ndStoryLyrics") && root.flag("ndRomaji"); lines: lyr.lines }

  property real at: 0
  property int idx: -1
  function tick() {
    if (!player) return
    at = Number(player.position) || 0
    idx = lyr.synced ? lyr.lineAt(at) : -1
    if (!marked && rec === "") mark(at, -1)
    if (rec === "on" && ((seeks && at >= to - 0.05) || Date.now() - began > (to - from) * 1000 + 700)) stop()
  }
  Timer { interval: 100; repeat: true; triggeredOnStart: true; running: root.up && root.song; onTriggered: root.tick() }

  // ── отрывок ──
  property real from: 0
  property real to: 0
  property bool marked: false      // пока отметок не ставили, отрывок начинается там, где песня сейчас
  readonly property bool seeks: song && player.canSeek && len > 0
  onKeyChanged: if (rec === "") { marked = false; mark(0, -1) }
  onClipChanged: mark(from, -1)
  function mark(a, b) {     // b < 0 — длина из настроек
    var L = len || 1e6
    a = Math.max(0, Math.min(L - 1, a)); if (b < 0) b = a + clip
    b = Math.min(L, b); if (b - a < 1) b = Math.min(L, a + 1); if (b - a > 60) b = a + 60
    from = a; to = b
  }
  function seek(s) { if (!seeks) return; player.position = Math.max(0, Math.min(len - 0.5, s)); Qt.callLater(tick) }

  // ── запись ──
  property string rec: ""          // "" | prep — диктофон запускается | on — пишет | save — дописывает файл
  property real began: 0
  property string news: ""         // что вышло: путь или ошибка
  property bool bad: false
  signal replay()                  // проиграть появление ещё раз
  function start() {
    if (!song || rec !== "") return
    if (to <= from) mark(from, -1)
    if (seeks && player.canPause) player.pause()
    news = ""; menu = false; rec = "prep"; tape.running = true
  }
  function stop() { if (rec === "prep" || rec === "on") { rec = "save"; tape.signal(15) } }
  Process {
    id: tape
    command: [String(Qt.resolvedUrl("nodes/story.py")).replace("file://", ""), root.song ? root.player.trackArtist + " - " + root.player.trackTitle : ""]
    stdout: SplitParser {
      onRead: line => {
        if (line === "ready") {
          if (root.rec !== "prep") return
          root.rec = "on"; root.began = Date.now(); root.replay()
          if (root.seeks) { root.player.position = root.from; root.at = root.from }
          if (root.player && root.player.canPlay) root.player.play()
        } else if (line.indexOf("saved ") === 0) {
          var f = line.slice(6); root.bad = false; root.news = f.replace(Quickshell.env("HOME"), "~")
          Quickshell.execDetached(["omarchy-notification-send", ndPal.tr("Story saved", "История записана"), root.news])
        } else if (line.indexOf("error ") === 0) {
          root.bad = true
          root.news = line === "error recorder" ? ndPal.tr("gpu-screen-recorder is not installed", "Нет gpu-screen-recorder") : line === "error window" ? ndPal.tr("The window is not on screen", "Окна нет на экране") : line.slice(6)
        }
      }
    }
    onRunningChanged: if (!running) { root.rec = ""; bye.restart() }
  }
  Timer { id: bye; interval: 9000; onTriggered: root.news = "" }
  property bool menu: false
  NdPal { id: ndPal }

  LazyLoader {
    active: root.on && root.up
    FloatingWindow {
      id: win
      title: "Spotify Story"
      implicitWidth: 468; implicitHeight: 832
      minimumSize: Qt.size(270, 480)
      color: ndPal.win
      onVisibleChanged: if (!visible) root.up = false     // закрыли как обычное окно
      readonly property var pal: ndPal
      readonly property real k: Math.max(0.1, Math.min(width / 576, height / 1024))
      function u(v) { return v * k }
      function fs(v) { return Math.max(8, v * k) }
      readonly property string mono: ndPal.pick(["IBM Plex Mono", "DotMatrix Term", "JetBrainsMono Nerd Font", "monospace"])
      function mmss(s) { s = Math.max(0, Math.floor(s)); return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0") }

      property real t: 0
      property real was: Date.now()
      Timer { interval: 33; repeat: true; running: root.playing || root.rec !== ""; onTriggered: { var n = Date.now(); win.t += Math.min(0.1, (n - win.was) / 1000); win.was = n } }
      // появление: мозаика слетается, строки проступают, полоса растёт от середины
      property real come: 0
      NumberAnimation { id: intro; target: win; property: "come"; from: 0; to: 1; duration: 1500 }
      function enter() { intro.restart(); title.again(); artist.again(); head.again() }
      Component.onCompleted: { intro.restart(); if (root.to <= root.from) root.mark(0, -1); keys.forceActiveFocus() }
      Connections { target: root; function onReplay() { win.enter() } function onKeyChanged() { win.enter() } }
      readonly property real grow: Math.max(0, Math.min(1, (come - 0.45) / 0.4))

      // подсказки гаснут, если ничего не трогать, и в записи их нет
      property bool idle: false
      function wake() { idle = false; nap.restart() }
      Timer { id: nap; interval: 6000; running: true; onTriggered: win.idle = true }
      readonly property bool hints: !idle && root.rec === ""

      FocusScope {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: e => {
          win.wake()
          if (e.modifiers & (Qt.MetaModifier | Qt.ControlModifier | Qt.AltModifier)) return
          var c = e.nativeScanCode      // по месту клавиши: в русской раскладке те же
          if (root.rec !== "") { if (c === 27 || e.key === Qt.Key_Escape) root.stop(); e.accepted = true; return }
          if (root.menu && sets.key(e)) { e.accepted = true; return }
          if (c === 39) root.menu = !root.menu
          else if (c === 56) root.put("ndStoryBeat", !root.flag("ndStoryBeat"))
          else if (c === 46) root.put("ndStoryLyrics", !root.flag("ndStoryLyrics"))
          else if (c === 27) root.start()
          else if (c === 34) { root.marked = true; root.mark(root.at, -1) }
          else if (c === 35) { root.marked = true; root.mark(root.at > root.from ? root.from : root.at - root.clip, root.at) }
          else if (e.key === Qt.Key_Space) { if (root.player && root.player.canTogglePlaying) root.player.togglePlaying() }
          else if (e.key === Qt.Key_Left) root.seek(root.at - 5)
          else if (e.key === Qt.Key_Right) root.seek(root.at + 5)
          else return
          e.accepted = true
        }
        HoverHandler { property point was; onPointChanged: { var p = point.position; if (p.x !== was.x || p.y !== was.y) { was = Qt.point(p.x, p.y); win.wake() } } }

        Item {
          id: page
          width: win.u(576); height: win.u(1024); anchors.centerIn: parent
          readonly property bool live: root.flag("ndStoryBeat")      // в такт; выключено — обложка целиком в цвете и ровный ромб
          readonly property real beat: live ? sound.beat : 0
          property real calm: live ? 0 : 1
          Behavior on calm { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
          NdTone { id: tint; art: root.song ? String(root.player.trackArtUrl || "") : ""; base: ndPal.accent; light: ndPal.light }

          NdDecode { id: head; cross: win; px: 54; cy: 47; size: 19; w: 420; color: ndPal.sub; font.family: win.mono
            say: (root.player ? String(root.player.identity || "") : "MUSIC").toUpperCase() + "  // " + (String(root.host.value("ndStoryName") || "") || Quickshell.env("USER") || "") }
          Rectangle { x: win.u(516); y: win.u(42); width: win.u(10); height: width; color: root.rec === "prep" ? ndPal.alert : tint.tone
            opacity: root.playing ? 0.25 + 0.75 * Math.max(page.beat, Math.floor(win.t / 0.6) % 2) : 0.4 }

          // ── мозаика ──
          Image { id: cover; visible: false; source: tint.art; sourceSize { width: 320; height: 320 } fillMode: Image.PreserveAspectCrop; asynchronous: true; width: 80; height: 64 }
          ShaderEffectSource { id: small; visible: false; sourceItem: cover; width: 80; height: 64; textureSize: Qt.size(80, 64); smooth: false }
          ShaderEffect {
            id: mosaic
            visible: cover.status === Image.Ready
            x: win.u(54); y: win.u(98); width: win.u(480); height: win.u(384)
            readonly property var source: small
            readonly property real fill: 16 / 24
            readonly property real come: win.come
            readonly property real beat: page.beat
            readonly property real dim: ndPal.light ? 0.3 : 0.34
            readonly property color back: ndPal.win
            readonly property color cap: ndPal.mix(ndPal.win, ndPal.ink, 0.86)
            function lv(i, peaks) { var L = peaks ? sound.peaks : sound.levels, calm = page.calm, f = j => { var v = Math.pow(Math.min(1, (L[j] || 0) * 1.15), 0.8); return peaks ? (calm > 0 ? 0 : v) : Math.max(v * (1 - calm), calm) }; return Qt.vector4d(f(i), f(i + 1), f(i + 2), f(i + 3)) }
            readonly property vector4d l0: lv(0)
            readonly property vector4d l1: lv(4)
            readonly property vector4d l2: lv(8)
            readonly property vector4d l3: lv(12)
            readonly property vector4d l4: lv(16)
            readonly property vector4d p0: lv(0, true)
            readonly property vector4d p1: lv(4, true)
            readonly property vector4d p2: lv(8, true)
            readonly property vector4d p3: lv(12, true)
            readonly property vector4d p4: lv(16, true)
            fragmentShader: Qt.resolvedUrl("shaders/ndmosaic.frag.qsb")
          }
          Grid {   // обложки нет — пустая сетка
            visible: !mosaic.visible; x: win.u(54); y: win.u(98); columns: 20; spacing: win.u(8); opacity: win.come
            Repeater { model: 320; Rectangle { required property int index; width: win.u(16); height: width; color: 16 - Math.floor(index / 20) <= Math.round((sound.levels[index % 20] || 0) * 16) ? tint.tone : ndPal.line } }
          }
          component Arm: Rectangle { color: tint.tone; opacity: (0.3 + 0.7 * page.beat) * win.come }
          Arm { x: win.u(478); y: win.u(89); width: win.u(60); height: Math.max(1, win.u(1.6)) }
          Arm { x: win.u(538) - width; y: win.u(89); width: Math.max(1, win.u(1.6)); height: win.u(57) }
          Arm { x: win.u(41); y: win.u(490) - height; width: win.u(60); height: Math.max(1, win.u(1.6)) }
          Arm { x: win.u(41); y: win.u(433); width: Math.max(1, win.u(1.6)); height: win.u(57) }

          // ── название, полоса ──
          TextMetrics { id: wide; font { family: ndPal.font; pixelSize: 36; letterSpacing: 6 } text: title.say }
          NdDecode { id: title; cross: win; readonly property real fit: Math.max(0.55, Math.min(1, 472 / Math.max(1, wide.width)))
            px: 54; cy: 538; size: 36 * fit; gap: 6 * fit; w: 474; wait: 300; say: root.song ? String(root.player.trackTitle) : ndPal.tr("Nothing playing", "Ничего не играет") }
          NdDecode { id: artist; cross: win; px: 54; cy: 579; size: 25; w: 474; wait: 420; color: ndPal.sub; font.family: win.mono; say: root.song ? String(root.player.trackArtist || "") : "" }
          Item {
            id: line
            x: win.u(54); y: win.u(626); width: win.u(472); height: 0
            readonly property real p: root.len > 0 ? Math.min(1, root.at / root.len) : 0
            readonly property real h: Math.max(2, Math.round(win.u(3)))
            Rectangle { width: parent.width * win.grow; x: (parent.width - width) / 2; y: -height / 2; height: line.h; color: ndPal.line }
            Rectangle { width: line.width * line.p * win.grow; y: -height / 2; height: line.h; color: tint.tone }
            Rectangle { x: line.width * line.p - width / 2; y: -height / 2; width: win.u(8); height: win.u(16); color: ndPal.ink; opacity: win.grow }
            MouseArea { x: 0; y: -win.u(12); width: parent.width; height: win.u(24); enabled: root.rec === "" && root.seeks; cursorShape: Qt.PointingHandCursor; onClicked: e => root.seek(e.x / width * root.len) }
            // отметки начала и конца отрывка
            Rectangle { visible: root.len > 0; opacity: win.hints ? 0.8 : 0; x: line.width * root.from / Math.max(1, root.len); width: line.width * (root.to - root.from) / Math.max(1, root.len); y: -win.u(15); height: Math.max(1, win.u(1.5)); color: ndPal.accent; Behavior on opacity { NumberAnimation { duration: 200 } } }
            component Mark: Item {
              id: mk
              property real sec: 0
              property int side: 1
              signal drag(real s)
              visible: root.len > 0; opacity: win.hints ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 200 } }
              x: line.width * sec / Math.max(1, root.len); y: -win.u(15)
              Rectangle { x: mk.side > 0 ? 0 : -width; width: Math.max(1, win.u(2)); height: win.u(12); color: ndPal.accent }
              Rectangle { x: mk.side > 0 ? 0 : -width; width: win.u(6); height: Math.max(1, win.u(2)); color: ndPal.accent }
              MouseArea { x: mk.side > 0 ? -win.u(12) : 0; y: -win.u(10); width: win.u(12); height: win.u(26); enabled: root.rec === ""; cursorShape: Qt.SizeHorCursor
                onPositionChanged: e => { var q = mapToItem(line, e.x, 0); mk.drag(q.x / line.width * root.len) } }
            }
            Mark { sec: root.from; side: 1; onDrag: s => { root.marked = true; root.mark(Math.min(s, root.to - 1), root.to) } }
            Mark { sec: root.to; side: -1; onDrag: s => { root.marked = true; root.mark(root.from, Math.max(s, root.from + 1)) } }
          }
          component Small: NdT { cross: win; size: 19; color: ndPal.sub; font.family: win.mono }
          Small { px: 54; cy: 655; text: win.mmss(root.at); opacity: win.grow }
          Small { edge: 526; cy: 655; text: root.len > 0 ? win.mmss(root.len) : "--:--"; opacity: win.grow }
          Small { cx: 290; cy: 655; size: 15; color: ndPal.accent; opacity: win.hints && root.len > 0 ? 1 : 0; text: win.mmss(root.from) + " – " + win.mmss(root.to) + "  ·  " + Math.round(root.to - root.from) + ndPal.tr(" s", " с") }

          // ── ромб или текст песни ──
          ShaderEffect {
            visible: !words.visible
            readonly property real side: 23
            readonly property real cell: win.u(6)
            readonly property real full: 0.66
            readonly property real t: win.t
            // уровни дёрганые: пятно догоняет их плавно
            property real low: page.live ? Math.min(1, ((sound.levels[0] || 0) + (sound.levels[1] || 0) + (sound.levels[2] || 0)) / 3 + 0.25 * page.beat) : 0.42 + 0.06 * Math.sin(win.t * 1.3)
            property real mid: page.live ? ((sound.levels[6] || 0) + (sound.levels[8] || 0) + (sound.levels[10] || 0)) / 3 : 0.3
            Behavior on low { NumberAnimation { duration: 90 } }
            Behavior on mid { NumberAnimation { duration: 140 } }
            readonly property real come: Math.max(0.001, win.grow)
            readonly property color ink: ndPal.ink
            readonly property color tone: tint.tone
            readonly property color idle: ndPal.mix(ndPal.win, ndPal.faint, 0.55)
            width: side * cell; height: width; x: win.u(290) - width / 2; y: win.u(785) - height / 2
            fragmentShader: Qt.resolvedUrl("shaders/nddiamond.frag.qsb")
          }
          Item {
            id: words
            visible: root.flag("ndStoryLyrics") && root.song
            x: win.u(54); y: win.u(690); width: win.u(472); height: win.u(196)
            readonly property var row: i => lyr.synced && i >= 0 && i < lyr.lines.length ? lyr.lines[i].text || "♪" : ""
            component Verse: Text { width: words.width; horizontalAlignment: Text.AlignLeft; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; textFormat: Text.PlainText; font { family: ndPal.font; pixelSize: win.fs(16) } color: ndPal.faint }
            Column {
              anchors.verticalCenter: parent.verticalCenter; spacing: win.u(10)
              Verse { text: words.row(root.idx - 1); maximumLineCount: 1; height: win.u(20) }
              Verse { text: lyr.synced ? root.idx < 0 ? "· · ·" : words.row(root.idx) : lyr.state === "loading" ? ndPal.tr("Looking for the lyrics", "Ищу текст") : lyr.state === "off" ? ndPal.tr("Lyrics are switched off", "Поиск текста выключен") : ndPal.tr("No timed lyrics", "Текста со временем нет")
                color: lyr.synced ? ndPal.ink : ndPal.sub; font { pixelSize: win.fs(lyr.synced ? 27 : 17); weight: Font.Medium } }
              Verse { visible: text !== ""; text: rom.at(root.idx); color: tint.tone; font.pixelSize: win.fs(17) }
              Verse { text: words.row(root.idx + 1); maximumLineCount: 1 }
            }
          }

          // ── низ ──
          Item {
            opacity: win.hints || root.news !== "" || root.rec === "save" || root.rec === "prep" ? 1 : 0
            Behavior on opacity { enabled: root.rec === ""; NumberAnimation { duration: 260 } }
            component Hint: NdT {
              id: hint
              property string say: ""
              signal tap()
              property bool lit: false
              cross: win; cy: 911; size: 18; font.family: win.mono; text: say; color: lit ? ndPal.sub : ndPal.faint; visible: root.news === "" && root.rec === ""
              MouseArea { anchors { fill: parent; margins: -4 } cursorShape: Qt.PointingHandCursor; onClicked: hint.tap() }
            }
            Hint { id: h1; px: 54; say: "S " + ndPal.tr("settings", "вид"); lit: root.menu; onTap: root.menu = !root.menu }
            Hint { id: h2; px: h1.x / win.k + h1.width / win.k + 20; say: "B " + ndPal.tr("beat", "такт"); lit: root.flag("ndStoryBeat"); onTap: root.put("ndStoryBeat", !root.flag("ndStoryBeat")) }
            Hint { px: h2.x / win.k + h2.width / win.k + 20; say: "L " + ndPal.tr("lyrics", "текст"); lit: root.flag("ndStoryLyrics"); onTap: root.put("ndStoryLyrics", !root.flag("ndStoryLyrics")) }
            Hint { edge: 526; say: "R " + ndPal.tr("record", "запись"); lit: true; onTap: root.start() }
            NdT { cross: win; px: 54; cy: 911; size: 15; w: 472; visible: root.rec !== "" || root.news !== ""; color: root.bad && root.rec === "" ? ndPal.alert : ndPal.sub; elide: Text.ElideMiddle
              text: root.rec === "prep" ? "" : root.rec === "save" ? "" : root.news }
          }

          // ── настройки ──
          NdBox {
            id: sets
            visible: root.menu && root.rec === ""
            pal: ndPal; arm: win.u(14); thick: 2
            x: win.u(54); y: win.u(170); width: win.u(472); height: win.u(66 + rows.length * 38)
            property int sel: 0
            readonly property var rows: [
              { t: ndPal.tr("Name after //", "Имя после //"), k: "ndStoryName", text: true }, { t: ndPal.tr("Move to the music", "Двигаться в такт"), k: "ndStoryBeat" },
              { t: ndPal.tr("Lyrics instead of the diamond", "Текст песни вместо ромба"), k: "ndStoryLyrics" }, { t: ndPal.tr("Romaji", "Ромадзи"), k: "ndRomaji" },
              { t: ndPal.tr("Length of the clip", "Длина отрывка"), k: "ndStoryLen", num: true }]
            function change(r, d) { if (r.text) { name.text = String(root.host.value(r.k) || ""); name.visible = true; name.forceActiveFocus(); name.selectAll() } else if (r.num) root.put(r.k, Math.max(5, Math.min(60, root.clip + (d || 1) * 5))); else root.put(r.k, !root.flag(r.k)) }
            function key(e) {
              if (e.key === Qt.Key_Escape) root.menu = false
              else if (e.key === Qt.Key_Down || e.key === Qt.Key_Tab) sel = (sel + 1) % rows.length
              else if (e.key === Qt.Key_Up || e.key === Qt.Key_Backtab) sel = (sel + rows.length - 1) % rows.length
              else if (e.key === Qt.Key_Left) { if (!rows[sel].text) change(rows[sel], -1) }
              else if (e.key === Qt.Key_Right || e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) change(rows[sel], 1)
              else return false
              return true
            }
            MouseArea { anchors.fill: parent }
            NdT { cross: win; px: 20; cy: 26; size: 16; gap: 2; font.weight: Font.Medium; text: ndPal.tr("STORY", "ИСТОРИЯ") }
            NdT { cross: win; edge: 452; cy: 26; size: 14; color: ndPal.sub; text: ndPal.tr("Esc close", "Esc закрыть") }
            Rectangle { x: 1; y: win.u(48); width: parent.width - 2; height: 1; color: ndPal.line }
            Repeater {
              model: sets.rows
              Item {
                id: row
                required property var modelData
                required property int index
                readonly property bool hot: sets.sel === index
                x: win.u(10); y: win.u(56 + index * 38); width: win.u(452); height: win.u(36)
                Rectangle { anchors.fill: parent; visible: row.hot; color: "transparent"; border { width: 1; color: ndPal.ink } }
                NdT { cross: win; px: 12; cy: 18; size: 16; w: 270; text: row.modelData.t }
                NdT { cross: win; edge: 440; cy: 18; size: 16; w: 170; visible: !(name.visible && row.modelData.text === true); color: row.modelData.text || row.modelData.num ? ndPal.sub : root.flag(row.modelData.k) ? ndPal.accent : ndPal.faint
                  text: row.modelData.text ? String(root.host.value(row.modelData.k) || Quickshell.env("USER") || "") : row.modelData.num ? "‹  " + root.clip + ndPal.tr(" s", " с") + "  ›" : root.flag(row.modelData.k) ? ndPal.tr("on", "вкл") : ndPal.tr("off", "выкл") }
                MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onEntered: sets.sel = row.index; onClicked: e => sets.change(row.modelData, e.x < width * 0.8 && row.modelData.num ? -1 : 1) }
              }
            }
            TextInput {
              id: name
              visible: false; x: win.u(290); y: win.u(56); width: win.u(160); height: win.u(36); verticalAlignment: TextInput.AlignVCenter; horizontalAlignment: TextInput.AlignRight
              color: ndPal.ink; selectionColor: ndPal.accent; maximumLength: 40; clip: true; font { family: ndPal.font; pixelSize: win.fs(16) }
              function done(keep) { if (!visible) return; visible = false; if (keep) root.put("ndStoryName", text.trim()); keys.forceActiveFocus() }
              Keys.onPressed: e => { if (e.key === Qt.Key_Escape) { done(false); e.accepted = true } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { done(true); e.accepted = true } }
              onActiveFocusChanged: if (!activeFocus) done(true)
            }
          }
        }
      }
    }
  }
}
