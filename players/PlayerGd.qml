import QtQuick
import ".."

// Плеер Guardian — карточка предмета: шапка редкости с названием, обложка плиткой, время крупным числом, спектр полосами
// характеристик и клавиши в подвале. Полный экран (act 4) — осмотр экзотики, GdInspect.qml.
PlayerBase {
  id: p
  implicitWidth: 372; implicitHeight: 316
  GdPal { id: gp }
  property string mpSource: ""
  function clock(x) { x = Math.max(0, Math.floor(x || 0)); var h = Math.floor(x / 3600), m = Math.floor(x % 3600 / 60); return (h ? h + ":" + ("0" + m).slice(-2) : m) + ":" + ("0" + (x % 60)).slice(-2) }
  readonly property color ink2: "#d5d7d6"
  skin: mkSkin({ font: gp.font, ink: "#ffffff", dim: Qt.rgba(1, 1, 1, 0.6), bg: gp.night, panel: Qt.rgba(0.055, 0.063, 0.075, 0.95), line: Qt.rgba(1, 1, 1, 0.24), accent: gp.accent, onAccent: gp.onAccent, radius: 0, border: 1, strip: true })
  component T: Text { color: p.ink2; font { family: gp.font; pixelSize: 13; features: { "tnum": 1 } } textFormat: Text.PlainText; elide: Text.ElideRight }

  Rectangle { anchors.fill: parent; color: Qt.rgba(0.055, 0.063, 0.075, 0.95) }
  GdPlate {
    id: head
    pal: gp; width: parent.width; height: 74; arcs: 0.18
    readonly property var look: gp.rarity(p.mpPlaying ? "exotic" : "legendary")
    from: look.top; to: gp.mix(Qt.color(look.bottom), gp.night, 0.12)
    Rectangle {
      x: 9; y: 9; width: 56; height: 56
      color: Qt.rgba(0, 0, 0, 0.3); border { width: 2; color: head.look.border }
      GdIcon { anchors.centerIn: parent; size: 30; kind: "music"; color: "#ffffff"; visible: art.status !== Image.Ready }
      Image { id: art; anchors { fill: parent; margins: 2 } source: p.mpCoverUrl; sourceSize: Qt.size(128, 128); fillMode: Image.PreserveAspectCrop; asynchronous: true }
    }
    T { x: 78; y: 15; width: parent.width - 92; text: p.mpTitle === "NO SIGNAL" ? gp.tr("Nothing is playing", "Ничего не играет") : p.mpTitle; color: "#ffffff"; font { pixelSize: 18; weight: Font.Bold; letterSpacing: -0.2 } }
    T { x: 78; y: 41; width: parent.width - 92; text: p.mpArtist === "— // —" ? "" : p.mpArtist; color: Qt.rgba(1, 1, 1, 0.8) }
  }
  // время
  T { id: big; x: 14; y: 86; text: p.clock(p.mpPosition); color: "#ffffff"; font { pixelSize: 30; weight: Font.DemiBold; letterSpacing: -0.6 } }
  T { anchors { left: big.right; leftMargin: 9; baseline: big.baseline } text: gp.tr("of ", "из ") + p.clock(p.mpLength); color: Qt.rgba(1, 1, 1, 0.6) }
  T { anchors { right: parent.right; rightMargin: 14; baseline: big.baseline } width: 130; horizontalAlignment: Text.AlignRight; text: p.mpSource; color: Qt.rgba(1, 1, 1, 0.6) }
  Rectangle {
    x: 14; y: 130; width: parent.width - 28; height: 5
    color: Qt.rgba(1, 1, 1, 0.16)
    Rectangle { width: Math.round(parent.width * p.frac); height: 5; color: gp.gold; Rectangle { anchors.right: parent.right; width: 2; height: 5; color: "#ffffff" } }
    MouseArea { anchors { fill: parent; margins: -7 } cursorShape: Qt.PointingHandCursor; onClicked: e => p.seekAt(e.x - 7, width - 14) }
  }
  // спектр
  Column {
    x: 14; y: 146; spacing: 0
    Repeater {
      model: [gp.tr("Bass", "Бас"), gp.tr("Low", "Низ"), gp.tr("Middle", "Середина"), gp.tr("High", "Верх")]
      GdBar { required property string modelData; required property int index; pal: gp; width: p.width - 28; labelW: 78; valueW: 28; ink: p.ink2; tint: "#f2f2f0"; label: modelData; v: p.levels && p.levels.length ? p.level(index, 4) : 0; value: String(Math.round(v * 100)) }
    }
  }
  // кнопки
  Row {
    anchors.horizontalCenter: parent.horizontalCenter; y: 236; spacing: 12
    Repeater {
      model: [["prev", 0], [p.mpPlaying ? "pause" : "play", 1], ["next", 2]]
      Rectangle {
        id: b
        required property var modelData
        width: 36; height: 36; radius: 18
        color: modelData[1] === 1 ? gp.mix(gp.night, gp.accent, 0.6) : Qt.rgba(1, 1, 1, bh.hovered ? 0.2 : 0.06)
        border { width: 1.5; color: Qt.rgba(1, 1, 1, bh.hovered || modelData[1] === 1 ? 0.95 : 0.4) }
        GdIcon { anchors.centerIn: parent; size: 18; kind: b.modelData[0]; color: "#ffffff" }
        HoverHandler { id: bh; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: p.act(b.modelData[1]) }
      }
    }
  }
  Rectangle {
    anchors.bottom: parent.bottom; width: parent.width; height: 34; color: "#08090b"
    Row {
      anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } spacing: 16
      Repeater {
        model: [["L", p.lyricsOpen ? gp.tr("Hide lyrics", "Скрыть текст") : gp.tr("Lyrics", "Текст"), 3], ["↗", gp.tr("Inspect", "Осмотреть"), 4]]
        GdKey { id: kk; required property var modelData; pal: gp; cap: modelData[0]; label: modelData[1]; ink: kh.hovered ? "#ffffff" : p.ink2
          HoverHandler { id: kh; cursorShape: Qt.PointingHandCursor } TapHandler { onTapped: p.act(kk.modelData[2]) } }
      }
    }
  }
}
