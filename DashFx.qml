import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Wayland

// Дашборд райса Fantasy — встроенный редактор фэнтези-консоли (свой). Открывается dashboardOpen, когда dashStyle —
// fantasy. Окно FxWin с пятью вкладками (1–5, ←→ / Tab или клик):
//   1 SPRITE — аватар-герой 16×16 крупно, палитра 16 цветов с номерами, имя, хост, время работы и часы;
//   2 MAP    — карта тайлов: каждое ядро CPU — тайл, цвет от холодного к горячему по нагрузке; справа — память и диск;
//   3 SFX    — CPU, память и сеть столбиками, как звуковые эффекты в редакторе SFX;
//   4 MUSIC  — трек в виде трекера: четыре дорожки нот бегут, пока играет; ◀◀ ▶/❚❚ ▶▶;
//   5 CARTS  — открытые окна картриджами на полке, клик / Enter — к окну.
// Esc / клик мимо — закрыть. Появляется рывком.
PanelWindow {
  id: win
  required property var host
  readonly property bool on: host.dashboardOpen && String(host.value("dashStyle")) === "fantasy"
  FxPal { id: fp }

  property real t: 0
  visible: t > 0.001
  screen: host.focusedScreen
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Ignore
  color: "transparent"
  WlrLayershell.namespace: "omarchy-dashboard"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: on ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

  property int tab: 0
  readonly property var tabs: ["SPRITE", "MAP", "SFX", "MUSIC", "CARTS"]
  onOnChanged: {
    if (on) { closing.stop(); opening.restart(); Hyprland.refreshToplevels(); statFile.reload(); netFile.reload() }
    else { opening.stop(); closing.restart() }
  }
  SequentialAnimation {
    id: opening
    NumberAnimation { target: win; property: "t"; to: 0.5; duration: 1 } PauseAnimation { duration: 60 }
    NumberAnimation { target: win; property: "t"; to: 1; duration: 1 }
  }
  NumberAnimation { id: closing; target: win; property: "t"; to: 0; duration: 100 }
  function close() { host.dashboardOpen = false }

  SysStats { id: ss; live: win.on }
  property date now: new Date()
  Timer { interval: 1000; repeat: true; running: win.on; triggeredOnStart: true; onTriggered: win.now = new Date() }
  readonly property real uptime: parseFloat(upFile.text()) || 0
  FileView { id: upFile; path: "/proc/uptime"; printErrors: false }

  // ── ядра CPU (/proc/stat) и сеть (/proc/net/dev) ──
  property var cores: []
  property var prevCores: []
  FileView {
    id: statFile; path: "/proc/stat"; printErrors: false
    onLoaded: {
      var lines = text().split("\n"), now = [], out = []
      for (var i = 0; i < lines.length; i++) {
        var m = lines[i].match(/^cpu(\d+)\s+(.*)$/)
        if (!m) continue
        var v = m[2].trim().split(/\s+/).map(Number), idle = v[3] + (v[4] || 0), tot = v.reduce(function(a, b) { return a + b }, 0)
        now.push([idle, tot])
      }
      for (var j = 0; j < now.length; j++) {
        var p = win.prevCores[j]
        out.push(p ? Math.max(0, Math.min(1, 1 - (now[j][0] - p[0]) / Math.max(1, now[j][1] - p[1]))) : 0)
      }
      win.prevCores = now; win.cores = out
    }
  }
  property var netHist: []
  property real prevNet: -1
  FileView {
    id: netFile; path: "/proc/net/dev"; printErrors: false
    onLoaded: {
      var sum = 0
      text().split("\n").forEach(function(l) {
        var m = l.match(/^\s*([^:\s]+):\s*(\d+)(?:\s+\d+){7}\s+(\d+)/)
        if (m && m[1] !== "lo") sum += Number(m[2]) + Number(m[3])
      })
      if (win.prevNet >= 0) { var h = win.netHist.concat([Math.max(0, sum - win.prevNet)]); win.netHist = h.slice(-40) }
      win.prevNet = sum
    }
  }
  Timer { interval: 1500; repeat: true; running: win.on; onTriggered: { statFile.reload(); netFile.reload(); upFile.reload() } }

  // ── плеер ──
  readonly property var player: {
    var all = Mpris.players.values
    for (var i = 0; i < all.length; i++) if (all[i].isPlaying) return all[i]
    return all.length ? all[0] : null
  }
  property int row: 0
  Timer { interval: 125; repeat: true; running: win.on && win.tab === 3 && !!win.player && win.player.isPlaying; onTriggered: win.row = (win.row + 1) % 64 }
  function hash(s) { var h = 7; s = String(s || ""); for (var i = 0; i < s.length; i++) h = (h * 31 + s.charCodeAt(i)) % 100003; return h }
  readonly property var noteNames: ["C-", "C#", "D-", "D#", "E-", "F-", "F#", "G-", "G#", "A-", "A#", "B-"]
  function note(ch, r) {
    var h = (hash(player ? player.trackTitle : "") + ch * 977 + r * 131) % 997
    if (ch === 3 ? r % 4 !== 0 : (h % 3 === 0)) return "--- --"
    var n = h % 12, oct = 2 + (h >> 4) % 4
    return noteNames[n] + oct + " " + (ch + 1).toString(16).toUpperCase() + (h % 16).toString(16).toUpperCase()
  }

  Rectangle { anchors.fill: parent; color: "black"; opacity: 0.55 * Math.min(1, win.t * 2) }
  MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: win.close() }

  FocusScope {
    anchors.fill: parent
    focus: win.on
    Keys.onPressed: function(e) {
      if (e.key === Qt.Key_Escape) { win.close(); e.accepted = true; return }
      var d = parseInt(e.text)
      if (d >= 1 && d <= 5) { win.tab = d - 1; e.accepted = true; return }
      if (e.key === Qt.Key_Tab || e.key === Qt.Key_Right && !keyNav.shown) { win.tab = (win.tab + 1) % 5; e.accepted = true; return }
      if (e.key === Qt.Key_Backtab || e.key === Qt.Key_Left && !keyNav.shown) { win.tab = (win.tab + 4) % 5; e.accepted = true; return }
      if (keyNav.handle(e)) e.accepted = true
    }

    FxWin {
      id: page
      pal: fp
      width: 1120; height: 680
      anchors.centerIn: parent
      opacity: win.t
      shadow: 10; pad: 22
      title: "FANTASY.P8  " + (fp.ok ? String(fp.t.title).replace(/^Fantasy /, "").toUpperCase() : "")
      tabs: win.tabs.map(function(s, i) { return (i + 1) + " " + s })
      tab: win.tab
      onTabClicked: function(i) { win.tab = i }
      MouseArea { anchors.fill: parent; anchors.margins: -30 }

      // ── 1 SPRITE ──
      Item {
        visible: win.tab === 0
        anchors.fill: parent
        Rectangle {
          id: canvas
          width: 16 * 20 + 8; height: width
          color: fp.panel; antialiasing: false
          Grid {
            x: 4; y: 4; columns: 16
            Repeater { model: 256; Rectangle { required property int index; width: 20; height: 20; color: (index + Math.floor(index / 16)) % 2 ? fp.bg : fp.mix(fp.bg, fp.panel, 0.5); antialiasing: false } }
          }
          Image { x: 4; y: 4; width: 320; height: 320; source: fp.sprite("hero"); smooth: false; fillMode: Image.PreserveAspectFit }
        }
        Grid {
          id: palGrid
          anchors.top: canvas.bottom; anchors.topMargin: 16
          columns: 8; spacing: 4
          Repeater {
            model: 16
            Rectangle {
              required property int index
              width: 37; height: 37; color: fp.col(index); antialiasing: false
              Text { x: 3; y: 3; text: index.toString(16).toUpperCase(); color: Qt.color(fp.col(index)).hslLightness > 0.5 ? "#000000" : "#ffffff"; font.family: fp.title; font.pixelSize: 6 }
            }
          }
        }
        Column {
          x: canvas.width + 50
          spacing: 18
          Text { text: Qt.formatTime(win.now, "HH:mm"); color: fp.fg; font.family: fp.title; font.pixelSize: 72 }
          Text { text: Qt.formatDate(win.now, "dddd d MMMM").toUpperCase(); color: fp.yellow; font.family: fp.title; font.pixelSize: 12 }
          Item { width: 1; height: 16 }
          Repeater {
            model: [["NAME", Quickshell.env("USER") || "player"], ["HOST", hostFile.text().trim()],
                    ["UPTIME", Math.floor(win.uptime / 3600) + "H " + Math.floor(win.uptime % 3600 / 60) + "M"],
                    ["PALETTE", fp.ok ? String(fp.t.title).replace(/^Fantasy /, "") : "—"],
                    ["AUTHOR", fp.ok && fp.t.author ? fp.t.author : "—"]]
            Row {
              required property var modelData
              required property int index
              spacing: 16
              Text { width: 110; text: parent.modelData[0]; color: fp.col(index + 9); font.family: fp.title; font.pixelSize: 10 }
              Text { text: String(parent.modelData[1]).toUpperCase(); color: fp.fg; font.family: fp.title; font.pixelSize: 10 }
            }
          }
        }
        FileView { id: hostFile; path: "/etc/hostname"; printErrors: false }
      }

      // ── 2 MAP ──
      Item {
        visible: win.tab === 1
        anchors.fill: parent
        Text { id: mapHead; text: "CPU  " + win.cores.length + " ЯДЕР · " + Math.round(ss.cpu * 100) + "%"; color: fp.fg; font.family: fp.title; font.pixelSize: 10 }
        Grid {
          id: coreGrid
          anchors.top: mapHead.bottom; anchors.topMargin: 14
          readonly property int n: Math.max(1, win.cores.length)
          columns: Math.ceil(Math.sqrt(n * 1.6))
          readonly property int cell: Math.min(110, Math.floor(620 / columns) - 6)
          spacing: 6
          Repeater {
            model: win.cores
            Rectangle {
              required property real modelData
              required property int index
              readonly property var ramp: [fp.blue, fp.cyan, fp.green, fp.yellow, fp.orange, fp.red]
              width: coreGrid.cell; height: coreGrid.cell
              color: ramp[Math.min(5, Math.floor(modelData * 6))]
              antialiasing: false
              readonly property color ink: Qt.color(color).hslLightness > 0.5 ? fp.bg : fp.fg
              Text { x: 6; y: 6; text: index.toString(16).toUpperCase(); color: parent.ink; font.family: fp.title; font.pixelSize: 8 }
              Text { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 6; text: Math.round(parent.modelData * 100); color: parent.ink; font.family: fp.title; font.pixelSize: 10 }
              Behavior on color { ColorAnimation { duration: 1 } }
            }
          }
        }
        Column {
          x: 680; width: parent.width - x
          spacing: 22
          Repeater {
            model: [["MEM", ss.mem, fp.green], ["DISK", ss.disk, fp.orange]].concat(ss.temp > 0 ? [["TEMP", Math.min(1, ss.temp / 100), fp.red]] : [])
            Column {
              required property var modelData
              spacing: 8
              Text { text: parent.modelData[0] + "  " + (parent.modelData[0] === "TEMP" ? Math.round(ss.temp) + "°" : Math.round(parent.modelData[1] * 100) + "%"); color: fp.fg; font.family: fp.title; font.pixelSize: 10 }
              Row {
                spacing: 3
                Repeater { model: 16; Rectangle { required property int index; width: 21; height: 26; antialiasing: false; color: index < Math.round(parent.parent.modelData[1] * 16) ? parent.parent.modelData[2] : fp.panel } }
              }
            }
          }
          Text { width: parent.width; wrapMode: Text.WordWrap; text: "ТАЙЛ = ЯДРО. ЦВЕТ: СИНИЙ — ПРОСТОЙ, КРАСНЫЙ — ПОД НАГРУЗКОЙ"; color: fp.dim; font.family: fp.title; font.pixelSize: 6; lineHeight: 1.4 }
        }
      }

      // ── 3 SFX ──
      Column {
        visible: win.tab === 2
        width: parent.width
        spacing: 20
        Repeater {
          model: [["SFX 00  CPU", ss.cpuHist, 1, fp.red], ["SFX 01  MEM", ss.memHist, 1, fp.green], ["SFX 02  NET", win.netHist, 0, fp.blue]]
          Column {
            id: sfx
            required property var modelData
            readonly property var vals: modelData[1] || []
            readonly property real vmax: modelData[2] > 0 ? modelData[2] : Math.max(1, Math.max.apply(null, vals.concat([1])))
            spacing: 6
            Text { text: sfx.modelData[0] + (sfx.modelData[2] > 0 ? "" : "  " + (vals.length ? Math.round(vals[vals.length - 1] / 1024 / 1.5) : 0) + " KB/S"); color: fp.fg; font.family: fp.title; font.pixelSize: 8 }
            Rectangle {
              width: page.width - 48; height: 150
              color: fp.panel; antialiasing: false
              Row {
                anchors.bottom: parent.bottom; anchors.bottomMargin: 4; x: 4
                spacing: 2
                Repeater {
                  model: 40
                  Item {
                    required property int index
                    readonly property real v: { var a = sfx.vals, i = a.length - 40 + index; return i >= 0 ? a[i] / sfx.vmax : 0 }
                    width: (page.width - 48 - 8) / 40 - 2; height: 142
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Math.round(parent.v * 17) * 8; color: sfx.modelData[3]; antialiasing: false }
                  }
                }
              }
            }
          }
        }
      }

      // ── 4 MUSIC ──
      Item {
        visible: win.tab === 3
        anchors.fill: parent
        Column {
          id: trackInfo
          width: parent.width
          spacing: 8
          Text { width: parent.width; elide: Text.ElideRight; text: (win.player && win.player.trackTitle ? win.player.trackTitle : "NO MUSIC").toUpperCase(); color: fp.fg; font.family: fp.title; font.pixelSize: 14 }
          Text { width: parent.width; elide: Text.ElideRight; text: win.player ? String(win.player.trackArtist || "") : "запустите плеер"; color: fp.dim; font.family: fp.mono; font.pixelSize: 17 }
        }
        Row {
          id: tracker
          anchors.top: trackInfo.bottom; anchors.topMargin: 18
          spacing: 10
          Repeater {
            model: 4
            Rectangle {
              id: chn
              required property int index
              width: 230; height: 400
              color: fp.panel; antialiasing: false
              Rectangle { width: parent.width; height: 22; color: fp.col(index + 8); antialiasing: false
                Text { anchors.centerIn: parent; text: "CH " + (chn.index + 1); color: Qt.color(fp.col(chn.index + 8)).hslLightness > 0.5 ? fp.bg : fp.fg; font.family: fp.title; font.pixelSize: 8 } }
              Column {
                y: 30; x: 10
                Repeater {
                  model: 13
                  Text {
                    required property int index
                    readonly property int r: (win.row + index - 6 + 64) % 64
                    text: (r < 10 ? "0" : "") + r + " " + win.note(chn.index, r)
                    color: index === 6 ? fp.fg : fp.dim
                    font.family: fp.mono; font.pixelSize: 17
                    height: 27
                  }
                }
              }
              Rectangle { y: 30 + 6 * 27 - 2; width: parent.width; height: 27; color: fp.alpha(fp.col(chn.index + 8), 0.25); antialiasing: false }
            }
          }
        }
        Row {
          anchors.top: tracker.bottom; anchors.topMargin: 16
          spacing: 10
          Repeater {
            model: ["◀◀", win.player && win.player.isPlaying ? "❚❚" : "▶", "▶▶"]
            Rectangle {
              id: mb
              required property string modelData
              required property int index
              width: 70; height: 34
              color: mh.containsMouse ? fp.accent : fp.panel; antialiasing: false
              Text { anchors.centerIn: parent; text: mb.modelData; color: mh.containsMouse ? fp.onAccent : fp.fg; font.family: fp.mono; font.pixelSize: 17 }
              MouseArea {
                id: mh; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: { var p = win.player; if (!p) return; if (mb.index === 0) p.previous(); else if (mb.index === 1) p.togglePlaying(); else p.next() }
              }
            }
          }
        }
      }

      // ── 5 CARTS ──
      Flow {
        visible: win.tab === 4
        width: parent.width
        spacing: 18
        Repeater {
          model: Hyprland.toplevels.values.slice(0, 18)
          Column {
            id: ct
            required property var modelData
            required property int index
            readonly property string app: String(modelData.lastIpcObject && modelData.lastIpcObject.class || modelData.appId || "?").split(".").pop()
            spacing: 4
            Item {
              width: 150; height: 170
              Rectangle { x: 6; y: 6; width: 144; height: 164; color: Qt.rgba(0, 0, 0, 0.5); antialiasing: false }
              Rectangle {
                width: 144; height: 164
                color: ca.containsMouse ? fp.fg : fp.dim; antialiasing: false
                Rectangle { x: 14; y: 24; width: parent.width - 28; height: 92; color: fp.col(ct.index + 8); antialiasing: false
                  Text { x: 8; y: 8; width: parent.width - 16; wrapMode: Text.WrapAnywhere; maximumLineCount: 3; text: ct.app.toUpperCase(); color: fp.bg; font.family: fp.title; font.pixelSize: 8 } }
                Repeater { model: 5; Rectangle { required property int index; x: 22 + index * 22; y: parent.height - 18; width: 12; height: 18; color: fp.bg; antialiasing: false } }
                Rectangle { x: 0; y: 0; width: 20; height: 14; color: fp.bg; antialiasing: false }
              }
              MouseArea {
                id: ca; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: { Quickshell.execDetached(["hyprctl", "eval", "hl.dispatch(hl.dsp.focus({ window = 'address:0x" + ct.modelData.address + "' }))"]); win.close() }
              }
            }
            Text { width: 150; elide: Text.ElideRight; text: "WS " + (ct.modelData.workspace ? ct.modelData.workspace.id : "?") + " · " + String(ct.modelData.title || ""); color: fp.dim; font.family: fp.title; font.pixelSize: 6 }
          }
        }
      }

      Text {
        anchors.right: parent.right; anchors.bottom: parent.bottom
        text: "1–5 / TAB — ВКЛАДКИ · ESC — ВЫХОД"
        color: fp.dim; font.family: fp.title; font.pixelSize: 6
      }
    }

    KeyNav { id: keyNav; anchors.fill: parent; z: 999; scope: page; active: win.on; ring: fp.fg }
  }
}
