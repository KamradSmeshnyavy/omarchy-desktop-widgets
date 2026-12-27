import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Wayland

// HUD Guardian на рабочем столе — как HUD Destiny 2, на данных ноутбука:
//   радар — занятые столы треугольниками по кругу (цвет стихии — текущий, золотой — стол, который зовёт), точки — их окна;
//   слева внизу, с лёгким наклоном: ромб стихии, полоса суперспособности — батарея, способности — Wi-Fi, Bluetooth и «не
//   беспокоить» с чёрточками заряда, «оружие» — память, процессор, диск, сеть; над ними баффы: таймер, «не засыпать», запись;
//   справа: кольцо задач (виджет «Задачи»), внизу — ближайшее напоминание или будильник.
// gdHud в widgets.json: empty — только на пустом столе (по умолчанию), always — и под окнами, off — нет. Окно на нижнем слое,
// ввода не берёт. Процессор и сеть читаются, только пока HUD виден.
Scope {
  id: root
  required property var host
  readonly property string mode: String(host.value("gdHud") || "empty")
  readonly property bool on: host.rice === "guardian" && mode !== "off"
  GdPal { id: gp }
  readonly property var pal: gp
  readonly property color ink: gp.light ? "#15191d" : "#ffffff"
  readonly property color well: gp.light ? Qt.rgba(0.07, 0.08, 0.1, 0.72) : Qt.rgba(0.03, 0.04, 0.05, 0.46)
  component T: Text { color: root.ink; font { family: gp.font; pixelSize: 14; features: { "tnum": 1 } } textFormat: Text.PlainText }

  property int seen: 0              // на скольких экранах HUD виден
  readonly property bool live: on && seen > 0
  GdStat { id: stat; live: root.live; every: 3000 }

  // ── состояние ──
  readonly property var wifi: live ? Networking.devices.values.find(d => d.type === DeviceType.Wifi) || null : null
  readonly property var link: wifi ? wifi.networks.values.find(n => n.connected) || null : null
  readonly property bool wired: live && Networking.devices.values.some(d => d.type !== DeviceType.Wifi && d.connected)
  readonly property var bt: live ? Bluetooth.defaultAdapter : null
  readonly property var btOn: live ? Bluetooth.devices.values.filter(d => d.connected) : []
  property bool dnd: false
  property bool awake: false
  property var todo: []
  FileView {
    path: root.on ? Quickshell.env("HOME") + "/.local/state/omarchy/notifications.json" : ""; watchChanges: true; printErrors: false
    onFileChanged: reload(); onLoaded: { try { root.dnd = JSON.parse(text() || "{}").dnd === true } catch (e) { root.dnd = false } }
  }
  FileView {
    path: root.on ? Quickshell.env("HOME") + "/.config/omarchy/widgets-todo.json" : ""; watchChanges: true; printErrors: false
    onFileChanged: reload(); onLoaded: { try { root.todo = JSON.parse(text()).filter(x => x && x.text) } catch (e) { root.todo = [] } } onLoadFailed: root.todo = []
  }
  FileView { id: awakeFile; path: root.on ? Quickshell.env("HOME") + "/.local/state/omarchy/indicators/stay-awake" : ""; printErrors: false; onLoaded: root.awake = true; onLoadFailed: root.awake = false }
  Process {
    id: rem
    command: ["omarchy-reminder", "show", "--json"]
    stdout: StdioCollector { onStreamFinished: { try { root.reminders = JSON.parse(text).reminders || [] } catch (e) { root.reminders = [] } } }
  }
  property var reminders: []
  property real now: Date.now()
  Timer { interval: 5000; repeat: true; running: root.live; triggeredOnStart: true; onTriggered: { root.now = Date.now(); awakeFile.reload() } }
  Timer { interval: 60000; repeat: true; running: root.live; triggeredOnStart: true; onTriggered: if (!rem.running) rem.running = true }
  readonly property var ts: host.timers
  readonly property int done: todo.filter(x => x.done).length
  // ближайшее: напоминание, иначе включённый будильник
  readonly property var next: {
    var r = reminders.filter(x => Number(x.at) * 1000 > now).sort((x, y) => x.at - y.at)[0]
    if (r) return { title: r.message || r.label || gp.tr("Reminder", "Напоминание"), when: String(r.atTime || ""), left: Number(r.at) - now / 1000, span: Math.max(60, Number(r.minutes) * 60) }
    if (ts && ts.alarmOn) {
      var p = ts.alarm.split(":").map(Number), d = new Date(now), a = new Date(now); a.setHours(p[0], p[1], 0, 0)
      if (a <= d) a.setDate(a.getDate() + 1)
      return { title: gp.tr("Alarm", "Будильник"), when: ts.alarm, left: (a - d) / 1000, span: 86400 }
    }
    return null
  }

  Variants {
    model: root.on ? root.host.layerScreens : []
    PanelWindow {
      id: win
      required property var modelData
      screen: modelData
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Normal
      exclusiveZone: 0
      color: "transparent"
      WlrLayershell.namespace: "omarchy-guardian-hud"
      WlrLayershell.layer: WlrLayer.Bottom
      mask: Region {}
      readonly property var monitor: Hyprland.monitorFor(modelData)
      readonly property var space: monitor ? monitor.activeWorkspace : null
      readonly property bool bare: !space || !space.toplevels || space.toplevels.values.length === 0
      readonly property bool want: root.mode === "always" || bare
      property real k: want ? 1 : 0
      Behavior on k { NumberAnimation { duration: win.want ? 420 : 160; easing.type: Easing.OutCubic } }
      visible: want || k > 0.01
      onVisibleChanged: root.seen += visible ? 1 : -1
      Component.onCompleted: if (visible) root.seen++
      Component.onDestruction: if (visible) root.seen--

      Item {
        id: view
        anchors.fill: parent
        opacity: win.k
        readonly property real u: Math.max(0.8, Math.min(1.5, height / 860))

        // ── радар ──
        Item {
          x: 44 * view.u; y: 32 * view.u; width: 160; height: 160
          scale: view.u; transformOrigin: Item.TopLeft
          Rectangle { anchors.fill: parent; anchors.margins: 2; radius: 78; color: gp.light ? Qt.rgba(1, 1, 1, 0.3) : Qt.rgba(0.03, 0.04, 0.055, 0.24); border { width: 1; color: gp.alpha(root.ink, 0.34) } }
          Rectangle { anchors.centerIn: parent; width: 62; height: 62; radius: 31; color: "transparent"; border { width: 1; color: gp.alpha(root.ink, 0.24) } }
          Shape {
            x: 80; y: 80; preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeColor: gp.alpha(root.ink, 0.85); strokeWidth: 2; fillColor: "transparent"
              PathAngleArc { radiusX: 78; radiusY: 78; startAngle: -94; sweepAngle: 50 }
              PathAngleArc { radiusX: 78; radiusY: 78; startAngle: 86; sweepAngle: 38; moveToStart: true } }
            ShapePath { strokeWidth: -1; fillColor: gp.accent; PathSvg { path: "M0 -9L7 8L0 4L-7 8Z" } }
          }
          Repeater {
            model: Hyprland.workspaces.values.filter(w => w.id > 0 && w.id <= 12)
            Item {
              id: mark
              required property var modelData
              readonly property int n: modelData.toplevels ? modelData.toplevels.values.length : 0
              readonly property bool cur: win.space === modelData
              readonly property color ink: modelData.urgent ? gp.gold : cur ? gp.accent : root.ink
              x: 80; y: 80
              rotation: (modelData.id - 1) * 36
              visible: cur || n > 0
              Shape { preferredRendererType: Shape.CurveRenderer
                ShapePath { strokeWidth: -1; fillColor: mark.ink; PathSvg { path: "M0 -66L-7 -77Q0 -79 7 -77Z" } } }
              Repeater { model: Math.min(4, mark.n); Rectangle { required property int index; x: [0, -11, 11, 0][index] - 4; y: [-48, -40, -40, -34][index] - 4; width: 8; height: 8; radius: 4; color: mark.ink; opacity: mark.cur || mark.modelData.urgent ? 1 : 0.7 } }
            }
          }
        }

        // ── кольцо задач ──
        Item {
          visible: root.todo.length > 0
          anchors { right: parent.right; rightMargin: 36 * view.u }
          y: 40 * view.u; width: 66; height: 66
          scale: view.u; transformOrigin: Item.TopRight
          Rectangle { anchors.centerIn: parent; width: 52; height: 52; radius: 26; color: gp.light ? "#2b3138" : Qt.rgba(0.063, 0.075, 0.094, 0.9) }
          Shape {
            x: 33; y: 33; preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeColor: gp.alpha(root.ink, 0.18); strokeWidth: 3; fillColor: "transparent"; PathAngleArc { radiusX: 30.5; radiusY: 30.5; startAngle: 0; sweepAngle: 360 } }
            ShapePath { strokeColor: gp.accent; strokeWidth: 3.4; fillColor: "transparent"; PathAngleArc { radiusX: 30.5; radiusY: 30.5; startAngle: -90; sweepAngle: 360 * root.done / Math.max(1, root.todo.length) } }
          }
          GdIcon { anchors.centerIn: parent; size: 28; kind: "check"; color: "#ffffff" }
          Column {
            anchors { right: parent.left; rightMargin: 14; verticalCenter: parent.verticalCenter }
            T { anchors.right: parent.right; text: root.done + gp.tr(" of ", " из ") + root.todo.length; font.pixelSize: 17 }
            T { anchors.right: parent.right; text: gp.tr("Tasks", "Задачи"); opacity: 0.72; font { pixelSize: 15; italic: true } }
          }
        }

        // ── ближайшее ──
        Column {
          visible: !!root.next
          anchors { right: parent.right; rightMargin: 36 * view.u; bottom: parent.bottom; bottomMargin: 44 * view.u }
          width: 290; spacing: 8
          scale: view.u; transformOrigin: Item.BottomRight
          Row {
            spacing: 12
            Item { width: 16; height: 18; Rectangle { anchors.centerIn: parent; width: 12; height: 12; rotation: 45; antialiasing: true; color: "transparent"; border { width: 2; color: gp.gold } Rectangle { anchors.centerIn: parent; width: 4; height: 4; color: gp.gold } } }
            T { width: 260; elide: Text.ElideRight; text: root.next ? root.next.title : ""; font { pixelSize: 15; weight: Font.DemiBold } }
          }
          GdRule { pal: gp; ink: root.ink; width: 290 }
          Item { width: 290; height: 17
            T { text: root.next ? root.next.when : ""; font.pixelSize: 13 }
            T { anchors.right: parent.right; visible: !!root.next && root.next.left > 0; text: root.next ? gp.tr("in ", "через ") + stat.span(root.next.left, gp.ru) : ""; font.pixelSize: 13 } }
          Rectangle { width: 290; height: 5; color: gp.alpha(root.ink, 0.16); Rectangle { height: 5; width: root.next ? 290 * Math.max(0, Math.min(1, 1 - root.next.left / root.next.span)) : 0; color: gp.okay } }
        }

        // ── супер, способности, оружие ── наклон — как у HUD игры
        Item {
          x: 44 * view.u; width: 560; height: 210
          anchors { bottom: parent.bottom; bottomMargin: 34 * view.u }
          scale: view.u; transformOrigin: Item.BottomLeft
          transform: Matrix4x4 { matrix: Qt.matrix4x4(1, 0, 0, 0, -0.0594, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }

          // баффы
          Column {
            x: 6; anchors { bottom: plateBox.top; bottomMargin: 18 }
            spacing: 7
            component Buff: Row {
              id: bf
              property string time: ""
              property string name: ""
              property color tint: gp.okay
              spacing: 9
              T { width: 48; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter; text: bf.time; font.pixelSize: 15 }
              Item { width: 22; height: 22
                Rectangle { anchors.centerIn: parent; width: 14; height: 14; rotation: 45; antialiasing: true; color: Qt.rgba(0.04, 0.055, 0.047, 0.6); border { width: 1.4; color: bf.tint } }
                Rectangle { x: 4.2; y: 2.6; width: 8.6; height: 2.2; rotation: -45; antialiasing: true; color: bf.tint } Rectangle { x: 9.4; y: 2.6; width: 8.6; height: 2.2; rotation: 45; antialiasing: true; color: bf.tint } }
              T { anchors.verticalCenter: parent.verticalCenter; text: bf.name; font.pixelSize: 15 }
            }
            Buff { visible: !!root.ts && root.ts.running; time: root.ts ? root.ts.fmt(root.ts.remaining) : ""; name: gp.tr("Focus", "Фокус") }
            Buff { visible: root.awake; time: "∞"; name: gp.tr("Stay awake", "Не засыпать") }
            Buff { visible: stat.charging; time: Math.round(stat.charge * 100) + ""; name: gp.tr("Charging", "Зарядка"); tint: gp.gold }
            Buff { visible: stat.temp >= 85; time: Math.round(stat.temp) + "°"; name: gp.tr("Overheat", "Перегрев"); tint: gp.alert }
          }

          Item {
            id: plateBox
            anchors.bottom: parent.bottom
            width: 560; height: 126
            Item {
              x: 0; y: -8; width: 96; height: 96; z: 2
              Rectangle { anchors.centerIn: parent; width: 66; height: 66; rotation: 45; antialiasing: true; color: gp.alpha(gp.mix(gp.night, gp.accent, 0.36), 0.88); border { width: 1.4; color: Qt.rgba(1, 1, 1, 0.62) } }
              GdMark { anchors.centerIn: parent; width: 50; height: 50; kind: gp.emblem; color: "#ffffff"; hole: gp.mix(gp.night, gp.accent, 0.36) }
            }
            // суперспособность — батарея
            Rectangle {
              x: 84; y: 0; width: 476; height: 9
              color: gp.alpha(root.ink, gp.light ? 0.25 : 0.17)
              Rectangle { width: Math.round(476 * stat.charge); height: 9; color: stat.charge < 0.15 && !stat.charging ? gp.alert : gp.light ? "#a1780f" : "#f0d56a"; Rectangle { anchors.right: parent.right; width: 2; height: 9; color: "#ffffff" } }
              Repeater { model: 2; Rectangle { required property int index; x: Math.round(476 * (index + 1) / 3); width: 1; height: 9; color: Qt.rgba(0, 0, 0, 0.5) } }
            }
            // способности
            Row {
              x: 98; y: 16; spacing: 7
              component Skill: Column {
                id: sk
                property string icon: ""
                property int level: 2
                property int charges: 0
                property bool on: true
                spacing: 4
                Rectangle {
                  width: 52; height: 52
                  color: sk.on ? gp.alpha(gp.mix(gp.night, gp.accent, 0.62), 0.92) : root.well
                  border { width: 1.5; color: sk.on ? Qt.rgba(1, 1, 1, 0.72) : Qt.rgba(1, 1, 1, 0.3) }
                  GdIcon { anchors.centerIn: parent; size: 28; kind: sk.icon; level: sk.level; color: sk.on ? "#ffffff" : Qt.rgba(1, 1, 1, 0.5) }
                }
                Repeater { model: sk.charges; Rectangle { width: 52; height: 4; color: gp.accent } }
              }
              Skill { icon: root.link ? "wifi" : root.wired ? "wired" : "wifi-off"; on: !!root.link || root.wired; readonly property real s: root.link ? root.link.signalStrength : 0; level: s > 0.66 ? 2 : s > 0.33 ? 1 : 0; charges: root.link ? level + 1 : root.wired ? 3 : 0 }
              Skill { icon: !root.bt || !root.bt.enabled ? "bt-off" : root.btOn.length ? "bt-on" : "bt"; on: !!root.bt && root.bt.enabled; charges: Math.min(3, root.btOn.length) }
              Skill { icon: root.dnd ? "msg-off" : "msg"; on: root.dnd; charges: root.dnd ? 1 : 0 }
            }
            // оружие
            Rectangle {
              x: 284; y: 16; width: 276; height: 109
              color: root.well
              Item {
                width: 271; height: 50
                GdIcon { x: 12; anchors.verticalCenter: parent.verticalCenter; size: 28; kind: "mem"; color: "#ffffff" }
                T { x: 50; anchors.verticalCenter: parent.verticalCenter; text: gp.tr("Memory", "Память"); color: Qt.rgba(1, 1, 1, 0.75); font.pixelSize: 12 }
                T { anchors { right: rest.left; rightMargin: 12; verticalCenter: parent.verticalCenter } text: Math.round(stat.memUsed); color: "#ffffff"; font { pixelSize: 29; weight: Font.DemiBold } }
                Item { id: rest; anchors.right: parent.right; width: 46; height: 50
                  Rectangle { y: 7; width: 1; height: 36; color: Qt.rgba(1, 1, 1, 0.4) }
                  T { anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } text: Math.round(stat.memTotal); color: "#ffffff"; font.pixelSize: 16 } }
                Rectangle { y: 48; width: parent.width; height: 2; color: Qt.rgba(1, 1, 1, 0.85) }
              }
              Repeater {
                model: [["cpu", gp.tr("Processor", "Процессор"), Math.round(stat.cpu * 100)], ["disk", gp.tr("Disk", "Диск"), Math.round(stat.disk * 100)]]
                Item { required property var modelData; required property int index
                  y: 50 + index * 19; width: 271; height: 19
                  GdIcon { x: 15; anchors.verticalCenter: parent.verticalCenter; size: 14; kind: modelData[0]; color: Qt.rgba(1, 1, 1, 0.85) }
                  T { x: 38; anchors.verticalCenter: parent.verticalCenter; text: modelData[1]; color: Qt.rgba(1, 1, 1, 0.7); font.pixelSize: 12 }
                  T { anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } text: modelData[2]; color: "#ffffff"; font.pixelSize: 13 }
                  Rectangle { y: 18; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.18) } }
              }
              // сеть: приём и отдача, шкала корнем — видно и малое
              Row {
                x: 12; y: 93; spacing: 14
                Repeater {
                  model: [["↓", "#5fd06f", stat.rx], ["↑", "#a98af0", stat.tx]]
                  Row { required property var modelData; spacing: 7
                    Rectangle { width: 17; height: 11; radius: 2; color: "transparent"; border { width: 1; color: modelData[1] } T { anchors.centerIn: parent; text: modelData[0]; color: modelData[1]; font { pixelSize: 9; weight: Font.Bold } } }
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 92; height: 4; color: Qt.rgba(1, 1, 1, 0.14); Rectangle { width: Math.round(92 * Math.min(1, Math.sqrt(modelData[2] / 12.5e6))); height: 4; color: modelData[1]; Rectangle { anchors.right: parent.right; width: 2; height: 4; color: "#ffffff"; visible: parent.width > 2 } } } }
                }
              }
              Column { anchors.right: parent.right; Rectangle { width: 4; height: 50; color: "#ffffff" } Rectangle { width: 4; height: 19; color: "#5fd06f" } Rectangle { width: 4; height: 19; color: "#a98af0" } }
            }
          }
        }
      }
    }
  }
}
