import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import Quickshell.Widgets

// Нижняя панель райса Mono (по мотивам agridyne/dotfiles-dt — его вторая панель KDE в пресете Panel Colorizer
// «Main Blur»): серые полупрозрачные острова со стальными полосами сверху и снизу. Слева — меню приложений и закреплённые
// приложения Omarchy (dock.pinned в shell.json) обесцвеченными значками (у него монохромный набор значков), запущенное —
// с чертой снизу; посередине — светлая заливка; справа — трей, корзина и панель настроек (Super+Alt+I).
// Окно занимает место у нижнего края (окна не залезают под него). Только у райса Mono или при monoDock: true.
Scope {
  id: root
  required property var host
  readonly property bool on: host.value("monoDock") === true || (host.value("monoDock") !== false && host.rice === "mono")
  readonly property int across: 38
  readonly property color edge: "#1f4163"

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
  function run(a) { Quickshell.execDetached(a) }

  PanelWindow {
    id: win
    visible: root.on
    screen: root.host.focusedScreen
    anchors { left: true; right: true; bottom: true }
    implicitHeight: root.across + 10
    exclusiveZone: root.across + 6
    color: "transparent"
    WlrLayershell.namespace: "omarchy-mono-dock"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // остров: серая плитка и стальные полосы; light — светлая вставка
    component Island: Item {
      id: isl
      property bool light: false
      property bool hot: false
      property color edge: "#1f4163"
      height: 38
      Rectangle { width: parent.width; height: 3; color: isl.edge }
      Rectangle { y: parent.height - 3; width: parent.width; height: 3; color: isl.edge }
      Rectangle {
        y: 4; width: parent.width; height: parent.height - 8
        radius: isl.light ? 1 : 4
        color: isl.light ? "#bbbbbc" : Qt.rgba(0.42, 0.42, 0.43, isl.hot ? 0.95 : 0.82)
        Behavior on color { ColorAnimation { duration: 120 } }
      }
    }

    Row {
      id: left
      x: 8; y: 4
      spacing: 6
      // меню приложений
      Island {
        width: 44; hot: menuHov.hovered
        Text { anchors.centerIn: parent; text: String.fromCodePoint(0xf08c7); color: "#f4f4f5"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 18 }
        HoverHandler { id: menuHov; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: root.run(["omarchy-shell", "shell", "summon", "omarchy.menu", "{\"menu\":\"apps\",\"browse\":true}"]) }
      }
      Island { width: 10; light: true }
      Repeater {
        model: root.apps
        Island {
          id: app
          required property var modelData
          width: 44; hot: appHov.hovered
          IconImage {
            id: ico
            anchors.centerIn: parent
            implicitSize: 22
            asynchronous: false
            source: app.modelData.icon !== "" ? Quickshell.iconPath(app.modelData.icon, "application-x-executable") : ""
            layer.enabled: true
            layer.effect: MultiEffect { saturation: -1; brightness: 0.08 }
          }
          Rectangle {
            visible: app.modelData.run
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - 9; width: 12; height: 2; radius: 1; color: "#f4f4f5"
          }
          HoverHandler { id: appHov; cursorShape: Qt.PointingHandCursor }
          TapHandler {
            onTapped: {
              var m = app.modelData
              if (m.run && m.addr) root.run(["hyprctl", "eval", "hl.dispatch(hl.dsp.focus({ window = 'address:" + m.addr + "' }))"])
              else root.run(["bash", "-c", "uwsm-app -- gtk-launch \"$1\"", "mono-dock", m.id])
            }
          }
        }
      }
    }

    Row {
      id: right
      anchors.right: parent.right; anchors.rightMargin: 8
      y: 4
      spacing: 6
      Island { width: 10; light: true }
      // трей
      Island {
        width: trayRow.implicitWidth + 20
        visible: SystemTray.items.values.length > 0
        Row {
          id: trayRow
          anchors.centerIn: parent
          spacing: 12
          Repeater {
            model: SystemTray.items.values
            IconImage {
              id: ti
              required property var modelData
              implicitSize: 18
              asynchronous: false
              source: ti.modelData.icon
              layer.enabled: true
              layer.effect: MultiEffect { saturation: -1; brightness: 0.1 }
              MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: function(m) {
                  if (m.button === Qt.RightButton || ti.modelData.onlyMenu) {
                    if (ti.modelData.hasMenu) ti.modelData.display(win, ti.mapToItem(null, 0, 0).x, win.height - root.across - 6)
                  } else ti.modelData.activate()
                }
              }
            }
          }
        }
      }
      Island { width: 10; light: true }
      // корзина
      Island {
        width: 44; hot: trashHov.hovered
        Text { anchors.centerIn: parent; text: String.fromCodePoint(0xf0a7a); color: "#f4f4f5"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 17 }
        HoverHandler { id: trashHov; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: root.run(["bash", "-c", "uwsm-app -- nautilus trash:///"]) }
      }
      // настройки
      Island {
        width: 44; hot: setHov.hovered
        Text { anchors.centerIn: parent; text: String.fromCodePoint(0xf0493); color: "#f4f4f5"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 17 }
        HoverHandler { id: setHov; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: root.run(["omarchy-shell", "widgets", "togglePrefs"]) }
      }
    }

    // светлая заливка между группами
    Island {
      light: true
      x: left.x + left.width + 6
      y: 4
      width: Math.max(0, right.x - x - 6)
    }
  }
}
