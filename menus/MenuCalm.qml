import QtQuick
import ".." as Parts

// Спокойный вид меню Super+M для HEX (look.variant "minimal"): слева разделы со значком и состоянием, справа настройки
// выбранного — переключатели, шкалы, значения. Модули, клавиши и команды — у MenuHx (m): набранная команда появляется
// внизу, только пока её печатают; ответ на неё висит там же.
Rectangle {
  id: v
  required property var m
  required property var pal
  readonly property alias body: sbody
  readonly property color soft: pal.mix(pal.dim, pal.fg, 0.35)
  readonly property color litFill: pal.alpha(pal.line, 0.8)
  readonly property int rh: 34
  readonly property var face: ({
    wifi: ["󰤨", "Wi-Fi"], bt: ["󰂯", "Bluetooth"], vpn: ["󰦝", "VPN"], audio: ["󰕾", "Sound"], display: ["󰃟", "Display"], hex: ["󰋙", "Look"],
    alerts: ["󰂚", "Notifications"], clock: ["󰥔", "Timer"], tray: ["󰇙", "Background"], power: ["󰐥", "Power"] })
  readonly property var words: ({ EXIT: "Exit point", TAILSCALE: "Tailscale", V2RAYN: "v2rayN", BRIGHTNESS: "Brightness", NIGHT: "Night light", READING: "Reading mode",
    PROFILE: "Profile", DECODE: "Decode effect", ACTIVITY: "Activity sounds", ACTVOLUME: "Their volume", WALL: "Live wallpaper", MASK: "Hide addresses",
    DND: "Do not disturb", LOG: "Recent on screen", RECENT: "", TIMER: "Timer", ALARM: "Alarm", DASHBOARD: "Dashboard", ITEMS: "", BATTERY: "Battery",
    POLICY: "Power profile", AWAKE: "Never sleep", LOCK: "Lock the screen", POWERMENU: "Power menu" })
  component T: Text {
    color: v.pal.fg
    font.family: v.pal.font; font.pixelSize: 13
    textFormat: Text.PlainText; elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
    height: v.rh
  }
  anchors.centerIn: parent
  width: Math.min(parent.width - 40, 780); height: Math.min(parent.height - 60, 470)
  radius: 10
  color: pal.alpha(pal.bg, 0.97)
  border { width: 1; color: pal.line }
  opacity: m.k
  MouseArea { anchors.fill: parent; onWheel: {} }

  Column {
    id: tree
    property bool kbdNav: false
    x: 14; y: 18; width: 252; spacing: 4
    Repeater {
      model: v.m.mods.length
      Rectangle {
        id: node
        required property int index
        readonly property var d: v.m.mods[index]
        readonly property bool lit: index === v.m.sel
        width: tree.width; height: v.rh; radius: 6
        color: lit ? (v.m.page === "" ? v.litFill : v.pal.panel) : nh.hovered ? v.pal.panel : "transparent"
        T { x: 12; text: v.face[node.d.id][0]; font.pixelSize: 15; color: node.lit ? v.pal.accent : v.soft }
        T { x: 40; text: v.face[node.d.id][1]; color: node.lit ? v.pal.bright : v.pal.fg }
        T { anchors { right: parent.right; rightMargin: 12 } width: Math.min(implicitWidth, 98); text: node.d.value; font.pixelSize: 12; color: node.d.bad ? v.pal.alert : v.pal.dim }
        HoverHandler { id: nh; cursorShape: Qt.PointingHandCursor }
        MouseArea { anchors.fill: parent; onClicked: v.m.use(node.index) }
      }
    }
  }
  Rectangle { x: 280; y: 18; width: 1; height: parent.height - 36; color: v.pal.line }

  Item {
    id: pane
    property bool kbdNav: v.m.page !== ""
    x: 300; y: 18; width: parent.width - x - 18; height: parent.height - 36 - (say.visible ? say.height + 8 : 0)
    clip: true
    SectionBody {
      id: sbody
      visible: !!v.m.cur.sec
      anchors.fill: parent
      md: v.m.md; page: v.m.open && v.m.cur.sec ? v.m.cur.sec : ""
      ink: v.pal.fg; dim: v.pal.dim; line: v.pal.line; hoverFill: v.pal.panel; litFill: v.pal.panel; litInk: v.pal.accent; barFill: v.pal.accent; field: v.pal.panel
      radius: 6; font: v.pal.font; size: 13; rowH: v.rh
    }
    Column {
      visible: !v.m.cur.sec
      width: parent.width; spacing: 4
      Repeater {
        model: v.m.rows.length
        Rectangle {
          id: opt
          required property int index
          readonly property var r: v.m.rows[index] || ({ n: "", v: "", d: "" })
          readonly property bool lit: v.m.page !== "" && index === v.m.row && !r.dead
          readonly property bool isFlag: r.on !== undefined && (r.v === "true" || r.v === "false")
          readonly property bool isGauge: r.num !== undefined && r.num >= 0
          readonly property string word: v.words[r.n] !== undefined ? v.words[r.n] : r.n
          // без названия (программы, уведомления) строка — само значение и пояснение
          readonly property bool bare: word === ""
          width: pane.width; height: v.rh; radius: 6
          color: lit ? v.litFill : oh.hovered && !r.dead ? v.pal.panel : "transparent"
          T { id: nm; x: 12; width: opt.bare ? parent.width - 24 : 170; text: opt.bare ? opt.r.v + (opt.r.dead ? "   " + opt.r.d : "") : opt.word; color: opt.lit ? v.pal.bright : opt.r.dead && opt.bare ? v.soft : v.pal.fg }
          Parts.HxSwitch { visible: opt.isFlag; pal: v.pal; on: !!opt.r.on; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } }
          Parts.HxMeter {
            visible: opt.isGauge; pal: v.pal; value: opt.isGauge ? opt.r.num : 0; live: !opt.r.dead
            width: 150; anchors { right: parent.right; rightMargin: 62; verticalCenter: parent.verticalCenter }
          }
          T { visible: !opt.isFlag && !opt.bare; anchors { right: parent.right; rightMargin: 12 }
            width: Math.min(implicitWidth, parent.width - 190); color: opt.r.dead ? v.pal.dim : v.soft
            text: opt.isGauge ? Math.round(opt.r.num * 100) + "%" : opt.r.v === "open" || opt.r.v === "run" ? "›" : opt.r.v }
          HoverHandler { id: oh; enabled: !opt.r.dead; cursorShape: Qt.PointingHandCursor }
          MouseArea {
            anchors.fill: parent; enabled: !opt.r.dead
            function pull(x) { if (opt.isGauge && opt.r.put) opt.r.put(Math.max(0, Math.min(1, (x - (width - 212)) / 150))) }
            onPressed: e => { v.m.page = v.m.cur.id; v.m.row = opt.index; if (opt.isGauge && e.x > width - 220) pull(e.x) }
            onPositionChanged: e => { if (pressed && opt.isGauge) pull(e.x) }
            onClicked: if (!opt.isGauge) v.m.act(opt.r)
            onWheel: w => { if (opt.r.adj) opt.r.adj(w.angleDelta.y > 0 ? 1 : -1) }
          }
        }
      }
      T { visible: v.m.rows.length === 0; x: 12; text: "Nothing here"; color: v.pal.dim }
    }
  }

  // команда и ответ
  Rectangle {
    id: say
    readonly property var last: v.m.log.length ? v.m.log[v.m.log.length - 1] : null
    visible: v.m.line !== "" || !!last
    x: 294; width: parent.width - x - 14; height: 32; radius: 6
    anchors { bottom: parent.bottom; bottomMargin: 14 }
    color: v.pal.panel
    Row {
      x: 12; visible: v.m.line !== ""
      T { height: 32; text: v.m.line; color: v.pal.bright }
      Rectangle { width: 2; height: 16; y: 8; color: v.pal.accent }
      T { height: 32; text: v.m.ghost; color: v.pal.dim }
    }
    T { x: 12; height: 32; width: parent.width - 24; visible: v.m.line === ""; text: say.last ? say.last[1] : ""; color: say.last && say.last[0] === "-" ? v.pal.alert : v.soft }
  }
}
