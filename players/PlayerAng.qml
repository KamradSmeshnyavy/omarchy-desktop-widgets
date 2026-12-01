import QtQuick
import Quickshell
import ".."

// Плеер райса AngelOS (порт angelOS by MixaDoDs, MIT) — его music.exe: окно Win98 с его спектром и плеером (обложка,
// трек, кнопки; в аду — горящая пластинка). Рисует его код (адаптер modules/desktop/AngPlayer.qml в
// ~/.local/share/omarchy-angelos/shell); здесь — размер под его окно.
PlayerBase {
  id: p
  implicitWidth: ang.item ? ang.item.width : 420
  implicitHeight: ang.item ? ang.item.height : 220

  Loader {
    id: ang
    source: "file://" + Quickshell.env("HOME") + "/.local/share/omarchy-angelos/shell/modules/desktop/AngPlayer.qml"
    Binding { target: ang.item; property: "screenName"; value: p.QsWindow.window && p.QsWindow.window.screen ? p.QsWindow.window.screen.name : ""; when: !!ang.item }
  }
}
