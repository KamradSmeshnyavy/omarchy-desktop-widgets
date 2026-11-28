import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Wayland

// Дашборд райса Handheld — экран «СОХРАНЕНИЯ / СТАТУС» карманной консоли (свой). Открывается dashboardOpen, когда
// dashStyle — handheld. Весь экран — HhBox с сеткой LCD, проявляется по тонам ступеньками:
//   слева — крупные часы, день недели разрядкой и дата; три слота сохранения (CPU, ПАМЯТЬ, ДИСК — шкала из 10 клеток)
//   и батарея ячейками;
//   справа — «ЗМЕЙКА» 16 × 12: длина — часы работы системы + 3 (до 60), ползёт сама к еде; WASD — рулить (5 с, потом
//   снова сама); стрелки остаются навигации по экрану;
//   внизу — картриджи: открытые окна (до 8), клик / Enter — к окну.
// Клавиатура — KeyNav (стрелки / Tab, Enter), Esc / клик мимо — закрыть.
PanelWindow {
  id: win
  required property var host
  readonly property bool on: host.dashboardOpen && String(host.value("dashStyle")) === "handheld"
  HhPal { id: hp }

  property real t: 0
  visible: t > 0.001
  screen: host.focusedScreen
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Ignore
  color: "transparent"
  WlrLayershell.namespace: "omarchy-dashboard"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: on ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

  onOnChanged: {
    if (on) { closing.stop(); opening.restart(); Hyprland.refreshToplevels(); snake.reset() }
    else { opening.stop(); closing.restart() }
  }
  // проявление ступеньками, как экран консоли
  SequentialAnimation {
    id: opening
    NumberAnimation { target: win; property: "t"; to: 0.34; duration: 1 } PauseAnimation { duration: 80 }
    NumberAnimation { target: win; property: "t"; to: 0.67; duration: 1 } PauseAnimation { duration: 80 }
    NumberAnimation { target: win; property: "t"; to: 1; duration: 1 }
  }
  NumberAnimation { id: closing; target: win; property: "t"; to: 0; duration: 120 }
  function close() { host.dashboardOpen = false }

  SysStats { id: ss; live: win.on }
  property date now: new Date()
  Timer { interval: 1000; repeat: true; running: win.on; triggeredOnStart: true; onTriggered: win.now = new Date() }
  readonly property real uptime: parseFloat(upFile.text()) || 0
  FileView { id: upFile; path: "/proc/uptime"; printErrors: false }
  Timer { interval: 30000; repeat: true; running: win.on; triggeredOnStart: true; onTriggered: upFile.reload() }
  readonly property var battery: UPower.displayDevice
  readonly property bool hasBattery: !!battery && battery.isLaptopBattery
  readonly property real charge: hasBattery ? battery.percentage : 1

  Rectangle { anchors.fill: parent; color: "black"; opacity: 0.5 * Math.min(1, win.t * 2) }
  MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: win.close() }

  // ── змейка ──
  QtObject {
    id: snake
    readonly property int cols: 16
    readonly property int rows: 12
    property var body: []
    property var food: ({ x: 10, y: 6 })
    property string dir: "r"
    property bool manual: false
    readonly property int target: Math.max(3, Math.min(60, 3 + Math.floor(win.uptime / 3600)))
    function reset() {
      var b = []
      for (var i = 0; i < Math.min(target, 12); i++) b.push({ x: 7 - i < 0 ? 0 : 7 - i, y: 6 })
      body = b; dir = "r"; placeFood()
    }
    function hit(p, b) { for (var i = 0; i < b.length; i++) if (b[i].x === p.x && b[i].y === p.y) return true; return false }
    function placeFood() {
      for (var n = 0; n < 50; n++) { var f = { x: Math.floor(Math.random() * cols), y: Math.floor(Math.random() * rows) }; if (!hit(f, body)) { food = f; return } }
    }
    function step(p, d) { return { x: (p.x + (d === "r" ? 1 : d === "l" ? -1 : 0) + cols) % cols, y: (p.y + (d === "d" ? 1 : d === "u" ? -1 : 0) + rows) % rows } }
    readonly property var opposite: ({ r: "l", l: "r", u: "d", d: "u" })
    function think() {
      var h = body[0], opts = ["r", "l", "u", "d"].filter(function(d) { return d !== snake.opposite[snake.dir] })
      opts.sort(function(a, b) {
        var pa = snake.step(h, a), pb = snake.step(h, b)
        return (Math.abs(pa.x - snake.food.x) + Math.abs(pa.y - snake.food.y)) - (Math.abs(pb.x - snake.food.x) + Math.abs(pb.y - snake.food.y))
      })
      for (var i = 0; i < opts.length; i++) if (!hit(step(h, opts[i]), body.slice(0, -1))) return opts[i]
      return dir
    }
    function tick() {
      if (!body.length) reset()
      if (!manual) dir = think()
      var h = step(body[0], dir)
      if (hit(h, body.slice(0, -1))) { reset(); return }
      var b = [h].concat(body)
      if (h.x === food.x && h.y === food.y) placeFood()
      if (body.length >= target) b.pop()          // пока короче цели — растёт на клетку за ход
      while (b.length > target) b.pop()
      body = b
    }
  }
  Timer { interval: 170; repeat: true; running: win.on; onTriggered: snake.tick() }
  Timer { id: manualOff; interval: 5000; onTriggered: snake.manual = false }

  FocusScope {
    anchors.fill: parent
    focus: win.on
    Keys.onPressed: function(e) {
      if (e.key === Qt.Key_Escape) { win.close(); e.accepted = true; return }
      var k = ({ "w": "u", "a": "l", "s": "d", "d": "r", "ц": "u", "ф": "l", "ы": "d", "в": "r" })[String(e.text).toLowerCase()]
      if (k) { if (k !== snake.opposite[snake.dir]) snake.dir = k; snake.manual = true; manualOff.restart(); e.accepted = true; return }
      if (keyNav.handle(e)) e.accepted = true
    }

    HhBox {
      id: page
      pal: hp
      width: 1120; height: 700
      anchors.centerIn: parent
      opacity: win.t
      thick: 4
      shadow: 8
      title: "СОХРАНЕНИЯ / СТАТУС"
      pad: 22
      MouseArea { anchors.fill: parent }

      // ── слева: часы, слоты, батарея ──
      Column {
        id: leftCol
        width: 560
        spacing: 16
        Text { text: Qt.formatTime(win.now, "HH:mm"); color: hp.ink; font.family: hp.title; font.pixelSize: 72 }
        Text {
          text: ["ВОСКРЕСЕНЬЕ", "ПОНЕДЕЛЬНИК", "ВТОРНИК", "СРЕДА", "ЧЕТВЕРГ", "ПЯТНИЦА", "СУББОТА"][win.now.getDay()].split("").join(" ")
          color: hp.ink; font.family: hp.title; font.pixelSize: 16
        }
        Text { text: Qt.formatDate(win.now, "dd.MM.yyyy") + "   PLAYTIME " + Math.floor(win.uptime / 3600) + "Ч " + Math.floor(win.uptime % 3600 / 60) + "М"; color: hp.mid; font.family: hp.title; font.pixelSize: 8 }
        Item { width: 1; height: 6 }
        Repeater {
          model: [["СЛОТ 1", "CPU", ss.cpu], ["СЛОТ 2", "ПАМЯТЬ", ss.mem], ["СЛОТ 3", "ДИСК", ss.disk]]
          Item {
            id: slotItem
            required property var modelData
            width: leftCol.width; height: 58
            HhBox {
              anchors.fill: parent
              pal: hp
              thick: 2; pad: 10
              Text { anchors.verticalCenter: parent.verticalCenter; text: slotItem.modelData[0]; color: hp.mid; font.family: hp.title; font.pixelSize: 8 }
              Text { x: 90; anchors.verticalCenter: parent.verticalCenter; text: slotItem.modelData[1]; color: hp.ink; font.family: hp.title; font.pixelSize: 8 }
              Row {
                x: 200; anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Repeater { model: 10; Rectangle { required property int index; width: 20; height: 16; antialiasing: false; color: index < Math.round(slotItem.modelData[2] * 10) ? hp.ink : hp.soft } }
              }
              Text { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: Math.round(slotItem.modelData[2] * 100) + "%"; color: hp.ink; font.family: hp.title; font.pixelSize: 8 }
            }
          }
        }
        Row {
          spacing: 12
          Text { anchors.verticalCenter: parent.verticalCenter; text: "БАТАРЕЯ"; color: hp.mid; font.family: hp.title; font.pixelSize: 8 }
          Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Repeater { model: 4; Rectangle { required property int index; width: 22; height: 26; antialiasing: false; color: index < Math.ceil(win.charge * 4) ? hp.ink : hp.soft; border.width: 2; border.color: hp.ink } }
            Rectangle { width: 5; height: 12; anchors.verticalCenter: parent.verticalCenter; color: hp.ink; antialiasing: false }
          }
          Text { anchors.verticalCenter: parent.verticalCenter; text: win.hasBattery ? Math.round(win.charge * 100) + "%" : "СЕТЬ"; color: hp.ink; font.family: hp.title; font.pixelSize: 8 }
        }
      }

      // ── справа: змейка ──
      HhBox {
        id: field
        pal: hp
        x: leftCol.width + 40
        width: snake.cols * 24 + 26; height: snake.rows * 24 + 26 + 22
        thick: 3; pad: 10
        title: "ЗМЕЙКА · " + snake.body.length + (snake.manual ? " · РУКИ" : " · WASD")
        Item {
          width: snake.cols * 24; height: snake.rows * 24
          Rectangle { x: snake.food.x * 24 + 6; y: snake.food.y * 24 + 6; width: 12; height: 12; color: hp.mid; antialiasing: false }
          Repeater {
            model: snake.body
            Rectangle {
              required property var modelData
              required property int index
              x: modelData.x * 24 + 1; y: modelData.y * 24 + 1; width: 22; height: 22
              color: index === 0 ? hp.ink : hp.mix(hp.ink, hp.mid, 0.4)
              antialiasing: false
            }
          }
        }
      }
      Text {
        x: field.x; y: field.y + field.height + 10
        text: "ДЛИНА = ЧАСЫ В ИГРЕ + 3"
        color: hp.mid; font.family: hp.title; font.pixelSize: 8
      }

      // ── картриджи ──
      Row {
        id: carts
        anchors.bottom: parent.bottom
        spacing: 14
        Repeater {
          model: Hyprland.toplevels.values.slice(0, 8)
          Column {
            id: ct
            required property var modelData
            readonly property string app: String(modelData.lastIpcObject && modelData.lastIpcObject.class || modelData.appId || "?").split(".").pop()
            spacing: 4
            Item {
              width: 84; height: 76
              Image { anchors.fill: parent; source: hp.sprite("cart"); smooth: false }
              Text { x: 14; y: 16; width: 56; elide: Text.ElideRight; text: ct.app.toUpperCase(); color: hp.ink; font.family: hp.title; font.pixelSize: 6 }
              MouseArea {
                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: { Quickshell.execDetached(["hyprctl", "eval", "hl.dispatch(hl.dsp.focus({ window = 'address:0x" + ct.modelData.address + "' }))"]); win.close() }
              }
            }
            Text { width: 84; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter; text: "СТОЛ " + (ct.modelData.workspace ? ct.modelData.workspace.id : "?"); color: hp.mid; font.family: hp.title; font.pixelSize: 6 }
          }
        }
      }
      Text {
        anchors.right: parent.right; anchors.bottom: parent.bottom
        text: "ESC — ВЫХОД"
        color: hp.mid; font.family: hp.title; font.pixelSize: 8
      }
      HhGrid { anchors.fill: parent; anchors.margins: -page.pad; pal: hp; z: 50 }
    }

    KeyNav { id: keyNav; anchors.fill: parent; z: 999; scope: page; active: win.on; ring: hp.ink }
  }
}
