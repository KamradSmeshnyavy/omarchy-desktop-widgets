import QtQuick
import QtQuick.Effects
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import Quickshell.Widgets

// Нижняя панель райса Mono (по мотивам agridyne/dotfiles-dt — его вторая панель KDE, облик с его видео на r/unixporn):
// прозрачная полоса 30 px, на ней тёмные пилюли #1e1e20 высотой 22 px со скруглением 5, как вверху. Слева — рабочие
// столы (номера; текущий — белый с чертой, занятые — светлее пустых); по центру — окна текущего стола (выбранное — с
// чертой снизу); справа — индикаторы Omarchy (не беспокоить, не засыпать, запись экрана — по файлам состояния, без
// опроса), монохромный трей со звуком, Bluetooth и Wi-Fi, корзина и настройки (Super+Alt+I). Окно занимает место
// у нижнего края. Только у райса Mono или monoDock: true.
Scope {
  id: root
  required property var host
  readonly property bool on: host.value("monoDock") === true || (host.value("monoDock") !== false && host.rice === "mono")
  readonly property int pillH: 22
  readonly property string font: "JetBrainsMono Nerd Font"

  function clsOf(t) { var o = t && t.lastIpcObject; return String(o && (o["class"] || o.initialClass) || (t && t.wayland && t.wayland.appId) || "").toLowerCase() }
  // рабочие столы: существующие (с окнами или текущий) по номеру, без спецстолов
  readonly property var spaces: Hyprland.workspaces.values.filter(function(w) { return w.id > 0 })
    .map(function(w) { return { id: w.id, name: String(w.name || w.id), active: Hyprland.focusedWorkspace && w.id === Hyprland.focusedWorkspace.id,
                                busy: Hyprland.toplevels.values.some(function(t) { return t.workspace && t.workspace.id === w.id }) } })
    .sort(function(x, y) { return x.id - y.id })

  // индикаторы Omarchy — по файлам состояния (слежение, без опроса)
  readonly property string home: Quickshell.env("HOME")
  property bool dnd: false
  FileView {
    path: root.home + "/.local/state/omarchy/notifications.json"
    watchChanges: root.on
    printErrors: false
    onLoaded: { try { root.dnd = JSON.parse(text() || "{}").dnd === true } catch (e) { root.dnd = false } }
    onFileChanged: reload()
  }
  FolderListModel { id: awakeDir; folder: "file://" + root.home + "/.local/state/omarchy/indicators"; nameFilters: ["stay-awake"]; showDirs: false }
  FolderListModel { id: recDir; folder: "file://" + (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"); nameFilters: ["omarchy-screenrecord-pid"]; showDirs: false }
  readonly property bool awake: awakeDir.count > 0
  readonly property bool recording: recDir.count > 0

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
      property bool dim: false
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
      Text { visible: b.glyph !== ""; anchors.centerIn: parent; text: b.glyph; color: b.dim ? "#5c5c5e" : "#ececed"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 14 }
      Rectangle { visible: b.mark; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 3; width: 10; height: 2; radius: 1; color: "#ececed" }
      HoverHandler { id: bh; cursorShape: Qt.PointingHandCursor }
      MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: function(m) { b.hit(m.button) } }
    }

    // слева: рабочие столы
    Pill {
      id: left
      x: 6; anchors.verticalCenter: parent.verticalCenter
      width: wsRow.implicitWidth + 8
      Row {
        id: wsRow
        anchors.centerIn: parent
        Repeater {
          model: root.spaces
          Item {
            required property var modelData
            width: 22; height: 22
            Rectangle { anchors.fill: parent; anchors.margins: 1; radius: 4; color: wh.hovered ? Qt.rgba(1, 1, 1, 0.1) : "transparent" }
            Text {
              anchors.centerIn: parent
              text: modelData.name
              color: modelData.active ? "#ffffff" : modelData.busy ? "#a8a8aa" : "#5c5c5e"
              font.family: root.font; font.pixelSize: 12; font.bold: modelData.active
            }
            Rectangle { visible: modelData.active; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 3; width: 10; height: 2; radius: 1; color: "#ececed" }
            HoverHandler { id: wh; cursorShape: Qt.PointingHandCursor }
            MouseArea { anchors.fill: parent; onClicked: root.run(["hyprctl", "eval", "hl.dispatch(hl.dsp.focus({ workspace = '" + modelData.id + "' }))"]) }
          }
        }
      }
      WheelHandler { onWheel: function(e) { root.run(["hyprctl", "eval", "hl.dispatch(hl.dsp.focus({ workspace = '" + (e.angleDelta.y > 0 ? "e-1" : "e+1") + "' }))"]) } }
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
      // индикаторы Omarchy: включённый — белый, выключенный — тусклый; запись экрана — только пока идёт
      Pill {
        width: indRow.implicitWidth + 8
        Row {
          id: indRow
          anchors.centerIn: parent
          Btn { visible: root.recording; glyph: String.fromCodePoint(0xf044a); onHit: root.run(["omarchy-capture-screenrecording", "--stop-recording"]) }
          Btn { glyph: String.fromCodePoint(0xf009b); dim: !root.dnd; onHit: root.run(["omarchy-toggle-notification-silencing"]) }
          Btn { glyph: String.fromCodePoint(0xf0176); dim: !root.awake; onHit: root.run(["omarchy-toggle-idle"]) }
        }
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
