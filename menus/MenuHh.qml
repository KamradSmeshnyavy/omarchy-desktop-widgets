import QtQuick
import Quickshell
import ".."

// Меню Super+M райса Handheld — сама карманная консоль (своё): корпус в светлый средний тон, экран (HhBox + сетка LCD)
// с меню «НАСТРОЙКИ», под ним крестовина, кнопки B / A, SELECT / START. Строки со ▶: WI-FI, BLUETOOTH, ЗВУК (разделы —
// открываются на том же экране), МИКРОФОН, ЯРКОСТЬ, НОЧЬ, ТИШИНА, НЕ СПАТЬ, СНИМОК, ВЫКЛЮЧИТЬ.
// Клавиши: ↑↓ / j k — строка, ←→ / h l — значение прямо в строке (шкалы ▮▮▮▯▯, ВКЛ / ВЫКЛ), Enter / A — выбрать,
// Esc / B — назад; SELECT (Tab) — Customizer, START (Space) — меню выключения. Кнопки корпуса нажимаются и мышью.
// Экран включается вспышкой и проявляется по тонам.
MenuBase {
  id: m
  body: sbody
  HhPal { id: hp }
  // [id, надпись, вид: page | toggle | level | act]
  readonly property var items: [["wifi", "WI-FI", "page"], ["bt", "BLUETOOTH", "page"], ["audio", "ЗВУК", "page"],
    ["mic", "МИКРОФОН", "toggle"], ["bright", "ЯРКОСТЬ", "level"], ["night", "НОЧЬ", "toggle"], ["dnd", "ТИШИНА", "toggle"],
    ["awake", "НЕ СПАТЬ", "toggle"], ["shot", "СНИМОК", "act"], ["power", "ВЫКЛЮЧИТЬ", "act"]]
  property int sel: 0
  onOpenChanged: if (open) { if (page === "") sel = 0; power = 0; boot.restart() }
  onPageChanged: { var i = items.findIndex(function(d) { return d[0] === page }); if (i >= 0) sel = i }

  function isOn(id) {
    var s = m.st
    if (!s) return false
    return id === "wifi" ? s.wifi : id === "bt" ? s.bt : id === "mic" ? !s.micMuted : id === "night" ? s.night
      : id === "dnd" ? s.dnd : id === "awake" ? s.caffeine : false
  }
  function lvl(id) {
    var s = m.st
    if (!s) return 0
    return id === "audio" ? (s.muted ? 0 : Math.min(1, s.vol)) : id === "bright" ? (s.bright < 0 ? 0.5 : s.bright) : 0
  }
  function bars(v) { var n = Math.round(v * 6); return "▮".repeat(n) + "▯".repeat(6 - n) }
  function valueOf(d) {
    var s = m.st
    if (!s) return ""
    if (d[0] === "wifi") return s.wifi ? (s.ssid ? String(s.ssid).toUpperCase().slice(0, 12) : "ВКЛ") : "ВЫКЛ"
    if (d[0] === "audio" || d[0] === "bright") return bars(lvl(d[0]))
    if (d[2] === "page" || d[2] === "toggle") return isOn(d[0]) ? "ВКЛ" : "ВЫКЛ"
    return ""
  }
  function adjust(d, dir) {
    var s = m.st
    if (!s) return
    if (d[0] === "audio") s.setVol(Math.max(0, Math.min(1.5, s.vol + dir * 0.1)))
    else if (d[0] === "bright") s.setBright(Math.max(0.02, Math.min(1, (s.bright < 0 ? 0.5 : s.bright) + dir * 0.1)))
    else if (d[0] === "wifi") s.toggleWifi(); else if (d[0] === "bt") s.toggleBt()
    else if (d[2] === "toggle") use(d)
  }
  function use(d) {
    var s = m.st
    if (d[2] === "page") { page = d[0]; return }
    if (d[0] === "mic") s.toggleMic(); else if (d[0] === "night") s.toggleNight(); else if (d[0] === "dnd") s.toggleDnd()
    else if (d[0] === "awake") s.toggleCaffeine()
    else if (d[0] === "bright") adjust(d, 1)
    else if (d[0] === "shot") { m.close(); m.run(["omarchy-capture-screenshot"]) }
    else if (d[0] === "power") start()
  }
  function start() { m.close(); m.host.powerOpen = true }
  function select() { m.close(); m.run(["omarchy-shell", "shell", "toggle", "kamradsmeshnyavy.customizer"]) }
  function keys(e) {
    if (e.key === Qt.Key_Tab) { select(); return true }
    if (m.page !== "") return false
    var n = items.length
    if (e.key === Qt.Key_Down || e.text === "j") { sel = (sel + 1) % n; return true }
    if (e.key === Qt.Key_Up || e.text === "k") { sel = (sel + n - 1) % n; return true }
    if (e.key === Qt.Key_Right || e.text === "l") { adjust(items[sel], 1); return true }
    if (e.key === Qt.Key_Left || e.text === "h") { adjust(items[sel], -1); return true }
    if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { use(items[sel]); return true }
    if (e.key === Qt.Key_Space) { start(); return true }
    return false
  }

  // включение экрана: вспышка и проявление по тонам (ступеньками)
  property real power: 0
  SequentialAnimation {
    id: boot
    NumberAnimation { target: m; property: "power"; to: 0.25; duration: 1 }
    PauseAnimation { duration: 70 }
    NumberAnimation { target: m; property: "power"; to: 0.5; duration: 1 }
    PauseAnimation { duration: 70 }
    NumberAnimation { target: m; property: "power"; to: 0.75; duration: 1 }
    PauseAnimation { duration: 70 }
    NumberAnimation { target: m; property: "power"; to: 1; duration: 1 }
  }

  readonly property color shell: hp.mix(hp.soft, hp.bg, 0.35)   // цвет корпуса
  Item {
    id: device
    width: 560; height: 760
    anchors.centerIn: parent
    opacity: Math.min(1, m.k * 2)
    transform: Translate { y: (1 - m.k) * 60 }
    MouseArea { anchors.fill: parent }

    // корпус
    Rectangle { x: 6; y: 8; width: parent.width; height: parent.height; radius: 18; color: hp.alpha(hp.ink, 0.5); antialiasing: true }
    Rectangle {
      anchors.fill: parent
      radius: 18
      color: m.shell
      border.width: 4; border.color: hp.ink
      Rectangle { x: parent.width - 120; y: parent.height - 120; width: 116; height: 116; radius: 18; color: "transparent" }
    }
    // рамка экрана
    Rectangle {
      id: bezel
      x: 34; y: 34; width: parent.width - 68; height: 420
      radius: 10
      color: hp.ink
      Text { x: 20; y: 8; text: "● POWER"; color: m.power > 0 ? hp.soft : hp.mid; font.family: hp.title; font.pixelSize: 8 }
      Text { anchors.right: parent.right; anchors.rightMargin: 20; y: 8; text: "DOT MATRIX WITH STEREO SOUND"; color: hp.mid; font.family: hp.title; font.pixelSize: 6 }
      HhBox {
        id: scr
        pal: hp
        x: 26; y: 28; width: parent.width - 52; height: parent.height - 54
        thick: 0
        title: m.page === "" ? "НАСТРОЙКИ" : m.items[m.sel][1]
        pad: 10
        opacity: m.power

        Column {
          visible: m.page === ""
          width: parent.width
          spacing: 2
          Repeater {
            model: m.items
            Rectangle {
              id: row
              required property var modelData
              required property int index
              readonly property bool cur: index === m.sel
              width: parent.width; height: 30
              color: cur ? hp.ink : ra.containsMouse ? hp.soft : "transparent"
              antialiasing: false
              Text { x: 6; anchors.verticalCenter: parent.verticalCenter; text: (row.cur ? "▶ " : "  ") + row.modelData[1]; color: row.cur ? hp.bg : hp.ink; font.family: hp.title; font.pixelSize: 8 }
              Text { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; text: m.valueOf(row.modelData); color: row.cur ? hp.bg : hp.mid; font.family: hp.title; font.pixelSize: 8 }
              MouseArea {
                id: ra; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton
                onEntered: m.sel = row.index
                onClicked: m.use(row.modelData)
                onWheel: function(w) { m.sel = row.index; m.adjust(row.modelData, w.angleDelta.y > 0 ? 1 : -1) }
              }
            }
          }
        }
        SectionBody {
          id: sbody
          visible: m.page !== ""
          anchors.fill: parent
          md: m.md; page: m.page
          ink: hp.ink; dim: hp.mid; litFill: hp.ink; litInk: hp.bg; hoverFill: hp.soft; line: hp.mid
          radius: 0; size: 14; rowH: 28; field: hp.soft; font: hp.mono; bar: "blocks"
          textOn: "[x] "; textOff: "[ ] "
        }
        HhGrid { anchors.fill: parent; pal: hp }
      }
      Rectangle { anchors.fill: scr; color: "white"; opacity: m.power > 0 && m.power < 0.5 ? 0.35 : 0 }
    }
    // логотип
    Text { x: 40; y: bezel.y + bezel.height + 16; text: "Handheld"; color: hp.ink; font.family: hp.title; font.pixelSize: 16; font.italic: true }

    // крестовина
    Item {
      id: dpad
      x: 60; y: 560; width: 120; height: 120
      Rectangle { x: 40; width: 40; height: 120; radius: 4; color: hp.ink }
      Rectangle { y: 40; width: 120; height: 40; radius: 4; color: hp.ink }
      Repeater {
        model: [[40, 0, "up"], [40, 80, "down"], [0, 40, "left"], [80, 40, "right"]]
        MouseArea {
          required property var modelData
          x: modelData[0]; y: modelData[1]; width: 40; height: 40
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            var d = modelData[2], n = m.items.length
            if (m.page !== "") return
            if (d === "up") m.sel = (m.sel + n - 1) % n
            else if (d === "down") m.sel = (m.sel + 1) % n
            else m.adjust(m.items[m.sel], d === "right" ? 1 : -1)
          }
        }
      }
    }
    // A / B
    Repeater {
      model: [["B", 340, 610], ["A", 430, 570]]
      Column {
        required property var modelData
        x: modelData[1]; y: modelData[2]
        spacing: 6
        Rectangle {
          width: 64; height: 64; radius: 32
          color: ab.pressed ? hp.mid : hp.ink
          Text { anchors.centerIn: parent; text: parent.parent.modelData[0]; color: m.shell; font.family: hp.title; font.pixelSize: 16 }
          MouseArea {
            id: ab; anchors.fill: parent; cursorShape: Qt.PointingHandCursor
            onClicked: { if (parent.parent.modelData[0] === "A") { if (m.page === "") m.use(m.items[m.sel]) } else { if (!m.back()) m.close() } }
          }
        }
      }
    }
    // SELECT / START
    Row {
      x: 190; y: 700; spacing: 40
      Repeater {
        model: ["SELECT", "START"]
        Column {
          required property string modelData
          spacing: 4
          Rectangle {
            width: 60; height: 14; radius: 7; rotation: -20; color: ss.pressed ? hp.mid : hp.ink
            MouseArea { id: ss; anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: parent.parent.modelData === "START" ? m.start() : m.select() }
          }
          Text { text: parent.modelData; color: hp.ink; font.family: hp.title; font.pixelSize: 6 }
        }
      }
    }
  }
}
