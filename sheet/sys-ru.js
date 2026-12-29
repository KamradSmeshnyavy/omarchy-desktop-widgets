.pragma library
// Русские подписи системных страниц (SysShared.qml). Переводится готовая строка: заголовок, подсказка, кнопка и значение;
// имена сетей, устройств и программ — как есть. Значение из частей («connected   57 %») переводится по частям.
var words = {
  "Output": "Выход", "Input": "Вход", "Programs": "Программы", "Volume": "Громкость", "Microphone": "Микрофон", "Enter mutes": "Enter — без звука", "Not plugged in": "Не подключены", "Nothing is playing": "Ничего не играет",
  "NetworkManager is not running": "NetworkManager не запущен", "blocked by the hardware switch": "выключен кнопкой на корпусе", "connected": "подключено", "Networks": "Сети", "saved": "в памяти", "open": "открытая", "enterprise": "рабочая", "locked": "с паролем",
  "connecting…": "подключаю…", "disconnecting…": "отключаю…", "forgetting…": "забываю…", "timed out": "нет ответа", "password required": "нужен пароль", "wrong password": "неверный пароль", "network lost": "сеть пропала", "could not connect": "не подключилась", "needs a login: use the last row": "нужен логин: последняя строка",
  "Password": "Пароль", "Enter connects, Esc cancels": "Enter — подключить, Esc — отмена", "Address": "Адрес", "Gateway": "Шлюз", "Speed": "Скорость", "Band": "Диапазон", "2.4 GHz": "2,4 ГГц", "5 GHz": "5 ГГц", "6 GHz": "6 ГГц",
  "Disconnect": "Отключиться", "Connect": "Подключиться", "Connect with a password": "Подключиться с паролем", "Share as a QR code": "Поделиться QR-кодом", "Forget the network": "Забыть сеть", "OFF": "ВЫКЛ", "ON": "ВКЛ", "SHOW": "ПОКАЗАТЬ", "FORGET": "ЗАБЫТЬ", "SURE?": "ТОЧНО?", "OPEN": "ОТКРЫТЬ",
  "Looking for networks…": "Ищу сети…", "Connection": "Соединение", "DHCP — the one of the router": "DHCP — тот, что у роутера", "Hidden and enterprise networks": "Скрытые и рабочие сети", "opens nmtui in a terminal": "откроется nmtui в терминале",
  "No Bluetooth adapter": "Bluetooth не найден", "Devices": "Устройства", "Forget the device": "Забыть устройство", "No saved devices": "Сохранённых нет", "New devices": "Новые устройства", "Look for devices": "Искать устройства", "Enter on a found one pairs it": "Enter на найденном — подключить", "pair": "подключить", "Nothing nearby yet…": "Рядом пока никого…",
  "Visible to others": "Видно другим", "nearby devices can find this one": "устройства рядом найдут этот ноутбук", "Others may pair": "Разрешить подключаться",
  "Keep the new mode?": "Оставить новый режим?", "KEEP": "ОСТАВИТЬ", "Go back now": "Вернуть сейчас", "BACK": "ВЕРНУТЬ", "Brightness": "Яркость", "Resolution": "Разрешение", "Scale": "Масштаб", "how large everything on this screen is": "насколько крупно всё на этом экране", "Rotation": "Поворот", "Reading the screens…": "Читаю экраны…",
  "Text and light": "Текст и свет", "Text size": "Размер текста", "shell, GTK programs and terminals together": "оболочка, GTK-программы и терминалы вместе", "Night light": "Ночной свет", "Warmth": "Теплота", "lower is warmer": "меньше — теплее",
  "Battery": "Батарея", "Charge": "Заряд", "Now": "Сейчас", "Health": "Здоровье", "Charge limit": "Предел заряда", "stopping early makes the battery last longer": "неполный заряд бережёт батарею", "on": "вкл", "full once": "до 100 % один раз", "off": "выкл",
  "charging": "заряжается", "discharging": "разряжается", "not charging": "не заряжается", "full": "полная", "unknown": "неизвестно", "Energy": "Питание", "Profile": "Профиль", "chosen by TLP": "выбирает TLP", "low power": "экономия", "power saver": "экономия", "quiet": "тихо", "balanced": "баланс", "performance": "мощность",
  "Stay awake": "Не засыпать", "no screensaver, lock or sleep": "без заставки, блокировки и сна", "When the screen goes off": "Когда гаснет экран", "screensaver and lock times": "время заставки и блокировки", "IDLE": "ВРЕМЯ",
  "Interface sounds": "Звуки интерфейса", "Their volume": "Их громкость", "Sound pack": "Пакет звуков", "theme": "из темы", "Windows and workspaces": "Окна и столы", "a sound when a window opens or closes": "звук, когда окно открывается или закрывается",
  "Notifications": "Уведомления", "Do not disturb": "Не беспокоить", "nothing pops up, but the inbox keeps it": "ничего не всплывает, но во входящих всё остаётся", "Show a test one": "Показать пробное", "Take all off the screen": "Убрать все с экрана", "they stay in the inbox": "во входящих они останутся", "HIDE": "УБРАТЬ",
  "Inbox": "Входящие", "Kept": "Хранится", "Clear the inbox": "Очистить входящие", "for good, they cannot be brought back": "насовсем, вернуть нельзя", "CLEAR": "ОЧИСТИТЬ", "Sounds": "Звуки", "volume and sound pack": "громкость и пакет звуков", "OPEN": "ОТКРЫТЬ",
  "Reading…": "Читаю…", "Opens by default": "Чем открывать", "Browser": "Браузер", "Terminal": "Терминал", "Editor": "Редактор", "Folders": "Папки", "Pictures": "Картинки", "Video": "Видео", "Music": "Музыка", "Mail links": "Почтовые ссылки", "Archives": "Архивы",
  "More": "Ещё", "Install another program": "Поставить другую программу", "the Omarchy menu": "меню Omarchy", "Without modifiers": "Без модификаторов", "Nothing found": "Ничего не нашлось",
  "Updates": "Обновления", "Packages to update": "Пакетов к обновлению", "checking…": "проверяю…", "could not check": "проверить не вышло", "none": "нет", "Check again": "Проверить ещё раз", "CHECK": "ПРОВЕРИТЬ", "Update the system": "Обновить систему", "in a terminal window, it asks before it starts": "в окне терминала, перед началом спросит", "UPDATE": "ОБНОВИТЬ",
  "Version": "Версия", "Last update": "Последнее обновление", "Packages": "Пакетов", "Computer": "Компьютер", "Model": "Модель", "Processor": "Процессор", "Memory": "Память", "Disk": "Диск", "Kernel": "Ядро", "Running for": "Работает", "Restart needed": "Нужен перезапуск", "the kernel was updated": "ядро обновилось", "stable": "стабильный канал"
}
function one(s) {
  if (words[s] !== undefined) return words[s]
  var m
  if ((m = /^goes back by itself in (\d+) s$/.exec(s))) return "само вернётся через " + m[1] + " с"
  if ((m = /^to (\d+) %$/.exec(s))) return "до " + m[1] + " %"
  if ((m = /^(\d+) % of new$/.exec(s))) return m[1] + " % от новой"
  if ((m = /^(\d+) cycles$/.exec(s))) return "циклов: " + m[1]
  if ((m = /^(?:(\d+)h )?(\d+)m (left|to full)$/.exec(s))) return (m[1] ? m[1] + " ч " : "") + m[2] + " мин " + (m[3] === "left" ? "осталось" : "до полной")
  if ((m = /^([\d.]+) Mbit\/s$/.exec(s))) return m[1] + " Мбит/с"
  if ((m = /^(\d+)h (\d+)m$/.exec(s))) return m[1] + " ч " + m[2] + " мин"
  if ((m = /^([\d /]+) GB$/.exec(s))) return m[1] + " ГБ"
  return s
}
function text(s) { return typeof s === "string" ? s.split("   ").map(one).join("   ") : s }
function line(r) {
  var o = Object.assign({}, r), own = r.k === "link" || r.k === "radio" || /^(app|key):/.test(r.id || "")
  if (!own) o.t = text(r.t)
  if (r.hint) o.hint = text(r.hint)
  if (r.label) o.label = text(r.label)
  if (r.val && !/^(gone|key:)/.test(r.id || "")) o.val = text(r.val)
  if (r.k === "pick" && !/^(dns$|prog:)/.test(r.id || "") && r.opts) o.opts = r.opts.map(function(x) { return { v: x.v, l: text(x.l) } })
  return o
}
