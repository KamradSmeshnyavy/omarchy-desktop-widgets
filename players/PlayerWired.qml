import QtQuick
import Quickshell
import Quickshell.Io

// Плеер Wired (Super+Alt+M; своё, в стиле карточек дашборда Wired): карточка 460 × 176 — base 95 %, рамка highlight_med,
// «now playing» слева сверху и «[ node 07 ]» в love; обложка в рамке iris, трек и исполнитель, уровни звука столбиками
// foam (как строки GitHub на дашборде), прогресс блоками ▮▯ в rose (клик — перемотка), кнопки [ << ] [ || ] [ >> ]
// [ txt ] [ full ] — текст песни и полный экран (общие для плееров). Цвета — роли палитры темы (wired.json).
PlayerBase {
  id: p
  implicitWidth: 460; implicitHeight: 176
  readonly property string wfont: font("CaskaydiaCove Nerd Font", "monospace")

  property var roles: ({})
  FileView {
    path: Quickshell.env("HOME") + "/.local/state/omarchy/current/theme/wired.json"
    watchChanges: true; printErrors: false
    onFileChanged: reload()
    onLoaded: { try { p.roles = JSON.parse(text()).roles || {} } catch (e) { p.roles = {} } }
  }
  function role(n) {
    if (roles[n]) return roles[n]
    var fb = { base: p.bg, text: p.fg, subtle: p.alpha(p.fg, 0.7), muted: p.alpha(p.fg, 0.45), love: p.urgent,
               rose: p.accent, iris: p.accent, foam: p.accent, surface: p.bg, overlay: p.alpha(p.fg, 0.1),
               highlight_med: p.alpha(p.fg, 0.25) }
    return fb[n] || p.fg
  }
  skin: mkSkin({ font: wfont, ink: role("text"), dim: role("muted"), bg: role("base"), panel: alpha(Qt.color(role("base")), 0.95),
    line: role("highlight_med"), accent: role("rose"), onAccent: role("base"), radius: 6, border: 1, upper: false,
    glyphs: ["[ << ]", "[ || ]", "[ |> ]", "[ >> ]"] })
  function blocks(v, n) { var k = Math.round(Math.max(0, Math.min(1, v)) * n); return "▮".repeat(k) + "▯".repeat(n - k) }

  Rectangle {
    anchors.fill: parent; radius: 6
    color: p.alpha(Qt.color(p.role("base")), 0.95)
    border.width: 1; border.color: p.role("highlight_med")

    Text { x: 16; y: 12; text: "now playing"; color: p.role("subtle"); font.family: p.wfont; font.pixelSize: 13 }
    Text { anchors.right: parent.right; anchors.rightMargin: 16; y: 12; text: "[ node 07 ]"; color: p.role("love"); font.family: p.wfont; font.pixelSize: 13 }

    // обложка
    Rectangle {
      id: cover
      x: 16; y: 40; width: 88; height: 88
      color: p.role("surface"); border.width: 1; border.color: p.role("iris"); clip: true
      Image {
        id: art
        anchors.fill: parent; anchors.margins: 1
        fillMode: Image.PreserveAspectCrop; asynchronous: true
        source: p.mpCoverUrl
      }
      Text {
        anchors.centerIn: parent; visible: art.status !== Image.Ready
        text: "no\nsignal"; horizontalAlignment: Text.AlignHCenter
        color: p.role("muted"); font.family: p.wfont; font.pixelSize: 11
      }
    }

    Column {
      x: 118; y: 40; width: parent.width - 118 - 16
      spacing: 4
      Text {
        width: parent.width; elide: Text.ElideRight
        text: p.mpTitle || "silence on the line"
        color: p.role("text"); font.family: p.wfont; font.pixelSize: 14; font.bold: true
      }
      Text {
        width: parent.width; elide: Text.ElideRight
        text: p.mpArtist || "—"
        color: p.role("subtle"); font.family: p.wfont; font.pixelSize: 12
      }
      // уровни звука столбиками
      Row {
        height: 26; spacing: 3
        Repeater {
          model: 30
          Item {
            required property int index
            width: 7; height: 26
            Rectangle {
              anchors.bottom: parent.bottom; width: parent.width
              height: Math.max(2, 26 * p.level(index, 30))
              color: p.role("foam")
              Behavior on height { NumberAnimation { duration: 90 } }
            }
          }
        }
      }
      Row {
        spacing: 10
        Text {
          text: p.blocks(p.frac, 22)
          color: p.role("rose"); font.family: p.wfont; font.pixelSize: 11
          MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: function(e) { p.seekAt(e.x, width) } }
        }
        Text { text: p.fmt(p.mpPosition) + " / " + p.fmt(p.mpLength); color: p.role("muted"); font.family: p.wfont; font.pixelSize: 11 }
      }
    }

    Row {
      x: 16; y: parent.height - 34; spacing: 8
      Repeater {
        model: [["[ << ]", 0], [p.mpPlaying ? "[ || ]" : "[ |> ]", 1], ["[ >> ]", 2], ["[ txt ]", 3], ["[ full ]", 4]]
        Text {
          required property var modelData
          readonly property bool lit: h.hovered || (modelData[1] === 3 && p.lyricsOpen)
          text: modelData[0]
          color: lit ? p.role("rose") : modelData[1] === 1 ? p.role("text") : p.role("subtle")
          font.family: p.wfont; font.pixelSize: 13
          HoverHandler { id: h; cursorShape: Qt.PointingHandCursor }
          TapHandler { onTapped: p.act(modelData[1]) }
        }
      }
    }
  }
}
