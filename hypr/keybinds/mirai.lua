--------------------------------------------------------------------------------
-- Mirai: Desktop Shell Keybindings (Launcher, PowerMenu, Theme & Wallpaper)
--------------------------------------------------------------------------------
hl.bind("ALT + SPACE", hl.dsp.exec_cmd("mirai launcher"))
hl.bind("SUPER + ESCAPE", hl.dsp.exec_cmd("mirai powermenu"))
hl.bind("SUPER + SPACE", hl.dsp.exec_cmd("mirai wallpaper toggle"))
hl.bind("SUPER + ALT + SPACE", hl.dsp.exec_cmd("mirai theme toggle"))
hl.bind("SUPER + S", hl.dsp.exec_cmd("mirai shelf toggle"))
hl.bind("SUPER + comma", hl.dsp.exec_cmd("mirai settings"))

-- Windows-style Alt+Tab Workspace Switcher
local function has_active_workspaces()
	for _, ws in ipairs(hl.get_workspaces()) do
		if ws.id and ws.id > 0 and (ws.windows or 0) > 0 then
			return true
		end
	end
	return false
end

local function ws_switcher_commit_left()
	if not hl.is_key_down("Alt_R") then
		hl.dispatch(hl.dsp.global("mirai:workspace-switcher-commit"))
		hl.dispatch(hl.dsp.submap("reset"))
	end
end

local function ws_switcher_commit_right()
	if not hl.is_key_down("Alt_L") then
		hl.dispatch(hl.dsp.global("mirai:workspace-switcher-commit"))
		hl.dispatch(hl.dsp.submap("reset"))
	end
end

hl.bind("ALT + TAB", function()
	if not has_active_workspaces() then
		return
	end
	hl.dispatch(hl.dsp.global("mirai:workspace-switcher-next"))
	hl.dispatch(hl.dsp.submap("mirai-ws-switcher"))
end, { repeating = true })

hl.bind("ALT + SHIFT + TAB", function()
	if not has_active_workspaces() then
		return
	end
	hl.dispatch(hl.dsp.global("mirai:workspace-switcher-prev"))
	hl.dispatch(hl.dsp.submap("mirai-ws-switcher"))
end, { repeating = true })

hl.define_submap("mirai-ws-switcher", function()
	hl.bind("ALT + TAB", hl.dsp.global("mirai:workspace-switcher-next"), { repeating = true })
	hl.bind("ALT + SHIFT + TAB", hl.dsp.global("mirai:workspace-switcher-prev"), { repeating = true })
	hl.bind("TAB", hl.dsp.global("mirai:workspace-switcher-next"), { repeating = true })
	hl.bind("SHIFT + TAB", hl.dsp.global("mirai:workspace-switcher-prev"), { repeating = true })
	hl.bind("RIGHT", hl.dsp.global("mirai:workspace-switcher-next"), { repeating = true })
	hl.bind("LEFT", hl.dsp.global("mirai:workspace-switcher-prev"), { repeating = true })
	hl.bind("RETURN", function()
		hl.dispatch(hl.dsp.global("mirai:workspace-switcher-commit"))
		hl.dispatch(hl.dsp.submap("reset"))
	end)
	hl.bind("ESCAPE", function()
		hl.dispatch(hl.dsp.global("mirai:workspace-switcher-cancel"))
		hl.dispatch(hl.dsp.submap("reset"))
	end)
	hl.bind("Alt_L", ws_switcher_commit_left, { release = true, ignore_mods = true })
	hl.bind("Alt_R", ws_switcher_commit_right, { release = true, ignore_mods = true })
	hl.bind("Meta_L", ws_switcher_commit_left, { release = true, ignore_mods = true })
	hl.bind("Meta_R", ws_switcher_commit_right, { release = true, ignore_mods = true })
end)
