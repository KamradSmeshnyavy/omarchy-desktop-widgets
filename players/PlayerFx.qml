import QtQuick
import ".."

// Плеер райса Fantasy — трекер-секвенсор (свой): окно FxWin 480 × 220 «MUSIC» с вкладкой номера трека; слева — обложка
// в клетке 96 px (уменьшена до 24 px, без сглаживания), справа — название и исполнитель; посередине — 16 шагов
// секвенсора цветами палитры (пройденная часть трека горит, клик — перемотать) и время; внизу ◀◀ ▶ / ❚❚ ▶▶, TXT (текст
// песни, акцентом, пока открыт) и FULL (полный экран).
PlayerBase {
  id: p
  implicitWidth: 480; implicitHeight: 220
  FxPal { id: fp }
  skin: mkSkin({ font: fp.title, body: fp.mono, upper: true, ink: fp.fg, dim: fp.dim, bg: fp.bg, panel: fp.panel, line: fp.panel,
    accent: fp.accent, onAccent: fp.onAccent, radius: 0, border: 0, shadow: 6, shadowColor: Qt.rgba(0, 0, 0, 0.5), pixel: true, size: 0.8,
    glyphs: ["◀◀", "❚❚", "▶", "▶▶"] })

  FxWin {
    pal: fp
    anchors.fill: parent
    shadow: 6; pad: 12
    title: p.mpPlaying ? "MUSIC  ▶ PLAY" : "MUSIC  ❚❚ STOP"
    tabs: ["SFX", "PAT"]
    tab: 1

    Rectangle {
      id: cover
      width: 96; height: 96
      color: fp.panel; antialiasing: false
      Image {
        anchors.fill: parent; anchors.margins: 4
        source: p.mpCoverUrl
        sourceSize.width: 24; sourceSize.height: 24
        fillMode: Image.PreserveAspectCrop
        smooth: false; asynchronous: true
      }
    }
    Column {
      x: cover.width + 14
      width: parent.width - x
      spacing: 8
      Text { width: parent.width; elide: Text.ElideRight; text: (p.mpTitle || "NO MUSIC").toUpperCase(); color: fp.fg; font.family: fp.title; font.pixelSize: 8 }
      Text { width: parent.width; elide: Text.ElideRight; text: p.mpArtist || "запустите плеер"; color: fp.dim; font.family: fp.mono; font.pixelSize: 15 }
      Row {
        id: steps
        spacing: 3
        Repeater {
          model: 16
          Rectangle {
            required property int index
            width: (cover.parent.width - cover.width - 14) / 16 - 3; height: 18
            color: index < Math.round(p.frac * 16) ? fp.col(index) : fp.panel
            border.width: index === Math.min(15, Math.floor(p.frac * 16)) ? 2 : 0; border.color: fp.fg
            antialiasing: false
          }
        }
      }
      Text { text: p.fmt(p.mpPosition) + " / " + p.fmt(p.mpLength); color: fp.fg; font.family: fp.title; font.pixelSize: 8 }
    }
    MouseArea {
      x: cover.width + 14; y: 50; width: parent.width - x; height: 22
      cursorShape: Qt.PointingHandCursor
      onClicked: function(m) { p.seekAt(m.x, width) }
    }
    Row {
      anchors.bottom: parent.bottom; anchors.right: parent.right
      spacing: 8
      Repeater {
        model: ["◀◀", p.mpPlaying ? "❚❚" : "▶", "▶▶", "TXT", "FULL"]
        Rectangle {
          id: btn
          required property string modelData
          required property int index
          readonly property bool lit: ba.containsMouse || (index === 3 && p.lyricsOpen)
          width: 56; height: 28
          color: lit ? fp.accent : fp.panel
          antialiasing: false
          Text { anchors.centerIn: parent; text: btn.modelData; color: btn.lit ? fp.onAccent : fp.fg; font.family: fp.mono; font.pixelSize: 15 }
          MouseArea { id: ba; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: p.act(btn.index) }
        }
      }
    }
  }
}
