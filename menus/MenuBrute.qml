import QtQuick
import Quickshell

// Меню Super+M Bruteon — «доска стикеров» (свой, в облике Bruteon: пастельные плитки с толстым контуром и жёсткой тенью,
// JetBrains Mono жирным). Плитки лежат на кремовой доске чуть вразнобой (каждая повёрнута на свой угол). Нажатая плитка
// «падает» на свою тень (сдвиг на 5 px, тень пропадает) и встаёт обратно; разделы Wi-Fi / Bluetooth / Sound раскрываются
// большой карточкой посреди доски, остальные плитки разъезжаются к краям и бледнеют. Клавиатура: стрелки / Tab / Enter
// (KeyNav), Esc — закрыть карточку, потом меню.
// Цвета — его Theme из перенесённой оболочки (адаптер BrutePalette.qml в ~/.local/share/omarchy-bruteon/shell): доска —
// его panel (крем или уголь), обводка и тень — его line / shadow, плитки — его пастели с текстом textOn; шапка — как у
// его панелей (плитка-значок, заголовок, клавиша ✕, тонкая линия). Без его кода — цвета темы и прежняя пастель.
MenuBase {
  id: m
  body: sbody
  Loader { id: pal; source: "file://" + Quickshell.env("HOME") + "/.local/share/omarchy-bruteon/shell/BrutePalette.qml" }
  readonly property var p: pal.item
  readonly property color text: p ? p.ink : (host ? host.foreground : "#161110")
  readonly property color paper: p ? p.panel : (host ? host.background : "#efe0d6")
  readonly property color ink: p ? p.line : text          // обводка
  readonly property color shade: p ? p.shadow : ink       // жёсткая тень
  readonly property bool dark: 0.299 * paper.r + 0.587 * paper.g + 0.114 * paper.b < 0.5
  function mix(a, c, t) { return Qt.rgba(a.r + (c.r - a.r) * t, a.g + (c.g - a.g) * t, a.b + (c.b - a.b) * t, 1) }
  readonly property color card: p ? p.base : (dark ? mix(paper, text, 0.07) : mix(paper, Qt.color("#ffffff"), 0.35))
  readonly property real depth: p ? p.shadowScale : 1
  function on(c) { return p ? p.textOn(c) : "#161110" }
  readonly property color dk: "#161110"
  readonly property string mono: Qt.fontFamilies().indexOf("JetBrainsMono Nerd Font") !== -1 ? "JetBrainsMono Nerd Font" : "monospace"
  readonly property var pastel: p ? ({ peach: p.peach, salmon: p.rose, green: p.mint, pink: p.mix(p.rose, p.lavender, 0.5), lavender: p.lavender,
                                      blue: p.mix(p.lavender, p.mint, 0.35), yellow: p.yellow, white: p.base })
                                  : ({ peach: "#ffb77a", salmon: "#ffb3a1", green: "#c5e1a5", pink: "#ffcbd5", lavender: "#dcc4ec", blue: "#90caf9", yellow: "#ffd98a", white: "#fbf5f1" })

  component Tile: Item {
    id: t
    property color fill: m.pastel.white
    property string icon: ""
    property string label: ""
    property string sub: ""
    property real tilt: 0
    property bool on: false
    property int r: 10
    signal hit()
    property real drop: 0
    readonly property real off: 4 * m.depth
    readonly property color txt: m.on(t.fill)
    rotation: tilt
    Rectangle { x: t.off; y: t.off; width: t.width; height: t.height; radius: t.r; color: m.shade; opacity: 1 - t.drop }
    Rectangle {
      x: t.off * t.drop - (hh.hovered && t.drop === 0 ? 2 : 0); y: x
      width: t.width; height: t.height; radius: t.r
      color: t.fill; border.width: 2; border.color: m.ink
      Column {
        anchors.centerIn: parent; spacing: 4
        Text { anchors.horizontalCenter: parent.horizontalCenter; visible: t.icon !== ""; text: t.icon; color: t.txt; font.family: m.mono; font.pixelSize: t.height > 90 ? 30 : 20 }
        Text { anchors.horizontalCenter: parent.horizontalCenter; visible: t.label !== ""; text: t.label; color: t.txt; font.family: m.mono; font.pixelSize: 13; font.bold: true }
        Text { anchors.horizontalCenter: parent.horizontalCenter; visible: t.sub !== ""; text: t.sub; color: t.txt; opacity: 0.65; font.family: m.mono; font.pixelSize: 10; width: Math.min(implicitWidth, t.width - 16); elide: Text.ElideRight }
      }
      Rectangle { visible: t.on; anchors { top: parent.top; right: parent.right; margins: 8 } width: 10; height: 10; radius: 5; color: t.txt }
    }
    SequentialAnimation { id: dropAnim
      NumberAnimation { target: t; property: "drop"; to: 1; duration: 90; easing.type: Easing.OutCubic }
      ScriptAction { script: t.hit() }
      NumberAnimation { target: t; property: "drop"; to: 0; duration: 160; easing.type: Easing.OutBack } }
    HoverHandler { id: hh; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: dropAnim.restart() }
  }
  // доска
  Item {
    id: board
    width: 760; height: 466
    anchors.centerIn: parent
    opacity: m.k
    scale: 0.94 + 0.06 * m.k
    Rectangle { x: 6 * m.depth; y: x; width: board.width; height: board.height; radius: 14; color: m.shade }
    Rectangle { anchors.fill: parent; radius: 14; color: m.paper; border.width: 2; border.color: m.ink }
    MouseArea { anchors.fill: parent }   // клики по доске не закрывают меню
    // шапка, как у его панелей
    Rectangle {
      id: badge
      x: 20; y: 9; width: 26; height: 26; radius: 8
      color: m.pastel.peach; border.width: 1.5; border.color: m.ink
      Text { anchors.centerIn: parent; text: "\u{F056E}"; font.family: m.mono; font.pixelSize: 13; color: m.on(m.pastel.peach) }
    }
    Text { anchors.left: badge.right; anchors.leftMargin: 10; anchors.verticalCenter: badge.verticalCenter; text: "Board · " + (Quickshell.env("USER") || ""); color: m.text; font.family: m.mono; font.pixelSize: 14; font.bold: true }
    Rectangle { x: 20; y: 41; width: board.width - 40; height: 1.5; color: m.ink; opacity: 0.25 }

    // плитки — разъезжаются, когда открыт раздел
    Item {
      id: tiles
      anchors.fill: parent
      anchors.topMargin: 14
      // открыт раздел — плитки уходят совсем (полупрозрачные за карточкой выглядели грязно), с ними и рамка фокуса
      opacity: m.page === "" ? 1 : 0
      visible: opacity > 0.01
      scale: m.page === "" ? 1 : 1.08
      enabled: m.page === ""
      Behavior on opacity { NumberAnimation { duration: 220 } }
      Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
      Tile { x: 30; y: 52; width: 220; height: 130; tilt: -2; fill: m.pastel.peach; icon: "\u{F05A9}"; label: "Wi-Fi"; sub: m.st && m.st.wifi ? (m.st.ssid || "on") : "off"; on: !!m.st && m.st.wifi; onHit: m.page = "wifi" }
      Tile { x: 270; y: 46; width: 220; height: 130; tilt: 1.5; fill: m.pastel.lavender; icon: "\u{F00AF}"; label: "Bluetooth"; sub: m.st && m.st.bt ? "on" : "off"; on: !!m.st && m.st.bt; onHit: m.page = "bt" }
      Tile { x: 510; y: 54; width: 220; height: 130; tilt: -1; fill: m.pastel.green; icon: "\u{F057E}"; label: "Sound"; sub: m.st ? Math.round(m.st.vol * 100) + "%" + (m.st.muted ? " · muted" : "") : ""; onHit: m.page = "audio" }
      Tile { x: 34; y: 210; width: 160; height: 96; tilt: 1; fill: m.pastel.pink; icon: "\u{F0594}"; label: "Night"; on: !!m.st && m.st.night; onHit: m.st.toggleNight() }
      Tile { x: 212; y: 206; width: 160; height: 96; tilt: -1.5; fill: m.pastel.blue; icon: "\u{F009B}"; label: "Silence"; on: !!m.st && m.st.dnd; onHit: m.st.toggleDnd() }
      Tile { x: 390; y: 212; width: 160; height: 96; tilt: 2; fill: m.pastel.yellow; icon: "\u{F0176}"; label: "Awake"; on: !!m.st && m.st.caffeine; onHit: m.st.toggleCaffeine() }
      Tile { x: 568; y: 208; width: 160; height: 96; tilt: -0.5; fill: m.pastel.white; icon: "\u{F036C}"; label: "Mic"; on: !!m.st && !m.st.micMuted; onHit: m.st.toggleMic() }
      Tile { x: 36; y: 336; width: 150; height: 84; tilt: -1; fill: m.pastel.white; icon: "\u{F019E}"; label: "Shot"; onHit: { m.close(); m.run(["omarchy-capture-screenshot"]) } }
      Tile { x: 206; y: 332; width: 150; height: 84; tilt: 1.5; fill: m.pastel.lavender; icon: "\u{F0493}"; label: "Tweak"; onHit: { m.close(); m.run(["omarchy-shell", "shell", "toggle", "kamradsmeshnyavy.customizer"]) } }
      Tile { x: 376; y: 338; width: 150; height: 84; tilt: -2; fill: m.pastel.white; icon: "\u{F033E}"; label: "Lock"; onHit: { m.close(); m.run(["omarchy-system-lock"]) } }
      Tile { x: 546; y: 334; width: 180; height: 84; tilt: 1; fill: m.pastel.salmon; icon: "\u{F0425}"; label: "Power"; onHit: { m.close(); m.host.powerOpen = true } }
    }

    // большая карточка раздела
    Item {
      id: big
      visible: m.page !== ""
      width: 580; height: 380
      anchors.centerIn: parent
      scale: m.page !== "" ? 1 : 0.9
      Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }
      Rectangle { x: 6 * m.depth; y: x; width: big.width; height: big.height; radius: 14; color: m.shade }
      Rectangle {
        anchors.fill: parent; radius: 14; color: m.card; border.width: 2; border.color: m.ink
        MouseArea { anchors.fill: parent }
        Row {
          x: 24; y: 18; spacing: 10
          Text { text: ({ wifi: "\u{F05A9}  Wi-Fi", bt: "\u{F00AF}  Bluetooth", audio: "\u{F057E}  Sound" })[m.page] || ""; color: m.text; font.family: m.mono; font.pixelSize: 16; font.bold: true }
        }
        Row {
          anchors.right: parent.right; anchors.rightMargin: 20; y: 12; spacing: 10
          Tile { visible: m.page === "wifi" || m.page === "bt"; width: 80; height: 32; r: 8; fill: (m.page === "wifi" ? m.st && m.st.wifi : m.st && m.st.bt) ? m.pastel.green : m.pastel.white; label: (m.page === "wifi" ? m.st && m.st.wifi : m.st && m.st.bt) ? "on" : "off"; onHit: m.page === "wifi" ? m.st.toggleWifi() : m.st.toggleBt() }
          Tile { visible: m.page === "bt"; width: 80; height: 32; r: 8; label: "scan"; onHit: m.md.scanBt() }
          Tile { width: 44; height: 32; r: 8; fill: m.pastel.pink; label: "✕"; onHit: m.page = "" }
        }
        SectionBody {
          id: sbody
          x: 28; y: 62; width: 524; height: 296
          md: m.md; page: m.page
          ink: m.text; dim: Qt.rgba(m.text.r, m.text.g, m.text.b, 0.65); litFill: m.pastel.green; litInk: m.on(m.pastel.green); line: m.ink
          hoverFill: m.mix(m.card, m.text, 0.08); field: m.paper; radius: 8; rowBorder: 2; font: m.mono; size: 12; rowH: 40
        }
      }
    }
  }
}
