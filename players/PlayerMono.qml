import QtQuick
import QtQuick.Effects

// Плеер Mono: карточка 440 × 170 в духе его Control Station (рамка #38383a, углы 8), обложка в ч/б слева, строки HUD
// «AUDIO_FEED : STREAMING», «TRACK_ID : …», «SOURCE : …», справа по краю — блоки Kurve (его визуализатор, «Blocks»),
// прогресс «[||||||.......]» и ячейки [ << ] [ || ] [ >> ] [ TXT ] [ FULL ] (текст песни, полный экран). JetBrains Mono,
// только серый.
PlayerBase {
  id: p
  implicitWidth: 440; implicitHeight: 170
  readonly property string mono: font("JetBrainsMono Nerd Font", "monospace")
  readonly property color ink: "#f2f2f3"
  readonly property color dimInk: Qt.rgba(0.95, 0.95, 0.95, 0.45)
  skin: mkSkin({ font: mono, ink: ink, dim: dimInk, bg: "#121213", panel: Qt.rgba(0.118, 0.118, 0.125, 0.97), line: "#38383a",
    accent: "#bbbbbc", onAccent: "#1e1e20", radius: 8, border: 1, upper: true, glyphs: ["[ << ]", "[ || ]", "[ |> ]", "[ >> ]"] })
  function bars(v, n) { var k = Math.round(Math.max(0, Math.min(1, v)) * n); return "[" + "|".repeat(k) + ".".repeat(n - k) + "]" }

  Rectangle {
    anchors.fill: parent; radius: 8
    color: Qt.rgba(0.118, 0.118, 0.125, 0.97); border.width: 1; border.color: "#38383a"

    // обложка в ч/б
    Rectangle {
      id: cover
      x: 12; y: 12; width: 106; height: 106; color: "#2a2a2c"; clip: true
      Image {
        id: art
        anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true
        source: p.mpCoverUrl
        layer.enabled: true
        layer.effect: MultiEffect { saturation: -1; contrast: 0.1 }
      }
      Text { anchors.centerIn: parent; visible: art.status !== Image.Ready; text: "NO_SIGNAL"; color: p.dimInk; font.family: p.mono; font.pixelSize: 10 }
    }

    Column {
      x: 130; y: 12; width: 230; spacing: 3
      Text { text: "AUDIO_FEED : " + (p.mpPlaying ? "STREAMING" : "PAUSED"); color: p.ink; font.family: p.mono; font.pixelSize: 12; font.bold: true }
      Text { width: parent.width; elide: Text.ElideRight; text: "TRACK_ID   : " + (p.mpTitle || "--"); color: p.ink; font.family: p.mono; font.pixelSize: 11 }
      Text { width: parent.width; elide: Text.ElideRight; text: "SOURCE     : " + (p.mpArtist || "--"); color: p.dimInk; font.family: p.mono; font.pixelSize: 11 }
      Item { width: 1; height: 8 }
      Text {
        text: p.bars(p.frac, 20)
        color: p.ink; font.family: p.mono; font.pixelSize: 11
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: function(e) { p.seekAt(e.x, width) } }
      }
      Text { text: p.fmt(p.mpPosition) + " / " + p.fmt(p.mpLength); color: p.dimInk; font.family: p.mono; font.pixelSize: 10 }
    }

    // Kurve: горизонтальные полосы блоков у правого края, растут влево
    Column {
      x: parent.width - 70; y: 12; spacing: 3
      Repeater {
        model: 14
        Row {
          required property int index
          layoutDirection: Qt.RightToLeft
          width: 58; spacing: 2
          Repeater {
            model: Math.max(0, Math.round(p.level(index, 14) * 9))
            Rectangle { width: 4; height: 4; radius: 2; color: p.ink }
          }
        }
      }
    }

    Row {
      x: 12; y: parent.height - 36; spacing: 6
      Repeater {
        model: [["[ << ]", 0], [p.mpPlaying ? "[ || ]" : "[ |> ]", 1], ["[ >> ]", 2], ["[ TXT ]", 3], ["[ FULL ]", 4]]
        Rectangle {
          required property var modelData
          readonly property bool lit: h.hovered || (modelData[1] === 3 && p.lyricsOpen)
          width: modelData[1] > 2 ? 64 : 56; height: 24; radius: 2
          color: lit ? "#bbbbbc" : Qt.rgba(1, 1, 1, 0.06)
          Text { anchors.centerIn: parent; text: modelData[0]; color: parent.lit ? "#1e1e20" : p.ink; font.family: p.mono; font.pixelSize: 11 }
          HoverHandler { id: h; cursorShape: Qt.PointingHandCursor }
          TapHandler { onTapped: p.act(modelData[1]) }
        }
      }
    }
  }
}
