import QtQuick

// Полоса текста песни под карточкой плеера (PlayerHost, кнопка вида «текст» — act(3)): плашка в облике вида (skin:
// заливка, рамка, скругление, жёсткая тень) с бегущими строками LyricsLines; раскрывается высотой, как текст в острове
// Bruteon. fullH — высота в раскрытом виде (окно плеера заранее берёт её под себя).
Item {
  id: ls
  required property var lyrics
  property var skin: null
  property bool open: false
  readonly property var sk: skin || ({ font: "monospace", body: "monospace", upper: false, ink: "#ffffff", dim: "#999999",
    panel: "#202020", line: "#404040", radius: 14, border: 1, shadow: 0, shadowColor: "#000000", pixel: false, size: 1 })
  readonly property real fullH: 150
  height: open ? fullH : 0
  clip: true
  Behavior on height { NumberAnimation { duration: ls.open ? 380 : 260; easing.type: Easing.OutCubic } }
  visible: height > 0.5

  Rectangle {
    visible: ls.sk.shadow > 0
    x: ls.sk.shadow; y: ls.sk.shadow
    width: parent.width - ls.sk.shadow; height: ls.fullH - ls.sk.shadow
    radius: ls.sk.radius; color: ls.sk.shadowColor; antialiasing: !ls.sk.pixel
  }
  Rectangle {
    id: box
    width: parent.width - ls.sk.shadow; height: ls.fullH - ls.sk.shadow
    radius: ls.sk.radius; antialiasing: !ls.sk.pixel
    color: ls.sk.panel
    border.width: ls.sk.border; border.color: ls.sk.line
    LyricsLines {
      anchors.fill: parent
      anchors.margins: 12
      lyrics: ls.lyrics
      skin: ls.sk
      visible: ls.open || ls.height > 1
      fontSize: Math.round(15 * ls.sk.size)
      lineGap: 6
    }
  }
}
