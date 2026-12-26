---------------------
---- KEYBINDINGS ----
---------------------

m.bind("SUPER + RETURN", "Open terminal", "mirai terminal")
m.bind("SUPER + Q", "Close window", hl.dsp.window.close())
m.bind(
	"SUPER + M",
	"Exit Hyprland session",
	"command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"
)
m.bind("SUPER + T", "Toggle floating", hl.dsp.window.float({ action = "toggle" }))
m.bind("SUPER + P", "Toggle pseudo-tiling", hl.dsp.window.pseudo())
m.bind("SUPER + J", "Toggle split orientation", hl.dsp.layout("togglesplit")) -- dwindle only
m.bind("SUPER + F", "Full screen", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
m.bind("SUPER + ALT + F", "Maximize window", hl.dsp.window.fullscreen({ mode = "maximized" }))
m.bind("SUPER + L", "Lock screen", "hyprlock")

-- Move focus with mainMod + arrow keys
m.bind("SUPER + left", "Move focus left", hl.dsp.focus({ direction = "left" }))
m.bind("SUPER + right", "Move focus right", hl.dsp.focus({ direction = "right" }))
m.bind("SUPER + up", "Move focus up", hl.dsp.focus({ direction = "up" }))
m.bind("SUPER + down", "Move focus down", hl.dsp.focus({ direction = "down" }))

-- Switch workspaces with SUPER + [0-9]
-- Move active window to a workspace with SUPER + SHIFT + [0-9]
for i = 1, 10 do
	local key = i % 10 -- 10 maps to key 0
	m.bind("SUPER + " .. key, "Switch to workspace " .. i, hl.dsp.focus({ workspace = i }))
	m.bind("SUPER + SHIFT + " .. key, "Move window to workspace " .. i, hl.dsp.window.move({ workspace = i }))
	m.bind(
		"SUPER + ALT + " .. key,
		"Move window silently to workspace " .. i,
		hl.dsp.window.move({ workspace = i, follow = false })
	)
end

-- Example special workspace (scratchpad)
m.bind("SUPER + grave", "Toggle scratchpad workspace", hl.dsp.workspace.toggle_special("scratchpad"))
m.bind("SUPER + ALT + grave", "Move window to scratchpad", hl.dsp.window.move({ workspace = "special:scratchpad" }))
m.bind(
	"SUPER + SHIFT + grave",
	"Move window silently to scratchpad",
	hl.dsp.window.move({ workspace = "special:scratchpad", follow = false })
)

m.bind("SUPER + CTRL + TAB", "Next workspace", hl.dsp.focus({ workspace = "e+1" }))
m.bind("SUPER + SHIFT + TAB", "Previous workspace", hl.dsp.focus({ workspace = "e-1" }))
m.bind("SUPER + TAB", "Previous active workspace", hl.dsp.focus({ workspace = "previous" }))

m.bind("SUPER + SHIFT + LEFT", "Swap window left", hl.dsp.window.swap({ direction = "l" }))
m.bind("SUPER + SHIFT + RIGHT", "Swap window right", hl.dsp.window.swap({ direction = "r" }))
m.bind("SUPER + SHIFT + UP", "Swap window up", hl.dsp.window.swap({ direction = "u" }))
m.bind("SUPER + SHIFT + DOWN", "Swap window down", hl.dsp.window.swap({ direction = "d" }))

m.bind("SUPER + code:20", "Shrink window width", hl.dsp.window.resize({ x = -100, y = 0, relative = true }))
m.bind("SUPER + code:21", "Expand window width", hl.dsp.window.resize({ x = 100, y = 0, relative = true }))
m.bind("SUPER + SHIFT + code:20", "Shrink window height", hl.dsp.window.resize({ x = 0, y = -100, relative = true }))
m.bind("SUPER + SHIFT + code:21", "Expand window height", hl.dsp.window.resize({ x = 0, y = 100, relative = true }))

m.bind("SUPER + ALT + code:20", "Shrink window width (fine)", hl.dsp.window.resize({ x = -25, y = 0, relative = true }))
m.bind("SUPER + ALT + code:21", "Expand window width (fine)", hl.dsp.window.resize({ x = 25, y = 0, relative = true }))
m.bind(
	"SUPER + SHIFT + ALT + code:20",
	"Shrink window height (fine)",
	hl.dsp.window.resize({ x = 0, y = -25, relative = true })
)
m.bind(
	"SUPER + SHIFT + ALT + code:21",
	"Expand window height (fine)",
	hl.dsp.window.resize({ x = 0, y = 25, relative = true })
)

-- Scroll through existing workspaces with SUPER + scroll
m.bind("SUPER + mouse_down", "Next workspace", hl.dsp.focus({ workspace = "e+1" }))
m.bind("SUPER + mouse_up", "Previous workspace", hl.dsp.focus({ workspace = "e-1" }))

-- Move/resize windows with SUPER + LMB/RMB and dragging
m.bind("SUPER + mouse:272", "Move window with mouse", hl.dsp.window.drag(), { mouse = true })
m.bind("SUPER + mouse:273", "Resize window with mouse", hl.dsp.window.resize(), { mouse = true })

-- Window Grouping
m.bind("SUPER + G", "Toggle window group", hl.dsp.group.toggle())
m.bind("SUPER + ALT + G", "Move window out of group", hl.dsp.window.move({ out_of_group = true }))
m.bind("SUPER + ALT + LEFT", "Move window into left group", hl.dsp.window.move({ into_group = "l" }))
m.bind("SUPER + ALT + RIGHT", "Move window into right group", hl.dsp.window.move({ into_group = "r" }))
m.bind("SUPER + ALT + UP", "Move window into upper group", hl.dsp.window.move({ into_group = "u" }))
m.bind("SUPER + ALT + DOWN", "Move window into lower group", hl.dsp.window.move({ into_group = "d" }))

m.bind("SUPER + ALT + TAB", "Next window in group", hl.dsp.group.next())
m.bind("SUPER + ALT + SHIFT + TAB", "Previous window in group", hl.dsp.group.prev())

m.bind("SUPER + CTRL + LEFT", "Previous window in group", hl.dsp.group.prev())
m.bind("SUPER + CTRL + RIGHT", "Next window in group", hl.dsp.group.next())

m.bind("SUPER + ALT + mouse_down", "Next window in group", hl.dsp.group.next())
m.bind("SUPER + ALT + mouse_up", "Previous window in group", hl.dsp.group.prev())
