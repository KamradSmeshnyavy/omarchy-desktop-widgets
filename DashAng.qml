import QtQuick
import Quickshell
import Quickshell.Wayland

// Дашборд райса AngelOS (порт angelOS by MixaDoDs, MIT) — его «стрим», как на его скриншоте: окно LIVE с его
// fastfetch (эмблема в «вебкамере», показания — чатом) и рядом его clock.exe, sysmon.exe, music.exe. Рисует его же
// код (адаптер modules/desktop/AngDash.qml в ~/.local/share/omarchy-angelos/shell). Открывается dashboardOpen, когда
// dashStyle — angelos; Esc / клик мимо — закрыть. Появляется рывком, как его окна.
PanelWindow {
  id: win
  required property var host
  readonly property bool on: host.dashboardOpen && String(host.value("dashStyle")) === "angelos"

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
    if (on) { closing.stop(); opening.restart() }
    else { opening.stop(); closing.restart() }
  }
  SequentialAnimation {
    id: opening
    NumberAnimation { target: win; property: "t"; to: 0.5; duration: 1 } PauseAnimation { duration: 60 }
    NumberAnimation { target: win; property: "t"; to: 1; duration: 1 }
  }
  NumberAnimation { id: closing; target: win; property: "t"; to: 0; duration: 100 }
  function close() { host.dashboardOpen = false }

  Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.45 * win.t) }
  MouseArea { anchors.fill: parent; onClicked: win.close() }

  Item {
    anchors.fill: parent
    opacity: win.t
    focus: win.on
    Keys.onPressed: function(e) { if (e.key === Qt.Key_Escape) { win.close(); e.accepted = true } }
    Loader {
      id: dash
      anchors.centerIn: parent
      active: win.visible || win.on
      source: "file://" + Quickshell.env("HOME") + "/.local/share/omarchy-angelos/shell/modules/desktop/AngDash.qml"
      Binding { target: dash.item; property: "open"; value: win.on; when: !!dash.item }
      Binding { target: dash.item; property: "screenName"; value: win.screen ? win.screen.name : ""; when: !!dash.item }
      MouseArea { anchors.fill: parent; z: -1 }
    }
  }
}
