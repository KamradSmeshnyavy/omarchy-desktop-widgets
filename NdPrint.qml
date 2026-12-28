import QtQuick

// Отпечаток квадратными точками, 13×15: дуги вокруг середины. Ждёт — по нему ходит строка, палец на датчике — белый,
// не узнан — красный, принят — заливается весь. Строка шагает таймером и только пока окно открыто.
Item {
  id: pr
  required property var pal
  property real step: 4
  property string mode: "need"      // need, on, miss, ok, pass
  property bool live: true
  readonly property int cols: 13
  readonly property int rows: 15
  width: cols * step; height: rows * step
  property int at: 0
  Timer { interval: 70; repeat: true; running: pr.live && pr.mode === "need"; onTriggered: pr.at = (pr.at + 1) % (pr.rows * 2 + 8) }
  readonly property int scan: at < rows ? at : at < rows * 2 ? rows * 2 - 1 - at : -9
  // дуги: сверху полукруги, ниже середины — почти прямые, с разрывами
  readonly property var dots: {
    var out = []
    for (var y = 0; y < rows; y++) for (var x = 0; x < cols; x++) {
      var dx = Math.abs(x - 6), dy = y - 7, d = Math.sqrt(dx * dx + (dy < 0 ? dy * dy : dy * dy * 0.16))
      if (dx * dx / 42 + dy * dy / 56 > 1) continue
      if (Math.round(d) % 2 !== 0) continue
      if ((x * 3 + y * 5) % 17 === 0 && y > 7) continue
      out.push([x, y])
    }
    return out
  }
  Repeater {
    model: pr.dots
    Rectangle {
      required property var modelData
      x: modelData[0] * pr.step; y: modelData[1] * pr.step
      width: pr.pal.snap(pr.step * 0.74); height: width
      color: pr.mode === "ok" || pr.mode === "on" ? pr.pal.ink : pr.mode === "miss" ? pr.pal.alert
        : pr.mode === "need" && Math.abs(modelData[1] - pr.scan) < 1 ? pr.pal.ink : pr.mode === "need" && Math.abs(modelData[1] - pr.scan) < 2 ? pr.pal.sub : pr.pal.faint
    }
  }
}
