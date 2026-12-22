import QtQuick

// Спокойный дашборд HEX (профиль с look.variant "minimal"): одна карточка — время, месяц, сеть, нагрузка, пять самых
// занятых программ. Данные и клавиши — у DashHex (d); z открывает полную доску с шестью панелями, Esc возвращает сюда.
Rectangle {
  id: c
  required property var d
  required property var pal
  readonly property int pad: 28
  readonly property color soft: pal.mix(pal.dim, pal.fg, 0.35)
  component T: Text {
    color: c.pal.fg
    font.family: c.pal.font; font.pixelSize: 13
    textFormat: Text.PlainText; elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
    height: 24
  }
  width: Math.min(parent.width - 40, 820); height: Math.min(parent.height - 40, 420)
  x: (parent.width - width) / 2; y: (parent.height - height) / 2 + (1 - d.t) * 10
  radius: 10
  color: pal.alpha(pal.bg, 0.97)
  border { width: 1; color: pal.line }

  // ── время и месяц ──
  Item {
    id: colL
    x: c.pad; y: c.pad; width: 268; height: parent.height - c.pad * 2
    Text { id: clock; x: -3; text: Qt.formatTime(c.d.now, "HH:mm"); color: c.pal.bright; font.family: c.pal.font; font.pixelSize: 68; font.weight: Font.Light; height: 74; verticalAlignment: Text.AlignVCenter }
    T { id: date; anchors.top: clock.bottom; anchors.topMargin: 4; text: Qt.locale("en_US").toString(c.d.now, "dddd, d MMMM"); color: c.soft }
    T { id: sky; visible: !!c.d.host.weather && !c.d.host.weather.error; anchors.top: date.bottom; width: parent.width; height: visible ? 24 : 0; text: c.d.skyText; color: c.pal.dim }
    Column {
      id: cal
      anchors.bottom: parent.bottom
      readonly property date first: new Date(c.d.now.getFullYear(), c.d.now.getMonth() + c.d.month, 1)
      readonly property int start: c.d.host.locale.firstDayOfWeek % 7
      readonly property int lead: (first.getDay() - start + 7) % 7
      readonly property int days: new Date(first.getFullYear(), first.getMonth() + 1, 0).getDate()
      T { visible: c.d.month !== 0; text: Qt.locale("en_US").toString(cal.first, "MMMM yyyy"); color: c.pal.accent }
      Grid {
        columns: 7
        Repeater {
          model: 7
          T { required property int index; width: 38; height: 28; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 11; color: c.pal.dim
            text: ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"][(cal.start + index) % 7] }
        }
        Repeater {
          model: Math.ceil((cal.lead + cal.days) / 7) * 7
          Item {
            required property int index
            readonly property int n: index - cal.lead + 1
            readonly property bool today: c.d.month === 0 && n === c.d.now.getDate()
            width: 38; height: 30
            Rectangle { visible: parent.today; anchors.centerIn: parent; width: 28; height: 26; radius: 6; color: c.pal.accent }
            T { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; text: parent.n > 0 && parent.n <= cal.days ? parent.n : ""
              font.weight: parent.today ? Font.DemiBold : Font.Normal
              color: parent.today ? c.pal.bg : (cal.start + parent.index) % 7 % 6 === 0 ? c.pal.dim : c.pal.fg }
          }
        }
      }
    }
    WheelHandler { onWheel: w => c.d.month += w.angleDelta.y > 0 ? -1 : 1 }
  }

  // ── сеть, нагрузка, программы ──
  Column {
    id: colR
    x: colL.x + colL.width + 44; y: c.pad; width: parent.width - x - c.pad
    Item {
      width: parent.width; height: 24
      T {
        readonly property var n: c.d.net
        text: !n.self ? "Network" : n.wan ? (n.wan.name === "tunnel" ? "VPN" : "No VPN") + (n.wan.place ? ", " + n.wan.place : "") : "Offline"
        color: n.self && n.wan && n.wan.name !== "tunnel" ? c.pal.warn : c.pal.fg
      }
      T {
        anchors.right: parent.right
        readonly property var r: c.d.rates.length ? c.d.rates[c.d.rates.length - 1] : [0, 0]
        text: "↓ " + c.d.bytes(r[0]) + "/s   ↑ " + c.d.bytes(r[1]) + "/s"; color: c.soft
      }
    }
    Canvas {
      id: graph
      width: parent.width; height: 76
      Connections { target: c.d; function onRatesChanged() { graph.requestPaint() } function onVisibleChanged() { graph.requestPaint() } }
      Connections { target: c.pal; function onAccentChanged() { graph.requestPaint() } }
      onWidthChanged: requestPaint()
      onVisibleChanged: requestPaint()
      onPaint: {
        var g = getContext("2d"), st = 4, n = Math.floor(width / st) + 1, r = c.d.rates.slice(-n), b = height - 2, peak = 4096
        g.clearRect(0, 0, width, height)
        g.fillStyle = String(c.pal.line); g.fillRect(0, b, width, 1)
        r.forEach(v => peak = Math.max(peak, v[0] + v[1]))
        if (r.length < 2) return
        var y = v => b - Math.sqrt((v[0] + v[1]) / peak) * (b - 8), x0 = width - (r.length - 1) * st
        g.beginPath(); g.moveTo(x0, y(r[0]))
        for (var i = 1; i < r.length; i++) { var x = x0 + i * st, my = (y(r[i - 1]) + y(r[i])) / 2; g.quadraticCurveTo(x - st, y(r[i - 1]), x - st / 2, my) }
        g.lineTo(width, y(r[r.length - 1]))
        g.strokeStyle = String(c.pal.accent); g.lineWidth = 1.5; g.stroke()
        g.lineTo(width, b); g.lineTo(x0, b); g.closePath()
        g.fillStyle = String(c.pal.alpha(c.pal.accent, 0.12)); g.fill()
      }
    }
    Item { width: 1; height: 16 }
    Repeater {
      model: ["CPU", "Memory", "Disk"]
      Item {
        required property string modelData
        required property int index
        readonly property var cores: c.d.sys.cores || []
        readonly property var pair: index === 1 ? c.d.sys.mem : c.d.sys.disk
        readonly property real v: index === 0 ? (cores.length ? cores.reduce((a, b) => a + b, 0) / cores.length / 100 : 0) : pair ? pair[0] / pair[1] : 0
        width: colR.width; height: 26
        T { text: parent.modelData; color: c.soft }
        HxMeter { pal: c.pal; x: 84; y: 4; width: parent.width - 84 - 116; value: parent.v; tint: parent.v > 0.9 ? c.pal.alert : c.pal.accent }
        T { anchors.right: parent.right; color: parent.v > 0.9 ? c.pal.alert : c.pal.fg
          text: parent.index === 0 ? Math.round(parent.v * 100) + "%" + (c.d.sys.temp ? "  " + c.d.sys.temp + "°" : "") : parent.pair ? c.d.bytes(parent.pair[0]) + " / " + c.d.bytes(parent.pair[1]) : "" }
      }
    }
    Item { width: 1; height: 14 }
    Repeater {
      model: Math.min(5, c.d.tops.length)
      Rectangle {
        required property int index
        readonly property var r: c.d.tops[c.first + index] || ({ app: "", cpu: 0, mem: 0 })
        readonly property bool lit: c.first + index === c.d.row(4)
        x: -10; width: colR.width + 20; height: 28; radius: 6
        color: lit ? c.pal.alpha(c.pal.line, 0.8) : ph.hovered ? c.pal.panel : "transparent"
        T { x: 10; height: parent.height; width: parent.width - 180; text: parent.r.app; color: parent.lit ? c.pal.bright : c.pal.fg }
        T { height: parent.height; anchors { right: parent.right; rightMargin: 84 } text: parent.r.cpu.toFixed(0) + "%"; color: parent.r.cpu > 50 ? c.pal.alert : c.soft }
        T { height: parent.height; anchors { right: parent.right; rightMargin: 10 } text: c.d.bytes(parent.r.mem); color: c.pal.dim }
        HoverHandler { id: ph; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: c.d.pick(4, c.first + parent.index); onDoubleTapped: c.d.act(4) }
      }
    }
  }
  property int first: 0
  Connections { target: c.d; function onRowsChanged() { var r = c.d.row(4); if (r < c.first) c.first = Math.max(0, r); else if (r > c.first + 4) c.first = r - 4 } }

  // вопрос перед завершением программы и короткие ответы
  Rectangle {
    visible: note.text !== ""
    anchors { right: parent.right; bottom: parent.bottom; margins: 12 }
    width: note.implicitWidth + 24; height: 30; radius: 6
    color: c.d.ask ? c.pal.warn : c.pal.panel
    T { id: note; anchors.centerIn: parent; height: 30; text: c.d.ask ? c.d.ask.text : c.d.note; color: c.d.ask ? c.pal.bg : c.pal.fg }
  }
}
