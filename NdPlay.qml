import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// Плеер Nodes — страница центра: «nd cross play» (Super+Alt+M). Облик — от Spotify Story: мозаика из обложки по спектру,
// расшифровка названия, оранжевый берётся из обложки. Справа — перемотка и кнопки (клавиша написана на каждой), снизу — текст песни.
// Пробел — пауза, ← → — на 5 с, Shift+← → — трек, ↑ ↓ — громкость, L — текст, B — в такт, S — Spotify Story, Tab — другой плеер.
Item {
  id: root
  required property var cross
  required property bool live
  readonly property var pal: cross.pal
  readonly property var host: cross.host
  function u(v) { return cross.u(v) }
  function fs(v) { return cross.fs(v) }
  property string query: ""
  property string focusId: ""

  // ── что играет ──
  readonly property var list: Mpris.players.values.filter(p => p && String(p.trackTitle || "") !== "")
  property var chosen: null
  readonly property var player: chosen && list.indexOf(chosen) !== -1 ? chosen : host.trackPlayer || null
  readonly property bool song: player !== null && String(player.trackTitle || "") !== ""
  readonly property bool playing: song && player.isPlaying
  readonly property string trackKey: song ? player.trackTitle + "|" + player.trackArtist : ""
  readonly property real len: song ? Number(player.length) || 0 : 0
  readonly property bool seeks: song && player.canSeek && len > 0
  readonly property bool words: host.flag("ndPlayLyrics") && lyr.enabled
  readonly property bool beats: host.flag("ndStoryBeat")
  // текст ищется для плеера, который выбрал хозяин; для другого — не показываем чужой
  readonly property bool sung: words && song && player === lyr.player && lyr.lines.length > 0
  NdSound { id: snd; wanted: root.live && root.playing; bars: 20; caps: true }
  Lyrics { id: lyr; host: root.host; wanted: root.live && root.host.flag("ndPlayLyrics") }
  NdTone { id: tint; art: root.song ? String(root.player.trackArtUrl || "") : ""; base: root.pal.accent; light: root.pal.light }
  property real at: 0
  property int idx: -1
  function tick() { if (!player) return; at = Number(player.position) || 0; idx = lyr.synced ? lyr.lineAt(at) : -1 }
  Timer { interval: root.sung ? 200 : 500; repeat: true; triggeredOnStart: true; running: root.live && root.song; onTriggered: root.tick() }
  function mmss(s) { s = Math.max(0, Math.floor(s)); return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0") }

  function toggle() { if (!song) { cross.close(); Quickshell.execDetached(["omarchy-launch-or-focus", "spotify"]) } else if (player.canTogglePlaying) player.togglePlaying() }
  function step(d) { if (!player) return; if (d > 0 && player.canGoNext) player.next(); else if (d < 0 && player.canGoPrevious) player.previous() }
  function seek(s) { if (!seeks) return; player.position = Math.max(0, Math.min(len - 0.5, s)); Qt.callLater(tick) }
  function louder(d) { var a = cross.st.sink && cross.st.sink.audio; if (!a) return; a.muted = false; a.volume = Math.max(0, Math.min(1, Math.round((a.volume + d * 0.05) * 100) / 100)) }
  function put(k, v) { var o = {}; o[k] = v; host.saveKeys(o) }
  function other() { if (list.length < 2) return; chosen = list[(list.indexOf(player) + 1) % list.length] }
  function story() { cross.close(); Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.event('nd story open')"]) }

  property real come: 0
  NumberAnimation { id: intro; target: root; property: "come"; from: 0; to: 1; duration: 900 }
  function enter() { intro.restart(); title.again(); artist.again(); head.again() }
  function begin(text) { chosen = null; focusId = ""; tick(); enter() }
  onTrackKeyChanged: if (live) { at = 0; enter() }
  readonly property real calm: beats ? 0 : 1

  function key(e) {
    if (e.modifiers & (Qt.ControlModifier | Qt.AltModifier)) return false
    var c = e.nativeScanCode, big = (e.modifiers & Qt.ShiftModifier) !== 0      // буквы — по месту клавиши: в русской раскладке те же
    if (e.key === Qt.Key_Space || e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (!e.isAutoRepeat) toggle() }
    else if (e.key === Qt.Key_Left) { if (big) step(-1); else seek(at - 5) }
    else if (e.key === Qt.Key_Right) { if (big) step(1); else seek(at + 5) }
    else if (e.key === Qt.Key_Up) louder(1)
    else if (e.key === Qt.Key_Down) louder(-1)
    else if (e.key === Qt.Key_Tab) other()
    else if (c === 46) put("ndPlayLyrics", !host.flag("ndPlayLyrics"))
    else if (c === 56) put("ndStoryBeat", !beats)
    else if (c === 39) story()
    else return false
    return true
  }
  function wheel(d) { louder(d) }
  function sway(slot) { return 0 }
  readonly property real dy: sung ? -60 : 0          // под текст песни страница поднимается
  function over(p) { return p.x >= -486 && p.x <= 508 && p.y >= -260 + dy && p.y <= (sung ? 270 : 156) }

  // ── кнопки: [что, клавиша, действие, включена] ──
  readonly property var chips: {
    var t = pal.tr, space = t("SPACE", "ПРОБЕЛ")
    if (!song) return [{ x: 44, y: 0, w: 212, t: t("OPEN SPOTIFY", "ОТКРЫТЬ SPOTIFY"), k: "ENTER", on: true, act: () => toggle() }]
    return [{ x: 44, y: -34, w: 142, t: playing ? t("PAUSE", "ПАУЗА") : t("PLAY", "ИГРАТЬ"), k: space, on: true, act: () => toggle() },
      { x: 194, y: -34, w: 141, t: t("PREV", "НАЗАД"), k: "⇧←", act: () => step(-1) }, { x: 343, y: -34, w: 141, t: t("NEXT", "ДАЛЬШЕ"), k: "⇧→", act: () => step(1) },
      { x: 44, y: 98, w: 142, t: t("LYRICS", "ТЕКСТ"), k: "L", lit: host.flag("ndPlayLyrics"), act: () => put("ndPlayLyrics", !host.flag("ndPlayLyrics")) },
      { x: 194, y: 98, w: 141, t: t("BEAT", "В ТАКТ"), k: "B", lit: beats, act: () => put("ndStoryBeat", !beats) }, { x: 343, y: 98, w: 141, t: t("STORY", "ИСТОРИЯ"), k: "S", act: () => story() }]
  }
  readonly property var cells: {
    var out = chips.map((c, i) => ({ id: "chip:" + i, mouse: true, x: c.x, y: c.y + dy, w: c.w, h: 36, pad: 3, act: c.act }))
    if (song) out.push({ id: "bar", mouse: true, x: 44, y: -106 + dy, w: 440, h: 22, pad: 2, act: px => { if (px !== undefined) seek(px / 440 * len) } },
      { id: "vol", mouse: true, x: 44, y: 44 + dy, w: 440, h: 22, pad: 2, act: px => { var a = cross.st.sink && cross.st.sink.audio; if (a && px !== undefined) { a.muted = false; a.volume = Math.round(px / 440 * 100) / 100 } } },
      { id: "art", mouse: true, x: -484, y: -240 + dy, w: 480, h: 384, pad: 6, act: () => toggle() })
    if (list.length > 1) out.push({ id: "other", mouse: true, x: 330, y: -243 + dy, w: 154, h: 26, pad: 2, act: () => other() })
    return out
  }

  Item {
    y: root.u(root.dy)
    Behavior on y { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
    // надписи — на плашке: под ними размытый номер стола
    NdBox { pal: root.pal; arm: root.u(17); thick: 2; x: root.pal.snap(root.u(22)); y: root.pal.snap(root.u(-250)); width: root.u(484); height: root.u(404); opacity: Math.min(1, root.come * 3) }
    Rectangle { x: root.u(-4); y: root.u(-48) - 1; width: root.u(26); height: 2; color: tint.tone; opacity: root.come }
    NdMosaic { x: root.u(-484); y: root.u(-240); win: root; sound: snd; art: tint.art; tone: tint.tone; back: root.pal.dim; beat: root.beats ? snd.beat : 0; calm: root.calm; come: root.come }

    NdDecode { id: head; cross: root.cross; tech: true; px: 44; cy: -230; size: 13; gap: 2; w: 280; color: root.pal.sub; say: (root.song ? String(root.player.identity || "") : root.pal.tr("MUSIC", "МУЗЫКА")).toUpperCase() }
    NdT { visible: root.list.length > 1; cross: root.cross; tech: true; edge: 484; cy: -230; size: 12; gap: 1; color: root.pal.sub; text: (root.list.indexOf(root.player) + 1) + " / " + root.list.length + "   TAB" }
    TextMetrics { id: wide; font { family: root.pal.font; pixelSize: 34 } text: title.say }
    NdDecode { id: title; cross: root.cross; readonly property real fit: Math.max(0.6, Math.min(1, 436 / Math.max(1, wide.width))); px: 44; cy: -192; size: 34 * fit; w: 440; wait: 120; font.weight: Font.Medium
      say: root.song ? String(root.player.trackTitle) : root.pal.tr("Nothing playing", "Ничего не играет") }
    NdDecode { id: artist; cross: root.cross; px: 44; cy: -154; size: 18; w: 440; wait: 220; color: root.pal.sub
      say: root.song ? [root.player.trackArtist, root.player.trackAlbum].filter(x => String(x || "") !== "").join("  ·  ") : "" }

    component Blocks: Item {
      id: bl
      property real part: 0
      property color ink: root.pal.ink
      Repeater { model: 44; Rectangle { required property int index; x: root.u(44 + index * 10); width: root.u(7); height: width; color: index < Math.max(bl.part > 0 ? 1 : 0, Math.round(bl.part * 44)) ? bl.ink : root.pal.line } }
    }
    Blocks { visible: root.song; y: root.u(-98); ink: tint.tone; part: root.len > 0 ? Math.min(1, root.at / root.len) : 0 }
    NdT { visible: root.song; cross: root.cross; tech: true; px: 44; cy: -70; size: 13; color: root.pal.sub; text: root.mmss(root.at) }
    NdT { visible: root.song && root.len > 0; cross: root.cross; tech: true; edge: 484; cy: -70; size: 13; color: root.pal.sub; text: root.mmss(root.len) }
    Blocks { visible: root.song; y: root.u(52); part: root.cross.st.vol; ink: root.cross.st.muted ? root.pal.sub : root.pal.ink }
    NdT { visible: root.song; cross: root.cross; tech: true; px: 44; cy: 30; size: 12; gap: 1.4; color: root.pal.sub; text: root.pal.tr("VOLUME", "ГРОМКОСТЬ") }
    NdT { visible: root.song; cross: root.cross; tech: true; edge: 484; cy: 30; size: 12; gap: 1; color: root.pal.sub; text: "↑ ↓   " + (root.cross.st.muted ? root.pal.tr("OFF", "ВЫКЛ") : Math.round(root.cross.st.vol * 100)) }
    Repeater {
      model: root.chips.length
      Rectangle {
        id: chip
        required property int index
        readonly property var d: root.chips[index] || ({ x: 0, y: 0, w: 0, t: "", k: "" })
        x: root.u(d.x); y: root.u(d.y); width: root.u(d.w); height: root.u(36)
        color: d.on ? root.pal.ink : root.pal.alpha(root.pal.box, 0.6); border { width: d.on ? 0 : 1; color: root.pal.line }
        Rectangle { visible: !!chip.d.lit; x: root.u(10); anchors.verticalCenter: parent.verticalCenter; width: root.u(7); height: width; color: tint.tone }
        NdT { cross: root.cross; px: chip.d.lit !== undefined ? 24 : 12; cy: 18; size: 12.5; font.weight: Font.Medium; text: chip.d.t; color: chip.d.on ? root.pal.inv : root.pal.ink }
        NdT { cross: root.cross; edge: chip.d.w - 10; cy: 18; size: 11; text: chip.d.k; color: chip.d.on ? root.pal.mix(root.pal.ink, root.pal.inv, 0.6) : root.pal.sub }
      }
    }
  }

  // ── текст песни: прошлая строка, та, что звучит, следующая ──
  Item {
    visible: root.sung
    NdBox { pal: root.pal; arm: root.u(17); thick: 1; x: root.pal.snap(root.u(-484)); y: root.pal.snap(root.u(120)); width: root.u(990); height: root.u(148) }
    Rectangle { x: root.u(264) - 1; y: root.u(94); width: 2; height: root.u(26); color: root.pal.ink; opacity: 0.75 }
    function row(d) { if (lyr.synced) { var l = lyr.lines[root.idx + d]; return l ? String(l.text || "♪") : "" } return d === 0 ? root.pal.tr("The lyrics have no timing: Super+Y", "У текста нет времени: Super+Y") : "" }
    id: song_
    NdT { cross: root.cross; cx: 11; cy: 146; size: 15; w: 960; color: root.pal.faint; text: song_.row(-1) }
    NdT { id: cur; cross: root.cross; cx: 11; cy: 193; size: lyr.synced ? 27 : 15; w: 960; font.weight: Font.Medium; text: song_.row(0)
      onTextChanged: rise.restart()
      NumberAnimation { id: rise; target: cur; property: "opacity"; from: 0.25; to: 1; duration: 220 } }
    NdT { cross: root.cross; cx: 11; cy: 240; size: 15; w: 960; color: root.pal.sub; text: song_.row(1) }
  }
}
