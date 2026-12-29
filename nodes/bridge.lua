-- Мост Nodes: Hyprland сам сообщает оболочке, где активное окно, и ведёт её за окном, пока его тащат мышью.
-- Загружает NdFrame.qml через hyprctl eval, пока включён райс Nodes, и снимает, когда выключен. Файлы Hyprland
-- не меняются; после его перезагрузки мост ставится заново. Опроса нет: координаты уходят только при событиях, а
-- таймер работает, лишь пока зажата кнопка мыши или (если включён квадрат у курсора) Super.
--
--   NodesBridge.start({ ring = false, hide = true, lone = true, mark = true, lines = true, ticks = true, keys = false, wheel = true, swipe = 1, dodge = true })
--   NodesBridge.again() — прислать всё заново
--   NodesBridge.stop()
--
-- Сообщения — события custom в сокете Hyprland (координаты общие для всех экранов):
--   nd win <экран> x y w h      активное окно;  nd win none — отмечать нечего
--   nd drag move|resize <экран> x y w h;  nd drag end
--   nd ring x y;  nd ring end
--   nd tabs <экран> <стол> <scratchpad|-> <окон в прокрутке> <какое из них активно> <стол>,<окон>,<s — прокрутка|d><f — выбрано плавающее окно>|…
--     (scratchpad — «@имя»; пустые столы не перечислены)
--   nd game on|off               ответ на NodesBridge.game()
--   nd key type|gap|back;  nd key mod <МОД+…>;  nd key press <МОД+…+КЛАВИША>    показ клавиш (keys = true)
--   nd vol <±шагов> <pid> <экран> x y w h <класс>    колесо громкости окна;  без окна — nd vol none
--   nd edge <±шагов>             громкость жестом: Super + четыре пальца вверх и вниз (swipe — скорость, 0 — нет)
--   nd wheel on <экран>;  nd wheel off    ловить прокрутку (wheel = true)
--   nd over 1|0                  ответ на NodesBridge.over(): под курсором окно
--   nd emoji|shot <экран> x y    открыть у курсора (точка — внутри экрана)
if NodesBridge then NodesBridge.stop() end

local N = { subs = {}, binds = {}, last = "", tabs = {} }
NodesBridge = N

local function send(s) hl.dispatch(hl.dsp.event("nd " .. s)) end
local function n(v) return math.floor(v + 0.5) end
local function where(w)
	local m = w.monitor
	return string.format("%s %d %d %d %d", m and m.name or "?", n(w.at.x), n(w.at.y), n(w.size.x), n(w.size.y))
end
local function every() -- раз в кадр экрана под курсором
	local m = hl.get_monitor_at_cursor()
	local hz = m and tonumber(m.refresh_rate) or 60
	return math.max(6, math.floor(1000 / math.max(30, hz)))
end

local function held() return hl.is_key_down("Super_L") or hl.is_key_down("Super_R") end

-- ── активное окно ──
local function mark()
	if N.drag or not N.opts.mark then return end
	local w = hl.get_active_window()
	local s = "win none"
	-- закрываемое окно ещё активно, но уже не на столе; развёрнутому на весь экран уголки не нужны
	if w and w.mapped and not w.hidden and (tonumber(w.fullscreen) or 0) < 2 then s = "win " .. where(w) end
	if s ~= N.last then
		N.last = s
		send(s)
	end
end
-- ── столы для отметок у края ──
local function rolls(w) return w.tiled_layout == "scrolling" or w.tiled_layout == "lua:tape" end -- «tape» — hypr/tape.lua в Customizer
local function word(s) return (tostring(s):gsub("^special:", ""):gsub("[^%w_.-]", "_")) end
local function scroll(w) -- окна стола с прокруткой по порядку: сколько их и которое активно
	local down = tostring(hl.get_config("scrolling.direction") or "right")
	down = down == "down" or down == "up"
	local list = {}
	for _, x in ipairs(w:get_windows() or {}) do
		if x.mapped and not x.hidden and not x.floating then list[#list + 1] = x end
	end
	table.sort(list, function(a, b)
		local a1, a2, b1, b2 = a.at.x, a.at.y, b.at.x, b.at.y
		if down then a1, a2, b1, b2 = a2, a1, b2, b1 end
		if a1 ~= b1 then return a1 < b1 end
		if a2 ~= b2 then return a2 < b2 end
		return a.address < b.address
	end)
	local act, at = w.last_window, 0
	for i, x in ipairs(list) do
		if act and x.address == act.address then at = i end
	end
	return #list, at
end
local function tabs()
	if not N.opts.ticks then return end
	local list = {}
	for _, w in ipairs(hl.get_workspaces()) do
		local s = rolls(w)
		if (w.windows > 0 or s) and (w.special or (w.id or 0) > 0) then
			list[#list + 1] = string.format("%s,%d,%s", w.special and "@" .. word(w.name) or w.id, w.windows, (s and "s" or "d") .. (w.last_window and w.last_window.floating and "f" or ""))
		end
	end
	list = #list > 0 and table.concat(list, "|") or "-"
	for _, m in ipairs(hl.get_monitors()) do
		local w, sp, k, at = m.active_workspace, m.active_special_workspace, 0, 0
		if w and not sp and rolls(w) then k, at = scroll(w) end
		local s = string.format("tabs %s %d %s %d %d %s", m.name, w and w.id or 0, sp and "@" .. word(sp.name) or "-", k, at, list)
		if N.tabs[m.name] ~= s then
			N.tabs[m.name] = s
			send(s)
		end
	end
end
local function look() mark(); tabs() end
function N.again() N.last, N.tabs = "", {}; look() end

-- раскладка пересчитывается после события: смотрим сразу за ним и ещё раз чуть позже
local function soon()
	if N.wait then return end
	N.wait = true
	hl.timer(function() N.wait = false; look() end, { timeout = 4, type = "oneshot" })
end
local function later() hl.timer(look, { timeout = 60, type = "oneshot" }) end
local function last() -- раскладку стола меняет отдельная программа: она доходит позже всех
	if N.far then return end
	N.far = true
	hl.timer(function() N.far = false; look() end, { timeout = 450, type = "oneshot" })
end

-- ── перетаскивание ──
local function drop()
	local d = N.drag
	if not d then return end
	N.drag = nil
	d.timer:set_enabled(false)
	if d.shown then send("drag end") end
	N.last = ""
	soon(); later()
end
local function take(kind)
	return function()
		drop()
		local w = hl.get_active_window()
		if not (N.opts.lines and w and w.mapped) then return end
		local d = { from = where(w), last = where(w), n = 0 }
		N.drag = d
		d.timer = hl.timer(function()
			d.n = d.n + 1
			local a = hl.get_window("address:" .. w.address)
			-- окно закрылось или отпускание потерялось (кнопка «зажата» больше десяти минут)
			if not a or d.n * d.step > 600000 then return drop() end
			local now = where(a)
			if now ~= d.last then
				d.last, d.shown = now, true
				send("drag " .. kind .. " " .. now)
			end
		end, { timeout = every(), type = "repeat" })
		d.step = every()
	end
end

-- ── квадрат у курсора, пока зажат Super ──
local function unring()
	local r = N.ring
	if not r then return end
	N.ring = nil
	r.timer:set_enabled(false)
	if r.hid then hl.config({ cursor = { invisible = false } }) end
	send("ring end")
end
local function ring()
	if N.ring or not N.opts.ring then return end
	local r = { last = "" }
	N.ring = r
	local function step()
		if not held() then return unring() end
		local c = hl.get_cursor_pos()
		if not c then return end
		local s = string.format("ring %.1f %.1f", c.x, c.y)
		if s ~= r.last then r.last = s; send(s) end
	end
	r.timer = hl.timer(step, { timeout = every(), type = "repeat" })
	if N.opts.hide and not hl.get_config("cursor.invisible") then
		r.hid = true
		hl.config({ cursor = { invisible = true } })
	end
	step()
end

-- ── показ клавиш (NdKeys.qml) ──
-- Набранный текст наружу не уходит: про букву, цифру или знак сообщаем только «type». Названы лишь сочетания с Super, Ctrl
-- и Alt да служебные клавиши. Под окном пароля и на блокировке (N.hush) молчим совсем: видна была бы длина пароля.
local NAME = { [9] = "ESC", [22] = "BACKSPACE", [23] = "TAB", [36] = "ENTER", [65] = "SPACE", [66] = "CAPS", [95] = "F11", [96] = "F12", [104] = "ENTER",
	[107] = "PRINT", [110] = "HOME", [111] = "↑", [112] = "PG UP", [113] = "←", [114] = "→", [115] = "END", [116] = "↓", [117] = "PG DN", [118] = "INS",
	[119] = "DEL", [121] = "MUTE", [122] = "VOL -", [123] = "VOL +", [135] = "MENU", [171] = "NEXT", [172] = "PLAY", [173] = "PREV", [232] = "BRI -", [233] = "BRI +" }
local TEXT = {} -- клавиши, которые печатают знак; подпись — по раскладке US, какая бы ни стояла
local function row(from, s) for c in s:gmatch("%S+") do TEXT[from] = c; from = from + 1 end end
row(10, "1 2 3 4 5 6 7 8 9 0 - =")
row(24, "Q W E R T Y U I O P [ ]")
row(38, "A S D F G H J K L ; ' `")
row(51, "\\ Z X C V B N M , . /")
row(79, "7 8 9 - 4 5 6 + 1 2 3 0 .")
TEXT[63], TEXT[94], TEXT[106] = "*", "<", "/"
for i = 1, 10 do NAME[66 + i] = "F" .. i end
local MOD = { [133] = "SUPER", [134] = "SUPER", [37] = "CTRL", [105] = "CTRL", [64] = "ALT" }
local function key(code)
	if N.hush or (N.wants and N.wants.pass) then return end
	local function down(l, r) return hl.is_key_down(l) or hl.is_key_down(r) end
	local on = { SUPER = held(), CTRL = down("Control_L", "Control_R"), ALT = hl.is_key_down("Alt_L") }
	if MOD[code] then on[MOD[code]] = true end
	local s, hot = "", on.SUPER or on.CTRL or on.ALT
	for _, m in ipairs({ "SUPER", "CTRL", "ALT" }) do if on[m] then s = s .. m .. "+" end end
	if MOD[code] then return send("key mod " .. s:sub(1, -2)) end
	local text = TEXT[code]
	if not hot and (text or code == 65) then return send(text and "key type" or "key gap") end
	if not hot and code == 22 then return send("key back") end
	if not text and not NAME[code] then return end
	if down("Shift_L", "Shift_R") then s = s .. "SHIFT+" end
	send("key press " .. s .. (text or NAME[code]))
end

-- ── громкость окна, части у курсора ──
local function pid(w) return string.format("%d %s %s", w.pid or 0, where(w), word(w.class ~= "" and w.class or "-")) end
local function under() -- окно под курсором: верхнее из видимых
	local c, m, best, rank = hl.get_cursor_pos(), hl.get_monitor_at_cursor(), nil, nil
	for _, s in ipairs(c and m and { m.active_special_workspace or false, m.active_workspace or false } or {}) do
		for _, w in ipairs(not best and s and s:get_windows() or {}) do
			if w.mapped and not w.hidden and c.x >= w.at.x and c.x < w.at.x + w.size.x and c.y >= w.at.y and c.y < w.at.y + w.size.y then
				local r = ((tonumber(w.fullscreen) or 0) > 0 and 2 or w.floating and 1 or 0) * 1e6 - (w.focus_history_id or 0)
				if not rank or r > rank then best, rank = w, r end
			end
		end
	end
	return best
end
function N.vol(k) -- k шагов громче или тише
	local w = under() or hl.get_active_window()
	send(w and w.mapped and string.format("vol %d %s", k, pid(w)) or "vol none")
end
-- Привязки mouse_up / mouse_down Hyprland исполняет только от колеса мыши: прокрутку тачпадом и трекпоинтом они не видят.
-- Поэтому, пока зажаты одни Super+Shift, NdVol держит прозрачный слой и ловит прокрутку сам. Любая другая клавиша — это уже
-- другое сочетание: слой убирается и до нового нажатия Super+Shift не вернётся.
local WHEEL = { [133] = true, [134] = true, [50] = true, [62] = true }
local function wheel(code, down)
	N.tap = (N.tap or 0) + 1
	if N.armed then N.armed = nil; send("wheel off") end
	if not down or not WHEEL[code] or N.hush or (N.wants and N.wants.pass) then return end
	local id = N.tap
	hl.timer(function()
		if N.tap ~= id or not N.opts.wheel or not held() or not (hl.is_key_down("Shift_L") or hl.is_key_down("Shift_R")) then return end
		local m = hl.get_monitor_at_cursor()
		if m then N.armed = true; send("wheel on " .. m.name) end
	end, { timeout = 110, type = "oneshot" })
end
function N.at(what)
	local c, m = hl.get_cursor_pos(), hl.get_monitor_at_cursor()
	if c and m then send(string.format("%s %s %d %d", what, m.name, n(c.x - m.x), n(c.y - m.y))) end
end

function N.over() send("over " .. (under() and 1 or 0)) end -- туда ли бросили файлы из «чёрной дыры»

-- ── центр (NdCross.qml) ──
-- Размытие у райса выключено (окна непрозрачные); под центром оно включается и потом возвращается прежним.
-- brightness = 1: своё потемнение размытия включалось и пропадало одним кадром, притемняет только центр
function N.veil(on, who) -- размытие нужно, пока открыт кто-то из них: центр (без имени) или меню
	N.wants = N.wants or {}
	N.wants[who or "cross"] = on or nil
	on = next(N.wants) ~= nil
	if on and not N.veiled then
		N.veiled = {}
		for _, k in ipairs({ "enabled", "size", "passes", "noise", "brightness", "contrast" }) do N.veiled[k] = hl.get_config("decoration.blur." .. k) end
		hl.config({ decoration = { blur = { enabled = true, size = 5, passes = 2, noise = 0, brightness = 1, contrast = 1 } } })
	elseif not on and N.veiled then
		hl.config({ decoration = { blur = N.veiled } })
		N.veiled = nil
	end
end

-- «Игра»: без анимаций, теней и притемнения неактивных окон; выключить — вернуть, что было
local GAME = { { "animations", "enabled" }, { "decoration", "dim_inactive" } }
function N.game(on)
	if on == true and not N.gamed then
		N.gamed = {}
		for i, k in ipairs(GAME) do N.gamed[i] = hl.get_config(k[1] .. "." .. k[2]); hl.config({ [k[1]] = { [k[2]] = false } }) end
	elseif on == false and N.gamed then
		for i, k in ipairs(GAME) do hl.config({ [k[1]] = { [k[2]] = N.gamed[i] } }) end
		N.gamed = nil
	end
	send("game " .. (N.gamed and "on" or "off"))
end

-- ── закреплённое окно (видео поверх, звонок) уступает курсору ──
-- Опроса нет: фокус идёт за мышью, и окно, на которое она зашла, становится активным. Зажатый Alt — дать до него дойти,
-- Super — его тащат. Отъезжает к другому краю, где курсора нет; фокус возвращается окну, что было до него.
local function dodge()
	if not N.opts.dodge or N.drag or held() or hl.is_key_down("Alt_L") or hl.is_key_down("Alt_R") then return end
	local w, c = hl.get_active_window(), hl.get_cursor_pos()
	local m = w and w.monitor
	if not (w and w.mapped and w.pinned and w.floating and m and c) or (tonumber(w.fullscreen) or 0) > 0 then return end
	local x, y, sx, sy = w.at.x, w.at.y, w.size.x, w.size.y
	local function on(px, py) return c.x >= px - 24 and c.x < px + sx + 24 and c.y >= py - 24 and c.y < py + sy + 24 end
	if not (c.x >= x and c.x < x + sx and c.y >= y and c.y < y + sy) then return end
	local mw, mh = m.width / m.scale, m.height / m.scale
	local rx, ry = m.x + m.x + mw - x - sx, m.y + m.y + mh - y - sy -- напротив
	local pad = 24
	local lx, hx, ly, hy = m.x + pad, m.x + mw - sx - pad, m.y + pad, m.y + mh - sy - pad
	for _, p in ipairs({ { rx, y }, { x, ry }, { rx, ry }, { lx, y }, { hx, y }, { x, ly }, { x, hy }, { lx, ly }, { hx, ly }, { lx, hy }, { hx, hy } }) do
		if not on(p[1], p[2]) then
			local a = "address:" .. w.address
			hl.dispatch(hl.dsp.window.move({ x = n(p[1]), y = n(p[2]), window = a }))
			local old = hl.get_last_window()
			if old and old.address ~= w.address and old.mapped and old.workspace and m.active_workspace and old.workspace.id == m.active_workspace.id then
				hl.dispatch(hl.dsp.focus({ window = "address:" .. old.address }))
			end
			return
		end
	end
end

-- ── громкость жестом ──
-- У автора видео — три пальца, но здесь ими перетаскивают окна (drag_3fg): поэтому четыре и с Super
local SWIPE = { fingers = 4, direction = "vertical", mods = "SUPER" }
function N.swiped(dy) -- пальцы прошли dy: вверх — громче, шаг 2 % на каждые 12 точек
	N.way = (N.way or 0) - dy * (N.opts.swipe or 0) / 12
	local k = N.way >= 0 and math.floor(N.way) or math.ceil(N.way)
	if k ~= 0 then N.way = N.way - k; send("edge " .. k) end
end
local function gesture(on)
	if (N.swipe or false) == on then return end
	local g = { action = "unset" }
	if on then
		g.action = { start = function() N.way = 0 end, update = function(e) if NodesBridge == N then N.swiped(e.delta and e.delta.y or 0) end end, finish = function() end }
	end
	for k, v in pairs(SWIPE) do g[k] = v end
	if pcall(hl.gesture, g) then N.swipe = on end
end

function N.stop()
	gesture(false)
	drop(); unring(); N.wants = {}; N.veil(false)
	if N.gamed then N.game(false) end
	if N.armed then send("wheel off") end
	for _, s in ipairs(N.subs) do s:remove() end
	for _, b in ipairs(N.binds) do b:remove() end
	for _, r in ipairs(N.rules or {}) do r:set_enabled(false) end
	N.subs, N.binds, N.rules, N.opts = {}, {}, {}, { mark = false, lines = false, ring = false, ticks = false }
	NodesBridge = nil
end

function N.start(opts)
	N.opts = opts
	for _, e in ipairs({ "window.active", "window.open", "window.close", "window.destroy", "window.fullscreen", "window.update_state",
		"window.move_to_workspace", "workspace.created", "workspace.removed", "workspace.active", "workspace.special_active", "workspace.move_to_monitor", "monitor.focused",
		"monitor.layout_changed", "layer.opened", "layer.closed", "config.props_refreshed" }) do
		N.subs[#N.subs + 1] = hl.on(e, soon)
	end
	if opts.dodge then N.subs[#N.subs + 1] = hl.on("window.active", function() hl.timer(dodge, { timeout = 1, type = "oneshot" }) end) end
	if (opts.swipe or 0) > 0 then gesture(true) end
	-- Клавиши раскладки (поменять местами, расширить с клавиатуры) событий не шлют: с зажатым Super смотрим после каждой
	N.subs[#N.subs + 1] = hl.on("input.keyboard.key", function(code, _, state)
		wheel(code, state == 1)
		if state ~= 1 then return end
		if N.opts.keys then key(code) end
		if held() then soon(); later(); last() end
		-- само нажатие Super Hyprland засчитывает после события — смотрим сразу за ним; отпускание заметит таймер квадрата
		if N.opts.ring and not N.ring then hl.timer(function() if held() then ring() end end, { timeout = 1, type = "oneshot" }) end
	end)
	local pass = { non_consuming = true, transparent = true }
	N.binds = {
		hl.bind("SUPER + mouse:272", take("move"), pass),
		hl.bind("SUPER + mouse:273", take("resize"), pass),
	}
	for _, b in ipairs({ "mouse:272", "mouse:273" }) do
		N.binds[#N.binds + 1] = hl.bind(b, drop, { release = true, ignore_mods = true, non_consuming = true, transparent = true })
	end
	-- Части оболочки появляются и движутся сами: сдвиг и проявление слоёв от Hyprland им мешают
	N.rules = { hl.layer_rule({ match = { namespace = "^(omarchy-nodes-.*|omarchy-menu)$" }, no_anim = true, animation = "none" }), -- меню проявляет себя само (NdView)
		hl.layer_rule({ match = { namespace = "^(omarchy-nodes-cross|omarchy-nodes-hub|omarchy-nodes-pass|omarchy-menu)$" }, blur = true, ignore_alpha = 0 }) }
	-- Окно Spotify Story — 9:16 посреди экрана, без прозрачности: его пишут в видео
	N.rules[#N.rules + 1] = hl.window_rule({ match = { title = "^Spotify Story$" }, float = true, center = true, size = "468 832", opacity = "1 override 1 override 1 override", no_blur = true, no_dim = true })
	-- Одно окно на столе стоит в раме: отступы с видео в долях экрана (80, 44, 122 из 1920×1080)
	if opts.lone then
		local m = hl.get_active_monitor()
		local w, h = 1440, 900
		if m and m.width and m.scale then w, h = m.width / m.scale, m.height / m.scale end
		N.rules[#N.rules + 1] = hl.workspace_rule({ workspace = "w[tv1]s[false]",
			gaps_out = { top = n(h * 0.0407), bottom = n(h * 0.113), left = n(w * 0.0417), right = n(w * 0.0417) } })
	end
	soon()
end
