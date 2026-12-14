import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "wired/land.js" as Land

// Дашборд Wired (по мотивам erdajt/hyprdots — его dashboard.png; лицензии нет, код свой): карточки с тегами
// «[ node NN ]» поверх обоев, две колонки. Широкая — часы блоками, год на GitHub (сетка вкладов, строки +/− за две
// недели — omarchy-wired-github), последние уведомления (история Omarchy). Узкая — signal (focus / keep on),
// ASCII-глобус с выходом VPN (omarchy-wired-vpn: v2rayN и Tailscale), время в приложениях (свой счётчик, ниже).
// Цвета — роли палитры темы (wired.json). Esc или клик мимо карточек — закрыть.
//
// Счётчик приложений работает всегда, пока включён райс Wired: раз в 10 с прибавляет 10 с классу окна в фокусе (не
// заголовку), не считает после минуты простоя, сохраняет раз в минуту в ~/.local/state/omarchy-wired/usage.json.
// «discard» / «mute app» историю уведомлений не трогают: скрытое — в ~/.local/state/omarchy-wired/hidden.json.
PanelWindow {
  id: win
  required property var host
  readonly property bool on: host.dashboardOpen && String(host.value("dashStyle")) === "wired"
  readonly property bool riceOn: host.rice === "wired" || String(host.value("dashStyle")) === "wired"
  readonly property string font: "CaskaydiaCove Nerd Font"
  readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/omarchy-wired"

  property real t: 0
  visible: t > 0.001
  screen: host.focusedScreen
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Ignore
  color: "transparent"
  WlrLayershell.namespace: "omarchy-dashboard"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: on ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

  onOnChanged: {
    if (on) {
      closing.stop(); opening.restart()
      if (!ghProbe.running) ghProbe.running = true
      if (!vpnProbe.running) vpnProbe.running = true
      if (!swProbe.running) swProbe.running = true
      notesDir.reload()
    } else { opening.stop(); closing.restart() }
  }
  NumberAnimation { id: opening; target: win; property: "t"; to: 1; duration: 260; easing.type: Easing.OutCubic }
  NumberAnimation { id: closing; target: win; property: "t"; to: 0; duration: 160; easing.type: Easing.InCubic }
  function close() { host.dashboardOpen = false }
  function run(a) { Quickshell.execDetached(a) }

  // ── роли палитры ──
  property var roles: ({})
  FileView {
    path: Quickshell.env("HOME") + "/.local/state/omarchy/current/theme/wired.json"
    watchChanges: true; printErrors: false
    onFileChanged: reload()
    onLoaded: { try { win.roles = JSON.parse(text()).roles || {} } catch (e) { win.roles = {} } }
  }
  function role(n) {
    var fb = { base: "#191724", love: "#eb6f92", pine: "#31748f", gold: "#f6c177", foam: "#9ccfd8", iris: "#c4a7e7",
               rose: "#ebbcba", text: "#e0def4", muted: "#6e6a86", surface: "#1f1d2e", overlay: "#26233a",
               highlight_med: "#403d52", highlight_high: "#524f67", subtle: "#908caa" }
    return roles[n] || fb[n] || "#ffffff"
  }
  function alpha(c, a) { var q = Qt.color(c); return Qt.rgba(q.r, q.g, q.b, a) }

  // ── часы ──
  property date now: new Date()
  Timer { interval: 1000; repeat: true; running: win.on; triggeredOnStart: true; onTriggered: win.now = new Date() }

  // ── GitHub ──
  property var gh: ({})
  Process {
    id: ghProbe
    command: ["sh", "-c", "command -v omarchy-wired-github >/dev/null && omarchy-wired-github"]
    stdout: StdioCollector { onStreamFinished: { try { win.gh = JSON.parse(text) } catch (e) {} } }
  }

  // ── VPN ──
  property var vpn: ({})
  Process {
    id: vpnProbe
    command: ["sh", "-c", "command -v omarchy-wired-vpn >/dev/null && omarchy-wired-vpn"]
    stdout: StdioCollector { onStreamFinished: { try { win.vpn = JSON.parse(text) } catch (e) {} } }
  }
  Timer { interval: 10000; repeat: true; running: win.on; onTriggered: if (!vpnProbe.running) vpnProbe.running = true }

  // ── signal: focus (DND), keep on (флаг Omarchy stay-awake) ──
  property bool focusOn: false
  property bool keepOn: false
  Process {
    id: swProbe
    command: ["sh", "-c", "omarchy-shell notifications dndState 2>/dev/null | tr -d '\\n'; echo; [ -f \"$HOME/.local/state/omarchy/indicators/stay-awake\" ] && echo keep || echo idle"]
    stdout: StdioCollector {
      onStreamFinished: {
        var l = text.split("\n")
        win.focusOn = /true|on|1/.test(l[0] || "")
        win.keepOn = (l[1] || "").trim() === "keep"
      }
    }
  }
  Timer { id: swAgain; interval: 600; onTriggered: if (!swProbe.running) swProbe.running = true }

  // ── уведомления: история Omarchy, скрытое — своё ──
  property var notes: []
  property var hidden: ({ ids: [], apps: [] })
  FileView {
    id: hiddenFile
    path: win.stateDir + "/hidden.json"
    printErrors: false
    onLoaded: { try { var h = JSON.parse(text()); win.hidden = { ids: h.ids || [], apps: h.apps || [] } } catch (e) {} }
  }
  function saveHidden() {
    Quickshell.execDetached(["sh", "-c", "mkdir -p \"$1\" && printf '%s' \"$2\" > \"$1/hidden.json\"", "sh", win.stateDir,
                             JSON.stringify({ ids: hidden.ids.slice(-200), apps: hidden.apps })])
  }
  Process {
    id: notesDir
    function reload() { if (!running) running = true }
    command: ["sh", "-c", "d=\"$HOME/.local/state/omarchy/notifications/history\"; for f in $(command ls -1t \"$d\" 2>/dev/null | head -20); do cat \"$d/$f\"; echo; done"]
    stdout: StdioCollector {
      onStreamFinished: {
        var out = []
        text.split("\n").forEach(function(l) { try { if (l.trim()) out.push(JSON.parse(l)) } catch (e) {} })
        win.notes = out
      }
    }
  }
  readonly property var shownNotes: notes.filter(function(n) {
    return hidden.ids.indexOf(String(n.timestamp) + ":" + n.id) < 0 && hidden.apps.indexOf(n.app) < 0
  }).slice(0, 5)
  function hideNote(n) { var h = hidden; h.ids = h.ids.concat([String(n.timestamp) + ":" + n.id]); hidden = h; hiddenChanged(); saveHidden() }
  function muteApp(app) { var h = hidden; if (h.apps.indexOf(app) < 0) h.apps = h.apps.concat([app]); hidden = h; hiddenChanged(); saveHidden() }
  function hideAll() { var h = hidden; h.ids = h.ids.concat(shownNotes.map(function(n) { return String(n.timestamp) + ":" + n.id })); hidden = h; hiddenChanged(); saveHidden() }

  // ── время в приложениях ──
  property var usage: ({})
  property bool usageDirty: false
  FileView {
    id: usageFile
    path: win.stateDir + "/usage.json"
    printErrors: false
    onLoaded: { try { win.usage = JSON.parse(text()) || {} } catch (e) {} }
  }
  IdleMonitor { id: idleMin; timeout: 60; respectInhibitors: false; enabled: win.riceOn }
  Timer {
    interval: 10000; repeat: true; running: win.riceOn
    onTriggered: {
      if (idleMin.isIdle) return
      var tl = ToplevelManager.activeToplevel
      var app = tl ? String(tl.appId || "") : ""
      if (!app) return
      var u = win.usage
      u[app] = (u[app] || 0) + 10
      win.usage = u
      win.usageDirty = true
    }
  }
  Timer {
    interval: 60000; repeat: true; running: win.riceOn
    onTriggered: {
      if (!win.usageDirty) return
      win.usageDirty = false
      Quickshell.execDetached(["sh", "-c", "mkdir -p \"$1\" && printf '%s' \"$2\" > \"$1/usage.json.tmp\" && mv \"$1/usage.json.tmp\" \"$1/usage.json\"",
                               "sh", win.stateDir, JSON.stringify(win.usage)])
    }
  }
  readonly property var topApps: {
    var u = usage, list = Object.keys(u).map(function(k) { return { app: k, s: u[k] } })
    list.sort(function(a, b) { return b.s - a.s })
    return list.slice(0, 6)
  }
  function hm(s) { var h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60); return h > 0 ? h + "h " + (m < 10 ? "0" : "") + m + "m" : m + "m" }
  function appName(id) {
    var e = DesktopEntries.heuristicLookup(id)
    return e && e.name ? e.name : id
  }
  function appIcon(id, iconName) {
    var e = DesktopEntries.heuristicLookup(id)
    return Quickshell.iconPath(e && e.icon ? e.icon : (iconName || id), true)
  }
  function short(n) { return n >= 1000 ? (n / 1000).toFixed(n >= 10000 ? 0 : 1) + "k" : String(n) }

  // ── фон: клик мимо карточек закрывает ──
  MouseArea { anchors.fill: parent; onClicked: win.close() }
  Item {
    anchors.fill: parent
    focus: win.on
    Keys.onEscapePressed: win.close()
  }

  // ── карточка ──
  component Card: Rectangle {
    id: card
    property string title
    property string tag
    property string action: ""
    signal actionClicked()
    default property alias content: body.data
    color: win.alpha(win.role("base"), 0.95)
    border.color: win.role("highlight_med")
    border.width: 1
    radius: 6
    height: body.y + body.childrenRect.height + 18
    MouseArea { anchors.fill: parent }   // клики по карточке не закрывают дашборд
    Text { x: 16; y: 12; text: card.title; color: win.role("subtle"); font.family: win.font; font.pixelSize: 14 }
    Row {
      anchors.right: parent.right; anchors.rightMargin: 16; y: 12
      spacing: 12
      Text {
        visible: card.action !== ""
        text: card.action; color: actHover.hovered ? win.role("text") : win.role("muted")
        font.family: win.font; font.pixelSize: 14
        HoverHandler { id: actHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: card.actionClicked() }
      }
      Text { text: card.tag; color: win.role("love"); font.family: win.font; font.pixelSize: 14 }
    }
    Item { id: body; x: 16; y: 42; width: card.width - 32 }
  }

  // ── блочные цифры 5×7 ──
  readonly property var digits: ({
    "0": ["01110", "10001", "10011", "10101", "11001", "10001", "01110"], "1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
    "2": ["01110", "10001", "00001", "00110", "01000", "10000", "11111"], "3": ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],
    "4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"], "5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
    "6": ["00110", "01000", "10000", "11110", "10001", "10001", "01110"], "7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
    "8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"], "9": ["01110", "10001", "10001", "01111", "00001", "00010", "01100"],
    ":": ["00000", "00100", "00100", "00000", "00100", "00100", "00000"]
  })
  component BlockText: Row {
    id: bt
    property string text
    property real cell: 10
    property color tint
    spacing: cell
    Repeater {
      model: bt.text.split("")
      delegate: Grid {
        required property string modelData
        readonly property var glyph: win.digits[modelData] || win.digits["0"]
        columns: 5
        Repeater {
          model: 35
          delegate: Rectangle {
            required property int index
            width: bt.cell; height: bt.cell
            color: glyph[Math.floor(index / 5)].charAt(index % 5) === "1" ? bt.tint : "transparent"
          }
        }
      }
    }
  }

  // ── раскладка ──
  Item {
    id: stage
    width: 980 + 20 + 480
    height: Math.max(wide.height, narrow.height)
    anchors.centerIn: parent
    anchors.verticalCenterOffset: 16   // ниже бара
    opacity: win.t
    // две колонки 1480 px: на узком экране (2880 при масштабе 2 = 1440) — уменьшить целиком, чтобы влезло
    readonly property real fit: Math.min(1, (win.width - 48) / width, (win.height - 96) / height)
    scale: fit * (0.98 + 0.02 * win.t)

    Column {
      id: wide
      width: 980
      spacing: 20

      Card {
        width: parent.width
        title: "local time"
        tag: "[ node 01 ]"
        Column {
          width: parent.width
          spacing: 12
          BlockText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(win.now, "HH:mm")
            cell: 11
            tint: win.role("rose")
          }
          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDate(win.now, "dddd, d MMMM yyyy").toLowerCase()
            color: win.role("subtle"); font.family: win.font; font.pixelSize: 14
          }
        }
      }

      Card {
        width: parent.width
        title: win.gh.login ? win.gh.login + " on github" : "github"
        tag: "[ node 08 ]"
        Column {
          width: parent.width
          spacing: 14
          Text {
            visible: !win.gh.weeks
            text: win.gh.error ? "gh: " + win.gh.error : "asking github…"
            color: win.role("muted"); font.family: win.font; font.pixelSize: 13
          }
          // сетка вкладов: недели по столбцам, дни по строкам; яркость — по доле от максимума
          Row {
            visible: !!win.gh.weeks
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 4
            readonly property int peak: {
              var m = 1, w = win.gh.weeks || []
              for (var i = 0; i < w.length; i++) for (var j = 0; j < w[i].length; j++) m = Math.max(m, w[i][j])
              return m
            }
            Repeater {
              model: win.gh.weeks || []
              delegate: Column {
                required property var modelData
                spacing: 4
                Repeater {
                  model: modelData
                  delegate: Rectangle {
                    required property int modelData
                    width: 11; height: 11; radius: 1
                    readonly property real k: modelData / parent.parent.parent.peak
                    color: modelData === 0 ? win.role("overlay") : k < 0.25 ? win.role("muted") : k < 0.55 ? win.role("iris") : win.role("rose")
                  }
                }
              }
            }
          }
          Text {
            visible: !!win.gh.weeks
            text: (win.gh.total || 0) + " contributions and " + (win.gh.commitsYear || 0) + " commits this year"
            color: win.role("text"); font.family: win.font; font.pixelSize: 14
          }
          // строки за две недели: добавленные вверх (foam), удалённые вниз (love)
          Row {
            visible: !!win.gh.days
            spacing: 40
            readonly property real peak: {
              var m = 1, d = win.gh.days || []
              for (var i = 0; i < d.length; i++) m = Math.max(m, d[i].add, d[i].del)
              return m
            }
            Row {
              id: bars
              spacing: 10
              Repeater {
                model: win.gh.days || []
                delegate: Column {
                  required property var modelData
                  readonly property real pk: bars.parent.peak
                  width: 26
                  Item {
                    width: 26; height: 60
                    Rectangle {
                      anchors.bottom: parent.bottom; width: parent.width
                      height: modelData.add > 0 ? Math.max(3, 60 * Math.sqrt(modelData.add / pk)) : 0
                      color: win.role("foam")
                    }
                  }
                  Text {
                    width: 26; horizontalAlignment: Text.AlignHCenter
                    text: (modelData.day < 10 ? "0" : "") + modelData.day
                    color: win.role("muted"); font.family: win.font; font.pixelSize: 12
                  }
                  Item {
                    width: 26; height: 34
                    Rectangle {
                      width: parent.width
                      height: modelData.del > 0 ? Math.max(3, 34 * Math.sqrt(modelData.del / pk)) : 0
                      color: win.role("love")
                    }
                  }
                }
              }
            }
            Column {
              anchors.verticalCenter: parent.verticalCenter
              spacing: 4
              Text { text: "+" + win.short(win.gh.added || 0) + " lines"; color: win.role("foam"); font.family: win.font; font.pixelSize: 14 }
              Text { text: "-" + win.short(win.gh.deleted || 0) + " lines"; color: win.role("love"); font.family: win.font; font.pixelSize: 14 }
              Text { text: (win.gh.commits14 || 0) + " commits"; color: win.role("gold"); font.family: win.font; font.pixelSize: 14 }
              Text { text: "in two weeks"; color: win.role("muted"); font.family: win.font; font.pixelSize: 14 }
            }
          }
        }
      }

      Card {
        width: parent.width
        title: "incoming"
        tag: "[ node 04 ]"
        action: win.shownNotes.length ? "discard all" : ""
        onActionClicked: win.hideAll()
        Column {
          width: parent.width
          spacing: 10
          Text {
            visible: win.shownNotes.length === 0
            text: "silence on the line"
            color: win.role("muted"); font.family: win.font; font.pixelSize: 13
          }
          Repeater {
            model: win.shownNotes
            delegate: Item {
              id: note
              required property var modelData
              width: parent.width
              height: 40
              HoverHandler { id: noteHover }
              Image {
                id: noteIcon
                width: 28; height: 28
                anchors.verticalCenter: parent.verticalCenter
                source: win.appIcon(String(modelData.app || "").toLowerCase(), modelData.appIcon)
                sourceSize: Qt.size(56, 56)
                asynchronous: true
              }
              Column {
                anchors.left: noteIcon.right; anchors.leftMargin: 12
                anchors.right: noteActs.left; anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                Row {
                  spacing: 8
                  Text { text: String(modelData.app || "").toLowerCase(); color: win.role("love"); font.family: win.font; font.pixelSize: 13 }
                  Text { text: modelData.summary || ""; color: win.role("text"); font.family: win.font; font.pixelSize: 13; elide: Text.ElideRight; width: 520 }
                }
                Text {
                  width: parent.width
                  text: String(modelData.body || "").replace(/<[^>]*>/g, "").split("\n")[0]
                  color: win.role("subtle"); font.family: win.font; font.pixelSize: 12; elide: Text.ElideRight
                }
              }
              Row {
                id: noteActs
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                spacing: 14
                opacity: noteHover.hovered ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 140 } }
                Text {
                  text: "discard"; color: dH.hovered ? win.role("text") : win.role("muted"); font.family: win.font; font.pixelSize: 13
                  HoverHandler { id: dH; cursorShape: Qt.PointingHandCursor }
                  TapHandler { onTapped: win.hideNote(note.modelData) }
                }
                Text {
                  text: "mute app"; color: mH.hovered ? win.role("love") : win.role("muted"); font.family: win.font; font.pixelSize: 13
                  HoverHandler { id: mH; cursorShape: Qt.PointingHandCursor }
                  TapHandler { onTapped: win.muteApp(note.modelData.app) }
                }
              }
            }
          }
        }
      }
    }

    Column {
      id: narrow
      x: 1000
      width: 480
      spacing: 20

      Card {
        width: parent.width
        title: "signal"
        tag: "[ node 11 ]"
        Column {
          width: parent.width
          spacing: 12
          Repeater {
            model: [
              { key: "focus", on: win.focusOn, note: "nothing gets through. messages wait in the history",
                act: ["omarchy-shell", "notifications", "toggleDnd"] },
              { key: "keep on", on: win.keepOn, note: "never lock when idle",
                act: ["omarchy-toggle-idle", "toggle"] }
            ]
            delegate: Item {
              required property var modelData
              width: parent.width; height: 36
              Column {
                Text { text: modelData.key; color: win.role("text"); font.family: win.font; font.pixelSize: 14 }
                Text { text: modelData.note; color: win.role("muted"); font.family: win.font; font.pixelSize: 11 }
              }
              Text {
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                text: modelData.on ? "[ ■ on ]" : "[ off □ ]"
                color: modelData.on ? win.role("gold") : win.role("muted")
                font.family: win.font; font.pixelSize: 14
              }
              HoverHandler { cursorShape: Qt.PointingHandCursor }
              TapHandler { onTapped: { win.run(modelData.act); swAgain.restart() } }
            }
          }
        }
      }

      Card {
        width: parent.width
        title: "uplink"
        tag: "[ node 09 ]"
        Column {
          width: parent.width
          spacing: 10
          Globe {
            id: globe
            anchors.horizontalCenter: parent.horizontalCenter
            running: win.on
            target: win.vpn.active ? { lat: win.vpn.lat, lon: win.vpn.lon } : null
          }
          Row {
            spacing: 8
            Rectangle {
              width: 8; height: 8; radius: 4; anchors.verticalCenter: parent.verticalCenter
              color: win.vpn.active ? win.role("foam") : win.role("love")
            }
            Text {
              text: win.vpn.active ? "connected · " + (win.vpn.place || win.vpn.country || win.vpn.label) : "exposed"
              color: win.vpn.active ? win.role("foam") : win.role("love"); font.family: win.font; font.pixelSize: 14
            }
          }
          Repeater {
            model: [
              { name: "v2rayN", s: win.vpn.v2rayn || {} },
              { name: "tailscale", s: win.vpn.tailscale || {} }
            ]
            delegate: Rectangle {
              required property var modelData
              visible: modelData.s.present === true
              width: parent.width; height: 26; radius: 4
              color: (modelData.name === "v2rayN" ? win.vpn.active === "v2rayn" : win.vpn.active === "tailscale") ? win.role("overlay") : "transparent"
              Text {
                x: 8; anchors.verticalCenter: parent.verticalCenter
                text: modelData.name; color: win.role("text"); font.family: win.font; font.pixelSize: 13
              }
              Text {
                anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                text: !modelData.s.up ? "down"
                  : modelData.name === "v2rayN" ? (modelData.s.name || "up")
                  : modelData.s.exit ? "exit · " + (modelData.s.city || modelData.s.name) : "up, no exit node"
                color: modelData.s.up ? win.role("subtle") : win.role("muted"); font.family: win.font; font.pixelSize: 13
              }
              HoverHandler { enabled: modelData.name === "tailscale"; cursorShape: Qt.PointingHandCursor }
              TapHandler {
                enabled: modelData.name === "tailscale"
                onTapped: { win.run(["omarchy-wired-vpn", "tailscale"]); vpnAgain.restart() }
              }
            }
          }
          Text { text: "click tailscale to bring it up or down"; color: win.role("muted"); font.family: win.font; font.pixelSize: 11 }
        }
      }

      Card {
        width: parent.width
        title: "where the hours went"
        tag: "[ node 06 ]"
        Column {
          width: parent.width
          spacing: 8
          Text {
            visible: win.topApps.length === 0
            text: "counting… (every 10 s, the focused app)"
            color: win.role("muted"); font.family: win.font; font.pixelSize: 13
          }
          Repeater {
            model: win.topApps
            delegate: Item {
              required property var modelData
              required property int index
              width: parent.width; height: 28
              Image {
                id: aIcon
                width: 20; height: 20; anchors.verticalCenter: parent.verticalCenter
                source: win.appIcon(modelData.app); sourceSize: Qt.size(40, 40); asynchronous: true
              }
              Text {
                anchors.left: aIcon.right; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter
                width: 150; elide: Text.ElideRight
                text: win.appName(modelData.app); color: win.role("text"); font.family: win.font; font.pixelSize: 13
              }
              Rectangle {
                x: 190; anchors.verticalCenter: parent.verticalCenter
                height: 12
                width: Math.max(4, 150 * modelData.s / Math.max(1, win.topApps[0].s))
                color: index === 0 ? win.role("rose") : win.role("highlight_high")
              }
              Text {
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                text: win.hm(modelData.s); color: win.role("subtle"); font.family: win.font; font.pixelSize: 13
              }
              HoverHandler { cursorShape: Qt.PointingHandCursor }
              TapHandler {
                onTapped: {
                  var e = DesktopEntries.heuristicLookup(modelData.app)
                  if (e) { e.execute(); win.close() }
                }
              }
            }
          }
        }
      }
    }
  }
  Timer { id: vpnAgain; interval: 2500; onTriggered: if (!vpnProbe.running) vpnProbe.running = true }

  // ── ASCII-глобус: ортографическая проекция маски суши, медленное вращение; при подключении — поворот к точке ──
  component Globe: Canvas {
    id: g
    property bool running: false
    property var target: null
    property real lon0: 0
    property real lat0: 15
    property real phase: 0
    readonly property int cols: 44
    readonly property int rows: 22
    readonly property var land: Land.grid()
    width: cols * 9; height: rows * 16
    renderTarget: Canvas.Image
    Timer {
      interval: 120; repeat: true; running: g.running
      onTriggered: {
        if (g.target && g.target.lon !== undefined && g.target.lon !== null) {
          var d = ((g.target.lon - g.lon0 + 540) % 360) - 180
          g.lon0 += d * 0.12
          g.lat0 += ((g.target.lat || 0) * 0.6 - g.lat0) * 0.12
        } else {
          g.lon0 = (g.lon0 + 0.8) % 360
          g.lat0 += (15 - g.lat0) * 0.05
        }
        g.phase = (g.phase + 1) % 1000
        g.requestPaint()
      }
    }
    onPaint: {
      var c = getContext("2d")
      c.reset()
      c.font = "14px '" + win.font + "'"
      c.textBaseline = "top"
      var R = 1.0, rad = Math.PI / 180
      var sl = Math.sin(lat0 * rad), cl = Math.cos(lat0 * rad)
      var land = win.role("foam"), sea = win.role("highlight_med"), edge = win.role("muted")
      var hasT = target && target.lat !== undefined && target.lat !== null
      for (var y = 0; y < rows; y++) {
        for (var x = 0; x < cols; x++) {
          // клетка 9×16 → круг: нормируем так, чтобы глобус был круглым
          var px = ((x + 0.5) / cols * 2 - 1), py = -((y + 0.5) / rows * 2 - 1)
          var rr = px * px + py * py
          if (rr > 1) continue
          var pz = Math.sqrt(1 - rr)
          // обратный поворот: точка на сфере → широта / долгота
          var lat = Math.asin(py * cl + pz * sl)
          var lon = lon0 * rad + Math.atan2(px, pz * cl - py * sl)
          var la = Math.round(90 - lat / rad), lo = Math.round(((lon / rad + 540) % 360))
          var row = g.land[Math.max(0, Math.min(179, la))]
          var isLand = row && row[lo % 360] === 1
          var light = pz
          var ch, col
          if (isLand) { ch = light > 0.75 ? "@" : light > 0.5 ? "%" : light > 0.25 ? "#" : "*"; col = land }
          else { ch = rr > 0.92 ? ":" : ((x + y + Math.floor(phase / 4)) % 7 === 0 ? "." : " "); col = rr > 0.92 ? edge : sea }
          if (hasT) {
            var tl = target.lat * rad, tn = target.lon * rad
            if (Math.abs(lat - tl) < 3.5 * rad && Math.abs(((lon - tn) / rad + 540) % 360 - 180) < 4) { ch = (phase % 6 < 3) ? "◆" : "◇"; col = win.role("love") }
          }
          if (ch === " ") continue
          c.fillStyle = col
          c.fillText(ch, x * 9, y * 16)
        }
      }
    }
  }
}
