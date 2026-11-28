import QtQuick
import Quickshell
import Quickshell.Io
import ".." as W

// Панель настроек райса Handheld (Super+Alt+I) — экран «ОПЦИИ» консоли: слева вкладки списком со ▶ (выбранная
// перевёрнута), посередине страница (SkPage) в тонах экрана, справа — «СВОИ 4 ТОНА»: четыре поля #rrggbb с образцами,
// «светлое на тёмном», предпросмотр экрана в этих тонах, 27 палитр райса (клик — подставить в поля как основу),
// «ПРИМЕНИТЬ» — omarchy-handheld-colors set … --apply (тема handheld-custom: все приложения, оболочка и ваши обои в этих
// тонах) и «ВЗЯТЬ ТЕКУЩУЮ ТЕМУ». Появляется рывком. Клавиатура и выпадающий список — SkinWindow.
SkinWindow {
  id: w
  region: frame
  openMs: 160
  openEasing: Easing.Linear
  W.HhPal { id: hp }
  readonly property int tabsW: 200
  readonly property int customW: 330

  Binding {
    target: Sk
    property: "t"
    value: ({ bg: "transparent", card: hp.alpha(hp.ink, 0.04), ink: hp.ink, dim: hp.mid, accent: hp.ink, onAccent: hp.bg,
              line: hp.mid, sel: hp.soft, font: hp.mono, head: hp.title, size: 15, caps: false, spacing: 0, radius: 0,
              border: 2, shadow: 0, shadowColor: hp.mid, toggle: "square", slider: "cells", title: "plain", chip: "box",
              popup: "list", swatch: "square", swap: "type", colW: 280, gap: 16, rowH: 30, labelW: 130, ring: hp.ink, knobRadius: 0 })
  }

  // ── свои цвета ──
  property var tones: ["#0f380f", "#306230", "#8bac0f", "#9bbc0f"]
  property bool invert: false
  property var palettes: []
  property string status: ""
  Process {
    id: listProc
    command: ["omarchy-handheld-colors", "list"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var d = JSON.parse(text)
          w.palettes = d.palettes || []
          if (d.custom && d.custom.colors && d.custom.colors.length === 4) { w.tones = d.custom.colors; w.invert = !!d.custom.invert }
        } catch (e) {}
      }
    }
  }
  // ── обои: как сводить в четыре тона (omarchy-handheld-colors walls …) ──
  property var walls: ({ pixel: 4, grid: 0.12, dither: 0.19, map: "tones" })
  property string wallStatus: ""
  Process {
    id: wallsGet
    command: ["omarchy-handheld-colors", "walls-get"]
    stdout: StdioCollector { onStreamFinished: { try { w.walls = JSON.parse(text) } catch (e) {} } }
  }
  Process { id: wallsProc; onExited: function(code) { w.wallStatus = code === 0 ? "ОБОИ ПЕРЕСОБРАНЫ И ПОКАЗАНЫ" : "ОШИБКА СБОРКИ"; wallsGet.running = true } }
  function resetWalls() {
    w.wallStatus = "ПО УМОЛЧАНИЮ…"
    wallsProc.command = ["omarchy-handheld-colors", "walls", "--reset"]
    wallsProc.running = true
  }
  // строка статуса: перевёрнутая (скин handheld) или как экран (handheld-screen) — по живому bar-skin.json
  readonly property string skinDir: Quickshell.env("HOME") + "/.config/omarchy/plugins/kamradsmeshnyavy.bar/skins/"
  property bool barInverted: true
  FileView {
    path: Quickshell.env("HOME") + "/.config/omarchy/bar-skin.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: { try { w.barInverted = String(JSON.parse(text()).background || "foreground") === "foreground" } catch (e) {} }
  }
  function setWall(key, v) { var d = Object.assign({}, w.walls); d[key] = v; w.walls = d }
  function rebuildWalls() {
    w.wallStatus = "СБОРКА ОБОЕВ…"
    wallsProc.command = ["omarchy-handheld-colors", "walls", "--pixel", String(w.walls.pixel), "--grid", String(w.walls.grid),
                         "--dither", String(w.walls.dither), "--map", String(w.walls.map)]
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
    for (var i = 0; i < 4; i++) if (!valid(w.tones[i])) { w.status = "ЦВЕТ " + (i + 1) + ": НУЖНО #RRGGBB"; return }
    w.status = "СБОРКА…"
    var cmd = ["omarchy-handheld-colors", "set"].concat(w.tones.map(hexOf))
    if (w.invert) cmd.push("--invert")
    cmd.push("--apply")
    applyProc.command = cmd
    applyProc.running = true
  }
  function setTone(i, c) { var t = w.tones.slice(); t[i] = c; w.tones = t }
  function lum(c) { c = Qt.color(c); return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b }
  readonly property var sorted: w.tones.filter(valid).map(hexOf).sort(function(a, b) { return lum(a) - lum(b) })
  readonly property color pvBg: sorted.length === 4 ? (w.invert ? sorted[0] : sorted[3]) : hp.bg
  readonly property color pvInk: sorted.length === 4 ? (w.invert ? sorted[3] : sorted[0]) : hp.ink
  readonly property color pvMid: sorted.length === 4 ? (w.invert ? sorted[2] : sorted[1]) : hp.mid

  Item {
    id: frame
    readonly property real pageH: Math.max(page.implicitHeight + 30, w.tabs.length * 30 + 30, customCol.implicitHeight + 30, 560)
    width: Math.min(w.width - 40, Math.max(1000, page.implicitWidth + w.tabsW + w.customW + 80))
    height: pageH + 70
    x: Math.round((w.width - width) / 2)
    y: Math.round((w.height - height) / 2)
    visible: w.k > 0.3

    W.HhBox {
      anchors.fill: parent
      pal: hp
      thick: 4; shadow: 8; pad: 14
      title: "ОПЦИИ · " + SheetCore.title(w.tab).toUpperCase() + "   " + (w.tabs.indexOf(w.tab) + 1) + "/" + w.tabs.length

      // вкладки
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
            color: isCur ? hp.ink : "transparent"
            antialiasing: false
            Text { x: 6; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 10; elide: Text.ElideRight; text: (tr.isCur ? "▶ " : "  ") + SheetCore.title(tr.modelData).toUpperCase(); color: tr.isCur ? hp.bg : hp.ink; font.family: hp.title; font.pixelSize: 8 }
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
      Rectangle { x: w.tabsW - 6; width: 2; height: parent.height; color: hp.mid; antialiasing: false }
      Item {
        x: w.tabsW + 8
        width: parent.width - x - w.customW - 16; height: parent.height
        clip: true
        SkPage { id: page; tab: w.tab; dir: w.dir; maxHeight: Math.min(560, w.height - 220) }
      }
      Rectangle { x: parent.width - w.customW - 8; width: 2; height: parent.height; color: hp.mid; antialiasing: false }

      // свои 4 тона и обои
      Column {
        id: customCol
        x: parent.width - w.customW + 6
        width: w.customW - 6
        spacing: 10
        Text { text: "СВОИ 4 ТОНА"; color: hp.ink; font.family: hp.title; font.pixelSize: 8 }
        Repeater {
          model: 4
          Row {
            id: tone
            required property int index
            spacing: 8
            Rectangle { width: 28; height: 26; color: w.valid(w.tones[tone.index]) ? w.hexOf(w.tones[tone.index]) : "transparent"; border.width: 2; border.color: hp.ink; antialiasing: false }
            SkField {
              width: 150
              text: w.tones[tone.index]
              placeholder: "#rrggbb"
              onTextChanged: if (text !== w.tones[tone.index]) w.setTone(tone.index, text)
              onAccepted: w.applyCustom()
            }
            Text { anchors.verticalCenter: parent.verticalCenter; text: "ТОН " + (tone.index + 1); color: hp.mid; font.family: hp.title; font.pixelSize: 6 }
          }
        }
        Row {
          spacing: 8
          Rectangle {
            width: 20; height: 20; color: w.invert ? hp.ink : "transparent"; border.width: 2; border.color: hp.ink; antialiasing: false
            SkHit { anchors.fill: parent; anchors.margins: -4; kbdRadius: 0; readonly property string rowLabel: "Светлое на тёмном"; onHit: w.invert = !w.invert }
          }
          Text { anchors.verticalCenter: parent.verticalCenter; text: "СВЕТЛОЕ НА ТЁМНОМ"; color: hp.ink; font.family: hp.title; font.pixelSize: 6 }
        }
        // предпросмотр
        Rectangle {
          width: parent.width; height: 92
          color: w.pvBg; border.width: 3; border.color: w.pvInk; antialiasing: false
          Rectangle { x: 3; y: 3; width: parent.width - 6; height: 18; color: w.pvInk; antialiasing: false
            Text { x: 6; anchors.verticalCenter: parent.verticalCenter; text: "ПРЕДПРОСМОТР"; color: w.pvBg; font.family: hp.title; font.pixelSize: 6 } }
          Column {
            x: 10; y: 28; spacing: 4
            Rectangle { width: 200; height: 18; color: w.pvInk; antialiasing: false
              Text { x: 6; anchors.verticalCenter: parent.verticalCenter; text: "▶ WI-FI"; color: w.pvBg; font.family: hp.title; font.pixelSize: 6 } }
            Text { x: 6; text: "  ЗВУК  ▮▮▮▮▯▯"; color: w.pvInk; font.family: hp.title; font.pixelSize: 6 }
            Text { x: 6; text: "  НОЧЬ  ВЫКЛ"; color: w.pvMid; font.family: hp.title; font.pixelSize: 6 }
          }
        }
        Row {
          spacing: 8
          Repeater {
            model: [["ПРИМЕНИТЬ", "apply"], ["ВЗЯТЬ ТЕКУЩУЮ", "current"]]
            Rectangle {
              id: bt
              required property var modelData
              width: (w.customW - 14) / 2; height: 30
              color: bh.containsMouse ? hp.ink : hp.bg
              border.width: 2; border.color: hp.ink; antialiasing: false
              Text { anchors.centerIn: parent; text: bt.modelData[0]; color: bh.containsMouse ? hp.bg : hp.ink; font.family: hp.title; font.pixelSize: 6 }
              SkHit {
                id: bh; anchors.fill: parent; kbdRadius: 0
                readonly property string rowLabel: bt.modelData[0]
                onHit: {
                  if (bt.modelData[1] === "apply") w.applyCustom()
                  else if (hp.ok) { w.tones = [String(hp.t.c0), String(hp.t.c1), String(hp.t.c2), String(hp.t.c3)]; w.invert = !!hp.t.invert; w.status = "ВЗЯТЫ ТОНЫ ТЕМЫ" }
                }
              }
            }
          }
        }
        Text { text: w.status; color: hp.ink; font.family: hp.title; font.pixelSize: 6 }
        Text { text: "ОСНОВА — ПАЛИТРЫ РАЙСА:"; color: hp.mid; font.family: hp.title; font.pixelSize: 6 }
        Flow {
          width: parent.width
          spacing: 4
          Repeater {
            model: w.palettes
            Item {
              id: chip
              required property var modelData
              width: 32; height: 14
              Row { Repeater { model: chip.modelData.colors; Rectangle { required property string modelData; width: 8; height: 14; color: modelData; antialiasing: false } } }
              SkHit {
                anchors.fill: parent
                kbdRadius: 0
                readonly property string rowLabel: chip.modelData.name
                onHit: { w.tones = chip.modelData.colors.slice(); w.invert = !!chip.modelData.invert; w.status = String(chip.modelData.name).toUpperCase() }
              }
            }
          }
        }
        // ── обои ──
        Rectangle { width: parent.width; height: 2; color: hp.mid; antialiasing: false }
        Text { text: "ОБОИ"; color: hp.ink; font.family: hp.title; font.pixelSize: 8 }
        Repeater {
          model: [["ПИКСЕЛЬ", "pixel", [[2, "2"], [3, "3"], [4, "4"], [6, "6"], [8, "8"]]],
                  ["СЕТКА LCD", "grid", [[0, "НЕТ"], [0.06, "СЛАБ"], [0.12, "СРЕД"], [0.25, "СИЛЬН"]]],
                  ["ДИЗЕРИНГ", "dither", [[0, "НЕТ"], [0.19, "МЯГК"], [0.33, "СРЕД"], [0.5, "СИЛЬН"]]],
                  ["СВОДИТЬ", "map", [["tones", "ПО ЯРКОСТИ"], ["nearest", "ПО ЦВЕТУ"]]]]
          Row {
            id: opt
            required property var modelData
            spacing: 4
            Text { width: 78; anchors.verticalCenter: parent.verticalCenter; text: opt.modelData[0]; color: hp.mid; font.family: hp.title; font.pixelSize: 6 }
            Repeater {
              model: opt.modelData[2]
              Rectangle {
                id: ch
                required property var modelData
                readonly property bool isCur: String(w.walls[opt.modelData[1]]) === String(modelData[0])
                width: Math.max(28, cl.implicitWidth + 10); height: 20
                color: isCur ? hp.ink : hit.containsMouse ? hp.soft : "transparent"
                border.width: 1; border.color: hp.ink; antialiasing: false
                Text { id: cl; anchors.centerIn: parent; text: ch.modelData[1]; color: ch.isCur ? hp.bg : hp.ink; font.family: hp.title; font.pixelSize: 6 }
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
              color: wbh.containsMouse ? hp.ink : hp.bg
              border.width: 2; border.color: hp.ink; antialiasing: false
              Text { anchors.centerIn: parent; text: wbt.modelData[0]; color: wbh.containsMouse ? hp.bg : hp.ink; font.family: hp.title; font.pixelSize: 6 }
              SkHit { id: wbh; anchors.fill: parent; kbdRadius: 0; readonly property string rowLabel: wbt.modelData[0]; onHit: wbt.modelData[1] === "rebuild" ? w.rebuildWalls() : w.resetWalls() }
            }
          }
        }
        Text { width: parent.width; wrapMode: Text.WordWrap; text: w.wallStatus || "ПЕРЕСБОРКА — ДЛЯ ТЕКУЩЕЙ ТЕМЫ HANDHELD; «ПРИМЕНИТЬ» СВОИ ЦВЕТА СОБИРАЕТ ОБОИ С ЭТИМИ ЖЕ НАСТРОЙКАМИ"; color: w.wallStatus ? hp.ink : hp.mid; font.family: hp.title; font.pixelSize: 6; lineHeight: 1.3 }

        // ── строка статуса ──
        Rectangle { width: parent.width; height: 2; color: hp.mid; antialiasing: false }
        Row {
          spacing: 4
          Text { width: 78; anchors.verticalCenter: parent.verticalCenter; text: "СТРОКА СТАТУСА"; color: hp.mid; font.family: hp.title; font.pixelSize: 6; wrapMode: Text.WordWrap }
          Repeater {
            model: [["ИНВЕРСНАЯ", true, "handheld.json"], ["КАК ЭКРАН", false, "handheld-screen.json"]]
            Rectangle {
              id: bb
              required property var modelData
              readonly property bool isCur: w.barInverted === modelData[1]
              width: 110; height: 22
              color: isCur ? hp.ink : bbh.containsMouse ? hp.soft : "transparent"
              border.width: 1; border.color: hp.ink; antialiasing: false
              Text { anchors.centerIn: parent; text: bb.modelData[0]; color: bb.isCur ? hp.bg : hp.ink; font.family: hp.title; font.pixelSize: 6 }
              SkHit { id: bbh; anchors.fill: parent; kbdRadius: 0; readonly property string rowLabel: "Строка статуса: " + bb.modelData[0]; onHit: StoreShared.act("bar", [w.skinDir + bb.modelData[2]]) }
            }
          }
        }
      }
      W.HhGrid { anchors.fill: parent; anchors.margins: -14; pal: hp; z: 50 }
    }
  }
  Connections { target: w; function onSearch() { page.search() } }
}
