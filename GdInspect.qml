import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Wayland

// Полноэкранный плеер Guardian — осмотр экзотики: слева обложка золотой плиткой, название, круглые «перки» (перемешать,
// назад, пауза, вперёд, повтор), плееры плитками и громкость; справа текст песни, «Осталось» крупно и спектр полосами
// характеристик; снизу линия трека. Клавиши: пробел — пауза, ←→ — трек, −+ — громкость, S — перемешать, R — повтор,
// L — текст, Esc — закрыть. Открывается как PlayerFull (host.playerFull), когда вид плеера — guardian.
PanelWindow {
  id: win
  required property var host
  required property var card
  readonly property bool on: host.playerFull && card.style === "guardian"
  readonly property var player: host.trackPlayer
  readonly property var lyrics: host.lyrics
  GdPal { id: gp }
  readonly property color ink: "#e8eaea"
  readonly property color dim: "#aeb4b7"
  component T: Text { color: win.ink; font { family: gp.font; pixelSize: 14; features: { "tnum": 1 } } textFormat: Text.PlainText; elide: Text.ElideRight }

  property real k: on ? 1 : 0
  Behavior on k { NumberAnimation { duration: win.on ? 320 : 180; easing.type: Easing.OutCubic } }
  visible: on || k > 0.01
  screen: host.focusedScreen
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Normal
  exclusiveZone: 0
  color: "transparent"
  WlrLayershell.namespace: "omarchy-player-full"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: on ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  Timer { interval: 500; repeat: true; running: win.on && !!win.player; onTriggered: if (win.player) win.player.positionChanged() }

  function close() { host.playerFull = false }
  function fmt(x) { x = Math.max(0, Math.floor(x || 0)); var h = Math.floor(x / 3600), m = Math.floor(x % 3600 / 60); return (h ? h + ":" + ("0" + m).slice(-2) : m) + ":" + ("0" + (x % 60)).slice(-2) }
  readonly property real len: player && player.length > 0 ? player.length : 0
  readonly property real pos: player ? player.position : 0
  property bool words: true
  readonly property var sink: Pipewire.defaultAudioSink
  PwObjectTracker { objects: win.on && win.sink ? [win.sink] : [] }
  readonly property real vol: sink && sink.audio ? sink.audio.volume : 0
  function louder(d) { if (sink && sink.audio) sink.audio.volume = Math.max(0, Math.min(1, vol + d * 0.05)) }
  function act(id) {
    var p = player
    if (!p) return
    if (id === "prev") p.previous(); else if (id === "next") p.next(); else if (id === "play" || id === "pause") p.togglePlaying()
    else if (id === "shuffle") { if (p.shuffleSupported) p.shuffle = !p.shuffle }
    else if (id === "loop" && p.loopSupported) p.loopState = p.loopState === MprisLoopState.None ? MprisLoopState.Playlist : p.loopState === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
  }
  // уровни cava — в семь полос
  function band(i) {
    var l = host.levels || [], a = Math.floor(i * l.length / 7), b = Math.max(a + 1, Math.floor((i + 1) * l.length / 7)), s = 0
    if (!l.length) return 0
    for (var j = a; j < b; j++) s += Number(l[j]) || 0
    return Math.min(1, s / (b - a))
  }

  FocusScope {
    anchors.fill: parent
    focus: true
    Connections { target: win; function onOnChanged() { if (win.on) keysItem.forceActiveFocus() } }
    Item {
      id: keysItem
      focus: true
      Keys.onPressed: e => {
        var s = String(e.text).toLowerCase(), i = s === "" ? -1 : "ыкдй".indexOf(s)
        if (i >= 0) s = "srlq"[i]
        e.accepted = true
        if (e.key === Qt.Key_Escape || s === "q") win.close()
        else if (e.key === Qt.Key_Space) win.act("pause")
        else if (e.key === Qt.Key_Left) win.act("prev")
        else if (e.key === Qt.Key_Right) win.act("next")
        else if (s === "-" || e.key === Qt.Key_Down) win.louder(-1)
        else if (s === "+" || s === "=" || e.key === Qt.Key_Up) win.louder(1)
        else if (s === "s") win.act("shuffle")
        else if (s === "r") win.act("loop")
        else if (s === "l") win.words = !win.words
        else e.accepted = false
      }
    }

    // фон: обои под тёмной вуалью
    Item {
      anchors.fill: parent; opacity: win.k
      Rectangle { anchors.fill: parent; color: gp.night }
      Image { y: -(win.screen ? win.screen.height - win.height : 0); width: parent.width; height: win.screen ? win.screen.height : parent.height; source: win.visible ? "file://" + Quickshell.env("HOME") + "/.local/state/omarchy/current/background" : ""; sourceSize.width: 1920; fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false }
      Rectangle { anchors.fill: parent; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Qt.rgba(0.03, 0.035, 0.047, 0.88) } GradientStop { position: 0.6; color: Qt.rgba(0.03, 0.035, 0.047, 0.42) } GradientStop { position: 1; color: Qt.rgba(0.03, 0.035, 0.047, 0.68) } } }
      MouseArea { anchors.fill: parent; onClicked: win.close(); onWheel: e => win.louder(e.angleDelta.y > 0 ? 1 : -1) }
    }

    Item {
      id: stage
      width: 1440; height: 860
      anchors.centerIn: parent
      scale: Math.min(win.width / 1440, win.height / 860) * (0.98 + 0.02 * win.k)
      opacity: win.k

      // ── предмет ──
      Rectangle {
        x: 110; y: 56; width: 80; height: 80
        gradient: Gradient { GradientStop { position: 0; color: gp.rarity("exotic").top } GradientStop { position: 1; color: gp.rarity("exotic").bottom } }
        border { width: 2; color: gp.rarity("exotic").border }
        GdIcon { anchors.centerIn: parent; size: 42; kind: "music"; color: "#ffffff"; visible: cover.status !== Image.Ready }
        Image { id: cover; anchors { fill: parent; margins: 2 } source: win.player ? String(win.player.trackArtUrl || "") : ""; sourceSize: Qt.size(256, 256); fillMode: Image.PreserveAspectCrop; asynchronous: true }
      }
      T { x: 214; y: 60; width: 560; text: win.player && win.player.trackTitle ? win.player.trackTitle.toUpperCase() : gp.tr("NOTHING IS PLAYING", "НИЧЕГО НЕ ИГРАЕТ"); color: "#ffffff"; font { pixelSize: text.length > 22 ? 30 : 42; weight: Font.Bold; letterSpacing: -1 } height: 50; verticalAlignment: Text.AlignVCenter }
      T { x: 214; y: 112; width: 560; text: win.player ? [win.player.trackArtist, win.player.trackAlbum].filter(x => x).join(" · ") : ""; color: "#c9cdcf"; font.pixelSize: 18 }
      GdRule { pal: gp; ink: "#ffffff"; x: 110; y: 164; width: 560 }

      T { x: 110; y: 194; text: gp.tr("Controls", "Управление"); color: win.dim }
      Row {
        x: 110; y: 222; spacing: 16
        Repeater {
          model: ["shuffle", "prev", win.player && win.player.isPlaying ? "pause" : "play", "next", "loop"]
          Rectangle {
            id: perk
            required property string modelData
            required property int index
            readonly property var p: win.player
            readonly property bool can: !!p && (index === 0 ? p.shuffleSupported : index === 4 ? p.loopSupported : index === 1 ? p.canGoPrevious : index === 3 ? p.canGoNext : true)
            readonly property bool lit: index === 2 || (index === 0 && can && p.shuffle) || (index === 4 && can && p.loopState !== MprisLoopState.None)
            width: 62; height: 62; radius: 31
            opacity: can ? 1 : 0.4
            color: lit ? gp.mix(gp.night, gp.accent, index === 2 ? 0.66 : 0.46) : Qt.rgba(1, 1, 1, ph.hovered ? 0.16 : 0.06)
            border { width: 2; color: lit ? "#ffffff" : Qt.rgba(1, 1, 1, ph.hovered ? 0.9 : 0.4) }
            GdIcon { anchors.centerIn: parent; size: 30; kind: perk.modelData; color: "#ffffff" }
            T { visible: perk.index === 4 && perk.lit && perk.p.loopState === MprisLoopState.Track; anchors { right: parent.right; bottom: parent.bottom; margins: 4 } text: "1"; color: "#ffffff"; font { pixelSize: 13; weight: Font.Bold } }
            HoverHandler { id: ph; enabled: perk.can; cursorShape: Qt.PointingHandCursor }
            TapHandler { enabled: perk.can; onTapped: win.act(perk.modelData) }
          }
        }
      }

      T { x: 110; y: 318; text: gp.tr("Players", "Плееры"); color: win.dim }
      Row {
        x: 110; y: 346; spacing: 12
        Repeater {
          model: Mpris.players.values.slice(0, 6)
          Item {
            id: src
            required property var modelData
            readonly property bool cur: modelData === win.player
            width: 72; height: 72
            GdTile { id: tl; pal: gp; rarity: src.modelData.isPlaying ? "exotic" : "rare"; icon: src.modelData.isPlaying ? "play" : "music"; hot: sh.hovered || src.cur }
            Rectangle { visible: ai.status === Image.Ready; anchors { left: parent.left; bottom: parent.bottom; margins: 4 } width: 22; height: 22; color: Qt.rgba(0, 0, 0, 0.5); Image { id: ai; anchors { fill: parent; margins: 2 } source: Quickshell.iconPath(String(src.modelData.desktopEntry || ""), true); sourceSize: Qt.size(36, 36) } }
            HoverHandler { id: sh; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: src.modelData.togglePlaying() }
          }
        }
      }

      T { x: 110; y: 452; text: gp.tr("Source", "Источник"); color: win.dim }
      Rectangle { x: 110; y: 480; width: 44; height: 44; color: "#ffffff"; GdIcon { anchors.centerIn: parent; size: 26; kind: win.sink && win.sink.audio && win.sink.audio.muted ? "vol-off" : "vol"; level: win.vol < 0.34 ? 0 : win.vol < 0.67 ? 1 : 2; color: "#15181c" } }
      T { x: 168; y: 482; width: 400; text: win.player ? win.player.identity : "—"; color: "#ffffff"; font { pixelSize: 15; weight: Font.Bold } }
      T { x: 168; y: 503; width: 400; text: (win.sink ? (win.sink.nickname || win.sink.description || win.sink.name) + ", " : "") + gp.tr("volume ", "громкость ") + Math.round(win.vol * 100); color: win.dim; font.pixelSize: 13 }

      // ── текст песни ──
      LyricsLines {
        x: 850; y: 60; width: 480; height: 350
        lyrics: win.lyrics; skin: win.card.skin || ({}); fontSize: 21; lineGap: 12
        visible: win.words && win.lyrics.state !== "idle" && !!win.card.skin
      }
      // ── осталось и спектр ──
      T { x: 950; width: 380; y: 432; horizontalAlignment: Text.AlignRight; text: gp.tr("Left", "Осталось"); font.pixelSize: 16 }
      T { x: 950; width: 380; y: 450; horizontalAlignment: Text.AlignRight; text: win.fmt(win.len - win.pos); color: "#ffffff"; font { pixelSize: 54; weight: Font.Bold; letterSpacing: -2 } }
      Column {
        x: 950; y: 532; spacing: 2
        Repeater {
          model: gp.ru ? ["Саб-бас", "Бас", "Низ", "Середина", "Верх середины", "Верх", "Воздух"] : ["Sub-bass", "Bass", "Low", "Middle", "Upper middle", "High", "Air"]
          GdBar { required property string modelData; required property int index; pal: gp; width: 380; labelW: 118; valueW: 34; ink: win.ink; tint: "#f2f2f0"; label: modelData; v: win.band(index); value: String(Math.round(v * 100)) }
        }
      }

      // ── трек ──
      Rectangle {
        id: line
        x: 110; y: 758; width: 1220; height: 6
        color: Qt.rgba(1, 1, 1, 0.22)
        Rectangle { width: win.len > 0 ? Math.round(parent.width * Math.min(1, win.pos / win.len)) : 0; height: 6; color: "#ffffff" }
        Rectangle { visible: lh.containsMouse; x: lh.mouseX - 10; y: -5; width: 2; height: 16; color: gp.gold }
        MouseArea { id: lh; anchors { fill: parent; margins: -10 } hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: e => { if (win.player && win.player.canSeek && win.len > 0) win.player.position = Math.max(0, Math.min(1, (e.x - 10) / line.width)) * win.len } }
      }
      T { x: 110; y: 774; text: win.fmt(win.pos); color: "#c9cdcf"; font.pixelSize: 13 }
      T { x: 1230; y: 774; width: 100; horizontalAlignment: Text.AlignRight; text: win.fmt(win.len); color: "#c9cdcf"; font.pixelSize: 13 }
      Row {
        anchors { right: parent.right; rightMargin: 44; bottom: parent.bottom; bottomMargin: 15 } spacing: 22
        Repeater { model: [["␣", gp.tr("Pause", "Пауза")], ["←→", gp.tr("Track", "Трек")], ["−+", gp.tr("Volume", "Громкость")], ["L", gp.tr("Lyrics", "Текст")], ["Esc", gp.tr("Close", "Закрыть")]]
          GdKey { required property var modelData; pal: gp; cap: modelData[0]; label: modelData[1]; ink: win.ink; size: 13 } }
      }
    }
  }
}
