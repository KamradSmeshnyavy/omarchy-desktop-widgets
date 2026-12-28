import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

// Пустой стол райса Nodes: большой номер стола точками 5×7, под ним время оранжевым и дата — размеры и места сняты
// с видео. Есть окна — номера нет. Появляется и гаснет на месте, без сдвига, за 130 мс. Нижний слой, ввода не берёт;
// часы обновляются раз в минуту и только пока их видно.
Scope {
  id: root
  required property var host
  readonly property bool on: host.rice === "nodes" && host.flag("ndClock")
  readonly property var pal: ndPal
  NdPal { id: ndPal }

  property int seen: 0
  SystemClock { id: clock; precision: SystemClock.Minutes; enabled: root.on && root.seen > 0 }
  function two(n) { return n < 10 ? "0" + n : String(n) }
  readonly property string time: two(clock.hours) + ":" + two(clock.minutes)
  readonly property string date: {
    var d = clock.date, ru = ndPal.ru
    var w = ru ? ["ВС", "ПН", "ВТ", "СР", "ЧТ", "ПТ", "СБ"] : ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]
    var m = ru ? ["ЯНВ", "ФЕВ", "МАР", "АПР", "МАЙ", "ИЮН", "ИЮЛ", "АВГ", "СЕН", "ОКТ", "НОЯ", "ДЕК"]
               : ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
    return w[d.getDay()] + " " + two(d.getDate()) + " " + m[d.getMonth()]
  }

  Variants {
    model: root.on ? root.host.layerScreens : []
    PanelWindow {
      id: win
      required property var modelData
      screen: modelData
      readonly property real k: ndPal.scale(modelData.width, modelData.height)
      implicitWidth: Math.round(360 * k)
      implicitHeight: Math.round(376 * k)
      // без якорей окно стоит по центру экрана, как номер на видео
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      mask: Region {}
      WlrLayershell.namespace: "omarchy-nodes-desk"
      WlrLayershell.layer: WlrLayer.Bottom

      readonly property var monitor: Hyprland.monitorFor(modelData)
      readonly property var space: monitor ? monitor.activeWorkspace : null
      readonly property bool bare: !space || !space.toplevels || space.toplevels.values.length === 0
      property real shown: bare ? 1 : 0
      Behavior on shown { NumberAnimation { duration: 130; easing.type: Easing.OutQuad } }
      visible: bare || shown > 0.01
      onVisibleChanged: root.seen += visible ? 1 : -1
      Component.onCompleted: if (visible) root.seen++
      Component.onDestruction: if (visible) root.seen--
      // пока номер гаснет, он остаётся прежним: стол уже другой
      property string number: "01"
      function renumber() { if (bare && space) number = space.id > 0 ? root.two(space.id) : "00" }
      onSpaceChanged: renumber()
      onBareChanged: renumber()

      Item {
        anchors.fill: parent
        opacity: win.shown
        // у всех трёх строк общий центр; высоты — из кадра: номер 361…579, время 607…661, дата 688…718
        NdDots {
          anchors.horizontalCenter: parent.horizontalCenter
          y: ndPal.snap(8 * win.k)
          text: win.number
          pitch: ndPal.snap(32 * win.k); dot: ndPal.snap(26 * win.k); advance: ndPal.snap(186 * win.k)
          on: ndPal.ink; off: ndPal.cell
        }
        NdDots {
          anchors.horizontalCenter: parent.horizontalCenter
          y: ndPal.snap(254 * win.k)
          text: root.time
          pitch: ndPal.snap(8 * win.k); dot: ndPal.snap(6.4 * win.k); advance: ndPal.snap(46 * win.k)
          on: ndPal.accent; off: ndPal.mix(ndPal.bg, ndPal.accent, 0.08)
        }
        NdDots {
          anchors.horizontalCenter: parent.horizontalCenter
          y: ndPal.snap(335 * win.k)
          text: root.date
          pitch: ndPal.snap(4.4 * win.k); dot: ndPal.snap(3.3 * win.k); advance: ndPal.snap(25.5 * win.k)
          on: ndPal.faint
        }
      }
    }
  }
}
