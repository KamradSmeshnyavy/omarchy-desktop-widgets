import QtQuick
import ".."

// Плеер райса Handheld — картридж (свой): экран HhBox 460 × 210 «NOW PLAYING» с сеткой LCD; слева — картридж ×8, на его
// наклейке — обложка в четыре тона (уменьшена до 16 px, без сглаживания); справа — название и исполнитель, шкала из
// 16 клеток (клик — перемотать) и время, кнопки [◀◀] [▶ / ❚❚] [▶▶] [TXT] [FULL] в рамках (наведённая — перевёрнута;
// TXT перевёрнута, пока текст песни открыт).
PlayerBase {
  id: p
  implicitWidth: 460; implicitHeight: 210
  HhPal { id: hp }
  skin: mkSkin({ font: hp.title, body: hp.mono, upper: true, ink: hp.ink, dim: hp.mid, bg: hp.bg, panel: hp.bg, line: hp.ink,
    accent: hp.ink, onAccent: hp.bg, radius: 0, border: 3, shadow: 6, shadowColor: hp.soft, pixel: true, size: 0.8,
    glyphs: ["◀◀", "❚❚", "▶", "▶▶"] })

  HhBox {
    pal: hp
    anchors.fill: parent
    thick: 3; shadow: 6; pad: 12
    title: p.mpPlaying ? "NOW PLAYING" : "PAUSED"

    Item {
      id: cart
      width: 120; height: 108
      Image { anchors.fill: parent; source: hp.sprite("cart"); smooth: false }
      Image {
        x: 24; y: 24; width: 72; height: 36
        source: p.mpCoverUrl
        sourceSize.width: 16; sourceSize.height: 8
        fillMode: Image.PreserveAspectCrop
        smooth: false; asynchronous: true
      }
    }
    Column {
      x: cart.width + 16
      width: parent.width - x
      spacing: 8
      Text { width: parent.width; elide: Text.ElideRight; text: (p.mpTitle || "NO CARTRIDGE").toUpperCase(); color: hp.ink; font.family: hp.title; font.pixelSize: 8 }
      Text { width: parent.width; elide: Text.ElideRight; text: p.mpArtist || "вставьте картридж"; color: hp.mid; font.family: hp.mono; font.pixelSize: 15 }
      Row {
        spacing: 2
        Repeater { model: 16; Rectangle { required property int index; width: (cart.parent.width - cart.width - 16) / 16 - 2; height: 10; antialiasing: false; color: index < Math.round(p.frac * 16) ? hp.ink : hp.soft } }
      }
      Text { text: p.fmt(p.mpPosition) + " / " + p.fmt(p.mpLength); color: hp.ink; font.family: hp.title; font.pixelSize: 8 }
    }
    MouseArea {
      x: cart.width + 16; y: 52; width: parent.width - x; height: 14
      cursorShape: Qt.PointingHandCursor
      onClicked: function(m) { p.seekAt(m.x, width) }
    }
    Row {
      anchors.bottom: parent.bottom; anchors.right: parent.right
      spacing: 10
      Repeater {
        model: ["◀◀", p.mpPlaying ? "❚❚" : "▶", "▶▶", "TXT", "FULL"]
        Rectangle {
          id: btn
          required property string modelData
          required property int index
          readonly property bool lit: ba.containsMouse || (index === 3 && p.lyricsOpen)
          width: 56; height: 30
          color: lit ? hp.ink : hp.bg
          border.width: 2; border.color: hp.ink; antialiasing: false
          Text { anchors.centerIn: parent; text: btn.modelData; color: btn.lit ? hp.bg : hp.ink; font.family: hp.mono; font.pixelSize: 15 }
          MouseArea { id: ba; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: p.act(btn.index) }
        }
      }
    }
    HhGrid { anchors.fill: parent; anchors.margins: -12; pal: hp }
  }
}
