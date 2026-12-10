import QtQuick
import Quickshell
import qs.Commons as Commons

// Панель настроек Bruteon (Super+Alt+I) — в облике его панели Settings (Darkkal44/Bruteon, applets/SettingsPanel.qml):
// карточка цвета его panel с обводкой на жёсткой тени, шапка — плитка-значок, «Settings» и клавиша ✕, под ней тонкая
// линия; слева столбик клавиш-разделов (выбранная — персиковая), справа страница. Открывается, как у него: проявление,
// масштаб 0.94 → 1 с отскоком и подъём на 24 px.
// Разделы: сначала его (Appearance, Time & Weather, Notifications, Dynamic Island, System — его код, адаптер
// BruteSettingsPage.qml из ~/.local/share/omarchy-bruteon/shell), затем наши (Core, Colors, Fonts, … — SkPage).
// Цвета — его Theme (адаптер BrutePalette.qml): светлый — кремовый, тёмный — его уголь; без его кода — цвета темы.
SkinWindow {
  id: w
  region: frame
  openMs: 360
  openEasing: Easing.OutBack
  readonly property string shellDir: "file://" + Quickshell.env("HOME") + "/.local/share/omarchy-bruteon/shell/"

  Loader { id: pal; source: w.shellDir + "BrutePalette.qml" }
  readonly property var p: pal.item
  readonly property color panel: p ? p.panel : Commons.Color.background
  readonly property color base: p ? p.base : Sk.mix(panel, Commons.Color.foreground, 0.06)
  readonly property color container: p ? p.container : Sk.mix(panel, Commons.Color.foreground, 0.12)
  readonly property color ink: p ? p.ink : Commons.Color.foreground
  readonly property color line: p ? p.line : ink
  readonly property color lineOuter: p ? p.lineOuter : ink
  readonly property color shade: p ? p.shadow : "#161110"
  readonly property color peach: p ? p.peach : Commons.Color.accent
  readonly property color rose: p ? p.rose : "#ffb4ab"
  readonly property real depth: p ? p.shadowScale : 1
  readonly property string mono: Sk.family("JetBrainsMono Nerd Font", "monospace")
  readonly property string monoBold: Sk.family("JetBrainsMono Nerd Font Bold", mono)
  function textOn(c) { return p ? p.textOn(c) : Sk.ink(c) }

  // его раздел (0…4) или -1 — наш (w.tab)
  property int brute: -1
  readonly property var brutePages: [
    { name: "Appearance", icon: "󰏘" }, { name: "Time & Weather", icon: "󰥔" }, { name: "Notifications", icon: "󰂚" },
    { name: "Dynamic Island", icon: "󰍹" }, { name: "System", icon: "󰒓" }
  ]
  readonly property var tabIcons: ({ core: "󰣆", colors: "󰏘", fonts: "󰛖", profiles: "󰀉", screen: "󰍹", windows: "󰖯",
    effects: "󰂵", animations: "󰑮", input: "󰌌", system: "󰒓", home: "󰋜", deck: "󰕮", bar: "󰕰", look: "󰉼", idle: "󰒲", shell: "󰆍" })
  function goOurs(t) { w.brute = -1; w.go(t) }
  // его раздел сразу: omarchy-shell widgets openPrefsPage brute:<0…4>
  Component.onCompleted: { var m = /^brute:(\d)$/.exec(String(Ui.sheet || "")); if (m) w.brute = Math.min(4, Number(m[1])) }

  Binding {
    target: Sk
    property: "t"
    value: ({ bg: w.panel, card: w.base, ink: w.ink, dim: Sk.alpha(w.ink, 0.6), accent: w.peach, onAccent: w.textOn(w.peach),
              line: w.line, sel: Sk.mix(w.base, w.peach, 0.35), font: w.mono, head: w.monoBold, size: 12, caps: false,
              spacing: 0, radius: 10, border: 1.5, shadow: Math.round(2 * w.depth), shadowColor: w.shade, toggle: "square",
              slider: "cells", title: "plain", chip: "fill", popup: "list", swatch: "block", swap: "fade", colW: 320, gap: 26,
              rowH: 28, labelW: 140, ring: w.peach, ringWidth: 2.5 })
  }

  // клавиша его вида: тень под лицом, лицо с обводкой 1.5, наведение — вверх-влево, нажатие — вниз на тень
  component Key: Item {
    id: key
    property string icon: ""
    property string text: ""
    property bool active: false
    property color fill: w.base
    property color hoverFill: w.container
    property color activeFill: w.peach
    property real r: 10
    property real drop: 2
    property int kbdOrder: 0
    signal hit()
    readonly property color face: active ? activeFill : (ma.containsMouse ? hoverFill : fill)
    Rectangle { x: key.drop * w.depth; y: x; width: key.width; height: key.height; radius: key.r; color: w.shade }
    Rectangle {
      width: key.width; height: key.height; radius: key.r
      color: key.face; border.width: 1.5; border.color: w.line
      Behavior on color { ColorAnimation { duration: 90 } }
      transform: Translate {
        x: ma.pressed ? key.drop : (ma.containsMouse ? -1 : 0); y: x
        Behavior on x { NumberAnimation { duration: 90 } }
      }
      Row {
        anchors.centerIn: parent; spacing: 6
        Text { visible: key.icon !== ""; text: key.icon; font.family: w.mono; font.pixelSize: 13; color: w.textOn(key.face); anchors.verticalCenter: parent.verticalCenter }
        Text { visible: key.text !== ""; text: key.text; font.family: w.monoBold; font.bold: true; font.pixelSize: 11; color: w.textOn(key.face); anchors.verticalCenter: parent.verticalCenter }
      }
    }
    SkHit { id: ma; anchors.fill: parent; kbdRadius: key.r; property int kbdOrder: key.kbdOrder; readonly property string rowLabel: key.text; onHit: key.hit() }
  }

  Item {
    id: frame
    readonly property real railW: 168
    readonly property real contentW: Math.max(460, w.brute >= 0 ? 500 : page.implicitWidth)
    width: Math.min(w.width - 64, 20 + railW + 24 + contentW + 20 + 6)
    height: Math.min(w.height - 100, Math.max(440, 56 + 16 + rail.implicitHeight + 24, 56 + 12 + (w.brute >= 0 ? 520 : page.implicitHeight) + 24))
    x: Math.round((w.width - width) / 2)
    y: Math.round((w.height - height) / 2 + (1 - w.k) * 24)
    opacity: Math.min(1, w.k * 2)
    scale: 0.94 + 0.06 * w.k
    Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

    // тень и карточка
    Rectangle { x: 6 * w.depth; y: x; width: frame.width - 6; height: frame.height - 6; radius: 14; color: w.shade }
    Rectangle {
      id: body
      width: frame.width - 6; height: frame.height - 6
      radius: 14; color: w.panel; border.width: 2; border.color: w.lineOuter
      MouseArea { anchors.fill: parent }

      // шапка
      Item {
        id: header
        width: parent.width; height: 56
        Rectangle {
          id: badge
          x: 20; width: 30; height: 30; radius: 10
          anchors.verticalCenter: parent.verticalCenter
          color: w.peach; border.width: 1.5; border.color: w.line
          Text { anchors.centerIn: parent; text: "󰒓"; font.family: w.mono; font.pixelSize: 15; color: w.textOn(w.peach) }
        }
        Text {
          anchors.left: badge.right; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter
          text: "Settings"; font.family: w.monoBold; font.bold: true; font.pixelSize: 16; color: w.ink
        }
        Text {
          anchors.right: closeKey.left; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
          text: "ESC · ?"; font.family: w.mono; font.pixelSize: 10; color: w.ink; opacity: 0.4
        }
        Key {
          id: closeKey
          anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
          width: 28; height: 28; icon: "󰅖"; drop: 1.5; hoverFill: w.rose; kbdOrder: 3000000
          onHit: w.close()
        }
        Rectangle {
          anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter
          width: parent.width - 40; height: 1.5; color: w.line; opacity: 0.25
        }
      }

      // столбик разделов: его, затем наши
      Flickable {
        id: railFlick
        x: 20; y: header.height + 16
        width: frame.railW + 4; height: body.height - y - 16
        contentHeight: rail.implicitHeight + 4
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
          id: rail
          width: frame.railW
          spacing: 6
          Text { text: "BRUTEON"; font.family: w.monoBold; font.bold: true; font.pixelSize: 9; color: w.ink; opacity: 0.5; visible: !!w.p }
          Repeater {
            model: w.p ? w.brutePages : []
            Key {
              required property var modelData
              required property int index
              width: rail.width; height: 30
              icon: modelData.icon; text: modelData.name
              active: w.brute === index
              kbdOrder: 2000000 + index
              onHit: w.brute = index
            }
          }
          Item { width: 1; height: 6; visible: !!w.p }
          Text { text: "OMARCHY"; font.family: w.monoBold; font.bold: true; font.pixelSize: 9; color: w.ink; opacity: 0.5; visible: !!w.p }
          Repeater {
            model: w.tabs
            Key {
              required property string modelData
              required property int index
              width: rail.width; height: 30
              icon: w.tabIcons[modelData] || "󰒓"; text: SheetCore.title(modelData)
              active: w.brute < 0 && w.tab === modelData
              kbdOrder: 2000100 + index
              onHit: w.goOurs(modelData)
            }
          }
        }
      }

      // страница
      Item {
        id: stage
        x: 20 + frame.railW + 24; y: header.height + 12
        width: body.width - x - 20; height: body.height - y - 16
        clip: true

        SkPage {
          id: page
          visible: w.brute < 0
          y: 4
          tab: w.tab
          dir: w.dir
          maxHeight: stage.height - 8
        }

        Flickable {
          id: bruteFlick
          visible: w.brute >= 0
          anchors.fill: parent
          contentHeight: brutePage.item ? brutePage.item.implicitHeight + 12 : 0
          topMargin: 6
          clip: true
          boundsBehavior: Flickable.StopAtBounds
          Loader {
            id: brutePage
            width: bruteFlick.width - 6
            active: !!w.p
            source: w.shellDir + "BruteSettingsPage.qml"
            onLoaded: item.closeRequested.connect(w.close)
            Binding { target: brutePage.item; property: "page"; value: Math.max(0, w.brute); when: brutePage.item !== null }
            Binding { target: brutePage.item; property: "width"; value: brutePage.width; when: brutePage.item !== null }
          }
        }
      }
    }
  }
  Connections { target: w; function onSearch() { w.brute = -1; page.search() } }
}
