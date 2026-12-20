local M = {}

--- Reads `appearance.blurEnabled` from Mirai's persistent `.config.json`.
--- Defaults to `true` when the file is missing or unreadable.
function M.is_blur_enabled()
	local data_home = os.getenv("XDG_DATA_HOME") or ((os.getenv("HOME") or "") .. "/.local/share")
	local f = io.open(data_home .. "/mirai/.config.json", "r")
	if not f then
		return true
	end
	local content = f:read("*a")
	f:close()
	local val = content and content:match('"blurEnabled"%s*:%s*(%a+)')
	if val == "false" then
		return false
	end
	return true
end

return M
