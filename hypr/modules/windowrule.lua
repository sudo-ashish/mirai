--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------
hl.window_rule({
	name = "suppress-maximize-events",
	match = { class = ".*" },

	suppress_event = "maximize",
})

hl.window_rule({
	name = "fix-xwayland-drags",
	match = {
		class = "^$",
		title = "^$",
		xwayland = true,
		float = true,
		fullscreen = false,
		pin = false,
	},

	no_focus = true,
})

hl.window_rule({
	name = "imv-rule",
	match = { class = "imv" },
	float = true,
	center = true,
	content = "photo",
	size = "960 650",
	opacity = "1.0 override",
})

hl.window_rule({
	name = "nautilus",
	match = { class = "org.gnome.Nautilus" },
	opacity = "1.0 override",
})

hl.window_rule({
	name = "localsend-rule",
	match = { class = "^(org.localsend.localsend_app|org.pulseaudio.pavucontrol)" },
	float = true,
	center = true,
	size = "960 650",
})

hl.window_rule({
	name = "tui-pin",
	match = { class = "^(tui-pin-.*)" },
	float = true,
	pin = true,
	center = true,
	size = "960 650",
})

hl.window_rule({
	name = "tui-float",
	match = { class = "^(tui-.*)" },
	float = true,
	center = true,
	size = "960 650",
})

hl.window_rule({
	name = "custom-float",
	match = { title = "webapp-create" },
	float = true,
	center = true,
	size = "960 650",
})

hl.window_rule({ match = { class = "org.gnome.Calculator" }, float = true, center = true })

hl.window_rule({
	name = "quickshell-reload-popup-suppress",
	match = { title = "^Quickshell: Config.*" },
	workspace = "special:silent silent",
	no_focus = true,
})

hl.window_rule({
	name = "mirai-settings",
	match = { title = "^Mirai Settings$" },
	float = true,
	center = true,
	size = "940 660",
})

hl.window_rule({
	name = "mirai-pkg",
	match = { title = "^Mirai App Installer$" },
	float = true,
	center = true,
	size = "940 660",
})

--------------------------------
---- QUICKSHELL LAYER RULES ----
--------------------------------
local mirai_cfg = require("modules.config")
local blur_enabled = mirai_cfg.is_blur_enabled()

hl.layer_rule({
	name = "mirai-blur",
	match = { namespace = "^mirai-.*" },
	blur = blur_enabled,
	blur_popups = blur_enabled,
	ignore_alpha = blur_enabled and 0.57 or 0.0,
})
