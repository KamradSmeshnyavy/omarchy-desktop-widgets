import QtQuick
import QtQuick.Effects
import ".." as Parts

// Плеер HEX — консольный, в духе ncmpcpp: заголовок с источником звука, обложка из шестнадцатеричных знаков (цвет знака —
// цвет обложки в этом месте; навести — сама обложка), трек, что играло до него (от запуска оболочки), спектр точками,
// полоса [=====>----] (клик или протяжка — перемотка) и строка состояния с кнопками: назад, пауза, вперёд, текст, весь экран.
PlayerBase {
  id: p
  property string mpAlbum: ""
  property string mpSource: ""
  readonly property bool has: mpTitle !== "" && mpTitle !== "NO SIGNAL"

  Parts.HxPal { id: pal }
  // HEX Minimal: без шапки и списка прошлых треков, спектр — рядом с обложкой, время — по краям полосы
  readonly property bool calm: pal.look.variant === "minimal"
  readonly property int lift: calm ? Math.round(rh / 2) : 0   // название стоит на верхней линии рамки
  readonly property var look: pal
  TextMetrics { id: ch; font.family: pal.font; font.pixelSize: pal.size; text: "0" }
  readonly property real cw: ch.advanceWidth
  readonly property int rh: pal.size + 5
  readonly property int cols: 60                     // знаков внутри рамки
  implicitWidth: Math.round(cw * (cols + 3)); implicitHeight: (calm ? rh + lift : rh + 2 + 6 + 8 + rh * 3) + 9 * (pal.size + 2) + 4 + rh * 2 + 8
  skin: mkSkin({ font: pal.font, ink: pal.fg, dim: pal.dim, bg: pal.bg, panel: pal.bg, line: pal.accent, accent: pal.accent,
    onAccent: pal.bg, radius: 0, border: 1, strip: true, glyphs: ["<<", "||", " > ", ">>"] })

  component T: Text {
    color: pal.fg
    font.family: pal.font; font.pixelSize: pal.size
    textFormat: Text.PlainText; elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
    height: p.rh
  }
  component Btn: Rectangle {
    id: b
    property string label
    property bool lit: false
    signal hit
    width: bt.implicitWidth; height: p.rh
    color: bh.hovered || lit ? pal.accent : "transparent"
    T { id: bt; text: "[" + b.label + "]"; color: bh.hovered || b.lit ? pal.bg : pal.accent }
    HoverHandler { id: bh; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: b.hit() }
  }

  // что играло: трек попадает сюда, когда сменился; повтор подряд не пишется
  property var played: []
  property var last: null
  Timer { id: settle; interval: 700; onTriggered: {          // название и исполнитель приходят по очереди
    if (!p.has) return
    var l = p.last
    if (l && l.title === p.mpTitle) { l.artist = p.artist; return }
    if (l) p.played = [l].concat(p.played).slice(0, 20)
    p.last = { t: Qt.formatTime(new Date(), "HH:mm"), title: p.mpTitle, artist: p.artist }
  } }
  readonly property string artist: mpArtist.indexOf("—") === 0 ? "" : mpArtist
  onMpTitleChanged: settle.restart()
  onArtistChanged: settle.restart()

  Rectangle {
    anchors { fill: parent; topMargin: p.lift }
    color: pal.bg
    border { width: 1; color: pal.accent }
    MouseArea { anchors.fill: parent }
  }
  Rectangle {
    id: head
    visible: !p.calm
    width: parent.width; height: p.rh + 2; color: pal.accent
    T { x: p.cw; height: parent.height; text: "player"; color: pal.bg; font.bold: true }
    T { anchors { right: parent.right; rightMargin: p.cw } height: parent.height; text: (p.mpSource ? p.mpSource.toLowerCase() + "  " : "") + (!p.has ? "stopped" : p.mpPlaying ? "playing" : "paused"); color: pal.bg }
  }

  Rectangle {
    visible: p.calm
    x: p.cw * 2; y: 0; width: cap.implicitWidth + p.cw * 2; height: p.rh; color: pal.bg
    T { id: cap; x: p.cw; text: !p.has ? "player" : p.mpSource ? p.mpSource.toLowerCase() : "player"; color: pal.accent; font.bold: true }
  }

  Item {
    id: main
    x: Math.round(p.cw * 1.5); y: p.calm ? p.rh - 4 + p.lift : head.height + 6
    width: Math.round(p.cw * p.cols); height: parent.height - y - 8

    // обложка: крупные пиксели картинки сквозь трафарет из знаков
    Item {
      id: art
      readonly property int n: 20
      readonly property int m: 9
      width: Math.ceil(p.cw * n); height: m * (pal.size + 2)
      readonly property bool ready: cover.status === Image.Ready
      Image {
        id: cover
        anchors.fill: parent; source: p.mpCoverUrl; asynchronous: true; fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(280, 280); visible: ah.hovered && ready
        readonly property bool ready: status === Image.Ready
      }
      ShaderEffectSource { id: small; sourceItem: cover; hideSource: false; textureSize: Qt.size(art.n, art.m); smooth: false; visible: false; width: art.width; height: art.height }
      Item {
        id: stencil
        anchors.fill: parent; visible: false; layer.enabled: true
        Column {
          Repeater {
            model: art.m
            T {
              required property int index
              height: pal.size + 2; font.bold: true; color: "white"
              text: { var s = "", k = p.mpTitle + index; for (var i = 0; i < art.n; i++) s += "0123456789abcdef"[(k.charCodeAt((i * 7 + index) % k.length) * (i + 3) + index * 5) % 16]; return s }
            }
          }
        }
      }
      MultiEffect {
        anchors.fill: parent
        source: small; visible: art.ready && !cover.visible
        maskEnabled: true; maskSource: stencil
        brightness: 0.12; saturation: 0.15
      }
      Column {
        visible: !art.ready
        Repeater { model: art.m; T { required property int index; height: pal.size + 2; color: pal.line; text: (index % 2 ? "00 " : "ff ").repeat(7).slice(0, art.n) } }
      }
      HoverHandler { id: ah }
    }

    Column {
      x: art.width + p.cw * 2; width: parent.width - x
      Parts.HxDecode { pal: p.look; shown: p.shown; key: p.mpTitle; width: parent.width; height: p.rh; elide: Text.ElideRight; font.bold: true; color: pal.bright; value: p.has ? p.mpTitle : "nothing is playing" }
      T { width: parent.width; text: p.artist; color: pal.accent }
      T { width: parent.width; text: p.mpAlbum; color: pal.dim }
      Item { width: 1; height: Math.round(p.rh / 2) }
      T { visible: !p.calm; text: "played before"; color: pal.accent2 }
      Repeater {
        model: p.calm ? 0 : 3
        Row {
          id: was
          required property int index
          readonly property var r: p.played[index] || null
          T { width: p.cw * 6; text: was.r ? was.r.t : "-"; color: pal.dim }
          T { width: p.cw * (p.cols - 28); text: was.r ? [was.r.title, was.r.artist].filter(x => x).join(" - ") : ""; color: pal.fg }
        }
      }
    }

    // спектр: сетка точек нарисована один раз, столбики — шторки цвета фона
    Item {
      id: viz
      x: p.calm ? art.width + p.cw * 2 : 0; y: p.calm ? art.height - height : art.height + 8
      width: parent.width - x; height: p.rh * 3
      readonly property int n: Math.floor(width / 8)
      clip: true
      Canvas {
        id: dots
        anchors.fill: parent
        onWidthChanged: requestPaint()
        Connections { target: p.look; function onAccentChanged() { dots.requestPaint() } function onAccent2Changed() { dots.requestPaint() } }
        onPaint: {
          var g = getContext("2d")
          g.clearRect(0, 0, width, height)
          for (var y = height - 2; y >= 0; y -= 4) {
            g.fillStyle = String(y < height * 0.3 ? pal.accent2 : pal.accent)
            for (var x = 0; x < viz.n * 8; x += 4) g.fillRect(x, y, 2, 2)
          }
        }
      }
      Repeater {
        model: viz.n
        Rectangle {
          required property int index
          x: index * 8; width: 8; color: pal.bg
          height: viz.height - 4 * Math.max(1, Math.round(p.level(index, viz.n) * viz.height / 4))
        }
      }
    }

    T {
      id: bar
      x: p.calm ? p.cw * 6 : 0; y: viz.y + viz.height + (p.calm ? 6 : 4)
      readonly property int n: p.cols - (p.calm ? 14 : 2)
      readonly property int f: Math.round(p.frac * (n - 1))
      text: "[" + (p.has ? "=".repeat(f) + ">" + "-".repeat(n - 1 - f) : "-".repeat(n)) + "]"
      color: pal.accent
      MouseArea {
        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
        onPressed: m => p.seekAt(m.x - p.cw, width - p.cw * 2)
        onPositionChanged: m => p.seekAt(m.x - p.cw, width - p.cw * 2)
      }
    }
    T { visible: p.calm; y: bar.y; text: p.has ? p.fmt(p.mpPosition) : "0:00"; color: pal.fg }
    T { visible: p.calm; y: bar.y; anchors.right: parent.right; text: p.has ? p.mpLength > 1 ? p.fmt(p.mpLength) : "live" : "0:00"; color: pal.dim }
    T { visible: !p.calm; y: bar.y + p.rh; text: p.has ? p.fmt(p.mpPosition) + "/" + (p.mpLength > 1 ? p.fmt(p.mpLength) : "live") : "0:00/0:00"; color: pal.fg }
    Row {
      y: bar.y + p.rh; anchors.right: parent.right; spacing: p.cw
      Btn { label: "<<"; onHit: p.act(0) }
      Btn { label: p.mpPlaying ? "pause" : "play"; onHit: p.act(1) }
      Btn { label: ">>"; onHit: p.act(2) }
      Btn { label: "lyrics"; lit: p.lyricsOpen; onHit: p.act(3) }
      Btn { label: "full"; onHit: p.act(4) }
    }
  }
}
