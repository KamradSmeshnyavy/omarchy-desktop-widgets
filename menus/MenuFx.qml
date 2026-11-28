import QtQuick
import Quickshell
import ".."

// Меню Super+M райса Fantasy — «SETTINGS.P8», редактор спрайтов фэнтези-консоли (своё). Окно FxWin с вкладками
// SPRITE / CODE:
//   SPRITE — слева сетка 4×4 тайлов, у каждого свой цвет палитры (0…F) и спрайт-значок; включённый тайл залит цветом,
//            выключенный — только контур; выбранный — в светлой двойной рамке, как выделение в редакторе. Под сеткой —
//            «FLAGS»: 8 флагов спрайта — уровень звука / яркости у выбранного тайла. Справа — «свойства» тайла: номер
//            цвета, имя, состояние и подсказки;
//   CODE   — разделы Wi-Fi / Bluetooth / звук (SectionBody) строками кода моноширинным.
// Клавиши: стрелки / h j k l — по тайлам, Enter — выбрать (раздел — во вкладке CODE), − / + и колесо — уровень,
// Esc — назад; Tab — Customizer. Окно появляется рывком снизу.
MenuBase {
  id: m
  body: sbody
  FxPal { id: fp }
  // [id, имя, вид: page | toggle | level | act, спрайт, спрайт «выкл» или ""]
  readonly property var items: [
    ["wifi", "WI-FI", "page", "antenna", ""], ["bt", "BLUETOOTH", "page", "radio", ""], ["audio", "ЗВУК", "page", "horn", ""],
    ["mic", "МИКРОФОН", "toggle", "mic", "mic-off"], ["bright", "ЯРКОСТЬ", "level", "lamp", ""],
    ["night", "НОЧЬ", "toggle", "star", "star-off"], ["dnd", "ТИШИНА", "toggle", "cat-sleep", "cat"],
    ["awake", "НЕ СПАТЬ", "toggle", "mug", "mug-cold"], ["shot", "СНИМОК", "act", "camera", ""],
    ["lock", "ЗАМОК", "act", "skull", ""], ["colors", "ЦВЕТА", "act", "gem", ""], ["custom", "CUSTOMIZER", "act", "wrench", ""],
    ["dash", "РЕДАКТОР", "act", "chest", ""], ["player", "МУЗЫКА", "act", "note", ""], ["calendar", "КАЛЕНДАРЬ", "act", "clock", ""],
    ["power", "ВЫКЛЮЧИТЬ", "act", "door", ""]]
  property int sel: 0
  onOpenChanged: if (open && page === "") sel = 0
  onPageChanged: { var i = items.findIndex(function(d) { return d[0] === page }); if (i >= 0) sel = i }

  function isOn(id) {
    var s = m.st
    if (!s) return false
    return id === "wifi" ? s.wifi : id === "bt" ? s.bt : id === "mic" ? !s.micMuted : id === "night" ? s.night
      : id === "dnd" ? s.dnd : id === "awake" ? s.caffeine : id === "audio" ? !s.muted : id === "bright" ? true : false
  }
  function lit(d) { return d[2] === "act" ? true : isOn(d[0]) }
  function lvl(id) {
    var s = m.st
    if (!s) return 0
    return id === "audio" ? (s.muted ? 0 : Math.min(1, s.vol)) : id === "bright" ? (s.bright < 0 ? 0.5 : s.bright) : -1
  }
  function stateText(d) {
    var s = m.st
    if (!s) return ""
    if (d[0] === "wifi") return s.wifi ? (s.ssid ? String(s.ssid).toUpperCase().slice(0, 14) : "ON") : "OFF"
    if (d[0] === "audio" || d[0] === "bright") return Math.round(lvl(d[0]) * 100) + "%"
    if (d[2] === "page" || d[2] === "toggle") return isOn(d[0]) ? "ON" : "OFF"
    return "RUN"
  }
  function adjust(d, dir) {
    var s = m.st
    if (!s) return
    if (d[0] === "audio") s.setVol(Math.max(0, Math.min(1.5, s.vol + dir * 0.125)))
    else if (d[0] === "bright") s.setBright(Math.max(0.02, Math.min(1, (s.bright < 0 ? 0.5 : s.bright) + dir * 0.125)))
  }
  function w(fn, arg) { m.run(arg === undefined ? ["omarchy-shell", "widgets", fn] : ["omarchy-shell", "widgets", fn, arg]) }
  function use(d) {
    var s = m.st
    if (d[2] === "page") { page = d[0]; return }
    if (d[0] === "mic") s.toggleMic(); else if (d[0] === "night") s.toggleNight(); else if (d[0] === "dnd") s.toggleDnd()
    else if (d[0] === "awake") s.toggleCaffeine()
    else if (d[0] === "bright") adjust(d, 1)
    else if (d[0] === "shot") { m.close(); m.run(["omarchy-capture-screenshot"]) }
    else if (d[0] === "lock") { m.close(); m.run(["omarchy-lock-screen"]) }
    else if (d[0] === "colors") { m.close(); w("openPrefsPage", "colors") }
    else if (d[0] === "custom") { m.close(); m.run(["omarchy-shell", "shell", "toggle", "kamradsmeshnyavy.customizer"]) }
    else if (d[0] === "dash") { m.close(); m.host.dashboardOpen = true }
    else if (d[0] === "player") { m.close(); w("togglePlayer") }
    else if (d[0] === "calendar") { m.close(); w("openSettingsSection", "calendar") }
    else if (d[0] === "power") { m.close(); m.host.powerOpen = true }
  }
  function keys(e) {
    if (e.key === Qt.Key_Tab) { m.close(); m.run(["omarchy-shell", "shell", "toggle", "kamradsmeshnyavy.customizer"]); return true }
    if (m.page !== "") return false
    var n = items.length
    if (e.key === Qt.Key_Right || e.text === "l") { sel = (sel + 1) % n; return true }
    if (e.key === Qt.Key_Left || e.text === "h") { sel = (sel + n - 1) % n; return true }
    if (e.key === Qt.Key_Down || e.text === "j") { sel = (sel + 4) % n; return true }
    if (e.key === Qt.Key_Up || e.text === "k") { sel = (sel + n - 4) % n; return true }
    if (e.text === "+" || e.text === "=") { adjust(items[sel], 1); return true }
    if (e.text === "-" || e.text === "_") { adjust(items[sel], -1); return true }
    if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) { use(items[sel]); return true }
    return false
  }
  readonly property var cur: items[sel]

  FxWin {
    id: win
    pal: fp
    width: 720; height: 520
    anchors.centerIn: parent
    opacity: m.k > 0.2 ? 1 : 0
    transform: Translate { y: Math.round((1 - m.k) * 6) * 10 }   // рывками по 10 px, как спрайт
    shadow: 8; pad: 14
    title: "SETTINGS.P8"
    tabs: ["SPRITE", "CODE"]
    tab: m.page === "" ? 0 : 1
    onTabClicked: function(i) { if (i === 0) m.back(); else if (m.page === "") m.page = m.cur[2] === "page" ? m.cur[0] : "wifi" }
    MouseArea { anchors.fill: parent; anchors.margins: -24 }

    // ── SPRITE ──
    Item {
      visible: m.page === ""
      anchors.fill: parent
      Grid {
        id: tiles
        columns: 4; spacing: 8
        Repeater {
          model: m.items
          Item {
            id: tl
            required property var modelData
            required property int index
            readonly property bool on: m.lit(modelData)
            readonly property color c: fp.col(index)
            readonly property bool cur: index === m.sel
            width: 84; height: 84
            Rectangle {
              anchors.fill: parent
              color: tl.on ? tl.c : fp.bg
              border.width: tl.on ? 0 : 3; border.color: tl.c
              antialiasing: false
            }
            Image {
              anchors.centerIn: parent
              width: 48; height: 48
              fillMode: Image.PreserveAspectFit
              smooth: false
              source: fp.sprite(!tl.on && tl.modelData[4] ? tl.modelData[4] : tl.modelData[3])
            }
            Text { x: 4; y: 3; text: (tl.index).toString(16).toUpperCase(); color: tl.on ? fp.bg : tl.c; font.family: fp.title; font.pixelSize: 6 }
            // выделение — двойная рамка: светлая и тёмная снаружи
            Rectangle { visible: tl.cur; anchors.fill: parent; anchors.margins: -3; color: "transparent"; border.width: 2; border.color: fp.fg; antialiasing: false }
            Rectangle { visible: tl.cur; anchors.fill: parent; anchors.margins: -5; color: "transparent"; border.width: 2; border.color: fp.bg; antialiasing: false }
            MouseArea {
              anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
              onEntered: m.sel = tl.index
              onClicked: m.use(tl.modelData)
              onWheel: function(wh) { m.sel = tl.index; m.adjust(tl.modelData, wh.angleDelta.y > 0 ? 1 : -1) }
            }
          }
        }
      }
      // флаги спрайта — уровень
      Column {
        anchors.top: tiles.bottom; anchors.topMargin: 16
        spacing: 6
        Text { text: "FLAGS" + (m.lvl(m.cur[0]) >= 0 ? "  −/+ · КОЛЕСО" : "  —"); color: fp.dim; font.family: fp.title; font.pixelSize: 8 }
        Row {
          spacing: 12
          Repeater {
            model: 8
            Rectangle {
              id: fl
              required property int index
              readonly property bool on: m.lvl(m.cur[0]) >= 0 && index < Math.round(m.lvl(m.cur[0]) * 8)
              width: 22; height: 22; radius: 11
              color: on ? fp.col(index + 8) : "transparent"
              border.width: 2; border.color: m.lvl(m.cur[0]) >= 0 ? fp.col(index + 8) : fp.panel
              MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { var d = m.cur; var target = (fl.index + 1) / 8, now = m.lvl(d[0]); if (now >= 0) m.adjust(d, Math.round((target - now) * 8)) } }
            }
          }
        }
      }
      // свойства
      Column {
        x: tiles.width + 30
        width: parent.width - x
        spacing: 12
        Text { text: "SPRITE " + (m.sel < 10 ? "00" : "0") + m.sel; color: fp.dim; font.family: fp.title; font.pixelSize: 8 }
        Rectangle {
          width: 120; height: 120
          color: fp.panel; antialiasing: false
          Image { anchors.centerIn: parent; width: 96; height: 96; fillMode: Image.PreserveAspectFit; smooth: false; source: fp.sprite(!m.lit(m.cur) && m.cur[4] ? m.cur[4] : m.cur[3]) }
        }
        Text { width: parent.width; elide: Text.ElideRight; text: m.cur[1]; color: fp.fg; font.family: fp.title; font.pixelSize: 12 }
        Row {
          spacing: 8
          Rectangle { width: 16; height: 16; color: fp.col(m.sel); antialiasing: false }
          Text { anchors.verticalCenter: parent.verticalCenter; text: "COL " + m.sel.toString(16).toUpperCase() + "  " + String(fp.col(m.sel)).toUpperCase(); color: fp.dim; font.family: fp.title; font.pixelSize: 6 }
        }
        Text { text: "= " + m.stateText(m.cur); color: m.lit(m.cur) ? fp.green : fp.red; font.family: fp.title; font.pixelSize: 10 }
        Item { width: 1; height: 10 }
        Text { text: "ENTER  " + (m.cur[2] === "page" ? "→ CODE" : m.cur[2] === "toggle" ? "ВКЛ / ВЫКЛ" : m.cur[2] === "level" ? "+1 ФЛАГ" : "ЗАПУСК"); color: fp.dim; font.family: fp.title; font.pixelSize: 6 }
        Text { text: "TAB    CUSTOMIZER"; color: fp.dim; font.family: fp.title; font.pixelSize: 6 }
        Text { text: "ESC    ЗАКРЫТЬ"; color: fp.dim; font.family: fp.title; font.pixelSize: 6 }
      }
    }

    // ── CODE: разделы ──
    Text {
      visible: m.page !== ""
      text: "-- " + (m.page === "wifi" ? "wifi.scan()" : m.page === "bt" ? "bt.devices()" : "audio.mix()")
      color: fp.dim; font.family: fp.mono; font.pixelSize: 15
    }
    SectionBody {
      id: sbody
      visible: m.page !== ""
      anchors.fill: parent
      anchors.topMargin: 26
      md: m.md; page: m.page
      ink: fp.fg; dim: fp.dim; litFill: fp.accent; litInk: fp.onAccent; hoverFill: fp.panel; line: fp.panel
      radius: 0; size: 15; rowH: 28; field: fp.panel; font: fp.mono; bar: "blocks"
      textOn: "true  "; textOff: "false "
    }
  }
}
