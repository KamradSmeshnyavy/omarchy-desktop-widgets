import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Wayland
import QtQuick
import qs.Commons as Commons
import "glyph" as Glyph
import "sheet" as SheetUi
import "dotmatrix" as DotMatrix
import "voyage" as Voy

// Виджеты рабочего стола: часы, now playing, визуализатор cava, кольца системы,
// и дашборд, выезжающий из-под бара / рамки (Dashboard.qml, IPC widgets toggleDashboard).
// Окна на слое Bottom — над обоями и под окнами, клики проходят насквозь (кроме
// кнопок плеера). Настройки — ~/.config/omarchy/widgets.json (Customizer → Widgets),
// применяются на лету. Данные (cava, /proc, MPRIS) собираются здесь один раз на все мониторы.
Item {
  id: root

  readonly property string home: Quickshell.env("HOME")
  readonly property string configPath: home + "/.config/omarchy/widgets.json"

  readonly property var defaults: ({
    clock: true,
    clockStyle: "big",          // big stacked terminal minimal vitreus yami
    clockVitreusLayout: "rule", // vitreus: rule (часы над минутами) pipe digital
    clockVitreusSize: 1.4,
    sysinfoStyle: "rings",      // rings vitreus (карточка-монитор: кольца и график сети) yami (три карточки с графиками)
    clockAnchor: "top-left",
    clock24: true,
    clockSeconds: false,
    media: true,
    mediaAnchor: "bottom-left",
    visualizer: true,
    visualizerStyle: "bars",    // bars mirror wave
    visualizerBars: 48,
    visualizerHeight: 140,
    visualizerAlpha: 0.45,
    visualizerIdle: false,      // показывать и без музыки (cava тогда работает всегда)
    sysinfo: true,
    sysinfoAnchor: "top-right",
    network: false,             // сеть: интерфейс, ↓/↑ и точечный осциллограф (NetWidget, как в NIHIL)
    networkAnchor: "top-left",
    todo: false,                // Todo / заметки (TodoWidget, ~/.config/omarchy/widgets-todo.json)
    todoAnchor: "right",
    todoMax: 8,
    term: false,                // терминал на обоях (TermWidget + omarchy-desk-term: kitty-панель на фоновом слое)
    termAnchor: "top-left",
    quote: false,               // цитата дня (QuoteWidget, свои — ~/.config/omarchy/widgets-quotes.txt)
    quoteAnchor: "bottom-right",
    weather: false,             // погода карточкой (WeatherWidget; город — weatherCity)
    weatherAnchor: "right",
    gdFigure: "core",           // Guardian: фигура в центре Super+M — core, emblem, laptop
    gdHud: "empty",             // Guardian: HUD на столе — empty (только на пустом), always, off
    ndClock: true,              // Nodes: большой номер стола с часами на пустом столе
    ndCorners: true,            // Nodes: два уголка у активного окна, перелетают к следующему
    ndLines: true,              // Nodes: линии по краям окна и размеры, пока его тащат или растягивают
    ndCentre: true,             // Nodes: и линии через центр этого окна
    ndRing: false,              // Nodes: квадрат вокруг курсора, пока зажат Super
    ndRingHide: true,           // сам курсор на это время прячется
    ndRingSize: 68,             // сторона квадрата, px
    ndRingLine: 2,              // толщина линии, px
    ndRingPop: 140,             // появление, мс (0 — сразу)
    ndOverRow: 5,               // Nodes: столов в ряду обзора
    ndOverLive: true,           // превью окон в обзоре живые; false — один снимок
    ndSwipeVol: 1,              // Nodes: громкость жестом Super + четыре пальца, скорость (0 — выключено)
    ndDodge: true,              // Nodes: закреплённое окно отъезжает от курсора, Alt — дойти до него
    ndDrift: 30,                // Nodes, центр (NdCross.qml): насколько панели уплывают от курсора, пикселей видео
    ndTilt: 3,                  // Nodes, центр: наклон панелей к курсору, градусов; 0 — всегда ровно
    ndDim: 50,                  // Nodes, центр: притемнение стола под панелями, %
    ndBob: 5,                   // Nodes: насколько покачиваются строки лаунчера и буфера обмена, пикселей видео; 0 — стоят
    ndTicks: true,              // Nodes: отметки столов у верхнего края, scratchpad — у нижнего, окна прокрутки — справа (NdTicks.qml)
    ndCards: true,              // Nodes: карточка уведомления раскрывается из отметки стола; false — отметка только мигает
    ndCardTime: 6,              // Nodes: сколько секунд карточка на экране (обе читает kamradsmeshnyavy.notifications/NdNotes.qml)
    ndSudo: true,               // Nodes: пароль sudo — окном (NdPass.qml), а не в терминале
    ndKeys: false,              // Nodes: показ нажатых клавиш внизу экрана (NdKeys.qml)
    ndHole: true,               // Nodes: «чёрная дыра» для файлов в правом верхнем углу (NdHole.qml)
    ndHoleSize: 90,
    ndHoleWeb: true,            // … берёт и картинки со страниц (скачивает)
    ndTimer: 25,                // Nodes: таймер — с какой минуты начинать (NdTimer.qml, NdTime.qml)
    ndChime: true,
    ndChimeVol: 70,
    ndRingFor: 60,              // сколько секунд звонит
    ndRipple: 1.5,              // толщина расходящихся квадратов
    ndVolStep: 3,               // Nodes: шаг громкости окна (Super+Shift+колесо), %
    ndNotes: "",                // Nodes: папка заметок; пусто — ~/Notes
    ndPair: "USD RUB",          // Nodes, режим узлов (NdHub.qml): какой курс показывать
    ndWaterGoal: 2000,          // … сколько воды выпить за день, мл; 0 — без панели воды
    ndGlass: 250,               // … сколько прибавляет один стакан
    ndSounds: true,             // Nodes: звуки шагов и нажатий (NdSnd.qml) — если в Customizer включены звуки и пакет nodes
    ndEdgeVol: true,            // Nodes: громкость прокруткой у левого края экрана (NdEdge.qml)
    ndGrey: true,               // Nodes: серый экран при низком заряде (NdLow.qml)…
    ndGreyAt: 15,               // …ниже скольких процентов
    ndSong: true,               // Nodes: что играет — строкой в нижнем левом углу стола (NdSong.qml)
    ndLyricsSide: "bottom",     // Nodes: текст песни (NdLyrics.qml) — у какого края: bottom top
    ndRomaji: true,             // … с ромадзи под японскими строками
    ndStoryName: "",            // Nodes: Spotify Story (NdStory.qml) — имя после «//»; пусто — имя пользователя
    ndStoryBeat: true,          // … вспышки в такт
    ndStoryLyrics: false,       // … текст песни вместо ромба
    ndStoryLen: 15,             // … длина отрывка для записи, с
    ndPlayLyrics: true,         // Nodes: плеер (NdPlay.qml) — с текстом песни внизу
    ndZones: "New_York London Dubai Tokyo",   // Nodes: дашборд (NdDash.qml) — города мирового времени, до четырёх
    ndLone: true,               // Nodes: одно окно на столе — в раме, с отступами от краёв экрана
    playerStyle: "auto",        // вид панели плеера (Super+Alt+M): auto — по райсу
    playerLyrics: true,         // текст песни в плеере (lrclib.net: уходят исполнитель, название, длина); false — не искать
    photo: false,               // фото-рамка (PhotoWidget): папка photoDir или текущие обои
    photoAnchor: "left",
    photoDir: "",
    photoInterval: 10,
    mediaStyle: "default",      // default yami (широкая карточка с визуализатором, видна и без плеера)
    calendar: false,            // календарь месяца (CalWidget; колесо — соседний месяц)
    calendarAnchor: "top-left",
    contrib: false,             // график вкладов GitHub (ContribWidget, нужен githubUser)
    contribAnchor: "bottom-right",
    githubUser: "",
    contribWeeks: 26,
    edgeMargin: 24,             // от внутреннего края бара / рамки до карточки
    edgeMerge: true,            // карточка у кромки бара / рамки встаёт вплотную и сливается с ней (как у Vitreus)
    tint: "accent",             // роль (accent foreground muted) или ключ colors.toml / #hex
    locale: "",                 // язык даты: "" — как в Customizer (customizer.json), иначе системный
    screens: "all",             // all primary
    weatherCity: "",            // город для погоды (open-meteo); пусто — блок погоды с подсказкой
    weatherUnits: "celsius",    // celsius fahrenheit
    desktopWidgets: true,       // false — слой виджетов рабочего стола не создаётся вовсе
    widgetStyle: "style",       // style (по стилю Customizer) · default · dotmatrix
    edgeHover: false,           // открытие дашборда / настроек / лаунчера по наведению на края экрана
    // Дашборд (Dashboard.qml / DotMatrixDashboard.qml) и меню выключения: стиль — BarStyle.qml.
    dashStyle: "default",       // default dotmatrix vitreus pencils rumda
    dashAvatar: "",             // vitreus: картинка карточки пользователя; пусто — ~/.face
    dashFollowBar: true,
    dashAttach: "auto",         // auto attached floating
    dashBackground: "background",
    dashAlpha: 0.94,
    dashRadius: 22,
    dashBorder: false,
    dashMedia: true,
    dashCalendar: true,
    dashWeather: true,
    dashStats: true,
    dashAnimation: "grow",      // grow slide fade liquid
    dashDuration: 340,
    // Домашний экран (HomeScreen.qml): часы, приветствие и плитки на пустом рабочем столе.
    home: false,
    homeName: "",               // имя в приветствии; пусто — $USER
    homeDots: true,             // точечная сетка на фоне
    homeHideWidgets: true,      // прятать виджеты на якорях, пока виден домашний экран
    homeLayout: "auto",        // classic glyph minimal
    homeScale: 1,               // множитель размера раскладки
    homeGreeting: true,
    homeDate: true,
    homeMeta: true,             // glyph: строка погоды, батареи и сети под приветствием
    homeBlink: false,           // мигающее двоеточие часов (glyph)
    homeCards: "auto",         // glyph: glyph — плоские карточки как в glyph-rice · style — материал стиля
    homeWidgets: "weather,calendar,temp,player,system",  // glyph: плитки бенто по порядку
    // Deck (Deck.qml): дашборд из-под нижнего края по наведению.
    deck: false,
    deckSections: "clock,weather,perf,net,media",
    deckScale: 1,
    deckCards: "auto",         // glyph — плоская карточка · style — материал стиля
    deckDelay: 150,             // мс курсора на полосе у края до открытия
    deckLayout: "auto",        // panel compact full
    deckTrigger: "dwell",       // dwell bump
    deckDim: 0.8,               // full: затемнение фона
    // Панель Super+M: drawer — панель настроек DOT-MATRIX (SettingsPanel), quick — Quick из glyph-rice (QuickPanel)
    settingsPanel: "auto",
    // Меню выключения: edge — полоса у края (PowerMenu), glyph — столбец слов Doto из glyph-rice (glyph/GlyphPower)
    powerStyle: "auto",
    // Обзор столов: grid — сетка столов с живыми окнами (Overview), starmap — звёздная карта Space (OverviewStarmap),
    // voyage — его звёздная карта, table — все окна таблицей (OverviewTable, Retro CRT), tree — дерево tmux (OverviewHx, HEX), nodes — карточки на линиях (NdOver)
    overviewStyle: "auto",
    niriZoom: 0.5,              // обзор niri: во сколько раз отдаляется стол
    bootIntro: true,           // заставка Modern при входе в сеанс (BootModern.qml), раз за вход
    settingsSkin: "auto",       // облик панели настроек (Super+Alt+I): auto — по райсу, или space, vitreus, crt, modern, rumda, yami, bruteon, cozytile, surface, unit3, dotmatrix, glyph
    // звёздная карта: начальный режим управления (route — по трассе, free — свободный полёт; F переключает) и вращение планет
    starmapNav: "route",
    starmapSpin: false,
    // Super+Ctrl+V: stock — стоковый менеджер буфера Omarchy, glyph — Clip из glyph-rice (glyph/Clip.qml)
    clipboardPanel: "auto"
  })

  property var raw: ({})
  property var palette: ({})

  function value(key) {
    var v = raw[key]
    v = v === undefined || v === null ? defaults[key] : v
    if (key === "overviewStyle" && v === "auto" && niri) return "niri"   // режим niri — свой обзор у любого райса
    return v === "auto" && partDefaults.default[key] !== undefined ? partFor(key) : v
  }
  // режим niri: его включает hypr/niri.lua в Customizer и пишет «on» / «off» в файл
  property bool niri: false
  FileView {
    path: (Quickshell.env("XDG_STATE_HOME") || root.home + "/.local/state") + "/omarchy/niri"
    printErrors: false; watchChanges: true
    onFileChanged: reload()
    onLoaded: root.niri = text().trim() === "on"
    onLoadFailed: root.niri = false
  }
  // Части райса со значением auto: вид выбирается по активному райсу (style.json "rice" — пишет вкладка «Райсы»
  // Customizer), без райса — по стилю (style.json "id"); стиль liquid — облик Vitreus.
  readonly property string rice: {
    var l = deskStyle.look || {}
    var r = String(l.rice || l.id || "")
    return r === "liquid" ? "vitreus" : r
  }
  readonly property var partDefaults: ({
    "default":   { settingsSkin: "space", homeLayout: "glyph", homeCards: "style", deckLayout: "panel", deckCards: "style", settingsPanel: "drawer", powerStyle: "edge", clipboardPanel: "stock", overviewStyle: "grid" },
    "glyph":     { settingsSkin: "glyph", homeLayout: "glyph", homeCards: "glyph", deckLayout: "panel", deckCards: "glyph", settingsPanel: "quick", powerStyle: "glyph", clipboardPanel: "glyph" },
    "dotmatrix": { settingsSkin: "dotmatrix", homeLayout: "glyph", homeCards: "glyph", deckLayout: "panel", deckCards: "glyph", settingsPanel: "drawer", powerStyle: "edge", clipboardPanel: "stock" },
    // Vitreus: дом — большие часы, Deck — во весь экран, карточки — материал основы, панели растут из бара
    "vitreus":   { settingsSkin: "vitreus", homeLayout: "minimal", homeCards: "style", deckLayout: "full", deckCards: "style", settingsPanel: "glassring", powerStyle: "edge", clipboardPanel: "stock" },
    // surface: меню выключения Cassini (снимок Сатурна), остальное — по стилю
    "cozytile":  { settingsSkin: "cozytile", homeLayout: "minimal", homeCards: "style", deckLayout: "panel", deckCards: "style", settingsPanel: "cozytile", powerStyle: "cozytile", clipboardPanel: "stock" },
    "surface":   { settingsSkin: "surface", homeLayout: "minimal", homeCards: "style", deckLayout: "panel", deckCards: "style", settingsPanel: "surface", powerStyle: "cassini", clipboardPanel: "stock" },
    // свои меню Super+M (MenuShell + menus/Menu*.qml), остальное — как у default
    "bruteon":   { settingsSkin: "bruteon", homeLayout: "glyph", homeCards: "style", deckLayout: "panel", deckCards: "style", settingsPanel: "bruteon", powerStyle: "edge", clipboardPanel: "stock" },
    "yami":      { settingsSkin: "yami", homeLayout: "glyph", homeCards: "style", deckLayout: "panel", deckCards: "style", settingsPanel: "yami", powerStyle: "edge", clipboardPanel: "stock" },
    "rumda":     { settingsSkin: "rumda", homeLayout: "glyph", homeCards: "style", deckLayout: "panel", deckCards: "style", settingsPanel: "rumda", powerStyle: "edge", clipboardPanel: "stock" },
    // Unit-3: Super+M — его радиальный центр управления NieR (NierControl.qml)
    "unit3":     { settingsSkin: "unit3", homeLayout: "minimal", homeCards: "style", deckLayout: "panel", deckCards: "style", settingsPanel: "unit3", powerStyle: "edge", clipboardPanel: "stock" },
    // Space: Super+M — бортовой компьютер (menus/MenuSpace.qml)
    "space":     { settingsSkin: "space", homeLayout: "minimal", homeCards: "style", deckLayout: "panel", deckCards: "style", settingsPanel: "space", powerStyle: "edge", clipboardPanel: "stock", overviewStyle: "voyage" },
    // Retro CRT: Super+M — «Главное меню ЭВМ» (menus/MenuCrt.qml), обзор — все окна таблицей (OverviewTable.qml)
    "crt":       { settingsSkin: "crt", homeLayout: "minimal", homeCards: "style", deckLayout: "panel", deckCards: "style", settingsPanel: "crt", powerStyle: "edge", clipboardPanel: "stock", overviewStyle: "table" },
    // Modern: Super+M — остров из бара (ModernIsland.qml)
    "modern":    { settingsSkin: "modern", homeLayout: "minimal", homeCards: "style", deckLayout: "panel", deckCards: "style", settingsPanel: "modern", powerStyle: "dial", clipboardPanel: "stock", overviewStyle: "modern" },
    // Quest: Super+M — командное меню ролевой игры (menus/MenuQuest.qml)
    "quest":     { settingsSkin: "quest", homeLayout: "minimal", homeCards: "style", deckLayout: "panel", deckCards: "style", settingsPanel: "quest", powerStyle: "edge", clipboardPanel: "stock" },
    // Cozy Room: Super+M — инвентарь предметов комнаты (menus/MenuRoom.qml), дашборд — сама комната (DashRoom.qml)
    "room":      { settingsSkin: "room", homeLayout: "minimal", homeCards: "style", deckLayout: "panel", deckCards: "style", settingsPanel: "room", powerStyle: "edge", clipboardPanel: "stock" },
    // Handheld: Super+M — карманная консоль (menus/MenuHh.qml), дашборд — экран сохранений со змейкой (DashHh.qml)
    "handheld":  { settingsSkin: "handheld", homeLayout: "minimal", homeCards: "style", deckLayout: "panel", deckCards: "style", settingsPanel: "handheld", powerStyle: "edge", clipboardPanel: "stock" },
    // Fantasy: Super+M — редактор спрайтов настроек (menus/MenuFx.qml), дашборд — редактор с вкладками (DashFx.qml)
    "fantasy":   { settingsSkin: "fantasy", homeLayout: "minimal", homeCards: "style", deckLayout: "panel", deckCards: "style", settingsPanel: "fantasy", powerStyle: "edge", clipboardPanel: "stock" },
    "angelos":   { settingsSkin: "space", homeLayout: "minimal", homeCards: "style", deckLayout: "panel", deckCards: "style", settingsPanel: "angelos", powerStyle: "edge", clipboardPanel: "stock" },
    // Mono: Super+M — его KDE Control Station (menus/MenuMono.qml)
    "mono":      { settingsSkin: "mono", homeLayout: "minimal", homeCards: "style", deckLayout: "panel", deckCards: "style", settingsPanel: "mono", powerStyle: "edge", clipboardPanel: "stock" },
    "wired":     { settingsSkin: "wired", homeLayout: "minimal", homeCards: "style", deckLayout: "panel", deckCards: "style", settingsPanel: "wired", powerStyle: "edge", clipboardPanel: "stock" },
    // HEX: Super+M — консоль в духе msfconsole (menus/MenuHx.qml)
    "hex":       { settingsSkin: "hex", homeLayout: "minimal", homeCards: "style", deckLayout: "panel", deckCards: "style", settingsPanel: "hex", powerStyle: "edge", clipboardPanel: "stock", overviewStyle: "tree" },
    // Guardian: Super+M — экран персонажа Destiny 2 (menus/MenuGd.qml), обзор столов — комплекты (OverviewGd.qml)
    "guardian":  { settingsSkin: "space", homeLayout: "minimal", homeCards: "style", deckLayout: "panel", deckCards: "style", settingsPanel: "guardian", powerStyle: "edge", clipboardPanel: "stock", overviewStyle: "loadouts" },
    // Nodes: бара нет, стол — NdDesk.qml и NdFrame.qml; обзор, дашборд, плеер, выключение и Super+M — страницы центра NdCross.qml
    "nodes":     { settingsSkin: "nodes", homeLayout: "minimal", homeCards: "style", deckLayout: "panel", deckCards: "style", settingsPanel: "nodes", powerStyle: "nodes", clipboardPanel: "nodes", overviewStyle: "nodes" }
  })
  function partFor(key) {
    var t = partDefaults[rice] || partDefaults["default"]
    return t[key] !== undefined ? t[key] : partDefaults["default"][key]
  }
  function num(key) {
    var n = Number(value(key))
    return isFinite(n) ? n : Number(defaults[key])
  }
  function flag(key) { return value(key) === true }

  // ── Открепляемые виджеты ───────────────────────────────────────────────
  // <name>Anchor = "free" + <name>Pos { cx, cy, screen } — свободное место (центр в долях экрана);
  // <name>Float = true — на слое поверх окон (DesktopLayer floating). Режим правки — IPC widgets
  // toggleEdit (Super+Ctrl+W): виджеты тащатся мышью, ПКМ — меню. Прежний якорь хранится в
  // <name>AnchorDocked, «Вернуть на место» возвращает его.
  property bool editMode: false

  // Deck: имя экрана, где он открыт ("" — закрыт). Открыт — опрос системы, сети и погоды.
  property string deckOn: ""
  onDeckOnChanged: if (deckOn !== "") weatherFetcher.refreshIfStale()

  // Где сейчас виден домашний экран: { "<экран>": true }. Пока виден — виджеты на якорях этого
  // экрана прячутся (homeHideWidgets), опрос системы и погоды работает.
  property var homeShown: ({})
  readonly property bool homeAny: Object.keys(homeShown).some(function(k) { return homeShown[k] })
  function setHomeShown(screen, on) {
    var o = Object.assign({}, homeShown)
    o[screen] = on
    homeShown = o
    if (on) weatherFetcher.refreshIfStale()
  }
  function homeHides(screen) { return flag("home") && homeShown[screen] === true && value("homeHideWidgets") !== false }
  Timer { interval: 10 * 60 * 1000; repeat: true; running: root.homeAny; onTriggered: weatherFetcher.refreshIfStale() }
  // карточка погоды на столе: при включении и раз в 20 мин (refreshIfStale сам не ходит чаще)
  Timer { interval: 20 * 60 * 1000; repeat: true; running: root.flag("weather"); triggeredOnStart: true; onTriggered: weatherFetcher.refreshIfStale() }
  onEditModeChanged: if (editMode) { dashboardOpen = false; settingsOpen = false; powerOpen = false; overviewOpen = false }
  readonly property var widgetNames: ["clock", "media", "sysinfo", "network", "todo", "quote", "photo", "contrib", "calendar", "weather", "term"]
  readonly property bool anyFloat: widgetNames.some(function(n) {
    return flag(n) && String(value(n + "Anchor")) === "free" && flag(n + "Float")
  })
  readonly property bool anyFree: widgetNames.some(function(n) { return flag(n) && String(value(n + "Anchor")) === "free" })
  // desktopWidgets = false — обычные (на якорях) виджеты не показываются; свободные, которые
  // расставили руками, остаются. HUD Guardian занимает их углы, а у Nodes стол пустой, поэтому с ними — так же.
  readonly property bool deskOff: value("desktopWidgets") === false || (rice === "guardian" && value("gdHud") !== "off") || rice === "nodes"

  // Слить ключи в widgets.json (тот же файл правит Customizer — пишем всё содержимое разом).
  function saveKeys(obj) {
    var next = Object.assign({}, raw)
    for (var k in obj) {
      if (obj[k] === undefined) delete next[k]
      else next[k] = obj[k]
    }
    raw = next
    configFile.setText(JSON.stringify(next, null, 2) + "\n")
  }
  function freeKeys(name, screen, cx, cy) {
    var o = {}
    var a = String(value(name + "Anchor"))
    if (a !== "free") o[name + "AnchorDocked"] = a
    o[name + "Anchor"] = "free"
    o[name + "Pos"] = { cx: Math.round(cx * 10000) / 10000, cy: Math.round(cy * 10000) / 10000, screen: screen }
    return o
  }
  function placeFree(name, screen, cx, cy) { saveKeys(freeKeys(name, screen, cx, cy)) }
  function setFloat(name, on, screen) {
    var o = String(value(name + "Anchor")) === "free" ? {}
      : freeKeys(name, screen, 0.5, 0.5)
    o[name + "Float"] = on
    saveKeys(o)
  }
  function dock(name) {
    var o = {}
    o[name + "Anchor"] = String(value(name + "AnchorDocked") || defaults[name + "Anchor"] || "top-left")
    o[name + "AnchorDocked"] = undefined
    o[name + "Float"] = undefined
    o[name + "Pos"] = undefined
    saveKeys(o)
  }
  // Карточку вытянули из дашборда мышью и отпустили в точке (cx, cy — доли экрана).
  function detachAt(name, screen, cx, cy) {
    var o = freeKeys(name, screen, cx, cy)
    o[name] = true
    o[name + "Float"] = true
    saveKeys(o)
    dashboardOpen = false
  }
  // Карточку из дашборда — на стол поверх окон, под дашбордом (как плеер Vitreus).
  function detach(name) {
    var o = freeKeys(name, focusedScreen ? String(focusedScreen.name) : "", 0.5, 0.22)
    o[name] = true
    o[name + "Float"] = true
    saveKeys(o)
    dashboardOpen = false
  }

  function resolve(spec, fallback) {
    var s = String(spec || "").trim()
    if (s === "") return fallback
    if (s.charAt(0) === "#") return Qt.color(s)
    if (s === "accent") return Commons.Color.accent
    if (s === "foreground") return Commons.Color.foreground
    if (s === "background") return Commons.Color.background
    if (s === "muted") return Commons.Color.muted
    if (s === "urgent") return Commons.Color.urgent
    if (palette[s]) return Qt.color(palette[s])
    return fallback
  }
  readonly property color accent: resolve(value("tint"), Commons.Color.accent)
  readonly property color foreground: Commons.Color.foreground
  readonly property color muted: Commons.Color.muted
  readonly property color background: Commons.Color.background
  // Шрифт обычных (не DOT-MATRIX) карточек: Omarchy или sans профиля шрифтов — токен typeface стиля.
  readonly property string fontFamily: dashStyle.fontFamily
  readonly property string iconFamily: Commons.Style.font.family   // Nerd-иконки — всегда шрифт Omarchy
  // style — по стилю Customizer (~/.config/omarchy/style.json): у DOT-MATRIX — dotmatrix-виджеты, у остальных —
  // обычные виджеты на подложке в материале стиля (WidgetCard). default — прежний вид без подложек.
  readonly property string widgetMode: String(value("widgetStyle"))
  readonly property bool dotmatrixWidgets: widgetMode === "dotmatrix" || (widgetMode === "style" && DotMatrix.Finish.dotmatrix)
  readonly property bool styledWidgets: widgetMode === "style" && !DotMatrix.Finish.dotmatrix
  readonly property bool gdDash: String(value("dashStyle")) === "guardian"
  readonly property bool dotmatrixDash: String(value("dashStyle")) === "dotmatrix"

  property string uiLang: ""
  readonly property bool ru: String(locale.name).indexOf("ru") === 0
  function tr(en, ruText) { return ru ? ruText : en }
  readonly property var locale: {
    var l = String(value("locale") || uiLang || "")
    return l !== "" ? Qt.locale(l) : Qt.locale()
  }
  FileView {
    path: root.home + "/.config/omarchy/customizer.json"
    watchChanges: true
    printErrors: false
    onLoaded: {
      try { root.uiLang = String(JSON.parse(text() || "{}").lang || "") } catch (e) { root.uiLang = "" }
    }
    onFileChanged: reload()
  }

  FileView {
    id: configFile
    path: root.configPath
    watchChanges: true
    printErrors: false
    onLoaded: {
      try {
        var parsed = JSON.parse(String(text() || "{}"))
        root.raw = parsed && typeof parsed === "object" && !Array.isArray(parsed) ? parsed : {}
      } catch (e) {
        console.warn("widgets.json: " + e)
      }
    }
    onLoadFailed: root.raw = {}
    onFileChanged: reload()
  }

  FileView {
    path: root.home + "/.local/state/omarchy/current/theme/colors.toml"
    watchChanges: true
    printErrors: false
    onLoaded: {
      var out = {}
      var lines = String(text() || "").split("\n")
      for (var i = 0; i < lines.length; i++) {
        var m = lines[i].match(/^\s*([A-Za-z0-9_]+)\s*=\s*["'](#[0-9A-Fa-f]{6})["']/)
        if (m) out[m[1]] = m[2]
      }
      root.palette = out
    }
    onFileChanged: reload()
  }

  // ── Плеер: играющий, иначе первый ─────────────────────────────────────
  readonly property var player: {
    var list = Mpris.players.values
    for (var i = 0; i < list.length; i++) if (list[i].isPlaying) return list[i]
    return list.length > 0 ? list[0] : null
  }
  readonly property bool playing: player !== null && player.isPlaying
  // плеер для панели плеера (Super+Alt+M), полного экрана и текста песни: играющий с треком, иначе первый с треком
  readonly property var trackPlayer: {
    var l = Mpris.players.values
    for (var i = 0; i < l.length; i++) if (l[i].isPlaying && l[i].trackTitle) return l[i]
    for (var j = 0; j < l.length; j++) if (l[j].trackTitle) return l[j]
    return l.length ? l[0] : null
  }
  // position у MPRIS не обновляется сам — дёргаем раз в секунду, пока играет.
  Timer {
    interval: 1000
    repeat: true
    running: root.playing && (root.flag("media") || root.dashboardOpen)
    onTriggered: if (root.player) root.player.positionChanged()
  }

  // ── cava ───────────────────────────────────────────────────────────────
  readonly property int bars: Math.max(8, Math.min(128, Math.round(num("visualizerBars"))))
  property var levels: []
  // cava нужна визуализатору, дашборду и плитке cava домашнего экрана (пока он виден).
  readonly property bool homeCava: homeAny && String(value("homeLayout")) === "glyph" && /(^|[\s,])cava([\s,]|$)/.test(String(value("homeWidgets")))
  readonly property bool cavaWanted: (flag("visualizer") || (dashboardOpen && value("dashStyle") !== "nodes") || (playerOpen && playerHost.style !== "nodes") || playerFull || homeCava || (flag("media") && ["yami", "bruteon"].indexOf(String(value("mediaStyle"))) !== -1))
    && (playing || flag("visualizerIdle"))
  readonly property string cavaConfig: [
    "[general]", "bars = " + bars, "framerate = 30", "sleep_timer = 2",
    // auto — вывод по умолчанию, и при смене устройства тоже; имя устройства cava 1.0 принимает за вход и слушает микрофон
    "[input]", "method = pipewire", "source = auto",
    "[output]", "method = raw", "raw_target = /dev/stdout", "data_format = ascii",
    "ascii_max_range = 100", "bar_delimiter = 59", "frame_delimiter = 10",
    "[smoothing]", "noise_reduction = 77", ""
  ].join("\n")

  Process {
    id: cava
    running: root.cavaWanted
    command: ["bash", "-c", "exec cava -p <(printf '%s' \"$1\")", "omarchy-widgets-cava", root.cavaConfig]
    onRunningChanged: if (!running) root.levels = []
    stdout: SplitParser {
      onRead: data => {
        var parts = data.split(";")
        var out = []
        for (var i = 0; i < parts.length; i++) if (parts[i] !== "") out.push(Number(parts[i]) / 100)
        root.levels = out
      }
    }
  }
  // Смена числа полос — перезапуск с новым конфигом.
  onCavaConfigChanged: if (cava.running) { cava.running = false; Qt.callLater(() => cava.running = root.cavaWanted) }

  // ── Система: CPU, RAM, температура, батарея ───────────────────────────
  property real cpu: 0
  property real mem: 0
  property real temp: 0
  property real memUsedGb: 0          // занято памяти, ГБ (домашний экран glyph)
  property real memTotalGb: 0
  property real gpu: -1               // загрузка видеокарты, % (−1 — ядро не отдаёт gpu_busy_percent)
  property string gpuName: ""
  property string hostName: ""
  property real uptime: 0             // с
  readonly property bool vitSys: flag("sysinfo") && String(value("sysinfoStyle")) === "vitreus"
  // дашборд «из воды» (dashStyle vitreus) тоже показывает хост, аптайм и скорость сети
  readonly property bool vitDash: ["vitreus", "pencils"].indexOf(String(value("dashStyle"))) !== -1
  readonly property bool vitData: vitSys || vitDash
  property real disk: 0               // занято на /, доля
  property int battery: -1
  property string batteryStatus: ""
  property var cpuPrev: null
  // История для графиков дашборда (по точке раз в 2 с).
  readonly property int historyLength: 60
  property var cpuHistory: []
  property var memHistory: []
  property string netIface: ""
  property real rxRate: 0
  property real txRate: 0
  property var netPrev: null
  property var rxHistory: []
  property var txHistory: []
  property var rxLong: []             // 120 точек для монитора Vitreus
  property var txLong: []

  // ── Дашборд и панель настроек ──────────────────────────────────────────
  property bool dashboardOpen: false
  property bool settingsOpen: false
  // панель настроек Super+Alt+I (Sheet, облик по райсу)
  property bool prefsOpen: false
  // Sheet (sheet/Sheet.qml) — его панель настроек вместо прежней Prefs: живёт, пока открыта; повторный вызов не обрывает,
  // а закрывает её с анимацией (close), конец — done
  property bool sheetOn: false
  // облик панели: settingsSkin auto | space | vitreus | crt | modern | quest | room | handheld | rumda | yami | bruteon | cozytile | surface | unit3 |
  // dotmatrix | glyph; auto — по райсу (partDefaults[rice].settingsSkin), без своего — облик Space.
  // Файл облика — sheet/Sheet<Облик>.qml (space и vitreus → Sheet.qml, ветку Vitreus включает Ui.skin)
  property string sheetSkin: "space"
  readonly property var sheetFiles: ({ space: "Sheet", vitreus: "Sheet", crt: "SheetCrt", modern: "SheetModern", rumda: "SheetRumda",
    yami: "SheetYami", bruteon: "SheetBrute", cozytile: "SheetCozy", surface: "SheetSurface", unit3: "SheetUnit3",
    dotmatrix: "SheetDots", glyph: "SheetGlyph", quest: "SheetQuest", room: "SheetRoom", handheld: "SheetHh", fantasy: "SheetFx", mono: "SheetMono", wired: "SheetWired", hex: "SheetHx", nodes: "SheetNd" })
  function skinNow() {
    var v = String(value("settingsSkin") || "auto")
    if (v === "auto") v = String(partFor("settingsSkin") || "space")
    return sheetFiles[v] ? v : "space"
  }
  readonly property var sheetItem: sheetLoader.item
  function openPage(page) { SheetUi.Ui.sheet = page; prefsOpen = true }
  onPrefsOpenChanged: {
    if (prefsOpen && !sheetOn) { sheetSkin = skinNow(); SheetUi.Ui.skin = sheetSkin; SheetUi.Ui.target = root.focusedScreen; sheetOn = true }
    else if (!prefsOpen && sheetOn && sheetItem) sheetItem.close()
  }
  property string settingsSection: ""   // раздел, который SettingsPanel раскроет при открытии
  // Меню выключения (PowerMenu.qml). Открытие одного закрывает другое.
  property bool powerOpen: false
  // панель Tasks Bruteon (TasksBrute.qml): задачи и помодоро
  property bool tasksOpen: false
  // панель плеера райса (PlayerHost.qml, Super+Alt+M)
  property bool playerOpen: false
  // полоса текста песни под карточкой плеера и полноэкранный плеер (PlayerFull.qml); текст — Lyrics.qml
  property bool playerLyrics: false
  property bool playerFull: false
  onPlayerFullChanged: if (playerFull) playerOpen = false
  Lyrics { id: lyricsSrc; host: root; wanted: (root.playerOpen && root.playerLyrics) || root.playerFull }
  readonly property alias lyrics: lyricsSrc
  // полный экран: у Bruteon — его NowPlaying, у остальных — PlayerFull в облике вида плеера
  function openFullPlayer() {
    if (root.brute("open", "nowplaying")) { root.playerOpen = false; return }
    root.playerFull = true
  }
  onPowerOpenChanged: { ndPage("power", powerOpen); if (powerOpen) { dashboardOpen = false; settingsOpen = false; overviewOpen = false; dashStyle.refresh() } }
  onPlayerOpenChanged: ndPage("play", playerOpen)
  // Nodes: обзор столов, дашборд, плеер и меню выключения — страницы центра (NdCross.qml). Флаг открыл — открываем страницу (раньше, чем гасить
  // соседние флаги: иначе закрытие соседа закрыло бы и центр);
  // центр закрылся сам — ndSync снимает флаг, и сюда приходит уже закрытый
  function ndStyle(page) { return page === "over" ? value("overviewStyle") : page === "dash" ? value("dashStyle") : page === "power" ? value("powerStyle") : playerHost.style }
  function ndPage(page, on) { if (ndCross.item && ndStyle(page) === "nodes" && on !== (ndCross.item.upPage === page)) ndCross.item.command(page) }
  function ndSync(page) {
    if (ndStyle("over") === "nodes") overviewOpen = page === "over"
    if (ndStyle("dash") === "nodes") dashboardOpen = page === "dash"
    if (ndStyle("play") === "nodes") playerOpen = page === "play"
    if (ndStyle("power") === "nodes") powerOpen = page === "power"
  }
  // Обзор рабочих столов (Overview.qml).
  property bool overviewOpen: false
  onOverviewOpenChanged: {
    ndPage("over", overviewOpen)
    if (overviewOpen) { dashboardOpen = false; settingsOpen = false; powerOpen = false }
    if (value("overviewStyle") === "voyage") voyageToggle(overviewOpen)
  }
  onSettingsOpenChanged: {
    // AngelOS: Super+M — его sidebar.exe (хост angelOS); «Пуск» — на Super+Space (omarchy-angelos space)
    if (settingsOpen && value("settingsPanel") === "angelos") {
      settingsOpen = false
      if (angelosHost.item) angelosHost.item.toggleSidebar()
      return
    }
    // Nodes: Super+M — центр со всеми панелями
    if (settingsOpen && value("settingsPanel") === "nodes") { settingsOpen = false; if (ndCross.item) ndCross.item.command("all"); return }
    if (settingsOpen) { dashboardOpen = false; powerOpen = false; overviewOpen = false }
    settingsFlag.setText(settingsOpen ? "1\n" : "0\n")
  }
  // Флаг для kamradsmeshnyavy.notifications: пока открыто меню Super+M (там же история), тосты не показываются.
  FileView {
    id: settingsFlag
    path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/omarchy-settings-open"
    printErrors: false
    Component.onCompleted: setText("0\n")
  }
  IpcHandler {
    target: "widgets"
    function toggleDashboard(): void { if (!root.brute("toggle", "dashboard")) root.dashboardOpen = !root.dashboardOpen }
    function openDashboard(): void { if (!root.brute("open", "dashboard")) root.dashboardOpen = true }
    function closeDashboard(): void { root.dashboardOpen = false }
    function toggleSettings(): void { if (!root.cae("settings")) root.settingsOpen = !root.settingsOpen }
    function openSettings(): void { root.settingsOpen = true }
    // Super+N: у Caelestia — её боковая панель (уведомления, запись, выключатели), у остальных — история уведомлений
    function toggleNotifications(): void { if (!root.cae("sidebar")) Quickshell.execDetached(["omarchy-shell", "notifications", "showHistory"]) }
    function closeSettings(): void { root.settingsOpen = false }
    // Панель настроек сразу с раскрытым разделом: wifi | bt | audio.
    function openSettingsSection(name: string): void {
      var bn = ({ wifi: "wifi", bt: "bluetooth" })[name]
      if (bn && root.brute("open", bn)) return
      root.settingsSection = name; root.settingsOpen = true
    }
    // рентген окон (HxXray.qml): on / off — нажали и отпустили клавишу (n — номер нажатия), toggle — без удержания
    function xray(how: string, n: string): void { if (how === "off" || !ndInfo.item) hxXray.command(how, n); if (ndInfo.item) ndInfo.item.command(how, n) }
    // командная строка (HxCmd.qml): cmd — открыть или закрыть, cmdText — открыть с готовым началом («vol »)
    function cmd(): void { hxCmd.toggle() }
    function cmdText(text: string): void { hxCmd.open(text) }
    // Nodes: режим узлов (hub: toggle open close | water undo — стакан воды без открытия | reset), текст песни, Spotify Story
    function hub(what: string): void { if (ndHub.item) ndHub.item.command(what) }
    function lyrics(what: string): void { if (ndLyrics.item) ndLyrics.item.command(what) }
    function story(what: string): void { if (ndStory.item) ndStory.item.command(what) }
    // центр Nodes (NdCross.qml): toggle | open | close | all | mixer | inbox | music | system; страницы — apps | clip | over | timer | note | dash | play | power
    // окно пароля sudo Nodes (NdPass.qml): зовёт scripts/bin/omarchy-askpass; не «ok» — спросит в терминале
    function sudo(job: string): string { return ndPass.item ? ndPass.item.ask(job) : "off" }
    function cross(what: string): void { if (ndCross.item) ndCross.item.command(what) }
    function togglePower(): void { if (!root.brute("toggle", "power")) root.powerOpen = !root.powerOpen }
    function openPower(): void { if (!root.brute("open", "power")) root.powerOpen = true }
    function closePower(): void { root.powerOpen = false }
    function toggleOverview(): void { if (!root.cae("overview")) root.overviewOpen = !root.overviewOpen }
    function toggleTasks(): void { if (!root.brute("toggle", "tasks")) root.tasksOpen = !root.tasksOpen }
    function togglePlayer(): void { if (!root.brute("toggle", "nowplaying")) root.playerOpen = !root.playerOpen }
    function toggleFullPlayer(): void { if (root.playerFull) root.playerFull = false; else root.openFullPlayer() }
    function toggleLyrics(): void { root.playerLyrics = !root.playerLyrics; if (root.playerLyrics && !root.playerFull) root.playerOpen = true }
    function openOverview(): void { root.overviewOpen = true }
    function timerStart(minutes: string): void { timerState.start(Number(minutes)) }
    function timerCancel(): void { timerState.cancel() }
    function timerDismiss(): void { timerState.dismiss() }
    function alarmSet(hhmm: string): void { timerState.setAlarm(hhmm) }
    function alarmToggle(): void { timerState.toggleAlarm() }
    function bootIntro(): void { if (root.rice === "modern") bootModern.play(600); else if (root.rice === "mono") bootMono.play(); else if (root.rice === "hex") bootHx.play(); else Quickshell.execDetached([bootModern.transition, "boot", root.rice]) }
    function closeOverview(): void { root.overviewOpen = false }
    function toggleEdit(): void { root.editMode = !root.editMode }
    // Shot: скриншот / запись области, окна или экрана с правкой снимка
    function shot(): void { glyphShot.open() }
    function togglePrefs(): void { if (!root.cae("prefs")) root.prefsOpen = !root.prefsOpen }
    // Modern: пилюля бара просит остров — страница, "x y w h" пилюли в окне бара, куда расти, hover | click
    function modernIsland(page: string, geom: string, align: string, mode: string): void {
      var g = geom.split(" ").map(Number)
      if (modernIslandItem.open && modernIslandItem.page === page && mode === "click") { modernIslandItem.close(); return }
      modernIslandItem.show(page, g[0], g[1], g[2], g[3], align, mode === "hover")
    }
    // открыть панель настроек на странице (кнопка FILTER пикера SCREENS → screen)
    function openPrefsPage(page: string): void { root.openPage(page) }
    // Clip: история буфера обмена (cliphist) в виде glyph-rice
    function clip(): void {
      if (root.brute("toggle", "clipboard")) return
      if (root.value("clipboardPanel") === "glyph") glyphClip.toggle()
      else if (root.value("clipboardPanel") === "nodes" && ndCross.item) ndCross.item.command("clip")
      else Quickshell.execDetached(["omarchy-shell", "shell", "toggle", "omarchy.clipboard"])
    }
    function toggleDeck(): void { root.deckOn = root.deckOn !== "" ? "" : (root.focusedScreen ? String(root.focusedScreen.name) : "") }
    function openEdit(): void { root.editMode = true }
    function closeEdit(): void { root.editMode = false }
    // Открепить / вернуть виджет: clock media sysinfo network todo quote photo.
    function detach(name: string): void { root.detach(name) }
    function dock(name: string): void { root.dock(name) }
  }
  onDashboardOpenChanged: { ndPage("dash", dashboardOpen); if (dashboardOpen) { settingsOpen = false; powerOpen = false; overviewOpen = false; dashStyle.refresh(); weatherFetcher.refreshIfStale() } }

  // Экран под курсором / с фокусом — дашборд открывается там.
  readonly property var focusedScreen: {
    var m = Hyprland.focusedMonitor
    var list = Quickshell.screens
    for (var i = 0; m && i < list.length; i++) if (list[i].name === m.name) return list[i]
    return list.length > 0 ? list[0] : null
  }

  // Стиль дашборда и меню выключения: как у бара или свой (BarStyle.qml, ключи dash* в widgets.json).
  BarStyle {
    id: dashStyle
    follow: root.value("dashFollowBar") !== false
    attach: String(root.value("dashAttach"))
    background: String(root.value("dashBackground"))
    alpha: root.num("dashAlpha")
    radius: root.num("dashRadius")
    border: root.flag("dashBorder")
  }
  readonly property var panelStyle: dashStyle

  // Подложки виджетов рабочего стола (WidgetCard): материал и токены стиля, фон — цвет фона темы.
  BarStyle {
    id: deskStyle
    follow: false
    attach: "floating"
    background: "background"
    alpha: 0.9
    radius: 18
    border: true
  }
  readonly property var deskStyle: deskStyle

  // Погода: open-meteo (без ключа), раз в 20 минут, только пока открыт дашборд.
  QtObject {
    id: weatherFetcher
    property double fetchedAt: 0
    property string fetchedFor: ""
    function refreshIfStale() {
      var city = String(root.value("weatherCity") || "").trim()
      if (city === "") { root.weather = null; return }
      var key = city + "|" + root.value("weatherUnits")
      if (key === fetchedFor && Date.now() - fetchedAt < 20 * 60 * 1000) return
      fetchedFor = key
      fetchedAt = Date.now()
      get("https://geocoding-api.open-meteo.com/v1/search?count=1&language=" + (root.ru ? "ru" : "en") +
          "&name=" + encodeURIComponent(city), function(geo) {
        var place = geo && geo.results && geo.results[0]
        if (!place) { root.weather = { error: root.tr("City not found: ", "Город не найден: ") + city }; return }
        get("https://api.open-meteo.com/v1/forecast?latitude=" + place.latitude + "&longitude=" + place.longitude +
            "&current=temperature_2m,weather_code,wind_speed_10m,wind_direction_10m,apparent_temperature,relative_humidity_2m" +
            "&daily=temperature_2m_max,temperature_2m_min,weather_code,sunrise,sunset,precipitation_probability_max&forecast_days=7&timezone=auto" +
            "&temperature_unit=" + root.value("weatherUnits"), function(f) {
          if (!f || !f.current) { root.weather = { error: root.tr("No weather data", "Нет данных о погоде") }; return }
          root.weather = {
            city: place.name, temp: f.current.temperature_2m, feels: f.current.apparent_temperature,
            code: f.current.weather_code, wind: f.current.wind_speed_10m,
            // дашборд Vitreus: влажность, направление ветра, вероятность дождя сегодня
            humidity: f.current.relative_humidity_2m, windDir: f.current.wind_direction_10m,
            rain: f.daily.precipitation_probability_max ? f.daily.precipitation_probability_max[0] : null,
            max: f.daily.temperature_2m_max[0], min: f.daily.temperature_2m_min[0],
            // Deck: восход / закат сегодня и прогноз (Deck берёт 4 дня, дашборд Vitreus — 7)
            sunrise: f.daily.sunrise ? f.daily.sunrise[0] : "", sunset: f.daily.sunset ? f.daily.sunset[0] : "",
            days: (f.daily.time || []).map(function(t, i) {
              return { date: t, code: f.daily.weather_code ? f.daily.weather_code[i] : 3,
                       max: f.daily.temperature_2m_max[i], min: f.daily.temperature_2m_min[i],
                       rain: f.daily.precipitation_probability_max ? f.daily.precipitation_probability_max[i] : null }
            })
          }
        })
      })
    }
    function get(url, done) {
      var xhr = new XMLHttpRequest()
      xhr.onreadystatechange = function() {
        if (xhr.readyState !== XMLHttpRequest.DONE) return
        var data = null
        try { data = JSON.parse(xhr.responseText) } catch (e) {}
        if (xhr.status !== 200) { weatherFetcher.fetchedAt = 0; root.weather = { error: root.tr("Weather unavailable", "Погода недоступна") }; return }
        done(data)
      }
      xhr.open("GET", url)
      xhr.send()
    }
  }
  property var weather: null

  Dashboard {
    host: root
  }

  // дашборд Space — на весь экран (как его Home)
  DashSpaceFull {
    host: root
  }

  // AngelOS: оболочка angelOS (MixaDoDs, MIT) — маскот, Ад, его эффекты и IPC "angelos". Его код лежит в
  // omarchy-rices/angelos/shell (vendor.py) и грузится по одному пути ~/.local/share/omarchy-angelos/shell —
  // так его синглтоны (Angel, Story, Theme) общие для всех плагинов. Нет кода — Loader просто пуст.
  Loader {
    id: angelosHost
    active: root.rice === "angelos"
    source: "file://" + Quickshell.env("HOME") + "/.local/share/omarchy-angelos/shell/modules/AngHost.qml"
    onStatusChanged: if (status === Loader.Error) console.warn("widgets: angelOS не загрузился — bash install.sh в omarchy-rices")
  }

  // Bruteon: оболочка Bruteon (Darkkal44, GPL-3.0) — его апплеты как есть (дашборд, настройки, Wi-Fi, Bluetooth,
  // питание, задачи, буфер, поиск, обои, часы, плеер, переключатель окон) и IPC "bruteon". Код — omarchy-rices/bruteon/shell
  // (vendor.py), грузится по одному пути ~/.local/share/omarchy-bruteon/shell (общие синглтоны). Клавиши Omarchy
  // (Super+Alt+D, Super+Escape, Super+Alt+M, Super+Ctrl+V, Wi-Fi / Bluetooth) у этого райса открывают его апплеты — brute();
  // Super+M — своя доска стикеров (menus/MenuBrute.qml), Super+Alt+I — его облик панели настроек (sheet/SheetBrute.qml).
  Loader {
    id: bruteonHost
    active: root.rice === "bruteon"
    source: "file://" + Quickshell.env("HOME") + "/.local/share/omarchy-bruteon/shell/BruteHost.qml"
    onStatusChanged: if (status === Loader.Error) console.warn("widgets: Bruteon не загрузился — bash install.sh в omarchy-rices")
  }
  // Caelestia: рамка и панели живут в баре (kamradsmeshnyavy.bar/RiceHost.qml), здесь — мост к ним (тот же brute()).
  Loader {
    id: caeBridge
    active: root.rice === "caelestia"
    source: "file://" + Quickshell.env("HOME") + "/.local/share/omarchy-caelestia/shell/CaeBridge.qml"
    onStatusChanged: if (status === Loader.Error) console.warn("widgets: Caelestia не загрузилась — bash install.sh в omarchy-rices")
  }
  function cae(name) { return root.rice === "caelestia" && caeBridge.item ? caeBridge.item.call(name) : false }
  // его апплет вместо нашей панели: true — забрал (стиль bruteon и хост загружен)
  function brute(how, name) {
    if (root.rice === "caelestia") return cae(name)
    if (root.rice !== "bruteon" || !bruteonHost.item) return false
    return bruteonHost.item[how](name)
  }

  // заставка Modern при входе в сеанс (раз за вход, bootIntro)
  BootModern {
    id: bootModern
    host: root
  }
  // заставка Mono при входе (в духе его Plymouth dotLock; BootMono.qml)
  BootMono {
    id: bootMono
    host: root
  }
  // заставка HEX — журнал этой загрузки (BootHx.qml); раз за вход её зовёт BootModern
  BootHx {
    id: bootHx
  }
  function playHex() { bootHx.play() }

  // дашборд Modern — его Home на весь экран
  DashModern {
    host: root
  }

  // Modern: пилюли бара вырастают в карточки, Super+M — тот же остров
  ModernIsland {
    id: modernIslandItem
    host: root
  }

  // дашборд Retro CRT — экран состояния на весь экран (его Home), включается как трубка
  DashCrt {
    host: root
  }

  // дашборд Quest — экран статуса героя ролевой игры
  DashQuest {
    host: root
  }

  // дашборд Cozy Room — сама комната с живыми предметами
  DashRoom {
    host: root
  }

  // дашборд Handheld — экран сохранений и статуса консоли со змейкой
  DashHh {
    host: root
  }

  // дашборд AngelOS — его «стрим» (DashAng.qml, его код)
  DashAng {
    host: root
  }

  DashFx {
    host: root
  }

  // дашборд Mono — его HUD на весь экран (DashMono.qml)
  DashMono {
    host: root
  }

  // дашборд Wired — карточки «[ node NN ]» (DashWired.qml); в нём же счётчик времени в приложениях
  DashWired {
    host: root
  }

  // дашборд HEX — «recon board»: панели tmux на живых данных (DashHex.qml)
  DashHex {
    host: root
  }

  DotMatrixDashboard {
    host: root
  }

  SettingsPanel {
    host: root
  }

  // Super+M: settingsPanel "quick" — Quick из glyph-rice вместо панели настроек
  QuickPanel {
    host: root
  }

  // Shot — скриншот из glyph-rice (glyph/Shot.qml): прицел над замёрзшим кадром, лупа, запись, редактор
  Binding { target: Glyph.GTheme; property: "nd"; value: root.rice === "nodes" }   // у Nodes снимок экрана — с уголками и линиями
  Glyph.Shot { id: glyphShot }
  // Clip — буфер обмена glyph-rice; GlyphPower — меню выключения glyph (powerStyle: "glyph")
  Glyph.Clip { id: glyphClip; screen: root.focusedScreen }
  Glyph.GlyphPower { host: root }
  // Cassini — меню выключения surface-dots (powerStyle: "cassini")
  PowerCassini { host: root }
  // меню выключения Cozytile (powerStyle: "cozytile")
  PowerCozy { host: root }
  // Диск — круговое меню выключения (powerStyle: "dial"), у Modern по умолчанию
  PowerDial { host: root }
  // задачи и помодоро Bruteon (кнопка Tasks на баре, toggleTasks)
  TasksBrute { host: root }
  // Hub surface в Super+M (settingsPanel: "surface")
  SurfaceHub { host: root }
  // центр управления NieR из Unit-3 в Super+M (settingsPanel: "unit3")
  NierControl { host: root }
  // меню Super+M райсов со своей механикой (menus/Menu*.qml в оболочке MenuShell)
  MenuShell { host: root; kind: "bruteon"; source: Qt.resolvedUrl("menus/MenuBrute.qml") }
  MenuShell { host: root; kind: "yami"; source: Qt.resolvedUrl("menus/MenuYami.qml") }
  MenuShell { host: root; kind: "cozytile"; source: Qt.resolvedUrl("menus/MenuCozy.qml") }
  MenuShell { host: root; kind: "rumda"; source: Qt.resolvedUrl("menus/MenuRumda.qml"); dim: 0.3 }
  MenuShell { host: root; kind: "glassring"; source: Qt.resolvedUrl("menus/MenuGlass.qml"); dim: 0.25 }
  MenuShell { host: root; kind: "instrument"; source: Qt.resolvedUrl("menus/MenuDots.qml"); ring: DotMatrix.Palette.signal }
  MenuShell { host: root; kind: "space"; source: Qt.resolvedUrl("menus/MenuSpace.qml"); dim: 0.35 }
  MenuShell { host: root; kind: "crt"; source: Qt.resolvedUrl("menus/MenuCrt.qml"); dim: 0.6 }
  MenuShell { host: root; kind: "quest"; source: Qt.resolvedUrl("menus/MenuQuest.qml"); dim: 0.5 }
  MenuShell { host: root; kind: "room"; source: Qt.resolvedUrl("menus/MenuRoom.qml"); dim: 0.45 }
  MenuShell { host: root; kind: "handheld"; source: Qt.resolvedUrl("menus/MenuHh.qml"); dim: 0.55 }
  MenuShell { host: root; kind: "fantasy"; source: Qt.resolvedUrl("menus/MenuFx.qml"); dim: 0.55 }
  MenuShell { host: root; kind: "mono"; source: Qt.resolvedUrl("menus/MenuMono.qml"); dim: 0; ring: "#f2f2f3" }
  // Wired: «layers» — стопка карточек-слоёв, погружение j/k (menus/MenuWired.qml)
  MenuShell { host: root; kind: "wired"; source: Qt.resolvedUrl("menus/MenuWired.qml"); dim: 0.35 }
  // HEX: консоль — модули, show options, приглашение (menus/MenuHx.qml)
  MenuShell { host: root; kind: "hex"; source: Qt.resolvedUrl("menus/MenuHx.qml"); dim: 0.4 }
  // Guardian: экран персонажа (menus/MenuGd.qml), Директор (DashGd.qml), HUD на столе (GdHud.qml), осмотр трека (GdInspect.qml)
  MenuShell { host: root; kind: "guardian"; source: Qt.resolvedUrl("menus/MenuGd.qml"); dim: 0.5 }
  LazyLoader { active: root.gdDash; DashGd { host: root } }
  LazyLoader { active: root.rice === "guardian" && root.value("gdHud") !== "off"; GdHud { host: root } }
  // Nodes: номер пустого стола (NdDesk.qml), уголки и линии у окон (NdFrame.qml, мост к Hyprland — nodes/bridge.lua)
  LazyLoader { active: root.rice === "nodes"; NdDesk { host: root } }
  LazyLoader { active: root.rice === "nodes"; NdFrame { host: root } }
  LazyLoader { id: ndPass; active: root.rice === "nodes"; NdPass { host: root } }      // окно пароля sudo (omarchy-sudo)
  // инструменты Nodes: громкость окна, рентген окон (вместо HxXray), эмодзи, снимок с подписью, таймер, показ клавиш, «чёрная дыра»
  readonly property var ndTimer: ndTime.item
  LazyLoader { active: root.rice === "nodes"; NdVol { host: root } }
  LazyLoader { active: root.rice === "nodes" && (root.flag("ndEdgeVol") || Number(root.value("ndSwipeVol")) > 0); NdEdge { host: root } }
  LazyLoader { active: root.rice === "nodes"; NdLow { host: root } }
  LazyLoader { id: ndHub; active: root.rice === "nodes"; NdHub { host: root } }         // режим узлов: Super+U
  LazyLoader { id: ndLyrics; active: root.rice === "nodes"; NdLyrics { host: root } }   // текст песни: Super+Y
  LazyLoader { id: ndStory; active: root.rice === "nodes"; NdStory { host: root } }     // Spotify Story: Super+Ctrl+Y
  LazyLoader { active: root.rice === "nodes" && root.flag("ndSong"); NdSong { host: root } }
  LazyLoader { id: ndInfo; active: root.rice === "nodes"; NdInfo { host: root } }
  LazyLoader { active: root.rice === "nodes"; NdEmoji { host: root } }
  LazyLoader { active: root.rice === "nodes"; NdShot { host: root } }
  LazyLoader { id: ndTime; active: root.rice === "nodes"; NdTimer { host: root } }
  LazyLoader { active: root.rice === "nodes" && root.flag("ndKeys"); NdKeys { host: root } }
  LazyLoader { active: root.rice === "nodes" && root.flag("ndHole"); NdHole { host: root } }
  LazyLoader { id: ndCross; active: root.rice === "nodes"; NdCross { host: root } }   // центр: Super+Space
  LazyLoader { active: root.rice === "nodes" && root.flag("ndTicks"); NdTicks { host: root } }   // отметки столов у края
  LazyLoader { active: playerHost.style === "guardian"; GdInspect { host: root; card: playerHost } }
  // плеер райса по Super+Alt+M (playerStyle)
  PlayerHost { id: playerHost; host: root }
  PlayerFull { host: root; card: playerHost }
  // таймер и будильник (полоса под плеером, IPC timer* / alarm*)
  TimerState { id: timerState; host: root }
  readonly property alias timers: timerState
  // шкала громкости NieR у левого края (райс Unit-3 или nierVolume)
  NierVolume { host: root }
  // райс Mono: стол (Kurve, двоичные часы, HUD) и нижняя панель-острова (monoDesk / monoDock в widgets.json)
  MonoDesk { host: root }
  MonoDock { host: root }
  LazyLoader {
    id: sheetLoader
    active: root.sheetOn
    source: Qt.resolvedUrl("sheet/" + (root.sheetFiles[root.sheetSkin] || "Sheet") + ".qml")
  }
  Connections {
    target: sheetLoader.item
    ignoreUnknownSignals: true
    function onDone() { root.sheetOn = false; root.prefsOpen = false }
  }

  EdgeHotzones {
    host: root
  }

  PowerMenu {
    host: root
  }

  Overview {
    host: root
  }

  // рентген окон HEX: пока зажата Super+Alt+X, поверх каждого окна — что у него внутри
  HxXray { id: hxXray }
  // командная строка стола HEX: Super+Shift+;
  HxCmd { id: hxCmd; host: root; sound: hxSound }
  // звуки активности (HEX), по умолчанию выключены
  HxSound { id: hxSound }
  // новые окна проступают из шестнадцатеричных цифр (HEX)
  HxBreach {}

  // звёздная карта Space: создаётся, только пока открыта (живые превью окон, шейдер неба)
  LazyLoader {
    active: root.overviewOpen && root.value("overviewStyle") === "starmap"
    OverviewStarmap { host: root }
  }

  // niri — стол отдаляется, столы стопкой, вся лента окон (OverviewNiri.qml); живёт, пока не доиграет приближение
  LazyLoader {
    active: root.value("overviewStyle") === "niri" && (root.overviewOpen || (niriView.item && niriView.item.up))
    id: niriView
    OverviewNiri { host: root }
  }

  // table — все окна таблицей (Retro CRT, его Overview)
  LazyLoader {
    active: root.overviewOpen && root.value("overviewStyle") === "table"
    OverviewTable { host: root }
  }

  // tree — «choose-tree» из tmux: дерево столов, окон и окон tmux с превью (HEX, OverviewHx.qml)
  LazyLoader {
    active: root.overviewOpen && root.value("overviewStyle") === "tree"
    OverviewHx { host: root }
  }

  // loadouts — «Комплекты» Destiny 2: столы плитками стихий, превью, окна (Guardian, OverviewGd.qml)
  LazyLoader {
    active: root.overviewOpen && root.value("overviewStyle") === "loadouts"
    OverviewGd { host: root }
  }

  // voyage — звёздная карта elifouts (voyage/Voyage.qml) как у него: живёт, пока идёт взлёт / полёт / посадка; повторный
  // вызов (Super+` / closeOverview) не обрывает её, а сажает домой (close), конец посадки — done
  property bool voyageOn: false
  LazyLoader {
    id: voyage
    active: root.voyageOn
    Voy.Voyage { onDone: { root.voyageOn = false; root.overviewOpen = false } }
  }
  function voyageToggle(open) {
    if (open && !voyageOn) { Voy.Ui.target = root.focusedScreen; voyageOn = true }
    else if (!open && voyageOn && voyage.item) voyage.item.close()
  }

  Process {
    id: sysProbe
    command: ["bash", "-c",
      "read -r _ u n s i w q sq st _ < /proc/stat; echo \"cpu $((u+n+s+i+w+q+sq+st)) $((i+w))\";" +
      "awk '/^MemTotal|^MemAvailable/{printf \"%s \", $2} END{print \"\"}' /proc/meminfo | sed 's/^/mem /';" +
      (root.vitData ? "echo \"up $(cut -d' ' -f1 /proc/uptime)\"; echo \"host $(</proc/sys/kernel/hostname)\";" +
        "for g in /sys/class/drm/card*/device/gpu_busy_percent; do [ -r \"$g\" ] && { d=${g%/gpu_busy_percent}; echo \"gpu $(<$g) $(basename $(readlink -f $d/driver) 2>/dev/null)\"; break; }; done;" : "") +
      (root.homeAny || root.deckOn !== "" ? "df -P / 2>/dev/null | awk 'NR==2{sub(\"%\",\"\",$5); print \"disk\", $5}';" : "") +
      "t=; for z in /sys/class/thermal/thermal_zone*; do case $(<$z/type) in x86_pkg_temp|TCPU|cpu*|k10temp) t=$(<$z/temp); break;; esac; done;" +
      "echo \"temp ${t:-$(</sys/class/thermal/thermal_zone0/temp)}\";" +
      "for b in /sys/class/power_supply/BAT*; do [ -e \"$b/capacity\" ] && { echo \"bat $(<$b/capacity) $(<$b/status)\"; break; }; done;" +
      // Скорость сети нужна дашборду DOT-MATRIX и виджету «Сеть».
      (!root.dotmatrixDash && !root.flag("network") && !root.vitData && !root.homeAny && root.deckOn === "" ? "" :
      "dev=$(ip route show default 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i==\"dev\"){print $(i+1); exit}}');" +
      "[ -n \"$dev\" ] && [ -r \"/sys/class/net/$dev/statistics/rx_bytes\" ] && echo \"net $dev $(</sys/class/net/$dev/statistics/rx_bytes) $(</sys/class/net/$dev/statistics/tx_bytes)\""
      )]
    stdout: StdioCollector {
      onStreamFinished: {
        var nowMs = Date.now()
        var lines = text.split("\n")
        for (var i = 0; i < lines.length; i++) {
          var f = lines[i].trim().split(/\s+/)
          if (f[0] === "cpu" && f.length >= 3) {
            var total = Number(f[1]), idle = Number(f[2])
            if (root.cpuPrev) {
              var dt = total - root.cpuPrev.total
              root.cpu = dt > 0 ? Math.max(0, Math.min(1, 1 - (idle - root.cpuPrev.idle) / dt)) : root.cpu
            }
            root.cpuPrev = { total: total, idle: idle }
            root.cpuHistory = root.cpuHistory.concat([root.cpu]).slice(-root.historyLength)
          } else if (f[0] === "mem" && f.length >= 3) {
            root.mem = Number(f[1]) > 0 ? 1 - Number(f[2]) / Number(f[1]) : 0
            root.memUsedGb = Math.max(0, Number(f[1]) - Number(f[2])) / 1048576
            root.memTotalGb = Number(f[1]) / 1048576
            root.memHistory = root.memHistory.concat([root.mem]).slice(-root.historyLength)
          } else if (f[0] === "up" && f.length >= 2) {
            root.uptime = Number(f[1])
          } else if (f[0] === "host" && f.length >= 2) {
            root.hostName = f[1]
          } else if (f[0] === "gpu" && f.length >= 2) {
            root.gpu = Number(f[1])
            root.gpuName = String(f[2] || "").toUpperCase()
          } else if (f[0] === "disk" && f.length >= 2) {
            root.disk = Number(f[1]) / 100
          } else if (f[0] === "temp" && f.length >= 2) {
            root.temp = Number(f[1]) / 1000
          } else if (f[0] === "bat" && f.length >= 2) {
            root.battery = Number(f[1])
            root.batteryStatus = f[2] || ""
          } else if (f[0] === "net" && f.length >= 4) {
            var iface = f[1], rx = Number(f[2]), tx = Number(f[3])
            root.netIface = iface
            if (root.netPrev && root.netPrev.iface === iface && nowMs > root.netPrev.ts) {
              var elapsed = (nowMs - root.netPrev.ts) / 1000
              root.rxRate = Math.max(0, (rx - root.netPrev.rx) / elapsed)
              root.txRate = Math.max(0, (tx - root.netPrev.tx) / elapsed)
            } else {
              root.rxRate = 0
              root.txRate = 0
            }
            root.netPrev = { iface: iface, rx: rx, tx: tx, ts: nowMs }
            root.rxHistory = root.rxHistory.concat([root.rxRate]).slice(-44)
            root.txHistory = root.txHistory.concat([root.txRate]).slice(-44)
            if (root.vitSys) {
              root.rxLong = root.rxLong.concat([root.rxRate]).slice(-120)
              root.txLong = root.txLong.concat([root.txRate]).slice(-120)
            }
          }
        }
      }
    }
  }
  Timer {
    interval: 2000
    repeat: true
    triggeredOnStart: true
    running: root.flag("sysinfo") || root.flag("network") || root.dashboardOpen || root.homeAny || root.deckOn !== ""
    onTriggered: if (!sysProbe.running) sysProbe.running = true
  }

  // ── Окна ───────────────────────────────────────────────────────────────
  // Обычный слой виджетов (Bottom) на каждом экране и слой «поверх окон» — только пока есть
  // открепленные виджеты с <name>Float (лишних поверхностей и копий виджетов не держим).
  // desktopWidgets = false прячет виджеты на якорях, но не расставленные руками и не открепленные
  // поверх окон; режим правки показывает всё — иначе нечего расставлять.
  readonly property var layerScreens: root.value("screens") === "primary" ? Quickshell.screens.slice(0, 1) : Quickshell.screens

  Variants {
    model: !root.deskOff || root.editMode || root.anyFree ? root.layerScreens : []
    delegate: Component {
      DesktopLayer { host: root }
    }
  }
  Variants {
    model: root.flag("deck") ? Quickshell.screens : []
    delegate: Component {
      Deck { host: root }
    }
  }
  Variants {
    model: root.flag("home") ? root.layerScreens : []
    delegate: Component {
      HomeScreen { host: root }
    }
  }
  Variants {
    model: root.anyFloat ? root.layerScreens : []
    delegate: Component {
      DesktopLayer { host: root; floating: true }
    }
  }
}
