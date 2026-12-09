import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import Quickshell.Widgets

// Нижняя панель райса Mono (по мотивам agridyne/dotfiles-dt — его вторая панель KDE, облик с его видео на r/unixporn):
// прозрачная полоса 30 px, на ней тёмные пилюли #1e1e20 высотой 22 px со скруглением 5, как вверху. Слева — меню
// приложений и закреплённые приложения Omarchy (dock.pinned в shell.json) обесцвеченными значками; по центру — окна
// текущего стола (выбранное — с чертой снизу); справа — спутник (связь: Wi-Fi в Super+M), трей со звуком, Bluetooth и
// Wi-Fi, корзина и настройки (Super+Alt+I). Окно занимает место у нижнего края. Только у райса Mono или monoDock: true.
Scope {
  id: root
  required property var host
  readonly property bool on: host.value("monoDock") === true || (host.value("monoDock") !== false && host.rice === "mono")
  readonly property int pillH: 22
  readonly property string font: "JetBrainsMono Nerd Font"

  property var pinned: []
  FileView {
    path: Quickshell.env("HOME") + "/.config/omarchy/shell.json"
    watchChanges: root.on
    printErrors: false
    onLoaded: { try { var d = JSON.parse(text() || "{}"); root.pinned = d.dock && Array.isArray(d.dock.pinned) ? d.dock.pinned : [] } catch (e) { root.pinned = [] } }
    onFileChanged: reload()
  }
  function clsOf(t) { var o = t && t.lastIpcObject; return String(o && (o["class"] || o.initialClass) || (t && t.wayland && t.wayland.appId) || "").toLowerCase() }
  function matches(cls, id, entry) {
    var a = String(id).toLowerCase().replace(/\.desktop$/, ""), e = entry ? String(entry.startupClass || entry.id || "").toLowerCase() : ""
    return cls !== "" && (cls === a || cls === e || a.indexOf(cls) !== -1 || cls.indexOf(a.split(".").pop()) !== -1)
  }
  readonly property var apps: pinned.map(function(id) {
    var e = DesktopEntries.byId(id) || DesktopEntries.heuristicLookup(id)
    var wins = Hyprland.toplevels.values.filter(function(t) { return root.matches(root.clsOf(t), id, e) })
    return { id: id, name: e ? e.name : id, icon: e ? String(e.icon || "") : "", run: wins.length > 0,
             addr: wins.length ? String(wins[0].lastIpcObject && wins[0].lastIpcObject.address || "") : "" }
  })
  // окна текущего стола
  readonly property var windows: Hyprland.toplevels.values.filter(function(t) {
    return t.workspace && Hyprland.focusedWorkspace && t.workspace.id === Hyprland.focusedWorkspace.id
  }).map(function(t) {
    var cls = root.clsOf(t), e = DesktopEntries.heuristicLookup(cls)
    return { icon: e ? String(e.icon || cls) : cls, addr: String(t.lastIpcObject && t.lastIpcObject.address || ""), active: t === Hyprland.activeToplevel }
  })
  function run(a) { Quickshell.execDetached(a) }

  PanelWindow {
    id: win
    visible: root.on
    screen: root.host.focusedScreen
    anchors { left: true; right: true; bottom: true }
    implicitHeight: 30
    exclusiveZone: 30
    color: "transparent"
    WlrLayershell.namespace: "omarchy-mono-dock"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    component Pill: Rectangle {
      height: 22; radius: 5
      color: Qt.rgba(0.115, 0.115, 0.122, 0.88)
    }
    // значок-кнопка: name — значок приложения (обесцвеченный) или glyph — символ Nerd Font
    component Btn: Item {
      id: b
      property string icon: ""
      property string glyph: ""
      property bool grey: true
      property bool mark: false
      signal hit(int button)
      width: 26; height: 22
      Rectangle { anchors.fill: parent; anchors.margins: 1; radius: 4; color: bh.hovered ? Qt.rgba(1, 1, 1, 0.1) : "transparent" }
      IconImage {
        visible: b.glyph === ""
        anchors.centerIn: parent
        implicitSize: 16
        asynchronous: false
        source: b.icon === "" ? "" : b.icon.indexOf("/") !== -1 || b.icon.indexOf("image:") === 0 ? b.icon : Quickshell.iconPath(b.icon, "application-x-executable")
        layer.enabled: b.grey
        layer.effect: MultiEffect { saturation: -1; brightness: 0.1 }
      }
      Text { visible: b.glyph !== ""; anchors.centerIn: parent; text: b.glyph; color: "#ececed"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 14 }
      Rectangle { visible: b.mark; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 3; width: 10; height: 2; radius: 1; color: "#ececed" }
      HoverHandler { id: bh; cursorShape: Qt.PointingHandCursor }
      MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: function(m) { b.hit(m.button) } }
    }

    // слева: меню и закреплённые
    Pill {
      id: left
      x: 6; anchors.verticalCenter: parent.verticalCenter
      width: leftRow.implicitWidth + 8
      Row {
        id: leftRow
        anchors.centerIn: parent
        Btn { glyph: String.fromCodePoint(0xf08c7); onHit: root.run(["omarchy-shell", "shell", "summon", "omarchy.menu", "{\"menu\":\"apps\",\"browse\":true}"]) }
        Repeater {
          model: root.apps
          Btn {
            required property var modelData
            icon: modelData.icon
            mark: modelData.run
            onHit: {
              if (modelData.run && modelData.addr) root.run(["hyprctl", "eval", "hl.dispatch(hl.dsp.focus({ window = 'address:" + modelData.addr + "' }))"])
              else root.run(["bash", "-c", "uwsm-app -- gtk-launch \"$1\"", "mono-dock", modelData.id])
            }
          }
        }
      }
    }

    // по центру: окна стола
    Pill {
      visible: root.windows.length > 0
      anchors.centerIn: parent
      width: winRow.implicitWidth + 8
      Row {
        id: winRow
        anchors.centerIn: parent
        Repeater {
          model: root.windows
          Btn {
            required property var modelData
            icon: modelData.icon
            grey: false
            mark: modelData.active
            onHit: root.run(["hyprctl", "eval", "hl.dispatch(hl.dsp.focus({ window = 'address:" + modelData.addr + "' }))"])
          }
        }
      }
    }

    // справа: спутник · трей · корзина и настройки
    Row {
      anchors.right: parent.right; anchors.rightMargin: 6
      anchors.verticalCenter: parent.verticalCenter
      spacing: 4
      Pill {
        width: 34
        Btn { anchors.centerIn: parent; glyph: String.fromCodePoint(0xf0471); onHit: root.run(["omarchy-shell", "widgets", "openSettingsSection", "wifi"]) }
      }
      Pill {
        width: trayRow.implicitWidth + 8
        Row {
          id: trayRow
          anchors.centerIn: parent
          Repeater {
            model: SystemTray.items.values
            Btn {
              id: ti
              required property var modelData
              icon: String(modelData.icon || "")
              grey: false
              onHit: function(button) {
                if (button === Qt.RightButton || ti.modelData.onlyMenu) {
                  if (ti.modelData.hasMenu) ti.modelData.display(win, ti.mapToItem(null, 0, 0).x, -4)
                } else ti.modelData.activate()
              }
            }
          }
          Btn { glyph: String.fromCodePoint(0xf057e); onHit: root.run(["omarchy-shell", "widgets", "openSettingsSection", "audio"]) }
          Btn { glyph: String.fromCodePoint(0xf00af); onHit: root.run(["omarchy-shell", "widgets", "openSettingsSection", "bt"]) }
          Btn { glyph: String.fromCodePoint(0xf05a9); onHit: root.run(["omarchy-shell", "widgets", "openSettingsSection", "wifi"]) }
          Btn { glyph: String.fromCodePoint(0xf005d); onHit: root.run(["omarchy-shell", "widgets", "toggleSettings"]) }
        }
      }
      Pill {
        width: 60
        Row {
          anchors.centerIn: parent
          Btn { glyph: String.fromCodePoint(0xf0a7a); onHit: root.run(["bash", "-c", "uwsm-app -- nautilus trash:///"]) }
          Btn { glyph: String.fromCodePoint(0xf0493); onHit: root.run(["omarchy-shell", "widgets", "togglePrefs"]) }
        }
      }
    }
  }
}
