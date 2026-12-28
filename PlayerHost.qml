import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Mpris

// Панель плеера у каждого райса (Super+Alt+M → omarchy-shell widgets togglePlayer). Окно справа на 39 % высоты экрана
// с фокусом мыши, вид — по райсу (playerStyle: auto → partFor), файл players/Player<Вид>.qml. Данные — MPRIS
// (Quickshell.Services.Mpris): играющий плеер, иначе первый с треком. API вида (как у плеера Unit-3):
//   свойства mpTitle, mpArtist, mpCoverUrl, mpPlaying, mpPosition (с), mpLength (с), shown;
//   сигналы playPause, nextTrack, prevTrack, seek(secs), lyricsToggled, fullscreenRequested; свойство lyricsOpen;
//   skin — облик полосы текста и полного экрана (PlayerBase.mkSkin); функция toggleVisible() — показать / спрятать.
// Окно живёт ещё 700 мс после закрытия, чтобы вид успел доиграть уход; щелчки сквозь пустое место проходят (mask).
PanelWindow {
  id: win
  required property var host

  // вид: playerStyle из widgets.json, auto — по райсу (style.json «rice» / «id»), без райса — surface (цвета темы)
  readonly property var files: ({
    hex: "players/PlayerHx.qml", guardian: "players/PlayerGd.qml",
    unit3: "players/PlayerUnit3.qml", bruteon: "players/PlayerBruteon.qml", cozytile: "players/PlayerCozytile.qml",
    rumda: "players/PlayerRumda.qml", surface: "players/PlayerSurface.qml", yami: "players/PlayerYami.qml",
    dotmatrix: "players/PlayerDots.qml", glyph: "players/PlayerDots.qml", vitreus: "players/PlayerVitreus.qml",
    space: "players/PlayerSpace.qml", crt: "players/PlayerCrt.qml", modern: "players/PlayerModern.qml", quest: "players/PlayerQuest.qml", room: "players/PlayerRoom.qml", handheld: "players/PlayerHh.qml", fantasy: "players/PlayerFx.qml", angelos: "players/PlayerAng.qml", mono: "players/PlayerMono.qml", wired: "players/PlayerWired.qml"
  })
  readonly property string style: {
    var v = String(host.value("playerStyle") || "auto")
    if (files[v] || v === "nodes") return v          // nodes — страница центра (NdPlay.qml), здесь окна нет
    if (host.rice === "nodes") return v === "auto" ? "nodes" : "surface"
    return files[host.rice] ? host.rice : "surface"
  }

  readonly property var player: host.trackPlayer
  // позиция MPRIS сама не обновляется — дёргаем раз в секунду, пока панель на экране
  Timer { interval: 1000; repeat: true; running: win.visible && !!win.player; onTriggered: if (win.player) win.player.positionChanged() }

  screen: host.focusedScreen
  anchors { top: true; right: true }
  margins.top: screen ? Math.round(screen.height * 0.39) : 300
  margins.right: 20
  exclusionMode: ExclusionMode.Ignore
  color: "transparent"
  // под карточкой — полоса текста песни (LyricsStrip, кнопка вида act(3)) и полоса таймера и будильника (TimerStrip),
  // ширина — по карточке, но не уже 300
  readonly property real cardW: view.item ? Math.max(1, view.item.implicitWidth) : 1
  readonly property real cardH: view.item ? Math.max(1, view.item.implicitHeight) : 1
  readonly property real stripW: Math.max(cardW, 300)
  // облик вида — для полосы текста и полноэкранного плеера (PlayerFull)
  readonly property var skin: view.item && view.item.skin ? view.item.skin : null
  implicitWidth: stripW
  implicitHeight: cardH + 10 + (host.playerLyrics ? lyr.fullH + 10 : 0) + strip.implicitHeight
  WlrLayershell.namespace: "omarchy-player"
  WlrLayershell.layer: WlrLayer.Top
  visible: style !== "nodes" && (host.playerOpen || linger.running)
  mask: Region { item: host.playerOpen ? whole : null }
  Item { id: whole; anchors.fill: parent }

  Timer { id: linger; interval: 700 }
  Connections {
    target: win.host
    function onPlayerOpenChanged() {
      if (!win.host.playerOpen) linger.restart()
      if (view.item && view.item.shown !== win.host.playerOpen) view.item.toggleVisible()
    }
  }

  Loader {
    id: view
    anchors.right: parent.right
    width: win.cardW; height: win.cardH
    source: win.files[win.style] || ""
    onLoaded: if (win.host.playerOpen && !item.shown) item.toggleVisible()
  }
  LyricsStrip {
    id: lyr
    lyrics: win.host.lyrics
    skin: win.skin
    open: win.host.playerLyrics && win.host.playerOpen
    y: win.cardH + 10
    anchors.right: parent.right
    width: win.stripW
  }
  TimerStrip {
    id: strip
    skin: win.skin && win.skin.strip ? win.skin : null
    host: win.host
    ts: win.host.timers
    y: win.cardH + 10 + lyr.height + (lyr.height > 0 ? 10 : 0)
    anchors.right: parent.right
    width: win.stripW
    opacity: win.host.playerOpen ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 220 } }
  }
  Binding { when: !!view.item; target: view.item; property: "mpTitle"; value: win.player && win.player.trackTitle ? win.player.trackTitle : "NO SIGNAL" }
  Binding { when: !!view.item; target: view.item; property: "mpArtist"; value: win.player && win.player.trackArtist ? win.player.trackArtist : "— // —" }
  Binding { when: !!view.item; target: view.item; property: "mpCoverUrl"; value: win.player ? String(win.player.trackArtUrl || "") : "" }
  Binding { when: !!view.item && view.item.mpAlbum !== undefined; target: view.item; property: "mpAlbum"; value: win.player ? String(win.player.trackAlbum || "") : "" }
  Binding { when: !!view.item && view.item.mpSource !== undefined; target: view.item; property: "mpSource"; value: win.player ? String(win.player.identity || "") : "" }
  Binding { when: !!view.item; target: view.item; property: "mpPlaying"; value: !!win.player && win.player.isPlaying }
  Binding { when: !!view.item; target: view.item; property: "mpPosition"; value: win.player ? win.player.position : 0 }
  Binding { when: !!view.item && view.item.levels !== undefined; target: view.item; property: "levels"; value: win.host.levels }
  Binding { when: !!view.item && view.item.lyricsOpen !== undefined; target: view.item; property: "lyricsOpen"; value: win.host.playerLyrics }
  Binding { when: !!view.item; target: view.item; property: "mpLength"; value: win.player && win.player.length > 0 ? win.player.length : 1 }
  Connections {
    target: view.item
    ignoreUnknownSignals: true
    function onPlayPause() { if (win.player) win.player.togglePlaying() }
    function onNextTrack() { if (win.player) win.player.next() }
    function onPrevTrack() { if (win.player) win.player.previous() }
    function onSeek(secs) { if (win.player && win.player.canSeek) win.player.position = secs }
    function onLyricsToggled() { win.host.playerLyrics = !win.host.playerLyrics }
    function onFullscreenRequested() { win.host.openFullPlayer() }
  }
}
