import QtQuick
import qs.Commons as Commons

// Панель настроек Mono — окно настроек KDE в его Monochrome (облик — его скриншоты «Kurve Settings» и «Panel
// colorizer Settings» из agridyne/dotfiles-dt; код свой): тёмное окно #1f1f21 с тонкой рамкой и скруглением 6;
// заголовок по центру «<Раздел> — Mono Settings» и значки окна справа (⌄ ⌃ ✕); слева — колонка разделов: значок над
// подписью, выбранный — на светлой плашке со скруглением; справа — заголовок раздела и форма (общий SkPage,
// подписи по правому краю, флажки-квадраты, ползунки-линии); внизу — кнопки «✓ OK», «✓ Apply», «⊘ Cancel»
// (настройки применяются сразу, кнопки закрывают окно). Всё JetBrains Mono, только серый.
SkinWindow {
  id: w
  region: frame
  openMs: 260
  readonly property color bg: "#1f1f21"
  readonly property color side: "#1c1c1e"
  readonly property color ink: "#e4e4e5"
  readonly property color line: "#3a3a3c"
  readonly property color sel: "#3b3b3e"
  readonly property string mono: Sk.family("JetBrainsMono Nerd Font", "monospace")
  Binding {
    target: Sk
    property: "t"
    value: ({ bg: w.bg, card: "#262628", ink: w.ink, dim: Sk.alpha(w.ink, 0.55), accent: "#d2d2d4", onAccent: "#141416",
              line: w.line, sel: w.sel, font: w.mono, head: w.mono, size: 12, caps: false, spacing: 0, radius: 4,
              border: 1, shadow: 0, toggle: "check", slider: "line", knobRadius: 8, title: "plain", chip: "invert",
              popup: "list", swatch: "square", swap: "fade", colW: 340, gap: 18, rowH: 30, labelW: 170, ring: "#d2d2d4" })
  }

  Item {
    id: frame
    readonly property real fullH: Math.min(w.height - 80, Math.max(page.implicitHeight + 130, w.tabs.length * 66 + 60))
    width: Math.min(w.width - 80, page.implicitWidth + 150 + 60)
    height: fullH
    x: Math.round((w.width - width) / 2)
    y: Math.round((w.height - height) / 2) + (1 - w.k) * 14
    opacity: w.k
    Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    // тень и окно
    Rectangle { anchors.fill: win; anchors.margins: -10; radius: 16; color: Qt.rgba(0, 0, 0, 0.35); z: -1 }
    Rectangle {
      id: win
      anchors.fill: parent
      radius: 6
      color: w.bg
      border.width: 1; border.color: w.line
      clip: true

      // заголовок окна
      Item {
        id: titleBar
        width: parent.width; height: 30
        Text { anchors.left: parent.left; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: "\u{F0623}"; color: w.ink; font.family: w.mono; font.pixelSize: 13 }
        Text { anchors.centerIn: parent; text: SheetCore.title(w.tab) + " — Mono Settings"; color: w.ink; font.family: w.mono; font.pixelSize: 12 }
        Row {
          anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
          spacing: 10
          Text { text: "⌄"; color: w.ink; font.family: w.mono; font.pixelSize: 13 }
          Text { text: "⌃"; color: w.ink; font.family: w.mono; font.pixelSize: 13 }
          Text {
            text: "✕"; color: xh.containsMouse ? "#ffffff" : w.ink; font.family: w.mono; font.pixelSize: 12
            SkHit { id: xh; anchors.fill: parent; anchors.margins: -4; property int kbdOrder: 3000000; onHit: w.close() }
          }
        }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: w.line }
      }

      // разделы: значок над подписью, выбранный — на плашке
      Rectangle {
        id: sideBar
        y: titleBar.height; width: 130; height: parent.height - titleBar.height
        color: w.side
        Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: w.line }
        Flickable {
          anchors.fill: parent; anchors.margins: 6
          contentHeight: tabCol.height
          clip: true
          boundsBehavior: Flickable.StopAtBounds
          Column {
            id: tabCol
            width: parent.width
            spacing: 4
            Repeater {
              model: w.tabs
              Item {
                id: tr
                required property string modelData
                required property int index
                readonly property bool cur: w.tab === modelData
                width: tabCol.width; height: 60
                Rectangle { anchors.fill: parent; radius: 6; color: tr.cur ? w.sel : th.containsMouse ? Sk.alpha(w.ink, 0.06) : "transparent" }
                Column {
                  anchors.centerIn: parent
                  spacing: 4
                  Text { anchors.horizontalCenter: parent.horizontalCenter; text: SheetCore.icon(tr.modelData); color: w.ink; font.family: w.mono; font.pixelSize: 20 }
                  Text { anchors.horizontalCenter: parent.horizontalCenter; text: SheetCore.title(tr.modelData); color: w.ink; font.family: w.mono; font.pixelSize: 11 }
                }
                SkHit { id: th; anchors.fill: parent; kbdRadius: 6; property int kbdOrder: 2000000 + tr.index; onHit: w.go(tr.modelData) }
              }
            }
          }
        }
      }

      // раздел: заголовок и форма
      Text {
        x: sideBar.width + 18; y: titleBar.height + 14
        text: SheetCore.title(w.tab)
        color: w.ink; font.family: w.mono; font.pixelSize: 17
      }
      SkPage {
        id: page
        x: sideBar.width + 24; y: titleBar.height + 52
        tab: w.tab
        dir: w.dir
        maxHeight: w.height - 80 - 30 - 52 - 56  // от окна, а не от frame: иначе петля через fullH
      }

      // кнопки снизу
      Row {
        anchors.right: parent.right; anchors.rightMargin: 10
        anchors.bottom: parent.bottom; anchors.bottomMargin: 10
        spacing: 6
        Repeater {
          model: [["✓  OK", true], ["✓  Apply", false], ["⊘  Cancel", true]]
          Rectangle {
            id: btn
            required property var modelData
            required property int index
            width: bt.implicitWidth + 30; height: 30; radius: 4
            color: bh.containsMouse ? "#2c2c2f" : "#232326"
            border.width: 1; border.color: w.line
            Text { id: bt; anchors.centerIn: parent; text: btn.modelData[0]; color: btn.index === 1 ? Sk.alpha(w.ink, 0.5) : w.ink; font.family: w.mono; font.pixelSize: 12 }
            SkHit { id: bh; anchors.fill: parent; kbdRadius: 4; property int kbdOrder: 2500000 + btn.index; onHit: if (btn.modelData[1]) w.close() }
          }
        }
      }
    }
  }
  Connections { target: w; function onSearch() { page.search() } }
}
