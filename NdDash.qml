import QtQuick
import Quickshell
import Quickshell.Io

// Дашборд Nodes — страница центра: «nd cross dash» (Super+Alt+D). Часы посередине, от них линии: календарь и мировое время
// слева, погода и нагрузка справа, выбранный день сверху, заметки снизу. Панели выезжают от часов, как в центре.
// Стрелки ходят по всему, что можно нажать: дни (сверху — подробности дня, точка — в этот день есть заметка, Enter — открыть её
// или написать новую), погода и мировое время — настройки, нагрузка — btop. PgUp / PgDn — месяц, Home — сегодня. Печатать — лаунчер.
Item {
  id: root
  required property var cross
  required property bool live
  readonly property var pal: cross.pal
  readonly property var host: cross.host
  readonly property var plates: ({
    cal: { x: -656, y: -310, w: 420, h: 372, dx: -1, dy: 0 }, world: { x: -656, y: 88, w: 420, h: 222, dx: -1, dy: 0, late: true },
    sky: { x: 236, y: -310, w: 420, h: 372, dx: 1, dy: 0 }, load: { x: 236, y: 88, w: 420, h: 222, dx: 1, dy: 0, late: true },
    day: { x: -210, y: -310, w: 420, h: 209, dx: 0, dy: -1 }, notes: { x: -210, y: 101, w: 420, h: 209, dx: 0, dy: 1 }
  })
  function two(n) { return n < 10 ? "0" + n : String(n) }
  function iso(d) { return Qt.formatDate(d, "yyyy-MM-dd") }

  property string query: ""
  property string focusId: ""
  function begin(text) { month = 0; focusId = "d:" + clock.date.getDate(); zoneRead.running = true; notesRead.running = true }
  function sway(slot) { return 0 }
  function over(p) {
    if (Math.abs(p.x) <= 210 && Math.abs(p.y) <= 75) return true
    for (var n in plates) { var s = plates[n]; if (p.x >= s.x && p.x <= s.x + s.w && p.y >= s.y && p.y <= s.y + s.h) return true }
    return false
  }
  function wheel(d) { if (/^(d:|prev|next)/.test(focusId)) turn(-d) }

  SystemClock { id: clock; precision: SystemClock.Seconds; enabled: root.live }
  readonly property int minute: clock.hours * 60 + clock.minutes
  NdStat { id: stat; live: root.live }

  // ── календарь ──
  property int month: 0
  readonly property date today: new Date(clock.date.getFullYear(), clock.date.getMonth(), clock.date.getDate())
  readonly property date shown: new Date(today.getFullYear(), today.getMonth() + month, 1)
  readonly property int days: new Date(shown.getFullYear(), shown.getMonth() + 1, 0).getDate()
  readonly property int firstDay: pal.locale.firstDayOfWeek % 7
  readonly property int lead: (shown.getDay() - firstDay + 7) % 7
  readonly property int picked: { var m = /^d:(\d+)$/.exec(focusId); return m ? Math.min(days, Number(m[1])) : 0 }
  readonly property date day: picked ? new Date(shown.getFullYear(), shown.getMonth(), picked) : today
  readonly property int apart: Math.round((day - today) / 86400000)
  function turn(d) { month += d; if (picked) focusId = "d:" + Math.min(picked, new Date(shown.getFullYear(), shown.getMonth() + 1, 0).getDate()) }
  function week(d) { var t = new Date(d.getFullYear(), d.getMonth(), d.getDate() + 4 - (d.getDay() || 7)), y = new Date(t.getFullYear(), 0, 1); return Math.ceil(((t - y) / 86400000 + 1) / 7) }
  readonly property int nth: Math.round((day - new Date(day.getFullYear(), 0, 1)) / 86400000) + 1
  readonly property int whole: Math.round((new Date(day.getFullYear() + 1, 0, 1) - new Date(day.getFullYear(), 0, 1)) / 86400000)

  // ── заметки ──
  property var notes: []
  readonly property var noted: { var o = {}; notes.forEach(n => { if (!o[n.day]) o[n.day] = n }); return o }
  readonly property var recent: notes.slice(0, 3)
  Process {
    id: notesRead
    command: [String(Qt.resolvedUrl("nodes/notes.py")).replace("file://", ""), "list", String(root.host.value("ndNotes") || "")]
    stdout: StdioCollector { onStreamFinished: { try { root.notes = JSON.parse(text) } catch (e) { root.notes = [] } } }
  }
  function open(n) { cross.close(); Quickshell.execDetached(["omarchy-launch-editor", n.path]) }

  // ── города ──
  property var zones: []
  readonly property string cities: String(host.value("ndZones") || "")
  onCitiesChanged: if (live) zoneRead.running = true
  Process {
    id: zoneRead
    command: [String(Qt.resolvedUrl("nodes/zones.py")).replace("file://", "")].concat(root.cities.split(/[\s,]+/).filter(x => x !== ""))
    stdout: StdioCollector { onStreamFinished: { try { root.zones = JSON.parse(text).slice(0, 4) } catch (e) { root.zones = [] } } }
  }

  // ── погода ──
  readonly property var w: host.weather && host.weather.error === undefined ? host.weather : null
  readonly property string deg: String(host.value("weatherUnits")) === "fahrenheit" ? "°F" : "°"
  function sky(c) {
    var t = [[[0], "sun", "Clear", "Ясно"], [[1, 2], "part", "Partly cloudy", "Переменная облачность"], [[3], "cloud", "Overcast", "Пасмурно"], [[45, 48], "fog", "Fog", "Туман"], [[51, 53, 55, 56, 57], "rain", "Drizzle", "Морось"],
      [[61, 63, 65, 66, 67, 80, 81, 82], "rain", "Rain", "Дождь"], [[71, 73, 75, 77, 85, 86], "snow", "Snow", "Снег"], [[95, 96, 99], "storm", "Thunderstorm", "Гроза"]]
    var r = t.find(x => x[0].indexOf(c) !== -1); return r ? { icon: r[1], t: pal.tr(r[2], r[3]) } : { icon: "cloud", t: "" }
  }
  readonly property var ahead: w && w.days ? w.days.slice(1, 7) : []
  readonly property real coldest: ahead.reduce((m, d) => Math.min(m, d.min), 99)
  readonly property real hottest: Math.max(coldest + 1, ahead.reduce((m, d) => Math.max(m, d.max), -99))

  // ── на что встать ──
  readonly property var cells: {
    var out = [{ id: "clock", x: -210, y: -75, w: 420, h: 150, pad: 4, act: () => cross.toClock() }], c = plates.cal
    out.push({ id: "prev", x: c.x + 326, y: c.y + 14, w: 32, h: 26, pad: 3, act: () => turn(-1) }, { id: "next", x: c.x + 370, y: c.y + 14, w: 32, h: 26, pad: 3, act: () => turn(1) })
    for (let i = 1; i <= days; i++) {
      var n = i - 1 + lead
      out.push({ id: "d:" + i, x: c.x + 18 + (n % 7) * 55 + 4, y: c.y + 80 + Math.floor(n / 7) * 46, w: 46, h: 38, pad: 1, act: () => { var f = noted[iso(day)]; if (f) open(f); else cross.turn("note") } })
    }
    out.push({ id: "world", x: plates.world.x, y: plates.world.y, w: 420, h: 222, pad: 4, act: () => cross.more("rice") })
    out.push({ id: "sky", x: plates.sky.x, y: plates.sky.y, w: 420, h: 372, pad: 4, act: () => cross.more("home") })
    out.push({ id: "load", x: plates.load.x, y: plates.load.y, w: 420, h: 222, pad: 4, act: () => { cross.close(); Quickshell.execDetached(["omarchy-launch-or-focus-tui", "btop"]) } })
    recent.forEach((r, i) => out.push({ id: "n:" + i, x: -192, y: plates.notes.y + 48 + i * 40, w: 384, h: 36, pad: 3, act: () => open(r) }))
    out.push({ id: "new", x: -192, y: plates.notes.y + 170, w: 384, h: 27, pad: 3, act: () => cross.turn("note") })
    return out
  }
  function key(e) {
    if (e.modifiers & (Qt.AltModifier | Qt.ControlModifier)) return false
    var dirs = {}; dirs[Qt.Key_Left] = "left"; dirs[Qt.Key_Right] = "right"; dirs[Qt.Key_Up] = "up"; dirs[Qt.Key_Down] = "down"
    var f = cells.find(c => c.id === focusId), dir = dirs[e.key]
    if (dir) {
      cross.byKeys()
      if (!f) { focusId = "clock"; return true }
      // с часов — в середину той стороны
      var to = f.id === "clock" ? ({ left: "d:" + (month === 0 ? clock.date.getDate() : 1), right: "sky", up: "clock", down: recent.length ? "n:0" : "new" })[dir] : ""
      var next = to ? cells.find(c => c.id === to) : cross.near(f, cells.filter(c => (picked === 0) || c.id.indexOf("d:") === 0), dir) || cross.near(f, cells, dir)
      if (next) focusId = next.id
    }
    else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) {   // по панелям
      cross.byKeys()
      var ring = ["clock", "sky", "load", recent.length ? "n:0" : "new", "world", "d:" + (month === 0 ? clock.date.getDate() : 1)], i = picked || /prev|next/.test(focusId) ? 5 : /^n/.test(focusId) ? 3 : ring.indexOf(focusId)
      focusId = ring[(i + (e.key === Qt.Key_Tab ? 1 : 5)) % 6]
    }
    else if (e.key === Qt.Key_PageUp) turn(-1)
    else if (e.key === Qt.Key_PageDown) turn(1)
    else if (e.key === Qt.Key_Home) { cross.byKeys(); month = 0; focusId = "d:" + clock.date.getDate() }
    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) { if (f && !e.isAutoRepeat) f.act() }
    else if (e.text.length === 1 && e.text > " " && e.text !== "\x7f") cross.turn("apps", e.text)
    else return false
    return true
  }

  // ── панели выезжают от часов: сначала ближние, следом нижние ──
  property real r1: live ? 1 : 0
  property real r2: live ? 1 : 0
  Behavior on r1 { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
  Behavior on r2 { SequentialAnimation { PauseAnimation { duration: root.live ? 90 : 0 } NumberAnimation { duration: 240; easing.type: Easing.OutCubic } } }
  component Plate: Item {
    id: pl
    required property string name
    property string title: ""
    property string note: ""
    readonly property var s: root.plates[name]
    readonly property real r: s.late ? root.r2 : root.r1
    readonly property bool on: root.focusId === name || (name === "cal" && (root.picked > 0 || /prev|next/.test(root.focusId))) || (name === "notes" && /^n(:|ew)/.test(root.focusId))
    readonly property real shift: root.cross.u(170) * (1 - r)
    x: root.pal.snap(root.cross.u(s.x) - s.dx * shift); y: root.pal.snap(root.cross.u(s.y) - s.dy * shift); z: -1
    width: root.cross.u(s.w); height: root.cross.u(s.h); opacity: Math.min(1, r * 1.25)
    NdBox { anchors.fill: parent; pal: root.pal; arm: root.cross.u(17); thick: 2 }
    NdDots { visible: pl.title !== ""; x: root.cross.u(17); y: root.cross.u(17); text: pl.title; pitch: root.pal.snap(2.85 * root.cross.k); dot: Math.max(1.5, root.pal.snap(2.1 * root.cross.k)); advance: root.pal.snap(17 * root.cross.k); on: pl.on ? root.pal.accent : root.pal.ink }
    NdT { cross: root.cross; tech: true; edge: 402; cy: 26; size: 12; gap: 1; w: 230; color: root.pal.sub; text: pl.note }
  }
  component Wire: Rectangle {
    required property var to
    property bool also: false
    color: to.on || also ? root.pal.accent : root.pal.ink; opacity: Math.max(0, to.r * 2 - 1) * (to.on || also ? 1 : 0.75)
  }
  Wire { to: pCal; also: pWorld.on; x: root.cross.u(-236); y: -1; width: root.cross.u(26); height: 2 }
  Wire { to: pSky; also: pLoad.on; x: root.cross.u(210); y: -1; width: root.cross.u(26); height: 2 }
  Wire { to: pDay; x: -1; y: root.cross.u(-101); width: 2; height: root.cross.u(26) }
  Wire { to: pNotes; x: -1; y: root.cross.u(75); width: 2; height: root.cross.u(26) }
  Wire { to: pWorld; x: root.cross.u(-446) - 1; y: root.cross.u(62); width: 2; height: root.cross.u(26) }
  Wire { to: pLoad; x: root.cross.u(446) - 1; y: root.cross.u(62); width: 2; height: root.cross.u(26) }

  // ── календарь ──
  Plate {
    id: pCal; name: "cal"; title: root.pal.locale.standaloneMonthName(root.shown.getMonth()).toUpperCase()
    NdT { visible: root.month !== 0; cross: root.cross; tech: true; edge: 312; cy: 27; size: 12; color: root.pal.sub; text: root.shown.getFullYear() }
    Repeater { model: [["prev", "‹", 326], ["next", "›", 370]]
      Rectangle { required property var modelData; x: root.cross.u(modelData[2]); y: root.cross.u(14); width: root.cross.u(32); height: root.cross.u(26); color: "transparent"; border { width: 1; color: root.pal.line }
        NdT { cross: root.cross; cx: 16; cy: 12; size: 15; text: parent.modelData[1]; color: root.focusId === parent.modelData[0] ? root.pal.ink : root.pal.sub } } }
    Repeater { model: 7; NdT { required property int index; readonly property int wd: (root.firstDay + index) % 7; cross: root.cross; tech: true; cx: 18 + index * 55 + 27; cy: 63; size: 11.5; gap: 1; color: root.pal.sub
      text: root.pal.locale.standaloneDayName(wd, Locale.ShortFormat).slice(0, 3).toUpperCase() } }
    Repeater {
      model: root.days
      Item {
        id: d
        required property int index
        readonly property int n: index + root.lead
        readonly property bool now: root.month === 0 && index + 1 === root.today.getDate()
        readonly property bool past: root.month < 0 || (root.month === 0 && index + 1 < root.today.getDate())
        readonly property int wd: (root.firstDay + n) % 7
        x: root.cross.u(18 + (n % 7) * 55 + 4); y: root.cross.u(80 + Math.floor(n / 7) * 46); width: root.cross.u(46); height: root.cross.u(38)
        Rectangle { anchors.fill: parent; color: d.now ? root.pal.ink : "transparent"; border { width: d.now ? 0 : 1; color: root.pal.mix(root.pal.box, root.pal.line, 0.45) } }
        NdT { cross: root.cross; tech: true; cx: 23; cy: 19; size: 15; text: d.index + 1; color: d.now ? root.pal.inv : d.past ? root.pal.faint : d.wd === 0 || d.wd === 6 ? root.pal.sub : root.pal.ink }
        Rectangle { visible: !!root.noted[root.iso(new Date(root.shown.getFullYear(), root.shown.getMonth(), d.index + 1))]; x: root.cross.u(36); y: root.cross.u(5); width: root.cross.u(5); height: width; color: root.pal.accent }
      }
    }
  }

  // ── выбранный день ──
  Plate {
    id: pDay; name: "day"
    NdDots { x: root.cross.u(18); y: root.cross.u(22); text: root.two(root.day.getDate()) + "." + root.two(root.day.getMonth() + 1); pitch: root.pal.snap(6.4 * root.cross.k); dot: root.pal.snap(5.2 * root.cross.k); advance: root.pal.snap(37 * root.cross.k); on: root.apart === 0 ? root.pal.ink : root.pal.accent }
    NdT { cross: root.cross; edge: 402; cy: 32; size: 15; font.weight: Font.Medium; font.capitalization: Font.Capitalize; text: root.pal.locale.standaloneDayName(root.day.getDay(), Locale.LongFormat) }
    NdT { cross: root.cross; edge: 402; cy: 55; size: 12.5; color: root.pal.sub
      text: root.apart === 0 ? root.pal.tr("today", "сегодня") : root.apart === 1 ? root.pal.tr("tomorrow", "завтра") : root.apart === -1 ? root.pal.tr("yesterday", "вчера")
        : root.apart > 0 ? root.pal.tr("in ", "через ") + root.pal.count(root.apart, ["day", "days"], ["день", "дня", "дней"]) : root.pal.count(-root.apart, ["day", "days"], ["день", "дня", "дней"]) + root.pal.tr(" ago", " назад") }
    component Span: Item {   // сколько прошло: название, деления, доля
      id: sp
      property string t: ""
      property string v: ""
      property real part: 0
      width: parent.width; height: root.cross.u(20)
      NdT { cross: root.cross; px: 18; cy: 10; size: 12; color: root.pal.sub; text: sp.t }
      Repeater { model: 22; Rectangle { required property int index; x: root.cross.u(104 + index * 10); y: root.cross.u(6.5); width: root.cross.u(7); height: width; color: index < Math.round(sp.part * 22) ? root.pal.ink : root.pal.line } }
      NdT { cross: root.cross; tech: true; edge: 402; cy: 10; size: 12; color: root.pal.sub; text: sp.v }
    }
    Span { y: root.cross.u(88); t: root.pal.tr("Day", "День"); part: root.apart > 0 ? 0 : root.apart < 0 ? 1 : root.minute / 1440; v: Math.round(part * 100) + " %" }
    Span { y: root.cross.u(114); t: root.pal.tr("Week", "Неделя") + " " + root.week(root.day); part: ((root.day.getDay() || 7) - 1 + (root.apart === 0 ? root.minute / 1440 : 1)) / 7; v: (root.day.getDay() || 7) + " / 7" }
    Span { y: root.cross.u(140); t: root.pal.tr("Year", "Год"); part: root.nth / root.whole; v: root.nth + " / " + root.whole }
    NdT { cross: root.cross; px: 18; cy: 183; size: 12.5; w: 384; color: root.noted[root.iso(root.day)] ? root.pal.ink : root.pal.faint
      text: root.noted[root.iso(root.day)] ? root.pal.tr("Note: ", "Заметка: ") + root.noted[root.iso(root.day)].name : root.picked ? root.pal.tr("Enter — write a note", "Enter — написать заметку") : "" }
  }

  // ── часы ──
  NdBox {
    pal: root.pal; arm: root.cross.u(10); thick: 1
    x: root.pal.snap(root.cross.u(-210)); y: root.pal.snap(root.cross.u(-75)); width: root.cross.u(420); height: root.cross.u(150)
    NdDots { x: root.pal.snap(root.cross.u(98)); y: root.pal.snap(root.cross.u(28)); text: root.two(clock.hours) + ":" + root.two(clock.minutes); pitch: root.pal.snap(8 * root.cross.k); dot: root.pal.snap(6.6 * root.cross.k); advance: root.pal.snap(46 * root.cross.k); on: root.pal.ink; off: root.pal.mix(root.pal.box, root.pal.cell, 0.75) }
    Repeater { model: 60; Rectangle { required property int index; x: root.cross.u(30 + index * 6); y: root.cross.u(102); width: root.cross.u(3.4); height: root.cross.u(5); color: index <= clock.seconds ? root.pal.ink : root.pal.line } }
    NdT { cross: root.cross; tech: true; cx: 210; cy: 126; size: 12; gap: 1.6; color: ticks ? root.pal.accent : root.pal.sub
      readonly property var timer: root.host.ndTimer || null
      readonly property bool ticks: timer !== null && timer.busy
      text: ticks ? root.pal.tr("TIMER  ", "ТАЙМЕР  ") + timer.clock(timer.left) : root.w && root.w.sunrise ? root.pal.tr("SUN  ", "СОЛНЦЕ  ") + String(root.w.sunrise).slice(11, 16) + " — " + String(root.w.sunset).slice(11, 16) : root.pal.tr("UP  ", "РАБОТАЕТ  ") + Math.floor(stat.since / 3600) + ":" + root.two(Math.floor(stat.since / 60) % 60) }
  }

  // ── заметки ──
  Plate {
    id: pNotes; name: "notes"; title: root.pal.tr("NOTES", "ЗАМЕТКИ"); note: root.notes.length ? String(root.notes.length) : ""
    NdT { visible: !root.recent.length; cross: root.cross; cx: 210; cy: 104; size: 13; color: root.pal.sub; text: root.pal.tr("No notes yet", "Заметок пока нет") }
    Repeater {
      model: root.recent.length
      Rectangle {
        id: nt
        required property int index
        readonly property var d: root.recent[index] || ({ name: "", head: "", day: "" })
        x: root.cross.u(18); y: root.cross.u(48 + index * 40); width: root.cross.u(384); height: root.cross.u(36); color: "transparent"; border { width: 1; color: root.pal.line }
        NdT { id: nm; cross: root.cross; px: 12; cy: 18; size: 13; w: nt.d.head ? 180 : 290; font.weight: Font.Medium; text: nt.d.name }
        NdT { cross: root.cross; px: 12 + nm.width / root.cross.k + 12; cy: 18; size: 12; w: 384 - 12 - nm.width / root.cross.k - 12 - 66; color: root.pal.sub; text: nt.d.head }
        NdT { cross: root.cross; tech: true; edge: 374; cy: 18; size: 11.5; color: root.pal.sub; text: nt.d.day.slice(8, 10) + "." + nt.d.day.slice(5, 7) }
      }
    }
    Rectangle { x: root.cross.u(18); y: root.cross.u(170); width: root.cross.u(384); height: root.cross.u(27); color: "transparent"; border { width: 1; color: root.pal.line }
      NdT { cross: root.cross; cx: 192; cy: 13.5; size: 12; gap: 1; color: root.focusId === "new" ? root.pal.ink : root.pal.sub; text: root.pal.tr("NEW NOTE", "НОВАЯ ЗАМЕТКА") } }
  }

  // ── мировое время: 24 деления — сутки города, светлые — день, оранжевое — сейчас ──
  Plate {
    id: pWorld; name: "world"; title: root.pal.tr("WORLD", "МИР"); note: root.pal.tr("Enter — cities", "Enter — города")
    NdT { visible: !root.zones.length; cross: root.cross; cx: 210; cy: 120; size: 13; color: root.pal.sub; text: root.pal.tr("No cities", "Города не заданы") }
    Repeater {
      model: root.zones.length
      Item {
        id: town
        required property int index
        readonly property var d: root.zones[index] || ({ en: "", ru: "", min: 0 })
        readonly property int own: -clock.date.getTimezoneOffset()
        readonly property int now: root.minute + d.min - own
        readonly property int hour: Math.floor(((now % 1440) + 1440) % 1440 / 60)
        readonly property real gap: (d.min - own) / 60
        y: root.cross.u(50 + index * 41); width: parent.width; height: root.cross.u(41)
        NdT { cross: root.cross; px: 18; cy: 12; size: 14; w: 110; text: root.pal.ru ? town.d.ru : town.d.en }
        NdT { cross: root.cross; px: 18; cy: 29; size: 11; color: root.pal.sub
          text: (town.gap === 0 ? root.pal.tr("same time", "как здесь") : (town.gap > 0 ? "+" : "−") + String(Math.abs(town.gap)).replace(".", root.pal.ru ? "," : ".") + root.pal.tr(" h", " ч")) + (town.now >= 1440 ? root.pal.tr(", tomorrow", ", завтра") : town.now < 0 ? root.pal.tr(", yesterday", ", вчера") : "") }
        Repeater { model: 24; Rectangle { required property int index; x: root.cross.u(134 + index * 8); y: root.cross.u(13); width: root.cross.u(5.6); height: root.cross.u(12); color: index === town.hour ? root.pal.accent : index >= 7 && index < 20 ? root.pal.seg : root.pal.line } }
        NdT { cross: root.cross; tech: true; edge: 402; cy: 19; size: 19; text: root.two(town.hour) + ":" + root.two(((town.now % 60) + 60) % 60) }
      }
    }
  }

  // ── погода ──
  Plate {
    id: pSky; name: "sky"; title: root.pal.tr("WEATHER", "ПОГОДА"); note: root.w ? root.w.city : ""
    NdT { visible: !root.w; cross: root.cross; cx: 210; cy: 180; size: 13; w: 380; color: root.pal.sub; text: root.host.weather && root.host.weather.error ? root.host.weather.error : String(root.host.value("weatherCity") || "") === "" ? root.pal.tr("No city yet — Enter opens the settings", "Город не задан — Enter откроет настройки") : root.pal.tr("Loading…", "Загружаю…") }
    Item {
      visible: root.w !== null; anchors.fill: parent
      readonly property var now: root.w ? root.sky(root.w.code) : ({ icon: "", t: "" })
      id: wx
      NdBits { x: root.cross.u(18); y: root.cross.u(54); icon: wx.now.icon; pitch: root.pal.snap(7.6 * root.cross.k); dot: root.pal.snap(6 * root.cross.k); on: root.pal.ink; off: root.pal.mix(root.pal.box, root.pal.cell, 0.75) }
      NdDots { id: tmp; x: root.cross.u(108); y: root.cross.u(56); text: root.w ? String(Math.round(root.w.temp)) : ""; pitch: root.pal.snap(6.4 * root.cross.k); dot: root.pal.snap(5.2 * root.cross.k); advance: root.pal.snap(37 * root.cross.k); on: root.pal.ink }
      NdT { cross: root.cross; px: 108 + tmp.width / root.cross.k + 7; cy: 63; size: 18; text: root.deg }
      NdT { cross: root.cross; px: 108; cy: 114; size: 13; w: 160; text: wx.now.t }
      component Fact: NdT { cross: root.cross; edge: 402; size: 12; w: 190; color: root.pal.sub }
      Fact { cy: 62; text: root.w ? root.pal.tr("feels ", "ощущается ") + Math.round(root.w.feels) + root.deg : "" }
      Fact { cy: 80; text: root.w ? root.pal.tr("wind ", "ветер ") + Math.round(root.w.wind) + root.pal.tr(" km/h", " км/ч") : "" }
      Fact { cy: 98; text: root.w && root.w.humidity !== undefined ? root.pal.tr("humidity ", "влажность ") + Math.round(root.w.humidity) + " %" : "" }
      Fact { cy: 116; text: root.w && root.w.rain !== null && root.w.rain !== undefined ? root.pal.tr("precipitation ", "осадки ") + Math.round(root.w.rain) + " %" : "" }
      Rectangle { x: 1; y: root.cross.u(137); width: parent.width - 2; height: 1; color: root.pal.line; opacity: 0.7 }
      Repeater {
        model: root.ahead.length
        Item {
          id: wd
          required property int index
          readonly property var d: root.ahead[index] || ({ date: "2000-01-01", code: 3, min: 0, max: 0, rain: null })
          readonly property var when: new Date(d.date + "T12:00:00")
          function at(v) { return Math.round((v - root.coldest) / (root.hottest - root.coldest) * 13) }
          y: root.cross.u(147 + index * 36); width: parent.width; height: root.cross.u(34)
          NdT { cross: root.cross; tech: true; px: 18; cy: 17; size: 13; gap: 1; color: wd.when.getDay() % 6 === 0 ? root.pal.sub : root.pal.ink; text: root.pal.locale.standaloneDayName(wd.when.getDay(), Locale.ShortFormat).slice(0, 3).toUpperCase() }
          NdBits { x: root.cross.u(66); y: root.cross.u(4); icon: root.sky(wd.d.code).icon; pitch: root.pal.snap(3 * root.cross.k); dot: root.pal.snap(2.3 * root.cross.k); on: root.pal.ink }
          NdT { visible: wd.d.rain !== null && wd.d.rain !== undefined && wd.d.rain >= 5; cross: root.cross; tech: true; edge: 150; cy: 17; size: 12; color: root.pal.sub; text: Math.round(wd.d.rain || 0) + " %" }
          NdT { cross: root.cross; tech: true; edge: 200; cy: 17; size: 13; color: root.pal.sub; text: Math.round(wd.d.min) + root.deg }
          Repeater { model: 14; Rectangle { required property int index; x: root.cross.u(212 + index * 10); y: root.cross.u(13.5); width: root.cross.u(7); height: width; color: index >= wd.at(wd.d.min) && index <= wd.at(wd.d.max) ? root.pal.ink : root.pal.line } }
          NdT { cross: root.cross; tech: true; edge: 402; cy: 17; size: 13; text: Math.round(wd.d.max) + root.deg }
        }
      }
    }
  }

  // ── нагрузка ──
  Plate {
    id: pLoad; name: "load"; title: root.pal.tr("LOAD", "НАГРУЗКА"); note: (stat.heat > 0 ? Math.round(stat.heat) + " °C   " : "") + "CPU " + Math.round((stat.cpu[stat.cpu.length - 1] || 0) * 100) + " %"
    Canvas {
      id: graph
      x: root.cross.u(18); y: root.cross.u(50); width: root.cross.u(384); height: root.cross.u(78)
      readonly property var data_: stat.cpu
      onData_Changed: requestPaint()
      readonly property color ink: root.pal.ink
      onInkChanged: requestPaint()
      onPaint: {
        var g = getContext("2d"), cw = width / 40, ch = height / 8, a = Math.max(1, cw - root.cross.u(2.6)), b = Math.max(1, ch - root.cross.u(2.6)); g.reset()
        for (var i = 0; i < 40; i++) {
          var v = data_[data_.length - 40 + i], n = v === undefined ? 0 : Math.max(1, Math.round(v * 8))
          for (var j = 0; j < 8; j++) { g.fillStyle = j < n ? (i === 39 ? root.pal.accent : j === n - 1 ? root.pal.ink : root.pal.seg) : root.pal.cell; g.fillRect(i * cw, height - (j + 1) * ch, a, b) }
        }
      }
    }
    component Meter: Item {
      id: mt
      property string t: ""
      property string v: ""
      property real part: 0
      width: parent.width; height: root.cross.u(20)
      NdT { cross: root.cross; px: 18; cy: 10; size: 12; color: root.pal.sub; text: mt.t }
      Repeater { model: 20; Rectangle { required property int index; x: root.cross.u(84 + index * 10); y: root.cross.u(6.5); width: root.cross.u(7); height: width; color: index < Math.round(mt.part * 20) ? (mt.part > 0.9 ? root.pal.alert : root.pal.ink) : root.pal.line } }
      NdT { cross: root.cross; tech: true; edge: 402; cy: 10; size: 12; text: mt.v }
    }
    function dot(s) { return root.pal.ru ? s.replace(".", ",") : s }
    function gib(x) { return x >= 100 ? Math.round(x) : dot(x.toFixed(1)) }
    function speed(b) { return b >= 1048576 ? dot((b / 1048576).toFixed(1)) + root.pal.tr(" MB/s", " МБ/с") : Math.round(b / 1024) + root.pal.tr(" KB/s", " КБ/с") }
    Meter { y: root.cross.u(136); t: root.pal.tr("Memory", "Память"); part: stat.ram.part; v: pLoad.gib(stat.ram.used) + " / " + Math.round(stat.ram.all) + root.pal.tr(" GB", " ГБ") }
    Meter { y: root.cross.u(160); t: root.pal.tr("Disk", "Диск"); part: stat.disk.part; v: Math.round(stat.disk.used) + " / " + Math.round(stat.disk.all) + root.pal.tr(" GB", " ГБ") }
    NdT { cross: root.cross; px: 18; cy: 196; size: 12; color: root.pal.sub; text: root.pal.tr("Network", "Сеть") }
    NdT { cross: root.cross; tech: true; px: 84; cy: 196; size: 12; text: "↓ " + pLoad.speed(stat.down) }
    NdT { cross: root.cross; tech: true; edge: 402; cy: 196; size: 12; text: "↑ " + pLoad.speed(stat.up) }
  }
}
