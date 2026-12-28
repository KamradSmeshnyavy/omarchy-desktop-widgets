import QtQuick
import Quickshell
import Quickshell.Io

// Звуки Nodes внутри его окон: tick — шаг по строкам и плиткам, toggle — нажатие, menu и close — центр открыт и закрыт.
// Звучат, только если в Customizer → Звуки включены звуки и выбран пакет nodes или nodes-video; проигрывает общий omarchy-sound.
Item {
  id: root
  visible: false
  property bool wanted: true
  property bool packed: false
  property real last: 0
  function play(name) {
    var now = Date.now()
    if (!wanted || !packed || (name === "tick" && now - last < 70)) return
    last = now
    Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/omarchy-sound", name])
  }
  FileView {
    path: Quickshell.env("HOME") + "/.config/omarchy/sounds.json"
    watchChanges: true; printErrors: false
    onFileChanged: reload()
    onLoaded: { try { var s = JSON.parse(text()); root.packed = s.sounds !== false && /^nodes(-|$)/.test(String(s.soundPack)) } catch (e) { root.packed = false } }
  }
}
