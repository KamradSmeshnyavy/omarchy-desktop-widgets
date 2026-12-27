import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Wayland

// Дашборд Guardian — Директор Destiny 2 (dashStyle: guardian): карта, где место — это часть ноутбука. Планеты: Погода, Сигналы
// (история уведомлений), Сеть, Питание, Хранилище, Службы (сбои systemd, контейнеры, Tailscale), в центре Система, под ней Рабочий
// стол; снизу шестигранники: Календарь, Задачи, Загрузки, Обновления, Копии; по бокам Таймер и Настройки. Подпись — живая строка,
// золотой знак — то, что ждёт внимания.
// Клавиши: стрелки / hjkl — место, Enter — приблизить, Q и E — соседний экран (плеер, персонаж), Esc — назад. Вблизи: ↑↓ — строка,
// Enter — сделать, ←→ — соседнее место, в задачах A — добавить, X — убрать. Данные — GdStat и guardian/director.py, только пока
// Директор открыт. Планеты и фон нарисованы процедурно (guardian/*.webp), картинок игры здесь нет.
PanelWindow {
  id: win
  required property var host
  readonly property bool on: host.dashboardOpen && String(host.value("dashStyle")) === "guardian"
  GdPal { id: gp }
  readonly property var pal: gp
  readonly property color ink: "#f1f0ec"
  readonly property color soft: "#d3d6d6"
  readonly property color dim: "#aeb4b7"
  component T: Text { color: win.soft; font { family: gp.font; pixelSize: 13; features: { "tnum": 1 } } textFormat: Text.PlainText; elide: Text.ElideRight }
  component Place: Text { color: win.ink; font { family: gp.display; pixelSize: 18; letterSpacing: 5.4; capitalization: Font.AllUppercase } textFormat: Text.PlainText; horizontalAlignment: Text.AlignHCenter; style: Text.Outline; styleColor: Qt.rgba(0, 0, 0, 0.45) }
  function tr(a, b) { return gp.tr(a, b) }

  property real k: on ? 1 : 0
  Behavior on k { NumberAnimation { duration: win.on ? 520 : 200; easing.type: win.on ? Easing.OutQuint : Easing.OutCubic } }
  visible: on || k > 0.01
  screen: host.focusedScreen
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Ignore
  color: "transparent"
  WlrLayershell.namespace: "omarchy-dashboard"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: on ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

  function close() { host.dashboardOpen = false }
  function run(a) { Quickshell.execDetached(a) }
  onOnChanged: if (on) {
    sel = "system"; near = false; row = 0; month = 0
    st.notesRead.running = true; st.remRead.running = true; more.running = true; if (!upd.running) upd.running = true
    keysItem.forceActiveFocus()
  }

  // ── данные ──
  GdStat { id: stat; live: win.on }
  SurfState { id: st }
  property var d: ({})
  property var updates: ({ n: -2, list: [] })       // −2 — ещё считаются, −1 — узнать не вышло
  readonly property string tool: Qt.resolvedUrl("guardian/director.py").toString().replace(/^file:\/\//, "")
  Process { id: more; command: [win.tool]; stdout: StdioCollector { onStreamFinished: { try { win.d = JSON.parse(text) } catch (e) {} } } }
  Process { id: upd; command: [win.tool, "updates"]; stdout: StdioCollector { onStreamFinished: { try { win.updates = JSON.parse(text) } catch (e) { win.updates = { n: -1, list: [] } } } } }
  Timer { interval: 10000; repeat: true; running: win.on; onTriggered: { if (!more.running) more.running = true; st.notesRead.running = true } }
  property date now: new Date()
  Timer { interval: 1000; repeat: true; running: win.on; triggeredOnStart: true; onTriggered: win.now = new Date() }
  readonly property var wifi: on ? Networking.devices.values.find(x => x.type === DeviceType.Wifi) || null : null
  readonly property var link: wifi ? wifi.networks.values.find(n => n.connected) || null : null
  readonly property bool wired: on && Networking.devices.values.some(x => x.type !== DeviceType.Wifi && x.connected)

  // задачи — тот же файл, что у виджета «Задачи»
  property var todo: []
  FileView {
    id: todoFile; path: Quickshell.env("HOME") + "/.config/omarchy/widgets-todo.json"; watchChanges: true; printErrors: false
    onFileChanged: reload(); onLoaded: { try { win.todo = JSON.parse(text()).filter(x => x && x.text) } catch (e) { win.todo = [] } }
  }
  // записывается через временный файл с правами 600
  function saveTodo(l) {
    todo = l
    run(["sh", "-c", "umask 077; f=$HOME/.config/omarchy/widgets-todo.json; printf '%s\\n' \"$1\" > \"$f.new\" && mv \"$f.new\" \"$f\"", "sh", JSON.stringify(l, null, 2)])
  }

  function many(n, one, few, lots, en) {
    if (!gp.ru) return n + " " + en + (n === 1 ? "" : "s")
    var a = n % 10, b = n % 100
    return n + " " + (a === 1 && b !== 11 ? one : a >= 2 && a <= 4 && (b < 12 || b > 14) ? few : lots)
  }
  function ago(t) {
    var s = Math.max(0, now / 1000 - t)
    return s < 60 ? tr("just now", "только что") : stat.span(s, gp.ru) + tr(" ago", " назад")
  }
  function sky(code) {
    var l = [[[0], "sun", "Clear", "ясно"], [[1, 2], "cloud", "Partly cloudy", "облачно"], [[3], "cloud", "Overcast", "пасмурно"], [[45, 48], "fog", "Fog", "туман"], [[51, 53, 55, 56, 57], "rain", "Drizzle", "морось"],
      [[61, 63, 65, 66, 67, 80, 81, 82], "rain", "Rain", "дождь"], [[71, 73, 75, 77, 85, 86], "snow", "Snow", "снег"], [[95, 96, 99], "storm", "Storm", "гроза"]].find(x => x[0].indexOf(code) !== -1)
    return l ? [l[1], tr(l[2], l[3])] : ["cloud", ""]
  }
  function deg(v) { return (v < 0 ? "−" : "") + Math.abs(Math.round(v)) + "°" }
  readonly property var wx: host.weather
  readonly property bool wxOk: !!wx && wx.error === undefined
  readonly property var dl: d.downloads || ({ n: 0, size: 0, last: [], today: 0 })
  readonly property var boxes: d.containers || []
  readonly property int down: (d.failed || []).length
  readonly property int busy: on ? Hyprland.workspaces.values.filter(w => w.id > 0 && w.toplevels && w.toplevels.values.length > 0).length : 0
  readonly property real snapAt: (d.snapshots || []).reduce((a, s) => Math.max(a, s.t), 0)
  readonly property int undone: todo.filter(x => !x.done).length

  // ── места: x, y, r — радиус; sub — живая строка; mark — сколько ждёт внимания ──
  readonly property var places: [
    { id: "weather", x: 176, y: 226, r: 75, art: "weather", t: tr("Weather", "Погода"), sub: wxOk ? deg(wx.temp) + ", " + sky(wx.code)[1] : wx && wx.error ? tr("no data", "нет данных") : tr("city not set", "город не задан") },
    { id: "signals", x: 470, y: 196, r: 46, art: "signals", t: tr("Signals", "Сигналы"), sub: st.notes.length ? tr("last ", "последний ") + ago(stampOf(st.notes[0])) : tr("quiet", "тихо"), mark: st.notes.filter(n => n.urgency === 2).length },
    { id: "network", x: 1190, y: 214, r: 66, art: "network", t: tr("Network", "Сеть"), sub: link || wired ? "↓ " + stat.rate(stat.rx, gp.ru) : tr("no connection", "нет связи") },
    { id: "storage", x: 1236, y: 508, r: 105, art: "storage", t: tr("Storage", "Хранилище"), sub: Math.round(stat.disk * 100) + tr(" % used", " % занято"), mark: stat.disk > 0.88 ? 1 : 0 },
    { id: "power", x: 206, y: 520, r: 62, art: "power", t: tr("Power", "Питание"), sub: !stat.hasBat ? tr("mains", "от сети") : Math.round(stat.charge * 100) + " %" + (stat.batTime > 0 ? " · " + stat.span(stat.batTime, gp.ru) : "") },
    { id: "services", x: 930, y: 300, r: 43, art: "servers", t: tr("Services", "Службы"), sub: down ? many(down, "сбой", "сбоя", "сбоев", "failure") : tr("all running", "без сбоев"), mark: down },
    { id: "system", x: 720, y: 330, r: 104, art: "core", t: tr("System", "Система"), sub: "CPU " + Math.round(stat.cpu * 100) + " % · " + Math.round(stat.temp) + "°" },
    { id: "desktop", x: 720, y: 588, r: 54, t: tr("Desktop", "Рабочий стол"), sub: many(busy, "комплект", "комплекта", "комплектов", "loadout") },
    { id: "timer", x: 58, y: 400, r: 28, t: tr("Timer", "Таймер"), icon: "clock" },
    { id: "prefs", x: 1382, y: 400, r: 28, t: tr("Settings", "Настройки"), icon: "gear" },
    { id: "calendar", x: 523, y: 790, r: 40, hex: "#33507c", icon: "cal", t: tr("Calendar", "Календарь"), mark: st.reminders.length },
    { id: "tasks", x: 621.5, y: 790, r: 40, hex: "#7c3434", icon: "check", t: tr("Tasks", "Задачи"), mark: undone },
    { id: "downloads", x: 720, y: 790, r: 40, hex: "#2f6a50", icon: "folder", t: tr("Downloads", "Загрузки"), mark: dl.today },
    { id: "updates", x: 818.5, y: 790, r: 40, hex: "#454a50", icon: "box", t: tr("Updates", "Обновления"), mark: Math.max(0, updates.n) },
    { id: "copies", x: 917, y: 790, r: 40, hex: "#1f7270", icon: "copies", t: tr("Snapshots", "Копии"), mark: snapAt > 0 && now / 1000 - snapAt > 14 * 86400 ? 1 : 0 }]
  function stampOf(n) { var t = Number(n.timestamp || n.time || 0); return t > 1e11 ? t / 1000 : t }
  function place(id) { return places.find(p => p.id === id) }
  property string sel: "system"
  readonly property var cur: place(sel)
  property bool near: false
  property int row: 0
  property int month: 0
  onSelChanged: { row = 0; month = 0; adding = false }

  // ── подробности: строки вида bar | kv | text | head | act | cal | input ──
  function act(t, note, go, extra) { return Object.assign({ k: "act", t: t, note: note || "", go: go }, extra || {}) }
  function openMenu(section) { close(); host.settingsSection = section; host.settingsOpen = true }
  readonly property var detail: {
    if (!near) return { rows: [] }
    var r = [], kv = (a, b) => r.push({ k: "kv", a: a, b: b }), bar = (a, v, s, c) => r.push({ k: "bar", a: a, v: v, s: s, c: c || "#f2f2f0" }), head = t => r.push({ k: "head", t: t }), txt = t => r.push({ k: "text", t: t })
    var rare = "legendary", kind = "", big = ""
    switch (sel) {
      case "weather":
        kind = wxOk ? sky(wx.code)[1] : ""; rare = "rare"
        if (!wxOk) { txt(wx && wx.error ? wx.error : tr("Set the city in the settings: Dashboard, weather. The forecast comes from open-meteo.com.", "Укажите город в настройках: Дашборд, погода. Прогноз берётся с open-meteo.com.")); r.push(act(tr("Open settings", "Открыть настройки"), "", () => { close(); host.prefsOpen = true })); break }
        big = deg(wx.temp)
        kv(tr("Today", "Сегодня"), deg(wx.min) + " … " + deg(wx.max)); if (wx.wind !== undefined) kv(tr("Wind", "Ветер"), Math.round(wx.wind) + tr(" km/h", " км/ч"))
        if (wx.humidity !== undefined) bar(tr("Humidity", "Влажность"), wx.humidity / 100, wx.humidity + " %"); if (wx.rain !== null && wx.rain !== undefined) bar(tr("Rain", "Осадки"), wx.rain / 100, wx.rain + " %")
        head(tr("Next days", "Дальше")); (wx.days || []).slice(1, 6).forEach(x => r.push({ k: "kv", a: new Date(x.date + "T12:00").toLocaleDateString(gp.locale, "dddd, d"), b: sky(x.code)[1] + "   " + deg(x.min) + " … " + deg(x.max) }))
        break
      case "signals":
        kind = tr("Notification history", "История уведомлений"); big = String(st.notes.length) + (st.notes.length === 8 ? "+" : "")
        if (!st.notes.length) txt(tr("No notifications yet.", "Уведомлений нет.")); st.notes.slice(0, 7).forEach(n => r.push({ k: "note", a: n.summary || n.app || n.appName || "", b: ago(stampOf(n)), c: String(n.body || "").replace(/<[^>]*>/g, "").replace(/\s+/g, " "), hot: n.urgency === 2 }))
        break
      case "network":
        rare = "rare"; kind = link ? "Wi-Fi" : wired ? tr("Wired", "Кабель") : tr("No connection", "Нет связи"); big = stat.rate(stat.rx, gp.ru)
        if (link) { kv(tr("Network", "Сеть"), link.name); bar(tr("Signal", "Сигнал"), link.signalStrength, Math.round(link.signalStrength * 100) + "") }
        bar(tr("Download", "Приём"), Math.sqrt(stat.rx / 12.5e6), stat.rate(stat.rx, gp.ru), "#5fd06f"); bar(tr("Upload", "Отдача"), Math.sqrt(stat.tx / 12.5e6), stat.rate(stat.tx, gp.ru), "#a98af0"); kv(tr("Interface", "Интерфейс"), stat.dev || "—")
        r.push(act(tr("Networks", "Сети"), "Super+M", () => openMenu("wifi"))); r.push(act("Bluetooth", "Super+M", () => openMenu("bt")))
        break
      case "storage":
        rare = stat.disk > 0.88 ? "exotic" : "rare"; kind = tr("System disk", "Системный диск"); big = Math.round(stat.disk * 100) + " %"
        bar(tr("Used", "Занято"), stat.disk, Math.round(stat.disk * 100) + " %", stat.disk > 0.88 ? gp.gold : "#f2f2f0"); kv(tr("Free", "Свободно"), stat.bytes(stat.diskFree * 1e9, gp.ru)); kv(tr("Total", "Всего"), stat.bytes(stat.diskTotal * 1e9, gp.ru))
        kv(tr("Downloads", "Загрузки"), stat.bytes(dl.size, gp.ru)); if (d.trash) kv(tr("Trash", "Корзина"), d.trash.n ? stat.bytes(d.trash.size, gp.ru) : tr("empty", "пусто"))
        r.push(act(tr("What takes the space", "Чем занят диск"), "gdu", () => { close(); run(["omarchy-launch-tui", "gdu", Quickshell.env("HOME")]) }))
        r.push(act(tr("Open files", "Открыть файлы"), "", () => { close(); run(["xdg-open", Quickshell.env("HOME")]) }))
        break
      case "power":
        rare = "uncommon"; kind = !stat.hasBat ? tr("Mains", "От сети") : stat.charging ? tr("Charging", "Заряжается") : tr("On battery", "От батареи"); big = Math.round(stat.charge * 100) + " %"
        bar(tr("Charge", "Заряд"), stat.charge, Math.round(stat.charge * 100) + " %", gp.gold); if (stat.batTime > 0) kv(stat.charging ? tr("Full in", "До полного") : tr("Left", "Осталось"), stat.span(stat.batTime, gp.ru))
        if (d.battery) { kv(tr("Draw", "Расход"), d.battery.watts.toFixed(1).replace(".", gp.ru ? "," : ".") + tr(" W", " Вт")); if (d.battery.health) bar(tr("Health", "Здоровье"), d.battery.health, Math.round(d.battery.health * 100) + " %", "#5fd06f"); if (d.battery.cycles) kv(tr("Cycles", "Циклов"), d.battery.cycles) }
        r.push(act(tr("Shut down menu", "Меню выключения"), "", () => { close(); host.powerOpen = true }))
        break
      case "services":
        rare = down ? "exotic" : "uncommon"; kind = "systemd"; big = down ? String(down) : tr("OK", "Норма")
        if (!down) txt(tr("No failed services.", "Служб с ошибками нет.")); (d.failed || []).slice(0, 5).forEach(u => r.push(act(u, tr("log", "журнал"), () => { close(); run(["omarchy-launch-tui", "bash", "-c", "journalctl -b -u \"$1\" || journalctl --user -b -u \"$1\"", "_", u]) })))
        if (boxes.length) { head(tr("Containers", "Контейнеры")); boxes.slice(0, 6).forEach(b => kv(b.name, b.up ? tr("running", "работает") : tr("stopped", "остановлен"))) }
        if (d.tailscale) { head("Tailscale"); kv(d.tailscale.up ? tr("Devices online", "Устройств в сети") : tr("State", "Состояние"), d.tailscale.up ? d.tailscale.online + tr(" of ", " из ") + d.tailscale.all : tr("off", "выключен")) }
        break
      case "system":
        kind = stat.cores + tr(" cores", gp.ru && stat.cores % 10 === 1 ? " ядро" : " ядер") + " · " + tr("up ", "работает ") + stat.span(stat.up, gp.ru); big = Math.round(stat.cpu * 100) + " %"
        bar(tr("Processor", "Процессор"), stat.cpu, Math.round(stat.cpu * 100) + " %"); bar(tr("Memory", "Память"), stat.mem, stat.memUsed.toFixed(1).replace(".", gp.ru ? "," : ".") + tr(" GB", " ГБ")); bar(tr("Temperature", "Нагрев"), (stat.temp - 30) / 70, Math.round(stat.temp) + "°", stat.temp >= 85 ? gp.alert : "#f2f2f0")
        kv(tr("Load", "Нагрузка"), stat.load.toFixed(2).replace(".", gp.ru ? "," : ".")); head(tr("Programs by memory", "Программы по памяти")); (d.programs || []).forEach(p => kv(p.name, p.cpu + " %   " + stat.bytes(p.mem, gp.ru)))
        r.push(act(tr("Task manager", "Диспетчер задач"), "btop", () => { close(); run(["omarchy-launch-or-focus-tui", "btop"]) }))
        break
      case "timer":
        rare = "uncommon"; var ts = host.timers; kind = ts.running ? tr("Running", "Идёт") : tr("Focus", "Фокус"); big = ts.running ? ts.fmt(ts.remaining) : "0:00"
        if (ts.running) { bar(tr("Left", "Осталось"), ts.frac, ts.fmt(ts.remaining), "#5fd06f"); r.push(act(tr("Stop", "Остановить"), "", () => ts.cancel())); r.push(act(tr("5 more minutes", "Ещё 5 минут"), "", () => ts.add(5))) }
        else [5, 15, 25, 45].forEach(x => r.push(act(many(x, "минута", "минуты", "минут", "minute"), x === 25 ? tr("one focus", "один фокус") : "", () => ts.start(x))))
        r.push(act(ts.alarmOn ? tr("Alarm at ", "Будильник на ") + ts.alarm : tr("Alarm is off", "Будильник выключен"), ts.alarmOn ? tr("turn off", "выключить") : tr("turn on ", "включить на ") + ts.alarm, () => ts.toggleAlarm()))
        break
      case "calendar":
        rare = "rare"; kind = now.toLocaleDateString(gp.locale, "dddd"); big = String(now.getDate()); r.push({ k: "cal" })
        head(tr("Reminders", "Напоминания")); if (!st.reminders.length) txt(tr("None. New one: Super+Ctrl+R.", "Нет. Новое: Super+Ctrl+R.")); st.reminders.slice(0, 4).forEach(x => kv(x.message || x.label, x.atTime || ""))
        break
      case "tasks":
        rare = "exotic"; kind = todo.length ? tr("Done ", "Сделано ") + (todo.length - undone) + tr(" of ", " из ") + todo.length : tr("Empty", "Пусто"); big = String(undone)
        todo.slice(0, 11).forEach((x, i) => r.push(act(x.text, "", () => { var l = todo.slice(); l[i] = { text: x.text, done: !x.done }; saveTodo(l) }, { check: true, done: x.done, i: i })))
        r.push(adding ? { k: "input" } : act(tr("Add a task", "Добавить задачу"), "A", () => { adding = true }))
        break
      case "downloads":
        rare = "uncommon"; kind = many(dl.n, "файл", "файла", "файлов", "file") + " · " + stat.bytes(dl.size, gp.ru); big = String(dl.today || 0); r.push({ k: "text", t: tr("Files over the last day: ", "Файлов за сутки: ") + (dl.today || 0) + "." })
        dl.last.forEach(f => r.push(act(f.name, f.folder ? tr("folder", "папка") : stat.bytes(f.size, gp.ru), () => { close(); run(["xdg-open", dl.dir + "/" + f.name]) }))); r.push(act(tr("Open the folder", "Открыть папку"), "", () => { close(); run(["xdg-open", dl.dir]) }))
        break
      case "updates":
        rare = updates.n > 0 ? "rare" : "common"; kind = tr("Packages", "Пакеты"); big = updates.n >= 0 ? String(updates.n) : "—"
        if (updates.n === -2) txt(tr("Checking…", "Проверяю…")); else if (updates.n === -1) txt(tr("Could not check: no network or the package database is busy.", "Узнать не вышло: нет сети или база пакетов занята.")); else if (!updates.n) txt(tr("Everything is up to date.", "Всё свежее."))
        updates.list.forEach(x => kv(x[0], x[1])); if (updates.n > updates.list.length) txt(tr("and ", "и ещё ") + (updates.n - updates.list.length) + (gp.ru ? "" : " more"))
        if (updates.n > 0) r.push(act(tr("Update in a terminal", "Обновить в терминале"), "omarchy update", () => { close(); run(["omarchy-launch-floating-terminal-with-presentation", "omarchy-update"]) }))
        break
      case "copies":
        rare = "rare"; kind = tr("System snapshots", "Снимки системы"); big = snapAt ? stat.span(now / 1000 - snapAt, gp.ru) : "—"
        if (!snapAt) txt(tr("No snapshots found.", "Снимков нет.")); (d.snapshots || []).forEach(s => kv(s.name === "root" ? tr("System", "Система") : tr("Home", "Домашний каталог"), new Date(s.t * 1000).toLocaleString(gp.locale, "d MMMM, HH:mm")))
        r.push(act(tr("Take a snapshot", "Сделать снимок"), tr("asks for the password", "спросит пароль"), () => { close(); run(["omarchy-launch-floating-terminal-with-presentation", "omarchy-snapshot create"]) }))
        break
    }
    return { rows: r, rare: rare, kind: kind, big: big }
  }
  // номера строк, которые можно выбрать
  readonly property var acts: { var o = []; detail.rows.forEach((x, i) => { if (x.k === "act") o.push(i) }); return o }
  onActsChanged: if (row >= acts.length) row = Math.max(0, acts.length - 1)
  property bool adding: false

  function open(id) {
    sel = id
    if (id === "desktop") { close(); host.overviewOpen = true }
    else if (id === "prefs") { close(); host.prefsOpen = true }
    else { near = true; row = 0 }
  }
  function go(x) { if (x && x.go) x.go() }
  // ближайшее место в сторону стрелки
  function toward(dx, dy) {
    var c = cur, best = null, q = 1e9
    places.forEach(p => { if (p.id === c.id) return
      var a = p.x - c.x, b = p.y - c.y, f = a * dx + b * dy, s = Math.abs(a * dy) + Math.abs(b * dx)
      if (f > 12 && s < f * 2.6 && f + s * 1.7 < q) { q = f + s * 1.7; best = p } })
    if (best) sel = best.id
  }
  readonly property var tabs: [["loadouts", tr("Loadouts", "Комплекты")], ["player", tr("Player", "Плеер")], ["map", tr("Director", "Директор")], ["character", tr("Character", "Персонаж")]]
  function tab(id) {
    if (id === "map") { near = false; return }
    close()
    if (id === "loadouts") host.overviewOpen = true; else if (id === "player") host.openFullPlayer(); else host.settingsOpen = true
  }

  Item {
    id: keysItem
    focus: true
    Keys.onPressed: e => {
      if (win.adding) return
      var k = e.key, s = String(e.text).toLowerCase(), i = s === "" ? -1 : "ролдйуфч".indexOf(s)
      if (e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return
      if (i >= 0) s = "hjklqeax"[i]
      e.accepted = true
      var enter = k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space, up = k === Qt.Key_Up || s === "k", dn = k === Qt.Key_Down || s === "j", lf = k === Qt.Key_Left || s === "h", rt = k === Qt.Key_Right || s === "l"
      if (s === "q") win.tab("player")
      else if (s === "e") win.tab("character")
      else if (win.near) {
        var order = win.places.filter(p => p.id !== "desktop" && p.id !== "prefs").map(p => p.id), at = order.indexOf(win.sel), n = win.acts.length
        if (k === Qt.Key_Escape || k === Qt.Key_Backspace) win.near = false
        else if (win.sel === "calendar" && (up || dn)) win.month += dn ? 1 : -1
        else if (up && n) win.row = (win.row + n - 1) % n
        else if (dn && n) win.row = (win.row + 1) % n
        else if (lf || rt) win.sel = order[(at + (rt ? 1 : -1) + order.length) % order.length]
        else if (enter) win.go(win.detail.rows[win.acts[win.row]])
        else if (s === "a" && win.sel === "tasks") win.adding = true
        else if (s === "x" && win.sel === "tasks") { var x = win.detail.rows[win.acts[win.row]]; if (x && x.check) { var l = win.todo.slice(); l.splice(x.i, 1); win.saveTodo(l) } }
        else e.accepted = false
      }
      else if (k === Qt.Key_Escape) win.close()
      else if (up) win.toward(0, -1); else if (dn) win.toward(0, 1); else if (lf) win.toward(-1, 0); else if (rt) win.toward(1, 0)
      else if (enter) win.open(win.sel)
      else e.accepted = false
    }
  }

  // ── карта ── камера: вблизи место уходит влево, остальное гаснет
  readonly property real u: Math.min(width / 1440, height / 900)
  property real z: near ? 1 : 0
  Behavior on z { NumberAnimation { duration: 520; easing.type: Easing.InOutCubic } }
  property real fx: cur ? cur.x : 720
  property real fy: cur ? cur.y : 330
  property real fr: cur ? cur.r : 100
  Behavior on fx { enabled: win.z > 0; NumberAnimation { duration: 460; easing.type: Easing.InOutCubic } }
  Behavior on fy { enabled: win.z > 0; NumberAnimation { duration: 460; easing.type: Easing.InOutCubic } }
  Behavior on fr { enabled: win.z > 0; NumberAnimation { duration: 460; easing.type: Easing.InOutCubic } }
  readonly property real zoom: 1 + (Math.max(1.5, Math.min(3.4, 190 / fr)) - 1) * z

  Rectangle { anchors.fill: parent; color: "#0a0d14"; opacity: win.k }
  Image {
    anchors.fill: parent; opacity: win.k
    source: win.visible ? Qt.resolvedUrl("guardian/sky.webp") : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true
    // небо отстаёт от карты
    scale: 1.02 + 0.10 * win.z + 0.05 * (1 - win.k)
    transform: Translate { x: (720 - win.fx) * 0.06 * win.z * win.u; y: (450 - win.fy) * 0.06 * win.z * win.u }
  }
  Rectangle { anchors.fill: parent; color: gp.accent; opacity: gp.emblem === "neutral" ? 0 : 0.055 * win.k }
  MouseArea { anchors.fill: parent; onClicked: win.near ? win.near = false : win.close() }

  Item {
    id: stage
    width: 1440; height: 900
    anchors.centerIn: parent
    scale: win.u; opacity: win.k

    Item {
      id: map
      width: 1440; height: 900
      transform: [
        Scale { origin.x: win.fx; origin.y: win.fy; xScale: win.zoom * (0.94 + 0.06 * win.k); yScale: xScale },
        Translate { x: (420 - win.fx) * win.z; y: (430 - win.fy) * win.z }]

      // линии карты и солнце
      Item {
        anchors.fill: parent; opacity: 1 - 0.75 * win.z
        Rectangle { x: 720; y: 60; width: 1; height: 580; color: Qt.rgba(1, 1, 1, 0.13) }
        Rectangle { x: 86; y: 400; width: 1268; height: 1; color: Qt.rgba(1, 1, 1, 0.13) }
        Shape {
          preferredRendererType: Shape.CurveRenderer
          ShapePath { strokeColor: Qt.rgba(1, 1, 1, 0.15); strokeWidth: 1; fillColor: "transparent"
            PathAngleArc { centerX: 720; centerY: 330; radiusX: 210; radiusY: 210; sweepAngle: 360 } PathAngleArc { centerX: 720; centerY: 470; radiusX: 330; radiusY: 330; sweepAngle: 360 }
            PathAngleArc { centerX: 720; centerY: 470; radiusX: 470; radiusY: 470; sweepAngle: 360 } PathAngleArc { centerX: 720; centerY: 470; radiusX: 640; radiusY: 640; sweepAngle: 360 } }
          ShapePath { strokeColor: Qt.rgba(1, 1, 1, 0.1); strokeWidth: 1; fillColor: "transparent"; PathSvg { path: "M300 130L720 400L1140 130M720 330L206 520M720 330L1236 508" } }
          ShapePath { strokeColor: Qt.rgba(0.94, 0.86, 0.63, 0.7); strokeWidth: 1; fillColor: "transparent"
            PathSvg { path: { var s = ""; for (var i = 0; i < 24; i++) { var a = i * Math.PI / 12, w = i % 2 ? 4 : 7, p = (x, y) => (720 + x * Math.cos(a) - y * Math.sin(a)).toFixed(1) + " " + (18 + x * Math.sin(a) + y * Math.cos(a)).toFixed(1); s += "M" + p(0, -92) + "L" + p(w, -62) + "L" + p(0, -48) + "L" + p(-w, -62) + "Z" } return s } } }
          ShapePath { strokeColor: "#f0dba0"; strokeWidth: 1; fillColor: Qt.rgba(0.85, 0.66, 0.28, 0.35); PathAngleArc { centerX: 720; centerY: 18; radiusX: 44; radiusY: 44; sweepAngle: 360 } }
          ShapePath { strokeColor: Qt.rgba(0.94, 0.86, 0.63, 0.8); strokeWidth: 1; fillColor: "transparent"; PathAngleArc { centerX: 720; centerY: 18; radiusX: 30; radiusY: 30; sweepAngle: 360 } }
        }
        Rectangle { x: 470; y: 736; width: 500; height: 1; color: Qt.rgba(1, 1, 1, 0.25) }
      }

      Repeater {
        model: win.places
        Item {
          id: pl
          required property var modelData
          required property int index
          readonly property var p: modelData
          readonly property bool cur: win.sel === p.id
          readonly property bool hot: cur && !win.near
          x: p.x; y: p.y
          opacity: cur ? 1 : 1 - 0.86 * win.z
          scale: 0.86 + 0.14 * win.k

          // планета
          Item {
            visible: !!pl.p.art
            Shape {
              preferredRendererType: Shape.CurveRenderer; opacity: 1 - win.z * 0.5
              ShapePath { strokeColor: Qt.rgba(1, 1, 1, 0.42); strokeWidth: 1; fillColor: "transparent"; PathAngleArc { radiusX: pl.p.r + 9; radiusY: radiusX; sweepAngle: 360 } }
              ShapePath { strokeColor: Qt.rgba(1, 1, 1, 0.5); strokeWidth: 4; fillColor: "transparent"; strokeStyle: ShapePath.DashLine; dashPattern: [0.25, 1.25]; capStyle: ShapePath.FlatCap; PathAngleArc { radiusX: pl.p.r + 15; radiusY: radiusX; sweepAngle: 360 } }
              ShapePath { strokeColor: Qt.rgba(1, 1, 1, 0.18); strokeWidth: 1; fillColor: "transparent"; PathAngleArc { radiusX: pl.p.r + 27; radiusY: radiusX; sweepAngle: 360 } }
            }
            Image { x: -width / 2; y: -height / 2; width: pl.p.r * 2.32; height: width; source: pl.p.art && win.visible ? Qt.resolvedUrl("guardian/" + pl.p.art + ".webp") : ""; asynchronous: true; mipmap: true }
            GdMark { visible: pl.p.id === "system"; x: -54; y: -54; width: 108; height: 108; kind: gp.emblem; color: gp.emblem === "neutral" || gp.light ? "#ffffff" : gp.mix(gp.accent, Qt.color("#ffffff"), 0.15); hole: "transparent" }
          }
          // рабочий стол — круглый узел
          Item {
            visible: pl.p.id === "desktop"
            Rectangle { x: -54; y: -54; width: 108; height: 108; radius: 54; color: Qt.rgba(0.04, 0.05, 0.07, 0.72); border { width: 2; color: Qt.rgba(1, 1, 1, 0.9) } }
            Rectangle { x: -63; y: -63; width: 126; height: 126; radius: 63; color: "transparent"; border { width: 1; color: Qt.rgba(1, 1, 1, 0.45) } }
            GdIcon { x: -25; y: -25; size: 50; kind: "desk"; color: "#ffffff" }
          }
          // боковые ромбы
          Item {
            visible: pl.p.id === "timer" || pl.p.id === "prefs"
            Rectangle { x: -20; y: -20; width: 40; height: 40; rotation: 45; antialiasing: true; color: pl.hot ? gp.alpha(gp.mix(gp.night, gp.accent, 0.5), 0.95) : Qt.rgba(0.047, 0.06, 0.08, 0.6); border { width: 1; color: Qt.rgba(1, 1, 1, pl.hot ? 1 : 0.6) } }
            GdIcon { x: -11; y: -11; size: 22; kind: pl.p.icon || ""; color: "#ffffff" }
          }
          // шестигранники
          Shape {
            visible: !!pl.p.hex; preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeColor: Qt.rgba(1, 1, 1, pl.hot ? 1 : 0.35); strokeWidth: pl.hot ? 2 : 1; fillColor: "transparent"; PathSvg { path: "M0 -41L35 -20V20L0 41L-35 20V-20Z" } }
            ShapePath { strokeColor: Qt.rgba(1, 1, 1, 0.7); strokeWidth: 1; fillColor: pl.p.hex || "transparent"; PathSvg { path: "M0 -35L30 -17.5V17.5L0 35L-30 17.5V-17.5Z" } }
          }
          GdIcon { visible: !!pl.p.hex; x: -16; y: -16; size: 32; kind: pl.p.hex ? pl.p.icon : ""; color: "#ffffff" }
          // выбор
          Rectangle { visible: !pl.p.hex && pl.p.id !== "timer" && pl.p.id !== "prefs"; opacity: pl.hot ? 1 : 0; property real q: pl.p.r + (pl.hot ? 3 : 14); x: -q; y: -q; width: 2 * q; height: 2 * q; radius: q; color: "transparent"; border { width: 2.6; color: "#ffffff" } Behavior on q { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } } Behavior on opacity { NumberAnimation { duration: 120 } } }

          // подписи
          Column {
            readonly property bool side: pl.p.id === "desktop"
            opacity: (1 - win.z) * (pl.p.id === "timer" || pl.p.id === "prefs" ? (pl.hot ? 1 : 0) : 1)
            x: side ? 88 : pl.p.id === "timer" ? -20 : pl.p.id === "prefs" ? -130 : -170; y: side ? -26 : pl.p.hex ? 46 : pl.p.r + (pl.p.icon ? 8 : 32); width: side ? 300 : pl.p.icon && !pl.p.hex ? 150 : 340
            Place { visible: !pl.p.hex; width: parent.width + (parent.side ? 0 : 5); horizontalAlignment: parent.side || pl.p.id === "timer" ? Text.AlignLeft : pl.p.id === "prefs" ? Text.AlignRight : Text.AlignHCenter; text: pl.p.t; font.pixelSize: pl.p.icon ? 14 : 18; font.letterSpacing: pl.p.icon ? 2 : 5.4 }
            T { visible: !!pl.p.hex; anchors.horizontalCenter: parent.horizontalCenter; text: pl.p.t; font.pixelSize: 12; color: pl.hot ? "#ffffff" : win.soft }
            Row {
              visible: !!pl.p.sub; spacing: 8
              anchors.horizontalCenter: parent.side ? undefined : parent.horizontalCenter
              T { text: pl.p.sub || ""; style: Text.Outline; styleColor: Qt.rgba(0, 0, 0, 0.5) }
              Item { visible: (pl.p.mark || 0) > 0; width: 13; height: 16; Rectangle { anchors.centerIn: parent; width: 9; height: 9; rotation: 45; antialiasing: true; color: gp.rarity("exotic").top; border { width: 1; color: "#f3dc7a" } } }
            }
          }
          // число у шестигранника
          Rectangle { visible: !!pl.p.hex && (pl.p.mark || 0) > 0; opacity: 1 - win.z; x: 14; y: -42; width: Math.max(18, mk.implicitWidth + 9); height: 18; radius: 3; color: "#5a4a10"; border { width: 1; color: "#e2bf3f" } T { id: mk; anchors.centerIn: parent; text: pl.p.mark || ""; color: "#f3dc7a"; font { pixelSize: 11; weight: Font.Bold } } }

          Item {
            x: -pl.p.r; y: -pl.p.r; width: pl.p.r * 2; height: width
            HoverHandler { enabled: !win.near; cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered) win.sel = pl.p.id }
            MouseArea { anchors.fill: parent; enabled: win.z < 0.5; onClicked: win.open(pl.p.id) }
          }
        }
      }
    }

    // ── рамка, шапка ──
    Rectangle { x: 16; y: 14; width: 1408; height: 872; color: "transparent"; border { width: 1; color: Qt.rgba(1, 1, 1, 0.34) } }
    Rectangle { x: 24; y: 22; width: 1392; height: 856; color: "transparent"; border { width: 1; color: Qt.rgba(1, 1, 1, 0.12) } }
    GdMark { x: 47; y: 39; width: 42; height: 42; kind: gp.emblem; color: "#ffffff"; hole: "#0a0d14" }
    T { x: 102; y: 38; text: win.now.toLocaleDateString(gp.locale, "dddd, d MMMM").toUpperCase(); color: "#ffffff"; font { pixelSize: 19; weight: Font.Bold; letterSpacing: 0.6 } }
    T {
      x: 102; y: 62; color: "#b9bec0"; font { pixelSize: 14; letterSpacing: 0.4 }
      // неделя по ISO
      text: { var t = new Date(win.now.getFullYear(), win.now.getMonth(), win.now.getDate()); t.setDate(t.getDate() + 3 - (t.getDay() + 6) % 7); var w = new Date(t.getFullYear(), 0, 4); return win.tr("WEEK ", "НЕДЕЛЯ ") + (1 + Math.round(((t - w) / 864e5 - 3 + (w.getDay() + 6) % 7) / 7)) + "  ·  " + Qt.formatTime(win.now, "HH:mm") }
    }
    Row {
      anchors { right: parent.right; rightMargin: 52 } y: 34; spacing: 26
      GdKey { anchors.verticalCenter: parent.verticalCenter; pal: gp; cap: "Q"; ink: win.soft; size: 13 }
      Repeater {
        model: win.tabs
        Item { id: tb; required property var modelData; readonly property bool cur: modelData[0] === "map"; width: tt.implicitWidth; height: 34
          T { id: tt; anchors.verticalCenter: parent.verticalCenter; text: tb.modelData[1].toUpperCase(); color: tb.cur || th.hovered ? "#ffffff" : win.soft; font { pixelSize: 14; weight: Font.DemiBold; letterSpacing: 0.7 } }
          Rectangle { visible: tb.cur; anchors.bottom: parent.bottom; width: parent.width; height: 3; color: "#ffffff" }
          HoverHandler { id: th; cursorShape: Qt.PointingHandCursor }
          MouseArea { anchors.fill: parent; onClicked: win.tab(tb.modelData[0]) } }
      }
      GdKey { anchors.verticalCenter: parent.verticalCenter; pal: gp; cap: "E"; ink: win.soft; size: 13 }
    }

    // ── вблизи: имя места и сведения ──
    Column {
      x: 220; width: 400; y: 690; opacity: Math.max(0, win.z * 2 - 1); visible: opacity > 0
      Place { width: parent.width; text: win.cur ? win.cur.t : ""; font { pixelSize: 34; letterSpacing: 10 } }
    }
    GdTip {
      id: tip
      x: 830 + (1 - win.z) * 40; width: 480
      height: Math.min(implicitHeight, 720)
      y: 450 - height / 2 + 10
      opacity: Math.max(0, win.z * 2 - 1); visible: opacity > 0
      pal: gp; rarity: win.detail.rare || "common"; title: win.cur ? win.cur.t : ""; kind: win.detail.kind || ""
      keys: win.acts.length ? [["↑↓", win.tr("Row", "Строка")], ["↵", win.tr("Do it", "Сделать")]].concat(win.sel === "tasks" ? [["X", win.tr("Remove", "Убрать")]] : []) : win.sel === "calendar" ? [["↑↓", win.tr("Month", "Месяц")]] : [["←→", win.tr("Next place", "Соседнее место")]]
      MouseArea { parent: tip; anchors.fill: parent; z: -1 }
      T { visible: text !== ""; text: win.detail.big || ""; color: "#ffffff"; font { pixelSize: 34; weight: Font.DemiBold; letterSpacing: -0.8 } }
      Rectangle { width: 452; height: 1; color: Qt.rgba(1, 1, 1, 0.14) }
      Repeater {
        model: win.near ? win.detail.rows.length : 0
        Item {
          id: ln
          required property int index
          readonly property var r: win.detail.rows[index] || ({ k: "" })
          readonly property bool lit: r.k === "act" && win.acts[win.row] === index
          width: 452
          height: ({ bar: 20, kv: 21, head: 30, act: 34, note: 42, input: 36, cal: 214 })[r.k] || tx.implicitHeight + 4
          GdBar { visible: ln.r.k === "bar"; pal: gp; width: 452; labelW: 112; valueW: 74; ink: tip.ink; label: ln.r.a || ""; v: ln.r.k === "bar" ? ln.r.v : 0; value: ln.r.s || ""; tint: ln.r.c || "#f2f2f0" }
          T { visible: ln.r.k === "kv"; width: 262; text: ln.r.a || ""; color: win.dim; font.pixelSize: 14 }
          T { visible: ln.r.k === "kv"; anchors.right: parent.right; text: ln.r.k === "kv" ? String(ln.r.b) : ""; color: "#ffffff"; font.pixelSize: 14 }
          T { visible: ln.r.k === "head"; y: 10; text: ln.r.k === "head" ? ln.r.t.toUpperCase() : ""; color: win.dim; font { pixelSize: 11; weight: Font.DemiBold; letterSpacing: 1.4 } }
          T { id: tx; visible: ln.r.k === "text"; width: 452; wrapMode: Text.Wrap; elide: Text.ElideNone; text: ln.r.k === "text" ? ln.r.t : ""; font.pixelSize: 14 }
          // уведомление
          Item { visible: ln.r.k === "note"; anchors.fill: parent
            Rectangle { y: 3; width: 3; height: 34; color: ln.r.hot ? gp.gold : Qt.rgba(1, 1, 1, 0.3) }
            T { x: 12; width: 320; text: ln.r.k === "note" ? ln.r.a : ""; color: "#ffffff"; font { pixelSize: 14; weight: Font.DemiBold } }
            T { anchors.right: parent.right; text: ln.r.k === "note" ? ln.r.b : ""; color: win.dim; font.pixelSize: 12 }
            T { x: 12; y: 20; width: 440; text: ln.r.k === "note" ? ln.r.c : ""; color: win.dim } }
          // действие
          Rectangle {
            visible: ln.r.k === "act"; anchors.fill: parent
            color: ln.lit ? Qt.rgba(1, 1, 1, 0.13) : ah.containsMouse ? Qt.rgba(1, 1, 1, 0.07) : "transparent"; border { width: 1; color: ln.lit ? "#ffffff" : Qt.rgba(1, 1, 1, 0.16) }
            Rectangle { visible: !!ln.r.check; x: 12; width: 11; height: 11; rotation: 45; antialiasing: true; anchors.verticalCenter: parent.verticalCenter; color: ln.r.done ? gp.gold : "transparent"; border { width: 1.4; color: ln.r.done ? gp.gold : "#ffffff" } }
            T { x: ln.r.check ? 36 : 12; anchors.verticalCenter: parent.verticalCenter; width: 440 - x - an.implicitWidth - 20; text: ln.r.k === "act" ? ln.r.t : ""; color: ln.r.done ? win.dim : "#ffffff"; font { pixelSize: 14; strikeout: !!ln.r.done } }
            T { id: an; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } text: ln.r.note || ""; color: win.dim; font.pixelSize: 12 }
            MouseArea { id: ah; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { win.row = Math.max(0, win.acts.indexOf(ln.index)); win.go(ln.r) } }
          }
          Loader { active: ln.r.k === "input"; anchors.fill: parent; sourceComponent: field }
          Loader { active: ln.r.k === "cal"; anchors.fill: parent; sourceComponent: calendar }
        }
      }
    }

    // ── подвал ──
    Row {
      anchors { right: parent.right; rightMargin: 44; bottom: parent.bottom; bottomMargin: 30 } spacing: 22
      Repeater {
        model: win.near ? [["←→", win.tr("Place", "Место")], ["Esc", win.tr("Back", "Назад")]] : [["←→", win.tr("Place", "Место")], ["↵", win.tr("Zoom in", "Приблизить")], ["Esc", win.tr("Close", "Закрыть")]]
        GdKey { required property var modelData; pal: gp; cap: modelData[0]; label: modelData[1]; ink: win.soft; size: 13 }
      }
    }
  }

  Component {
    id: field
    Rectangle {
      color: Qt.rgba(1, 1, 1, 0.08); border { width: 1; color: gp.gold }
      TextInput {
        anchors { fill: parent; leftMargin: 12; rightMargin: 12 } verticalAlignment: TextInput.AlignVCenter; clip: true
        color: "#ffffff"; selectionColor: gp.accent; font { family: gp.font; pixelSize: 14 }
        Component.onCompleted: forceActiveFocus()
        function done() { win.adding = false; keysItem.forceActiveFocus() }
        onAccepted: { var t = text.trim(); if (t !== "") win.saveTodo(win.todo.concat([{ text: t, done: false }])); done() }
        Keys.onEscapePressed: done()
      }
    }
  }
  Component {
    id: calendar
    Item {
      id: cal
      readonly property date first: new Date(win.now.getFullYear(), win.now.getMonth() + win.month, 1)
      readonly property int shift: (first.getDay() + 6) % 7
      readonly property int days: new Date(first.getFullYear(), first.getMonth() + 1, 0).getDate()
      T { text: { var s = gp.locale.standaloneMonthName(cal.first.getMonth(), Locale.LongFormat) + " " + cal.first.getFullYear(); return s.charAt(0).toUpperCase() + s.slice(1) } color: "#ffffff"; font { pixelSize: 15; weight: Font.DemiBold } }
      Repeater { model: 7; T { required property int index; x: index * 64; y: 26; width: 60; horizontalAlignment: Text.AlignHCenter; text: gp.locale.dayName((index + 1) % 7, Locale.ShortFormat); color: win.dim; font.pixelSize: 11 } }
      Repeater {
        model: cal.days
        Rectangle { required property int index; readonly property bool today: win.month === 0 && index + 1 === win.now.getDate(); readonly property int c: (index + cal.shift) % 7
          x: c * 64; y: 44 + Math.floor((index + cal.shift) / 7) * 28; width: 60; height: 24; color: today ? gp.rarity("exotic").top : Qt.rgba(1, 1, 1, 0.05)
          T { anchors.centerIn: parent; text: parent.index + 1; color: parent.today ? "#ffffff" : parent.c > 4 ? win.dim : win.soft; font.weight: parent.today ? Font.Bold : Font.Normal } }
      }
    }
  }
}
