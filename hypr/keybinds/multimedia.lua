--------------------------------------------------------------------------------
-- Mirai: Multimedia & Hardware Keybindings (Volume, Brightness, Touchpad, Media)
--------------------------------------------------------------------------------

-- Volume (Quickshell OSD)
hl.bind(
	"XF86AudioRaiseVolume",
	hl.dsp.exec_cmd("mirai osd volume raise"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86AudioLowerVolume",
	hl.dsp.exec_cmd("mirai osd volume lower"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86AudioMute",
	hl.dsp.exec_cmd("mirai osd volume mute-toggle"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86AudioMicMute",
	hl.dsp.exec_cmd("mirai osd mic mute-toggle"),
	{ locked = true, repeating = true }
)

-- Fine Volume Adjustments (1%)
hl.bind(
	"ALT + XF86AudioRaiseVolume",
	hl.dsp.exec_cmd("mirai osd volume raise-fine"),
	{ locked = true, repeating = true }
)
hl.bind(
	"ALT + XF86AudioLowerVolume",
	hl.dsp.exec_cmd("mirai osd volume lower-fine"),
	{ locked = true, repeating = true }
)

-- Brightness (Quickshell OSD)
hl.bind(
	"XF86MonBrightnessUp",
	hl.dsp.exec_cmd("mirai osd brightness raise"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86MonBrightnessDown",
	hl.dsp.exec_cmd("mirai osd brightness lower"),
	{ locked = true, repeating = true }
)
hl.bind(
	"ALT + XF86MonBrightnessUp",
	hl.dsp.exec_cmd("mirai osd brightness raise-fine"),
	{ locked = true, repeating = true }
)
hl.bind(
	"ALT + XF86MonBrightnessDown",
	hl.dsp.exec_cmd("mirai osd brightness lower-fine"),
	{ locked = true, repeating = true }
)

-- Media keys
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("mirai media next"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("mirai media toggle"), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("mirai media toggle"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("mirai media prev"), { locked = true })

-- Touchpad / Trackpad toggle
hl.bind("XF86TouchpadToggle", hl.dsp.exec_cmd("mirai touchpad toggle"), { locked = true })
hl.bind("XF86TouchpadOn", hl.dsp.exec_cmd("mirai touchpad on"), { locked = true })
hl.bind("XF86TouchpadOff", hl.dsp.exec_cmd("mirai touchpad off"), { locked = true })

-- Refresh rate toggle (Quickshell OSD)
hl.bind("SUPER + SHIFT + R", hl.dsp.exec_cmd("mirai osd refreshRate"), { locked = true })
