import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Лаунчер Nodes: открывается набором текста в центре (Super+Space и печатать) или событием «nd cross apps» (Super+R у автора).
// Сверху — чем пользуются чаще (~/.local/state/omarchy/nodes-apps.json), дальше по алфавиту; первый Enter — запустить.
// «=» считает (qalc), «;» — буфер обмена, «@» — обзор столов, «/ ! > ?» — меню Omarchy и его режимы (NdCross.toMenu),
// «:» — эмодзи у курсора, а у других райсов — тоже режим меню.
Item {
  id: root
  required property var cross
  required property bool live
  readonly property var pal: cross.pal
  property alias query: tree.query
  readonly property real ox: -218
  readonly property real oy: -286

  // ── сколько раз запускали ──
  property var used: ({})
  FileView {
    id: store
    path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/omarchy/nodes-apps.json"
    printErrors: false
    onLoaded: { try { root.used = JSON.parse(text()) || {} } catch (e) { root.used = {} } }
  }
  function note(id) { var o = Object.assign({}, used), was = o[id] || { n: 0 }; o[id] = { n: was.n + 1, t: Math.floor(Date.now() / 1000) }; used = o; store.setText(JSON.stringify(o)) }
  // свежесть: за две недели вес запуска падает вдвое
  function worth(id) { var h = used[id]; return h ? h.n * Math.pow(0.5, (Date.now() / 1000 - h.t) / 1209600) : 0 }

  // окна самого райса Nodes: у остальных их нет
  readonly property var own: !cross.ndRice ? [] : [
    { id: "nd-story", run: "story open", icon: "multimedia-audio-player", name: "Spotify Story", about: pal.tr("Portrait music visualizer to record for a story", "Вертикальная картинка под музыку — записать в историю"), more: "music video record запись музыка видео" },
    { id: "nd-hub", run: "hub open", icon: "preferences-system-network", name: pal.tr("Node mode", "Режим узлов"), about: pal.tr("Clock, music, rate and water on links", "Часы, музыка, курс и вода на линиях"), more: "hub hydro show-off курс вода usd" },
    { id: "nd-lyrics", run: "lyrics open", icon: "audio-x-generic", name: pal.tr("Lyrics", "Текст песни"), about: pal.tr("Line by line, with romaji", "Строка за строкой, с ромадзи"), more: "lyrics karaoke песня слова" }]
  readonly property var apps: {
    var seen = {}, out = []
    DesktopEntries.applications.values.forEach(e => {
      if (!e || e.noDisplay || seen[e.id]) return
      seen[e.id] = true
      var name = String(e.name || e.id), about = String(e.genericName || e.comment || "")
      out.push({ e: e, id: e.id, name: name, low: name.toLowerCase(), about: [about, String(e.comment || "")].find(s => s !== "" && s !== name) || "",
        more: (about + " " + (e.comment || "") + " " + Array.from(e.keywords || []).join(" ") + " " + e.id).toLowerCase() })
    })
    // свои окна райса — рядом с программами
    own.forEach(o => out.push({ e: { icon: o.icon }, id: o.id, run: o.run, name: o.name, low: o.name.toLowerCase(), about: o.about, more: (o.about + " " + o.more).toLowerCase() }))
    return out.sort((a, b) => a.low < b.low ? -1 : a.low > b.low ? 1 : 0)
  }

  // набрали не в той раскладке: «ашкуащч» — firefox
  readonly property string cyr: "йцукенгшщзхъфывапролджэячсмитьбю"
  readonly property string lat: "qwertyuiop[]asdfghjkl;'zxcvbnm,."
  function flip(s) { return s.split("").map(c => { var i = cyr.indexOf(c), j = lat.indexOf(c); return i !== -1 ? lat[i] : j !== -1 ? cyr[j] : c }).join("") }
  function score(a, words) {
    var sum = 0
    for (var i = 0; i < words.length; i++) {
      var w = words[i], at = a.low.indexOf(w)
      if (at === 0) sum += 100
      else if (at > 0) sum += /[\s\-_.(]/.test(a.low[at - 1]) ? 70 : 40
      else if ((" " + a.more).indexOf(" " + w) !== -1) sum += 14
      else if (w.length > 2 && a.more.indexOf(w) !== -1) sum += 8
      else return 0
    }
    return sum / words.length
  }
  // (сортировка в QML не хранит порядок равных — сравниваем и место в алфавите)
  function find(q) {
    var words = q.toLowerCase().split(/\s+/).filter(w => w !== "")
    if (!words.length) return apps.map((a, i) => ({ a: a, s: worth(a.id), i: i })).sort((x, y) => y.s - x.s || x.i - y.i).map(x => x.a)
    return apps.map((a, i) => ({ a: a, s: score(a, words), i: i })).filter(x => x.s > 0).map(x => { x.s += Math.min(20, worth(x.a.id) * 4); return x }).sort((x, y) => y.s - x.s || x.i - y.i).map(x => x.a)
  }
  readonly property bool sum: query.charAt(0) === "="
  readonly property var found: {
    if (sum) return []
    var l = find(query)
    return l.length || query === "" ? l : find(flip(query.toLowerCase()))
  }
  readonly property var rows: {
    if (sum) return answer === "" ? [] : [{ id: "sum", title: answer, sub: pal.tr("Enter copies", "Enter — скопировать"), mark: "=", chips: chip }]
    return found.map(a => ({ id: a.id, title: a.name, sub: a.about, pic: icon(a.e.icon), chips: chip }))
  }
  readonly property var chip: [{ id: "enter", text: "ENTER", x: tree.boxW - 57, w: 57, act: () => root.enter() }]
  function icon(v) { var s = String(v || ""); return s === "" ? "" : s.indexOf("://") !== -1 ? s : s[0] === "/" ? "file://" + s : Quickshell.iconPath(s, true) }

  // ── счёт ──
  property string answer: ""
  onQueryChanged: { if (sum) wait.restart(); else answer = ""; hand() }
  Timer { id: wait; interval: 120; onTriggered: { var x = root.query.slice(1).trim(); if (x === "") { root.answer = ""; return } calc.running = false; calc.command = ["timeout", "3", "qalc", "-t", "--", x]; calc.running = true } }
  Process { id: calc; stdout: StdioCollector { onStreamFinished: if (root.sum) root.answer = text.trim().split("\n")[0].slice(0, 200) } }
  // режимы, которые живут не здесь
  function hand() {
    if (cross.under) { cross.late(); return }   // меню уже на экране, а клавиша ещё пришла сюда
    var c = query.charAt(0), rest = query.slice(1)
    if (c === ";") cross.turn("clip", rest)
    else if (c === "@") cross.overview(rest)
    else if (c === ":" && cross.ndRice) { cross.close(); Quickshell.execDetached(["hyprctl", "eval", "if NodesBridge then NodesBridge.at('emoji') end"]) }
    else if (c === "/") cross.toMenu(rest, 1)
    else if (c === "!" || c === ">" || c === "?" || c === ":") cross.toMenu(query, 0)
  }

  // запись — когда центр уже погас: иначе список перестроится на глазах
  property string launched: ""
  Timer { id: later; interval: 300; onTriggered: root.note(root.launched) }

  // сначала пусто: тот же знак, что в прошлый раз («>»), иначе не изменил бы строку, и меню не открылось бы
  function begin(text) { tree.query = ""; tree.query = text || ""; tree.sel = 0; tree.lead = 0 }
  readonly property bool rising: tree.rising
  function enter() {
    if (sum) { if (answer !== "") { Quickshell.execDetached(["wl-copy", "--", answer]); cross.close() } return }
    var a = found[tree.sel]
    if (!a) return
    launched = a.id; later.restart(); cross.close()
    if (a.run) { Hyprland.dispatch("hl.dsp.event('nd " + a.run + "')"); return }
    Quickshell.execDetached(["uwsm-app", "--", "gtk-launch", a.id + ".desktop"])
  }
  function key(e) {
    if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { enter(); return true }
    if (e.key === Qt.Key_Tab) { cross.byKeys(); tree.step(1); return true }
    if (e.key === Qt.Key_Backtab) { cross.byKeys(); tree.step(-1); return true }
    return tree.type(e)
  }
  function wheel(d) { tree.roll(-d) }
  readonly property string focusId: tree.focusId
  readonly property var cells: tree.cells(i => { tree.sel = i; root.enter() }).map(c => Object.assign(c, { x: c.x + ox, y: c.y + oy }))
  function sway(slot) { return tree.sway(slot) }
  function over(p) { return p.x >= ox - 24 && p.x <= ox + 460 && p.y >= oy && p.y <= oy + 82 }

  NdTree {
    id: tree
    x: root.cross.u(root.ox); y: root.cross.u(root.oy)
    cross: root.cross; live: root.live; rows: root.rows
    hint: root.pal.tr("Search apps", "Найти программу")
    tally: root.cross.handing ? "" : root.sum ? "qalc" : root.pal.count(root.rows.length, ["app", "apps"], ["программа", "программы", "программ"])
  }
}
