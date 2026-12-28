import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Меню выключения Nodes — страница центра: «nd cross power», клавиша меню выключения и плитка «Выход» в системе. На месте часов —
// что выбрано, от неё линии к действиям. ← → или цифры — выбрать, Enter — сделать; выход, перезагрузка и выключение ждут второго
// нажатия три секунды (деления гаснут). Команды — те же, что в меню системы Omarchy.
Item {
  id: root
  required property var cross
  required property bool live
  readonly property var pal: cross.pal
  property string query: ""
  property int at: 0
  readonly property string focusId: "act:" + at
  property string armed: ""
  property real fuse: 0               // 1 → 0, пока ждём второго нажатия
  NumberAnimation { id: burn; target: root; property: "fuse"; from: 1; to: 0; duration: 3000; onFinished: root.armed = "" }
  function calm() { burn.stop(); armed = ""; fuse = 0 }
  property bool sleeps: true
  property bool deep: false
  readonly property int windows: Hyprland.toplevels.values.length
  Process {
    id: probe
    command: ["bash", "-c", "omarchy-toggle-enabled suspend-off >/dev/null 2>&1 && echo nosuspend; omarchy-hibernation-available >/dev/null 2>&1 && echo hibernate; true"]
    stdout: StdioCollector { onStreamFinished: { root.sleeps = text.indexOf("nosuspend") === -1; root.deep = text.indexOf("hibernate") !== -1 } }
  }
  readonly property var acts: {
    var tr = pal.tr, open = windows > 0 ? pal.count(windows, ["window is open", "windows are open"], ["окно открыто", "окна открыты", "окон открыто"]) : tr("No open windows", "Открытых окон нет")
    var out = [{ id: "lock", t: tr("LOCK", "ЗАМОК"), n: tr("Lock", "Замок"), s: tr("The screen locks, programs keep running", "Экран закроется, программы продолжат работать"), run: "omarchy-system-lock" }]
    if (sleeps) out.push({ id: "suspend", t: tr("SLEEP", "СОН"), n: tr("Sleep", "Сон"), s: tr("Everything stays open, the laptop sleeps", "Всё останется открытым, ноутбук уснёт"), run: "systemctl suspend" })
    if (deep) out.push({ id: "hibernate", t: tr("HIBERNATE", "ГИБЕРНАЦИЯ"), n: tr("Hibernate", "Гибернация"), s: tr("Memory goes to the disk, power goes off", "Память уйдёт на диск, питание выключится"), run: "systemctl hibernate" })
    out.push({ id: "logout", t: tr("LOG OUT", "ВЫХОД"), n: tr("Log out", "Выход"), s: open, twice: true, run: "omarchy-system logout" })
    out.push({ id: "reboot", t: tr("REBOOT", "РЕСТАРТ"), n: tr("Reboot", "Рестарт"), s: open, twice: true, run: "omarchy-system reboot" })
    out.push({ id: "shutdown", t: tr("POWER OFF", "ВЫКЛЮЧИТЬ"), n: tr("Power off", "Выключить"), s: open, twice: true, run: "omarchy-system shutdown" })
    return out
  }
  readonly property var now: acts[at] || acts[0]
  function begin(text) { at = 0; calm(); if (!probe.running) probe.running = true }
  onLiveChanged: if (!live) calm()
  function pick(i) { if (i < 0 || i >= acts.length || i === at) return; at = i; calm() }
  function go(i) {
    pick(i)
    var a = now
    if (a.twice && armed !== a.id) { armed = a.id; burn.restart(); return }
    calm(); cross.close()
    Quickshell.execDetached(["bash", "-c", a.run])
  }
  function key(e) {
    if (e.modifiers & (Qt.ControlModifier | Qt.AltModifier)) return false
    var to = cross.letters[e.key]
    if (e.key === Qt.Key_Left || e.key === Qt.Key_Backtab || to === "left") pick((at + acts.length - 1) % acts.length)
    else if (e.key === Qt.Key_Right || e.key === Qt.Key_Tab || to === "right") pick((at + 1) % acts.length)
    else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_9) pick(e.key - Qt.Key_1)
    else if (e.isAutoRepeat && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) return true     // зажатый Enter — не второе нажатие
    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) go(at)
    else if (e.key === Qt.Key_Escape && armed !== "") calm()
    else return false
    return true
  }
  function wheel(d) { pick(Math.max(0, Math.min(acts.length - 1, at - d))) }
  function sway(slot) { return 0 }
  function over(p) { return Math.abs(p.x) <= Math.max(210, wide / 2) && p.y >= -135 && p.y <= 184 }
  readonly property int step: 134
  readonly property real wide: acts.length * step - 14
  function slot(i) { return -wide / 2 + i * step }
  readonly property var cells: acts.map((a, i) => ({ id: "act:" + i, x: slot(i), y: 60, w: step - 14, h: 124, pad: 5, hover: () => root.pick(i), act: () => root.go(i) }))

  property real r: live ? 1 : 0
  Behavior on r { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

  // ── линии: от плашки к действиям, к выбранному — оранжевая ──
  readonly property real grow: Math.max(0, r * 2 - 1)
  component Wire: Rectangle { color: root.pal.line; opacity: root.grow }
  Wire { x: -1; y: root.cross.u(15); width: 2; height: root.cross.u(22) }
  Wire { x: root.cross.u(root.slot(0) + 60); y: root.cross.u(37) - 1; width: root.cross.u((root.acts.length - 1) * root.step); height: 2 }
  Repeater { model: root.acts.length; Wire { required property int index; x: root.cross.u(root.slot(index) + 60) - 1; y: root.cross.u(37); width: 2; height: root.cross.u(23) } }
  Item {
    id: hot
    readonly property color ink: root.pal.accent
    property real to: root.slot(root.at) + 60
    Behavior on to { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    opacity: root.grow
    Rectangle { x: -1; y: root.cross.u(15); width: 2; height: root.cross.u(22); color: hot.ink }
    Rectangle { x: Math.min(0, root.cross.u(hot.to)) - 1; y: root.cross.u(37) - 1; width: Math.abs(root.cross.u(hot.to)) + 2; height: 2; color: hot.ink }
    Rectangle { x: root.cross.u(hot.to) - 1; y: root.cross.u(37); width: 2; height: root.cross.u(23); color: hot.ink }
  }

  NdBox {
    pal: root.pal; arm: root.cross.u(10); thick: 1
    x: root.pal.snap(root.cross.u(-210)); y: root.pal.snap(root.cross.u(-135)); width: root.cross.u(420); height: root.cross.u(150)
    NdT { cross: root.cross; tech: true; px: 18; cy: 20; size: 12; gap: 2; color: root.pal.sub; text: root.pal.tr("SESSION", "СЕАНС") }
    NdT { cross: root.cross; tech: true; edge: 402; cy: 20; size: 12; gap: 1; color: root.pal.sub; text: root.cross.st.uptime === "" ? "" : root.pal.ru ? root.cross.st.uptime.replace(/ days?/, " д").replace(/ hours?/, " ч").replace(/ minutes?/, " мин").replace(/ weeks?/, " нед").replace(/,/g, "") : root.cross.st.uptime }
    NdDots {
      anchors.horizontalCenter: parent.horizontalCenter; y: Math.round(root.cross.u(65) - height / 2); text: root.now.t
      readonly property real f: Math.min(1, 9 / Math.max(1, text.length))
      pitch: root.pal.snap(5.4 * f * root.cross.k); dot: Math.max(1.5, root.pal.snap(4.3 * f * root.cross.k)); advance: root.pal.snap(34 * f * root.cross.k)
      on: root.armed !== "" ? root.pal.accent : root.pal.ink
    }
    NdT { cross: root.cross; cx: 210; cy: 108; size: 13.5; w: 384; color: root.armed !== "" ? root.pal.ink : root.pal.sub; text: root.armed !== "" ? root.pal.tr("Enter again to confirm, Esc cancels", "Ещё раз Enter — подтвердить, Esc — отмена") : root.now.s }
    Repeater {
      model: 38
      Rectangle { required property int index; x: root.cross.u(20 + index * 10); y: root.cross.u(130); width: root.cross.u(7); height: Math.max(2, root.cross.u(4)); color: root.armed !== "" && index < root.fuse * 38 ? root.pal.accent : root.pal.line; opacity: root.now.twice ? 1 : 0.35 }
    }
  }
  Repeater {
    model: root.acts.length
    Rectangle {
      id: tile
      required property int index
      readonly property var d: root.acts[index] || ({ id: "", n: "" })
      readonly property bool on: root.at === index
      readonly property bool hot: on && root.armed !== ""
      x: root.cross.u(root.slot(index) * (0.55 + 0.45 * root.r) - (1 - root.r) * 27); y: root.cross.u(60 - 60 * (1 - root.r)); z: -1
      width: root.cross.u(120); height: root.cross.u(124); opacity: Math.min(1, root.r * 1.25)
      color: hot ? root.pal.accent : on ? root.pal.ink : root.pal.box
      Behavior on color { ColorAnimation { duration: 110 } }
      border { width: on ? 0 : 1; color: root.pal.line }
      NdBits { anchors.horizontalCenter: parent.horizontalCenter; y: root.cross.u(24); icon: tile.d.id; pitch: root.pal.snap(5.6 * root.cross.k); dot: root.pal.snap(4.4 * root.cross.k); on: tile.on ? root.pal.inv : root.pal.ink }
      NdT { cross: root.cross; cx: 60; cy: 99; size: 13; w: 110; font.weight: Font.Medium; text: tile.d.n; color: tile.on ? root.pal.inv : root.pal.ink }
      NdT { cross: root.cross; tech: true; px: 8; cy: 12; size: 10.5; text: String(tile.index + 1); color: tile.on ? root.pal.mix(root.pal.ink, root.pal.inv, 0.5) : root.pal.faint }
    }
  }
}
