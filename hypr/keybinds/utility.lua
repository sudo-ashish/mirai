---------------------
----   utility   ----
---------------------

m.bind("SUPER + E", "Open file manager", "nautilus --new-window")

---- SCREENSHOT ----
m.bind("PRINT", "Screenshot region", "mirai screenshot region")
m.bind("ALT + PRINT", "Screenshot active window", "mirai screenshot window")
m.bind("SHIFT + PRINT", "Screenshot region to clipboard", "mirai screenshot clipboard region")

---- MIRAI CONTROLS ----
m.bind("SUPER + B", "Toggle top bar", "mirai bar toggle")
m.bind("SUPER + ALT + B", "Toggle compositor blur", "mirai blur toggle")
m.bind("SUPER + SHIFT + B", "Toggle system monitor", "mirai sysmon")

---- APPS ----
m.bind("SUPER + I", "Open package manager", "mirai pkg")
m.bind("SUPER + SHIFT + C", "Create web app", "mirai terminal float webapp-create")
m.bind("XF86Calculator", "Open calculator", "gnome-calculator")
m.bind("SUPER + SHIFT + T", "Open system monitor (btop)", "mirai terminal float btop")
