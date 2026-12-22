import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Звуки активности HEX (по умолчанию выключены, команда :sound): события стола, трафик, клавиши. Звучит omarchy-hex-sound —
// он сам синтезирует щелчки; сюда — только режим, громкость и имена событий, по строке на его ввод.
Scope {
  id: root
  HxPal { id: pal }
  readonly property bool on: pal.ok && pal.sound !== "off"
  function play(name) { if (proc.running) proc.write(name + "\n") }
  function tune() { play("mode " + pal.sound); play("vol " + pal.soundVolume) }
  Connections {
    target: pal
    function onSoundChanged() { root.tune() }
    function onSoundVolumeChanged() { root.tune(); root.play("ok") }
  }
  Connections {
    target: Hyprland
    enabled: root.on
    function onRawEvent(e) {
      if (e.name === "openwindow") root.play("open")
      else if (e.name === "closewindow") root.play("close")
      else if (e.name === "workspace") root.play("ws")
    }
  }
  Process {
    id: proc
    running: root.on
    stdinEnabled: true
    command: [Quickshell.env("HOME") + "/.local/bin/omarchy-hex-sound"]
    onStarted: { root.tune(); root.play("ok") }
  }
}
