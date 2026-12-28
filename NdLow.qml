import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.UPower

// Серый экран при низком заряде в райсе Nodes: шейдер экрана shaders/ndgrey.frag (без времени — лишних кадров не рисует).
// Свой шейдер, выбранный в Customizer, не трогает: включается, только когда никакого нет, и снимает только себя.
Scope {
  id: root
  required property var host
  readonly property var bat: UPower.displayDevice
  readonly property bool low: bat !== null && bat.isLaptopBattery && UPower.onBattery && bat.percentage > 0
    && bat.percentage * 100 < (Number(host.value("ndGreyAt")) || 15)
  readonly property bool want: host.flag("ndGrey") && low
  readonly property string file: String(Qt.resolvedUrl("shaders/ndgrey.frag")).replace("file://", "")
  onWantChanged: set(want)
  Component.onCompleted: set(want)
  Component.onDestruction: set(false)
  function set(on) {
    Quickshell.execDetached(["bash", "-c",
      "now=$(hyprctl getoption decoration:screen_shader -j | jq -r .str); [[ $now == '[[EMPTY]]' ]] && now=; " +
      "if [[ $2 == on && -z $now ]]; then new=$1; elif [[ $2 == off && $now == \"$1\" ]]; then new=; else exit 0; fi; " +
      "hyprctl eval \"hl.config({ decoration = { screen_shader = \\\"$new\\\" } })\" >/dev/null", "nd-grey", file, on ? "on" : "off"])
  }
  // перечитанный конфиг сбрасывает шейдер
  Timer { id: again; interval: 700; onTriggered: root.set(true) }
  Connections { target: Hyprland; enabled: root.want; function onRawEvent(e) { if (e.name === "configreloaded") again.restart() } }
}
