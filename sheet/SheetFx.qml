import QtQuick
import Quickshell
import Quickshell.Io
import ".." as W

// Панель настроек райса Fantasy (Super+Alt+I) — окно редактора «OPTIONS.P8»: слева вкладки списком (выбранная —
// красной клеткой), посередине страница (SkPage) цветами палитры, справа — «СВОИ 16 ЦВЕТОВ»: сетка 4×4 клеток палитры
// (клик — выбрать клетку, её цвет правится полем #rrggbb), предпросмотр строки редактора в этих цветах, 12 палитр райса
// (клик — подставить как основу), «ПРИМЕНИТЬ» — omarchy-fantasy-colors set … --apply (тема fantasy-custom: все
// приложения, оболочка и ваши обои в этих цветах) и «ВЗЯТЬ ТЕКУЩУЮ ТЕМУ»; ниже — как сводить обои (пиксель,
// дизеринг, сетка), «ПЕРЕСОБРАТЬ ОБОИ» и «ПО УМОЛЧАНИЮ». Появляется рывком. Клавиатура и выпадающий список — SkinWindow.
SkinWindow {
  id: w
  region: frame
  openMs: 140
  openEasing: Easing.Linear
  W.FxPal { id: fp }
  readonly property int tabsW: 200
  readonly property int customW: 340

  Binding {
    target: Sk
    property: "t"
    value: ({ bg: "transparent", card: fp.alpha(fp.fg, 0.04), ink: fp.fg, dim: fp.dim, accent: fp.accent, onAccent: fp.onAccent,
              line: fp.panel, sel: fp.panel, font: fp.mono, head: fp.title, size: 15, caps: false, spacing: 0, radius: 0,
              border: 2, shadow: 0, shadowColor: fp.panel, toggle: "square", slider: "cells", title: "plain", chip: "box",
              popup: "list", swatch: "square", swap: "type", colW: 280, gap: 16, rowH: 30, labelW: 130, ring: fp.fg, knobRadius: 0 })
  }

  // ── свои цвета ──
  property var cols: fp.colors.slice()
  property int pick: 0
  property var palettes: []
  property string status: ""
  Process {
    id: listProc
    command: ["omarchy-fantasy-colors", "list"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var d = JSON.parse(text)
          w.palettes = d.palettes || []
          if (d.custom && d.custom.colors && d.custom.colors.length === 16) w.cols = d.custom.colors
        } catch (e) {}
      }
    }
  }
  property var walls: ({ pixel: 4, dither: 0.22, grid: 0 })
  property string wallStatus: ""
  Process {
    id: wallsGet
    command: ["omarchy-fantasy-colors", "walls-get"]
    stdout: StdioCollector { onStreamFinished: { try { w.walls = JSON.parse(text) } catch (e) {} } }
  }
  Process { id: wallsProc; onExited: function(code) { w.wallStatus = code === 0 ? "ОБОИ ПЕРЕСОБРАНЫ И ПОКАЗАНЫ" : "ОШИБКА СБОРКИ"; wallsGet.running = true } }
  function setWall(key, v) { var d = Object.assign({}, w.walls); d[key] = v; w.walls = d }
  function rebuildWalls() {
    w.wallStatus = "СБОРКА ОБОЕВ…"
    wallsProc.command = ["omarchy-fantasy-colors", "walls", "--pixel", String(w.walls.pixel), "--dither", String(w.walls.dither),
                         "--grid", String(w.walls.grid)]
    wallsProc.running = true
  }
  function resetWalls() {
    w.wallStatus = "ПО УМОЛЧАНИЮ…"
    wallsProc.command = ["omarchy-fantasy-colors", "walls", "--reset"]
    wallsProc.running = true
  }
  Component.onCompleted: { listProc.running = true; wallsGet.running = true }
  Process {
    id: applyProc
    onExited: function(code) { w.status = code === 0 ? "ПРИМЕНЕНО" : "ОШИБКА — ПРОВЕРЬТЕ ЦВЕТА" }
  }
  function valid(c) { return /^#?[0-9a-fA-F]{6}$/.test(String(c).trim()) }
  function hexOf(c) { c = String(c).trim(); return c.charAt(0) === "#" ? c : "#" + c }
  function applyCustom() {
    for (var i = 0; i < 16; i++) if (!valid(w.cols[i])) { w.status = "ЦВЕТ " + i.toString(16).toUpperCase() + ": НУЖНО #RRGGBB"; return }
    w.status = "СБОРКА…"
    applyProc.command = ["omarchy-fantasy-colors", "set"].concat(w.cols.map(hexOf)).concat(["--apply"])
    applyProc.running = true
  }
  function setCol(i, c) { var t = w.cols.slice(); t[i] = c; w.cols = t }
  function lum(c) { c = Qt.color(c); return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b }
  function sat(c) { c = Qt.color(c); return c.hsvSaturation }
  readonly property var good: w.cols.filter(valid).map(hexOf)
  // роли предпросмотра — как в build.py: фон — самый тёмный, текст — самый светлый, акцент — ближайший к красному
  readonly property var sortedCols: good.slice().sort(function(a, b) { return lum(a) - lum(b) })
  function nearest(target) {
    var t = Qt.color(target), best = "", bd = 1e9
    good.forEach(function(c) { var q = Qt.color(c), d = 3 * Math.pow(q.r - t.r, 2) + 4 * Math.pow(q.g - t.g, 2) + 2 * Math.pow(q.b - t.b, 2); if (d < bd && c !== w.sortedCols[0] && c !== w.sortedCols[w.sortedCols.length - 1]) { bd = d; best = c } })
    return best || target
  }
  readonly property color pvBg: sortedCols.length ? sortedCols[0] : fp.bg
  readonly property color pvFg: sortedCols.length ? sortedCols[sortedCols.length - 1] : fp.fg
  readonly property color pvRed: good.length === 16 ? nearest("#e03040") : fp.red

  Item {
    id: frame
    readonly property real pageH: Math.max(page.implicitHeight + 30, w.tabs.length * 30 + 30, customCol.implicitHeight + 30, 560)
    width: Math.min(w.width - 40, Math.max(1000, page.implicitWidth + w.tabsW + w.customW + 80))
    height: pageH + 60
    x: Math.round((w.width - width) / 2)
    y: Math.round((w.height - height) / 2)
    visible: w.k > 0.3

    W.FxWin {
      anchors.fill: parent
      pal: fp
      shadow: 10; pad: 14
      title: "OPTIONS.P8 · " + SheetCore.title(w.tab).toUpperCase()
      tabs: [(w.tabs.indexOf(w.tab) + 1) + "/" + w.tabs.length]
      tab: 0

      Column {
        id: tabsCol
        width: w.tabsW - 20
        Repeater {
          model: w.tabs
          Rectangle {
            id: tr
            required property string modelData
            required property int index
            readonly property bool isCur: w.tab === modelData
            width: tabsCol.width; height: 30
            color: isCur ? fp.accent : "transparent"
            antialiasing: false
            Rectangle { x: 0; width: 6; height: parent.height; color: fp.col(tr.index); antialiasing: false }
            Text { x: 14; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 18; elide: Text.ElideRight; text: SheetCore.title(tr.modelData).toUpperCase(); color: tr.isCur ? fp.onAccent : fp.fg; font.family: fp.title; font.pixelSize: 8 }
            SkHit {
              anchors.fill: parent; kbdRadius: 0
              property int kbdOrder: 2000000 + tr.index
              readonly property string rowLabel: SheetCore.title(tr.modelData)
              readonly property string rowHint: "Enter — открыть · Tab / [ ] — соседняя"
              onHit: w.go(tr.modelData)
            }
          }
        }
      }
      Rectangle { x: w.tabsW - 6; width: 2; height: parent.height; color: fp.panel; antialiasing: false }
      Item {
        x: w.tabsW + 8
        width: parent.width - x - w.customW - 16; height: parent.height
        clip: true
        SkPage { id: page; tab: w.tab; dir: w.dir; maxHeight: Math.min(560, w.height - 220) }
      }
      Rectangle { x: parent.width - w.customW - 8; width: 2; height: parent.height; color: fp.panel; antialiasing: false }

      Column {
        id: customCol
        x: parent.width - w.customW + 6
        width: w.customW - 6
        spacing: 10
        Text { text: "СВОИ 16 ЦВЕТОВ"; color: fp.fg; font.family: fp.title; font.pixelSize: 8 }
        Grid {
          columns: 8; spacing: 4
          Repeater {
            model: 16
            Rectangle {
              id: cell
              required property int index
              width: 36; height: 30
              color: w.valid(w.cols[index]) ? w.hexOf(w.cols[index]) : "transparent"
              border.width: index === w.pick ? 3 : 1; border.color: index === w.pick ? fp.fg : fp.panel
              antialiasing: false
              Text { x: 3; y: 2; text: cell.index.toString(16).toUpperCase(); color: w.lum(cell.color) > 0.5 ? "#000000" : "#ffffff"; font.family: fp.title; font.pixelSize: 6 }
              SkHit { anchors.fill: parent; kbdRadius: 0; readonly property string rowLabel: "Цвет " + cell.index.toString(16).toUpperCase(); onHit: w.pick = cell.index }
            }
          }
        }
        Row {
          spacing: 8
          Text { anchors.verticalCenter: parent.verticalCenter; text: "COL " + w.pick.toString(16).toUpperCase(); color: fp.dim; font.family: fp.title; font.pixelSize: 8 }
          SkField {
            width: 150
            text: w.cols[w.pick]
            placeholder: "#rrggbb"
            onTextChanged: if (text !== w.cols[w.pick]) w.setCol(w.pick, text)
            onAccepted: w.applyCustom()
          }
        }
        // предпросмотр строки редактора
        Rectangle {
          width: parent.width; height: 74
          color: w.pvBg; antialiasing: false
          Rectangle { width: parent.width; height: 16; color: w.pvRed; antialiasing: false
            Text { x: 6; anchors.verticalCenter: parent.verticalCenter; text: "1 2 3  ПРЕДПРОСМОТР"; color: w.lum(w.pvRed) > 0.55 ? w.pvBg : w.pvFg; font.family: fp.title; font.pixelSize: 6 } }
          Row {
            x: 6; y: 24; spacing: 2
            Repeater { model: w.good; Rectangle { required property string modelData; width: 18; height: 18; color: modelData; antialiasing: false } }
          }
          Text { x: 6; y: 50; text: "> unlock(\"***\")"; color: w.pvFg; font.family: fp.mono; font.pixelSize: 14 }
        }
        Row {
          spacing: 8
          Repeater {
            model: [["ПРИМЕНИТЬ", "apply"], ["ВЗЯТЬ ТЕКУЩУЮ", "current"]]
            Rectangle {
              id: bt
              required property var modelData
              width: (w.customW - 14) / 2; height: 30
              color: bh.containsMouse ? fp.accent : fp.panel
              antialiasing: false
              Text { anchors.centerIn: parent; text: bt.modelData[0]; color: bh.containsMouse ? fp.onAccent : fp.fg; font.family: fp.title; font.pixelSize: 6 }
              SkHit {
                id: bh; anchors.fill: parent; kbdRadius: 0
                readonly property string rowLabel: bt.modelData[0]
                onHit: {
                  if (bt.modelData[1] === "apply") w.applyCustom()
                  else if (fp.ok) { w.cols = fp.colors.slice(); w.status = "ВЗЯТЫ ЦВЕТА ТЕМЫ" }
                }
              }
            }
          }
        }
        Text { text: w.status; color: fp.fg; font.family: fp.title; font.pixelSize: 6 }
        Text { text: "ОСНОВА — ПАЛИТРЫ РАЙСА:"; color: fp.dim; font.family: fp.title; font.pixelSize: 6 }
        Flow {
          width: parent.width
          spacing: 6
          Repeater {
            model: w.palettes
            Item {
              id: chip
              required property var modelData
              width: 48; height: 12
              Row { Repeater { model: chip.modelData.colors; Rectangle { required property string modelData; width: 3; height: 12; color: modelData; antialiasing: false } } }
              SkHit {
                anchors.fill: parent
                kbdRadius: 0
                readonly property string rowLabel: chip.modelData.name
                onHit: { w.cols = chip.modelData.colors.slice(); w.status = String(chip.modelData.name).toUpperCase() }
              }
            }
          }
        }
        // ── обои ──
        Rectangle { width: parent.width; height: 2; color: fp.panel; antialiasing: false }
        Text { text: "ОБОИ"; color: fp.fg; font.family: fp.title; font.pixelSize: 8 }
        Repeater {
          model: [["ПИКСЕЛЬ", "pixel", [[2, "2"], [3, "3"], [4, "4"], [6, "6"], [8, "8"]]],
                  ["ДИЗЕРИНГ", "dither", [[0, "НЕТ"], [0.12, "МЯГК"], [0.22, "СРЕД"], [0.4, "СИЛЬН"]]],
                  ["СЕТКА", "grid", [[0, "НЕТ"], [0.08, "СЛАБ"], [0.16, "СРЕД"], [0.3, "СИЛЬН"]]]]
          Row {
            id: opt
            required property var modelData
            spacing: 4
            Text { width: 78; anchors.verticalCenter: parent.verticalCenter; text: opt.modelData[0]; color: fp.dim; font.family: fp.title; font.pixelSize: 6 }
            Repeater {
              model: opt.modelData[2]
              Rectangle {
                id: ch
                required property var modelData
                readonly property bool isCur: String(w.walls[opt.modelData[1]]) === String(modelData[0])
                width: Math.max(28, cl.implicitWidth + 10); height: 20
                color: isCur ? fp.accent : hit.containsMouse ? fp.panel : "transparent"
                border.width: 1; border.color: isCur ? fp.accent : fp.dim; antialiasing: false
                Text { id: cl; anchors.centerIn: parent; text: ch.modelData[1]; color: ch.isCur ? fp.onAccent : fp.fg; font.family: fp.title; font.pixelSize: 6 }
                SkHit { id: hit; anchors.fill: parent; kbdRadius: 0; readonly property string rowLabel: opt.modelData[0] + " " + ch.modelData[1]; onHit: w.setWall(opt.modelData[1], ch.modelData[0]) }
              }
            }
          }
        }
        Row {
          spacing: 8
          Repeater {
            model: [["ПЕРЕСОБРАТЬ ОБОИ", "rebuild"], ["ПО УМОЛЧАНИЮ", "reset"]]
            Rectangle {
              id: wbt
              required property var modelData
              width: (w.customW - 14) / 2; height: 26
              color: wbh.containsMouse ? fp.accent : fp.panel
              antialiasing: false
              Text { anchors.centerIn: parent; text: wbt.modelData[0]; color: wbh.containsMouse ? fp.onAccent : fp.fg; font.family: fp.title; font.pixelSize: 6 }
              SkHit { id: wbh; anchors.fill: parent; kbdRadius: 0; readonly property string rowLabel: wbt.modelData[0]; onHit: wbt.modelData[1] === "rebuild" ? w.rebuildWalls() : w.resetWalls() }
            }
          }
        }
        Text { width: parent.width; wrapMode: Text.WordWrap; text: w.wallStatus || "ПЕРЕСБОРКА — ДЛЯ ТЕКУЩЕЙ ТЕМЫ FANTASY; «ПРИМЕНИТЬ» СВОИ ЦВЕТА СОБИРАЕТ ОБОИ С ЭТИМИ ЖЕ НАСТРОЙКАМИ"; color: w.wallStatus ? fp.fg : fp.dim; font.family: fp.title; font.pixelSize: 6; lineHeight: 1.3 }
      }
    }
  }
  Connections { target: w; function onSearch() { page.search() } }
}
