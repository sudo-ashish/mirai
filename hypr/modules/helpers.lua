--------------------------------------------------------------------------------
-- Mirai: Hyprland Lua Helper Wrappers (Omarchy-style)
--------------------------------------------------------------------------------

---@class Mirai.Helpers
local M = {}

---Registers a Hyprland keybind with a human-readable description string.
---Accepts a shell command string (wrapped via `hl.dsp.exec_cmd`), an
---`HL.Dispatcher`, or a Lua callback function.
---@param keys string
---@param description string|nil
---@param action string|HL.Dispatcher|function
---@param opts? HL.BindOptions
---@return HL.Keybind
function M.bind(keys, description, action, opts)
	assert(type(keys) == "string" and keys ~= "", "m.bind: keys must be a non-empty string")
	assert(
		description == nil or type(description) == "string",
		"m.bind: description must be a string or nil for keybind '" .. keys .. "'"
	)
	assert(action ~= nil, "m.bind: action is required for keybind '" .. keys .. "'")

	local bind_opts = {}
	if opts ~= nil then
		assert(type(opts) == "table", "m.bind: opts must be a table for keybind '" .. keys .. "'")
		for k, v in pairs(opts) do
			bind_opts[k] = v
		end
	end

	if type(description) == "string" and description ~= "" then
		bind_opts.description = description
	end

	local dispatcher = type(action) == "string" and hl.dsp.exec_cmd(action) or action
	if next(bind_opts) ~= nil then
		return hl.bind(keys, dispatcher, bind_opts)
	end
	return hl.bind(keys, dispatcher)
end

---Unbinds any existing binding on `keys` and registers a new described keybind.
---@param keys string
---@param description string|nil
---@param action string|HL.Dispatcher|function
---@param opts? HL.BindOptions
---@return HL.Keybind
function M.rebind(keys, description, action, opts)
	assert(type(keys) == "string" and keys ~= "", "m.rebind: keys must be a non-empty string")
	pcall(hl.unbind, keys)
	return M.bind(keys, description, action, opts)
end

m = M

return M
