-- Размытие под центром (NdCross.qml) у райсов без моста Nodes (nodes/bridge.lua делает это сам, см. N.veil).
-- Если у райса размытие и так включено, его настройки не трогаем; выключенное включается на время и гасится обратно.
-- Правило для окна центра ставится один раз на загрузку настроек Hyprland (глобальная таблица живёт до перезагрузки).
return function(on)
	if not NodesVeil then
		NodesVeil = {}
		hl.layer_rule({ match = { namespace = "^omarchy-nodes-cross$" }, blur = true, ignore_alpha = 0, no_anim = true, animation = "none" })
	end
	if on and not NodesVeil.was and hl.get_config("decoration.blur.enabled") == false then
		NodesVeil.was = {}
		for _, k in ipairs({ "enabled", "size", "passes", "noise", "brightness", "contrast" }) do NodesVeil.was[k] = hl.get_config("decoration.blur." .. k) end
		hl.config({ decoration = { blur = { enabled = true, size = 5, passes = 2, noise = 0, brightness = 1, contrast = 1 } } })
	elseif not on and NodesVeil.was then
		hl.config({ decoration = { blur = NodesVeil.was } })
		NodesVeil.was = nil
	end
end
