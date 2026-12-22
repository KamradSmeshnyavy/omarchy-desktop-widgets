import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Звуки активности HEX (по умолчанию выключены, команда :sound): события стола, трафик, клавиши. Звучит omarchy-hex-sound —
// он сам синтезирует щелчки; сюда — только режим, громкость и имена событий, по строке на его ввод.
Scope {
  id: root
  HxPal { id: pal }
  readonly property bool on: pal.ok && pal.activity !== "off"
  property bool packed: false
  FileView {
    path: Quickshell.env("HOME") + "/.config/omarchy/sounds.json"
    watchChanges: true; printErrors: false
    onFileChanged: reload()
    onLoaded: { try { var s = JSON.parse(text()); root.packed = s.sounds !== false && s.windowSounds === true } catch (e) { root.packed = false } }
  }
  function play(name) { if (proc.running) proc.write(name + "\n") }
  function tune() { play("mode " + pal.activity); play("vol " + pal.activityVolume) }
  Connections {
    target: pal
    function onActivityChanged() { root.tune() }
    function onActivityVolumeChanged() { root.tune(); root.play("ok") }
  }
  Connections {
    target: Hyprland
    // включены «события окон» обычного пакета (Customizer → Звуки) — не звучать вдвоём
    enabled: root.on && !root.packed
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
