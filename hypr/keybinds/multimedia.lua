--------------------------------------------------------------------------------
-- Mirai: Multimedia & Hardware Keybindings (Volume, Brightness, Touchpad, Media)
--------------------------------------------------------------------------------

-- Volume (Quickshell OSD)
m.bind(
	"XF86AudioRaiseVolume",
	"Raise volume",
	"mirai osd volume raise",
	{ locked = true, repeating = true }
)
m.bind(
	"XF86AudioLowerVolume",
	"Lower volume",
	"mirai osd volume lower",
	{ locked = true, repeating = true }
)
m.bind(
	"XF86AudioMute",
	"Toggle audio mute",
	"mirai osd volume mute-toggle",
	{ locked = true, repeating = true }
)
m.bind(
	"XF86AudioMicMute",
	"Toggle microphone mute",
	"mirai osd mic mute-toggle",
	{ locked = true, repeating = true }
)

-- Fine Volume Adjustments (1%)
m.bind(
	"ALT + XF86AudioRaiseVolume",
	"Raise volume (fine)",
	"mirai osd volume raise-fine",
	{ locked = true, repeating = true }
)
m.bind(
	"ALT + XF86AudioLowerVolume",
	"Lower volume (fine)",
	"mirai osd volume lower-fine",
	{ locked = true, repeating = true }
)

-- Brightness (Quickshell OSD)
m.bind(
	"XF86MonBrightnessUp",
	"Increase display brightness",
	"mirai osd brightness raise",
	{ locked = true, repeating = true }
)
m.bind(
	"XF86MonBrightnessDown",
	"Decrease display brightness",
	"mirai osd brightness lower",
	{ locked = true, repeating = true }
)
m.bind(
	"ALT + XF86MonBrightnessUp",
	"Increase display brightness (fine)",
	"mirai osd brightness raise-fine",
	{ locked = true, repeating = true }
)
m.bind(
	"ALT + XF86MonBrightnessDown",
	"Decrease display brightness (fine)",
	"mirai osd brightness lower-fine",
	{ locked = true, repeating = true }
)

-- Media keys
m.bind("XF86AudioNext", "Next media track", "mirai media next", { locked = true })
m.bind("XF86AudioPause", "Play or pause media", "mirai media toggle", { locked = true })
m.bind("XF86AudioPlay", "Play or pause media", "mirai media toggle", { locked = true })
m.bind("XF86AudioPrev", "Previous media track", "mirai media prev", { locked = true })

-- Touchpad / Trackpad toggle
m.bind("XF86TouchpadToggle", "Toggle touchpad", "mirai touchpad toggle", { locked = true })
m.bind("XF86TouchpadOn", "Enable touchpad", "mirai touchpad on", { locked = true })
m.bind("XF86TouchpadOff", "Disable touchpad", "mirai touchpad off", { locked = true })

-- Refresh rate toggle (Quickshell OSD)
m.bind("SUPER + SHIFT + R", "Cycle display refresh rate", "mirai osd refreshRate", { locked = true })
