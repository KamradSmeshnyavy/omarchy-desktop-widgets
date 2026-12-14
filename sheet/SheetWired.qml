import QtQuick
import Quickshell
import Quickshell.Io

// Панель настроек Wired (Super+Alt+I; своё, как карточки дашборда Wired): окно base 95 % с рамкой highlight_med и
// скруглением 6, в верхней кромке — «settings :: <раздел>» и «[ node 12 ]» в love; слева — разделы строками
// «[ node NN ] раздел», текущий — подложка overlay с рамкой iris; справа — заголовок раздела и форма (общий SkPage:
// флажки-квадраты, ползунки-линии); внизу — подсказки клавиш. CaskaydiaCove, цвета — роли палитры (wired.json).
SkinWindow {
  id: w
  region: frame
  openMs: 240

  property var roles: ({})
  FileView {
    path: Quickshell.env("HOME") + "/.local/state/omarchy/current/theme/wired.json"
    watchChanges: true; printErrors: false
    onFileChanged: reload()
    onLoaded: { try { w.roles = JSON.parse(text()).roles || {} } catch (e) { w.roles = {} } }
  }
  function role(n) {
    var fb = { base: "#191724", love: "#eb6f92", gold: "#f6c177", foam: "#9ccfd8", iris: "#c4a7e7", rose: "#ebbcba",
               text: "#e0def4", muted: "#6e6a86", subtle: "#908caa", surface: "#1f1d2e", overlay: "#26233a",
               highlight_med: "#403d52", highlight_high: "#524f67" }
    return roles[n] || fb[n] || "#ffffff"
  }
  readonly property string wfont: Sk.family("CaskaydiaCove Nerd Font", "monospace")
  Binding {
    target: Sk
    property: "t"
    value: ({ bg: w.role("base"), card: w.role("surface"), ink: w.role("text"), dim: w.role("subtle"),
              accent: w.role("rose"), onAccent: w.role("base"), line: w.role("highlight_med"), sel: w.role("overlay"),
              font: w.wfont, head: w.wfont, size: 12, caps: false, spacing: 0, radius: 3, border: 1, shadow: 0,
              toggle: "check", slider: "line", knobRadius: 6, title: "plain", chip: "invert", popup: "list",
              swatch: "square", swap: "fade", colW: 340, gap: 18, rowH: 30, labelW: 170, ring: w.role("iris") })
  }

  Item {
    id: frame
    readonly property real fullH: Math.min(w.height - 80, Math.max(page.implicitHeight + 120, w.tabs.length * 34 + 90))
    width: Math.min(w.width - 80, page.implicitWidth + 230 + 60)
    height: fullH
    x: Math.round((w.width - width) / 2)
    y: Math.round((w.height - height) / 2) + (1 - w.k) * 12
    opacity: w.k
    Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    Rectangle {
      id: win
      anchors.fill: parent
      radius: 6
      color: Sk.alpha(w.role("base"), 0.96)
      border.width: 1; border.color: w.role("highlight_med")

      // подписи в верхней кромке
      Rectangle {
        x: 14; y: -9; height: 18; width: ttl.implicitWidth + 12; color: w.role("base")
        Text { id: ttl; anchors.centerIn: parent; text: "settings :: " + SheetCore.title(w.tab).toLowerCase(); color: w.role("subtle"); font.family: w.wfont; font.pixelSize: 12 }
      }
      Rectangle {
        anchors.right: parent.right; anchors.rightMargin: 14; y: -9; height: 18; width: tg.implicitWidth + 12; color: w.role("base")
        Row {
          id: tg
          anchors.centerIn: parent
          spacing: 10
          Text { text: "[ node 12 ]"; color: w.role("love"); font.family: w.wfont; font.pixelSize: 12 }
          Text {
            text: "×"; color: xh.containsMouse ? w.role("love") : w.role("subtle"); font.family: w.wfont; font.pixelSize: 14
            SkHit { id: xh; anchors.fill: parent; anchors.margins: -4; property int kbdOrder: 3000000; onHit: w.close() }
          }
        }
      }

      // разделы
      Flickable {
        id: rail
        x: 12; y: 18; width: 210; height: parent.height - 18 - 42
        contentHeight: tabCol.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
          id: tabCol
          width: parent.width
          spacing: 2
          Repeater {
            model: w.tabs
            Rectangle {
              id: tr
              required property string modelData
              required property int index
              readonly property bool cur: w.tab === modelData
              width: tabCol.width; height: 30; radius: 3
              color: tr.cur ? w.role("overlay") : th.containsMouse ? w.role("surface") : "transparent"
              border.width: tr.cur ? 1 : 0; border.color: w.role("iris")
              Row {
                x: 8; anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                Text { text: "[ " + (tr.index < 9 ? "0" : "") + (tr.index + 1) + " ]"; color: tr.cur ? w.role("love") : w.role("muted"); font.family: w.wfont; font.pixelSize: 11 }
                Text { text: SheetCore.icon(tr.modelData); color: tr.cur ? w.role("rose") : w.role("subtle"); font.family: w.wfont; font.pixelSize: 13 }
                Text { text: SheetCore.title(tr.modelData).toLowerCase(); color: tr.cur ? w.role("text") : w.role("subtle"); font.family: w.wfont; font.pixelSize: 12; font.weight: tr.cur ? Font.Bold : Font.Normal }
              }
              SkHit { id: th; anchors.fill: parent; kbdRadius: 3; property int kbdOrder: 2000000 + tr.index; onHit: w.go(tr.modelData) }
            }
          }
        }
      }
      Rectangle { x: rail.x + rail.width + 10; y: 18; width: 1; height: parent.height - 60; color: w.role("highlight_med") }

      // раздел
      Text {
        x: rail.x + rail.width + 26; y: 20
        text: SheetCore.title(w.tab).toLowerCase()
        color: w.role("text"); font.family: w.wfont; font.pixelSize: 16; font.bold: true
      }
      Rectangle { x: rail.x + rail.width + 26; y: 46; width: Math.min(220, parent.width * 0.3); height: 2; color: w.role("rose") }
      SkPage {
        id: page
        x: rail.x + rail.width + 26; y: 60
        tab: w.tab
        dir: w.dir
        maxHeight: w.height - 80 - 60 - 50
      }

      // подсказки
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: 12
        text: "tab section   ↑↓ row   ←→ value   enter toggle   / search   esc close"
        color: w.role("muted"); font.family: w.wfont; font.pixelSize: 11
      }
    }
  }
  Connections { target: w; function onSearch() { page.search() } }
}
