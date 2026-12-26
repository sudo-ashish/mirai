--------------------------------------------------------------------------------
-- Mirai: Desktop Shell Keybindings (Launcher, PowerMenu, Theme & Wallpaper)
--------------------------------------------------------------------------------
m.bind("ALT + SPACE", "Toggle app launcher", "mirai launcher")
m.bind("SUPER + ESCAPE", "Open power menu", "mirai powermenu")
m.bind("SUPER + SPACE", "Toggle wallpaper picker", "mirai wallpaper toggle")
m.bind("SUPER + ALT + SPACE", "Toggle theme switcher", "mirai theme toggle")
m.bind("SUPER + S", "Toggle file staging shelf", "mirai shelf toggle")
m.bind("SUPER + comma", "Open settings", "mirai settings")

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

m.bind("ALT + TAB", "Switch to next active workspace", function()
	if not has_active_workspaces() then
		return
	end
	hl.dispatch(hl.dsp.global("mirai:workspace-switcher-next"))
	hl.dispatch(hl.dsp.submap("mirai-ws-switcher"))
end, { repeating = true })

m.bind("ALT + SHIFT + TAB", "Switch to previous active workspace", function()
	if not has_active_workspaces() then
		return
	end
	hl.dispatch(hl.dsp.global("mirai:workspace-switcher-prev"))
	hl.dispatch(hl.dsp.submap("mirai-ws-switcher"))
end, { repeating = true })

hl.define_submap("mirai-ws-switcher", function()
	m.bind(
		"ALT + TAB",
		"Next workspace in switcher",
		hl.dsp.global("mirai:workspace-switcher-next"),
		{ repeating = true }
	)
	m.bind(
		"ALT + SHIFT + TAB",
		"Previous workspace in switcher",
		hl.dsp.global("mirai:workspace-switcher-prev"),
		{ repeating = true }
	)
	m.bind("TAB", "Next workspace in switcher", hl.dsp.global("mirai:workspace-switcher-next"), { repeating = true })
	m.bind(
		"SHIFT + TAB",
		"Previous workspace in switcher",
		hl.dsp.global("mirai:workspace-switcher-prev"),
		{ repeating = true }
	)
	m.bind("RIGHT", "Next workspace in switcher", hl.dsp.global("mirai:workspace-switcher-next"), { repeating = true })
	m.bind("LEFT", "Previous workspace in switcher", hl.dsp.global("mirai:workspace-switcher-prev"), { repeating = true })
	m.bind("RETURN", "Commit workspace switch", function()
		hl.dispatch(hl.dsp.global("mirai:workspace-switcher-commit"))
		hl.dispatch(hl.dsp.submap("reset"))
	end)
	m.bind("ESCAPE", "Cancel workspace switch", function()
		hl.dispatch(hl.dsp.global("mirai:workspace-switcher-cancel"))
		hl.dispatch(hl.dsp.submap("reset"))
	end)
	m.bind(
		"Alt_L",
		"Commit workspace switch on release",
		ws_switcher_commit_left,
		{ release = true, ignore_mods = true }
	)
	m.bind(
		"Alt_R",
		"Commit workspace switch on release",
		ws_switcher_commit_right,
		{ release = true, ignore_mods = true }
	)
	m.bind(
		"Meta_L",
		"Commit workspace switch on release",
		ws_switcher_commit_left,
		{ release = true, ignore_mods = true }
	)
	m.bind(
		"Meta_R",
		"Commit workspace switch on release",
		ws_switcher_commit_right,
		{ release = true, ignore_mods = true }
	)
end)
