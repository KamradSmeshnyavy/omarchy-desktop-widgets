import QtQuick
import Quickshell
import ".."

// Плеер райса AngelOS (порт angelOS by MixaDoDs, MIT) — его music.exe: окно Win98 с его спектром и плеером (обложка,
// трек, кнопки; в аду — горящая пластинка). Рисует его код (адаптер modules/desktop/AngPlayer.qml в
// ~/.local/share/omarchy-angelos/shell); здесь — размер под его окно и под ним две выпуклые кнопки его цветами:
// «текст» (текст песни, вдавлена, пока открыт) и «экран» (полный экран). Облик полного экрана — его pal.
PlayerBase {
  id: p
  readonly property var pal: ang.item && ang.item.pal ? ang.item.pal : null
  readonly property real winW: ang.item ? ang.item.width : 420
  readonly property real winH: ang.item ? ang.item.height : 220
  readonly property color face: pal ? pal.face : bg
  readonly property color text: pal ? pal.text : fg
  implicitWidth: winW
  implicitHeight: winH + 6 + 26
  skin: mkSkin({ font: pal ? pal.fontTitle : font("JetBrainsMono Nerd Font", "monospace"), body: pal ? pal.fontBody : "",
    ink: text, dim: alpha(text, 0.6), bg: pal && pal.dark ? Qt.darker(face, 1.4) : face, panel: face, line: alpha(text, 0.45),
    accent: pal ? pal.accent : accent, onAccent: face, radius: 0, border: 2, shadow: 2, shadowColor: pal ? pal.shadow : "#000000",
    pixel: true })

  Loader {
    id: ang
    source: "file://" + Quickshell.env("HOME") + "/.local/share/omarchy-angelos/shell/modules/desktop/AngPlayer.qml"
    Binding { target: ang.item; property: "screenName"; value: p.QsWindow.window && p.QsWindow.window.screen ? p.QsWindow.window.screen.name : ""; when: !!ang.item }
  }

  Row {
    anchors.right: parent.right
    y: p.winH + 6
    spacing: 6
    Repeater {
      model: [["текст", 3], ["экран", 4]]
      Item {
        id: b
        required property var modelData
        readonly property bool down: ma.pressed || (modelData[1] === 3 && p.lyricsOpen)
        width: lbl.implicitWidth + 24; height: 26
        // выпуклая кнопка Win98: светлый край сверху-слева, тёмный снизу-справа; нажатая — наоборот
        Rectangle { anchors.fill: parent; color: p.face; border.width: 1; border.color: p.alpha(p.text, 0.8) }
        Rectangle { x: 1; y: 1; width: parent.width - 2; height: 1; color: b.down ? p.alpha(p.text, 0.5) : Qt.lighter(p.face, 1.5) }
        Rectangle { x: 1; y: 1; width: 1; height: parent.height - 2; color: b.down ? p.alpha(p.text, 0.5) : Qt.lighter(p.face, 1.5) }
        Rectangle { x: 1; y: parent.height - 2; width: parent.width - 2; height: 1; color: b.down ? Qt.lighter(p.face, 1.5) : p.alpha(p.text, 0.5) }
        Rectangle { x: parent.width - 2; y: 1; width: 1; height: parent.height - 2; color: b.down ? Qt.lighter(p.face, 1.5) : p.alpha(p.text, 0.5) }
        Text {
          id: lbl
          anchors.centerIn: parent
          anchors.horizontalCenterOffset: b.down ? 1 : 0
          anchors.verticalCenterOffset: b.down ? 1 : 0
          text: b.modelData[0]
          color: ma.containsMouse ? (p.pal ? p.pal.accent : p.accent) : p.text
          font.family: p.skin.body
          font.pixelSize: 12
        }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: p.act(b.modelData[1]) }
      }
    }
  }
}
