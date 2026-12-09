import QtQuick
import Quickshell

// Меню Super+M райса Mono — «терминал HUD» (свой, в облике его HUD в духе YoRHa; концепт утверждён 2026-12-09):
// окно «BUNKER_CONTROL // STATION 01», разделы — строки HUD «WIFI_LINK : ESTABLISHED [ | ]», «AUDIO_OUT : [||||....] 60%».
// Строка с разделом (Wi-Fi, Bluetooth, звук) по Enter / клику раскрывается вниз плашкой в рамке: сначала печатается
// «> OPENING WIFI_LINK...», затем выезжает список (общий SectionBody, ползунки — «[|||....]»). Ползунки DISPLAY и
// AUDIO_OUT крутятся ←/→ прямо в строке, переключатели — «[ ON ]» / «[ OFF ]». Внизу — «[ ALL SYSTEMS NOMINAL ]».
// Клавиши — KeyNav (стрелки / hjkl / Tab / Enter), Esc — свернуть плашку, затем закрыть; буквы w / b / a — разделы,
// n — ночник, d — не беспокоить, q — закрыть.
MenuBase {
  id: m
  body: sbody
  readonly property color ink: "#f2f2f3"
  readonly property color dimInk: Qt.rgba(0.95, 0.95, 0.95, 0.45)
  readonly property color edge: "#1f4163"
  readonly property string mono: "JetBrainsMono Nerd Font"
  property bool blink: true
  property date now: new Date()
  Timer { interval: 530; repeat: true; running: m.open; onTriggered: { m.blink = !m.blink; m.now = new Date() } }

  function bars(v, n) {
    var k = Math.round(Math.max(0, Math.min(1, v)) * n)
    return "[" + "|".repeat(k) + ".".repeat(n - k) + "]"
  }
  function pct(v) { return ("  " + Math.round(Math.max(0, v) * 100)).slice(-3) + "%" }
  function onOff(b) { return b ? "[ ON  ]" : "[ OFF ]" }

  // раскрытие раздела: печать заголовка, затем список
  property string typed: ""
  readonly property string opening: page === "" ? "" : "> OPENING " + ({ wifi: "WIFI_LINK", bt: "BT_RELAY", audio: "AUDIO_OUT" })[page] + "..."
  onOpeningChanged: { typed = ""; if (opening !== "") typer.restart() }
  Timer {
    id: typer
    interval: 18; repeat: true
    onTriggered: { if (m.typed.length < m.opening.length) m.typed = m.opening.slice(0, m.typed.length + 1); else stop() }
  }
  readonly property bool typedDone: opening !== "" && typed.length >= opening.length

  function keys(e) {
    var map = ({}); map[Qt.Key_W] = "wifi"; map[Qt.Key_B] = "bt"; map[Qt.Key_A] = "audio"
    if (m.page === "" && map[e.key]) { m.page = map[e.key]; return true }
    if (m.page !== "") return false
    if (e.key === Qt.Key_N) { m.st.toggleNight(); return true }
    if (e.key === Qt.Key_D) { m.st.toggleDnd(); return true }
    if (e.key === Qt.Key_Q) { m.close(); return true }
    return false
  }

  // строка HUD: ключ, значение; section — раздел, который она раскрывает; adjust — ползунок (←/→)
  component HudRow: Item {
    id: r
    property string key: ""
    property string value: ""
    property string section: ""
    property bool dim: false
    property var adjust: null
    property int index: 0
    signal hit()
    readonly property bool kbdNav: true
    function kbdPress() { r.hit() }
    function kbdAdjust(d) { if (r.adjust) r.adjust(d * 0.05) }
    readonly property bool current: m.page !== "" && m.page === r.section
    width: 500; height: 24
    opacity: m.k > 0.5 ? 1 : 0
    Behavior on opacity { SequentialAnimation { PauseAnimation { duration: r.index * 30 } NumberAnimation { duration: 80 } } }
    Rectangle { anchors.fill: parent; color: rh.hovered || r.current ? Qt.rgba(1, 1, 1, 0.07) : "transparent" }
    Text {
      x: 4; anchors.verticalCenter: parent.verticalCenter
      text: (r.current ? "> " : "  ") + (r.key + "            ").slice(0, 12) + ": " + r.value
      color: r.dim ? m.dimInk : m.ink
      font.family: m.mono; font.pixelSize: 13
    }
    HoverHandler { id: rh; cursorShape: Qt.PointingHandCursor }
    MouseArea {
      anchors.fill: parent
      onClicked: r.hit()
      onWheel: function(w) { if (r.adjust) r.adjust(w.angleDelta.y > 0 ? 0.05 : -0.05) }
    }
  }

  Item {
    id: win
    width: 560
    height: Math.min(parent.height - 80, head.y + head.height + 10 + list.height + 60)
    anchors.centerIn: parent
    opacity: m.k
    scale: 0.97 + 0.03 * m.k
    Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

    // стальные полосы сверху и снизу, как у островов бара
    Rectangle { width: parent.width; height: 3; color: m.edge }
    Rectangle { y: parent.height - 3; width: parent.width; height: 3; color: m.edge }
    Rectangle {
      y: 4; width: parent.width; height: parent.height - 8; radius: 4
      color: Qt.rgba(0.118, 0.118, 0.125, 0.96)
      border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.1)
      MouseArea { anchors.fill: parent }
    }

    Column {
      id: head
      x: 24; y: 20; spacing: 6
      Row {
        spacing: 0
        Text { width: 360; text: "BUNKER_CONTROL // STATION 01"; color: m.ink; font.family: m.mono; font.pixelSize: 14; font.bold: true }
        Text { width: 152; horizontalAlignment: Text.AlignRight; text: Qt.formatTime(m.now, "HH:mm:ss"); color: m.dimInk; font.family: m.mono; font.pixelSize: 12 }
      }
      Rectangle { width: 512; height: 1; color: Qt.rgba(1, 1, 1, 0.25) }
    }

    Flickable {
      id: flick
      x: 22; y: head.y + head.height + 10
      width: 516
      height: win.height - y - 56
      contentHeight: list.height
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      Column {
        id: list
        spacing: 1
        HudRow {
          index: 0; key: "WIFI_LINK"; section: "wifi"
          value: m.st && m.st.wifi ? (m.st.ssid !== "" ? "ESTABLISHED [ | ]  " + m.st.ssid : "SEARCHING  [ ? ]") : "OFFLINE    [ - ]"
          onHit: m.page = m.page === "wifi" ? "" : "wifi"
        }
        Loader { objectName: "unfold"; active: m.page === "wifi"; visible: active; sourceComponent: unfold }
        HudRow {
          index: 1; key: "BT_RELAY"; section: "bt"
          value: m.st && m.st.bt ? "ACTIVE     [ | ]" : "STANDBY    [ - ]"
          onHit: m.page = m.page === "bt" ? "" : "bt"
        }
        Loader { objectName: "unfold"; active: m.page === "bt"; visible: active; sourceComponent: unfold }
        HudRow {
          index: 2; key: "AUDIO_OUT"; section: "audio"
          value: m.st && m.st.muted ? "[ MUTED ]" : m.bars(m.st ? m.st.vol : 0, 10) + " " + m.pct(m.st ? m.st.vol : 0)
          adjust: function(d) { if (m.st) m.st.setVol(Math.max(0, Math.min(1, m.st.vol + d))) }
          onHit: m.page = m.page === "audio" ? "" : "audio"
        }
        Loader { objectName: "unfold"; active: m.page === "audio"; visible: active; sourceComponent: unfold }
        HudRow {
          index: 3; key: "DISPLAY"
          visible: !!m.st && m.st.bright >= 0
          value: m.bars(m.st ? m.st.bright : 0, 10) + " " + m.pct(m.st ? m.st.bright : 0)
          adjust: function(d) { if (m.st) m.st.setBright(Math.max(0.02, Math.min(1, m.st.bright + d))) }
          onHit: {}
        }
        HudRow { index: 4; key: "NIGHT_MODE"; value: m.onOff(!!m.st && m.st.night); onHit: m.st.toggleNight() }
        HudRow { index: 5; key: "SILENCE"; value: m.onOff(!!m.st && m.st.dnd); onHit: m.st.toggleDnd() }
        HudRow { index: 6; key: "STAY_AWAKE"; value: m.onOff(!!m.st && m.st.caffeine); onHit: m.st.toggleCaffeine() }
        HudRow { index: 7; key: "MIC_INPUT"; value: m.onOff(!!m.st && !m.st.micMuted); onHit: m.st.toggleMic() }
        HudRow {
          index: 8; key: "POWER_MODE"
          value: m.st && m.st.profile !== "" ? m.st.profile.toUpperCase().replace("-", "_") : "BALANCED"
          onHit: m.st.cycleProfile()
        }
        Item { width: 1; height: 8 }
        Rectangle { width: 512; height: 1; color: Qt.rgba(1, 1, 1, 0.15) }
        Item { width: 1; height: 6 }
        HudRow { index: 9; key: "CAPTURE"; value: "SCREEN >>"; dim: true; onHit: { m.close(); m.run(["omarchy-capture-screenshot"]) } }
        HudRow { index: 10; key: "CUSTOMIZER"; value: "OPEN >>"; dim: true; onHit: { m.close(); m.run(["omarchy-shell", "shell", "toggle", "kamradsmeshnyavy.customizer"]) } }
        HudRow { index: 11; key: "LOCK"; value: "ENGAGE >>"; dim: true; onHit: { m.close(); m.run(["omarchy-system-lock"]) } }
        HudRow { index: 12; key: "POWER"; value: "SHUTDOWN_MENU >>"; dim: true; onHit: { m.close(); m.host.powerOpen = true } }
      }
    }

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      y: win.height - 38
      text: "[ ALL SYSTEMS NOMINAL ]" + (m.blink ? "" : " ")
      color: m.ink; font.family: m.mono; font.pixelSize: 13; font.bold: true
    }
  }

  // плашка раскрытого раздела: печатный заголовок, затем список в рамке
  Component {
    id: unfold
    Item {
      width: 512
      height: 300
      Rectangle { x: 14; y: 4; width: parent.width - 20; height: parent.height - 8; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.3) }
      Text {
        x: 26; y: 12
        text: m.typed + (m.typedDone ? "" : "_")
        color: m.dimInk; font.family: m.mono; font.pixelSize: 12
      }
    }
  }
  // сам список — один SectionBody поверх плашки (MenuShell ждёт его в body: Esc закрывает в нём поле / карточку)
  SectionBody {
    id: sbody
    readonly property Item slot: {
      var l = list.children
      for (var i = 0; i < l.length; i++) if (l[i].objectName === "unfold" && l[i].active) return l[i]
      return null
    }
    visible: m.page !== "" && m.typedDone && slot !== null
    opacity: visible ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 160 } }
    parent: slot ? slot : m
    x: 26; y: 34; width: 476; height: 258
    md: m.md; page: m.page
    ink: m.ink; litFill: m.ink; litInk: "#1e1e20"; radius: 1; font: m.mono; size: 12; rowH: 28
    textOn: "[ ON  ] "; textOff: "[ OFF ] "; bar: "pipes"
  }
}
