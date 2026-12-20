---------------------
----   utility   ----
---------------------

hl.bind("SUPER + E", hl.dsp.exec_cmd("nautilus --new-window"))

---- SCREENSHOT ----
hl.bind("PRINT", hl.dsp.exec_cmd("mirai screenshot region"))
hl.bind("ALT + PRINT", hl.dsp.exec_cmd("mirai screenshot window"))
hl.bind("SHIFT + PRINT", hl.dsp.exec_cmd("mirai screenshot clipboard region"))

---- MIRAI CONTROLS ----
hl.bind("SUPER + B", hl.dsp.exec_cmd("mirai bar toggle"))
hl.bind("SUPER + ALT + B", hl.dsp.exec_cmd("mirai blur toggle"))
hl.bind("SUPER + SHIFT + B", hl.dsp.exec_cmd("mirai sysmon"))

---- APPS ----
hl.bind("SUPER + I", hl.dsp.exec_cmd("mirai pkg"))
hl.bind("SUPER + SHIFT + C", hl.dsp.exec_cmd("mirai terminal float webapp-create"))
hl.bind("XF86Calculator", hl.dsp.exec_cmd("gnome-calculator"))
hl.bind("SUPER + SHIFT + T", hl.dsp.exec_cmd("mirai terminal float btop"))
