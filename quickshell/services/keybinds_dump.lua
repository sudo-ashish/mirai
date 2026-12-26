-- Evaluates Hyprland Lua keybind modules in a sandboxed mock `hl` environment
-- and emits structured JSON records for Mirai Settings.

local hypr_dir = arg[1]
if not hypr_dir or hypr_dir == "" then
	io.stderr:write("Usage: lua keybinds_dump.lua <hypr_dir> <category=path>...\n")
	os.exit(1)
end

package.path = hypr_dir .. "/?.lua;" .. hypr_dir .. "/?/init.lua;" .. package.path

local function json_escape(str)
	return (
		tostring(str)
			:gsub("\\", "\\\\")
			:gsub('"', '\\"')
			:gsub("\b", "\\b")
			:gsub("\f", "\\f")
			:gsub("\n", "\\n")
			:gsub("\r", "\\r")
			:gsub("\t", "\\t")
			:gsub("[%z\1-\31]", function(c)
				return string.format("\\u%04x", string.byte(c))
			end)
	)
end

local function is_array(tbl)
	if type(tbl) ~= "table" then
		return false
	end
	local count = 0
	for k in pairs(tbl) do
		if type(k) ~= "number" or k < 1 or math.floor(k) ~= k then
			return false
		end
		count = count + 1
	end
	for i = 1, count do
		if tbl[i] == nil then
			return false
		end
	end
	return true
end

local function json_encode(val)
	local t = type(val)
	if val == nil then
		return "null"
	elseif t == "boolean" then
		return val and "true" or "false"
	elseif t == "number" then
		return tostring(val)
	elseif t == "string" then
		return '"' .. json_escape(val) .. '"'
	elseif t == "table" then
		if is_array(val) then
			local parts = {}
			for i = 1, #val do
				parts[#parts + 1] = json_encode(val[i])
			end
			return "[" .. table.concat(parts, ",") .. "]"
		else
			local keys = {}
			for k in pairs(val) do
				keys[#keys + 1] = tostring(k)
			end
			table.sort(keys)
			local parts = {}
			for _, k in ipairs(keys) do
				parts[#parts + 1] = '"' .. json_escape(k) .. '":' .. json_encode(val[k])
			end
			return "{" .. table.concat(parts, ",") .. "}"
		end
	end
	return '"' .. json_escape(tostring(val)) .. '"'
end

local function format_arg(v)
	local t = type(v)
	if t == "string" then
		return v
	elseif t == "number" or t == "boolean" then
		return tostring(v)
	elseif t == "table" then
		local keys = {}
		for k in pairs(v) do
			keys[#keys + 1] = k
		end
		table.sort(keys, function(a, b)
			return tostring(a) < tostring(b)
		end)
		local parts = {}
		for _, k in ipairs(keys) do
			parts[#parts + 1] = tostring(k) .. "=" .. format_arg(v[k])
		end
		return table.concat(parts, ", ")
	end
	return tostring(v)
end

local function make_dsp_node(prefix)
	return setmetatable({}, {
		__index = function(_, key)
			local next_prefix = prefix == "" and key or (prefix .. "." .. key)
			return make_dsp_node(next_prefix)
		end,
		__call = function(_, ...)
			local n = select("#", ...)
			if prefix == "exec_cmd" or prefix == "exec_raw" then
				local cmd = select(1, ...)
				return { kind = "exec", summary = tostring(cmd or "") }
			elseif prefix == "global" then
				local name = select(1, ...)
				return { kind = "global", summary = "global: " .. tostring(name or "") }
			elseif prefix == "submap" then
				local name = select(1, ...)
				return { kind = "submap", summary = "submap: " .. tostring(name or "") }
			end

			local arg_parts = {}
			for i = 1, n do
				local v = select(i, ...)
				if v ~= nil then
					arg_parts[#arg_parts + 1] = format_arg(v)
				end
			end
			local suffix = #arg_parts > 0 and ("(" .. table.concat(arg_parts, ", ") .. ")") or "()"
			return { kind = "dsp", summary = prefix .. suffix }
		end,
	})
end

local FLAG_ORDER = {
	"locked",
	"repeating",
	"release",
	"mouse",
	"ignore_mods",
	"non_consuming",
	"transparent",
	"dont_inhibit",
	"long_press",
	"click",
	"drag",
	"submap_universal",
}

local function extract_flags(opts)
	local out = {}
	if type(opts) ~= "table" then
		return out
	end
	for _, flag in ipairs(FLAG_ORDER) do
		if opts[flag] == true then
			out[#out + 1] = flag
		end
	end
	return out
end

local function extract_fn_action(fn)
	local info = debug.getinfo(fn, "S")
	if not info or not info.source or info.source:sub(1, 1) ~= "@" then
		return "Lua callback"
	end
	local src_path = info.source:sub(2)
	local f = io.open(src_path, "r")
	if not f then
		return "Lua callback"
	end
	local lines = {}
	local line_no = 0
	for line in f:lines() do
		line_no = line_no + 1
		if line_no >= info.linedefined and line_no <= info.lastlinedefined then
			lines[#lines + 1] = line
		elseif line_no > info.lastlinedefined then
			break
		end
	end
	f:close()
	local body = table.concat(lines, "\n")
	local cmds = {}
	for cmd in body:gmatch("hl%.dsp%.exec_cmd%s*%(%s*['\"](.-)['\"]%s*%)") do
		cmds[#cmds + 1] = cmd
	end
	for cmd in body:gmatch("hl%.exec_cmd%s*%(%s*['\"](.-)['\"]%s*%)") do
		cmds[#cmds + 1] = cmd
	end
	for name in body:gmatch("hl%.dsp%.global%s*%(%s*['\"](.-)['\"]%s*%)") do
		cmds[#cmds + 1] = "global: " .. name
	end
	for name in body:gmatch("hl%.dsp%.submap%s*%(%s*['\"](.-)['\"]%s*%)") do
		if name ~= "reset" then
			cmds[#cmds + 1] = "submap: " .. name
		end
	end
	if #cmds > 0 then
		return table.concat(cmds, " → ")
	end
	return "Lua callback"
end

local function format_action(dispatcher)
	local t = type(dispatcher)
	if t == "table" and type(dispatcher.summary) == "string" then
		return dispatcher.summary
	elseif t == "function" then
		return extract_fn_action(dispatcher)
	elseif t == "string" then
		return dispatcher
	end
	return tostring(dispatcher or "")
end

local function resolve_caller_line(active_file)
	for level = 2, 8 do
		local info = debug.getinfo(level, "Sl")
		if not info then
			break
		end
		local src = info.source or ""
		if src == "@" .. active_file or info.short_src == active_file then
			return info.currentline or 0
		end
	end
	local fallback = debug.getinfo(3, "l") or debug.getinfo(2, "l")
	return (fallback and fallback.currentline) or 0
end

local active_category = ""
local active_file = ""
local active_source_name = ""
local current_submap = ""
local records = {}
local errors = {}

local function noop()
	return nil
end

hl = {
	env = noop,
	monitor = noop,
	config = noop,
	curve = noop,
	animation = noop,
	gesture = noop,
	window_rule = noop,
	layer_rule = noop,
	workspace_rule = noop,
	device = noop,
	permission = noop,
	on = noop,
	exec_cmd = noop,
	dispatch = noop,
	unbind = noop,
	timer = noop,
	get_workspaces = function()
		return {}
	end,
	get_windows = function()
		return {}
	end,
	get_monitors = function()
		return {}
	end,
	get_active_window = function()
		return nil
	end,
	get_active_workspace = function()
		return nil
	end,
	get_current_submap = function()
		return current_submap
	end,
	is_key_down = function()
		return false
	end,
	define_submap = function(name, reset_or_fn, maybe_fn)
		local fn = type(reset_or_fn) == "function" and reset_or_fn or maybe_fn
		if type(fn) ~= "function" then
			return
		end
		local prev = current_submap
		current_submap = tostring(name or "")
		local ok, err = pcall(fn)
		current_submap = prev
		if not ok then
			errors[#errors + 1] = active_source_name .. ": " .. tostring(err)
		end
	end,
	bind = function(keys, dispatcher, opts)
		local desc = ""
		if type(opts) == "table" then
			if type(opts.description) == "string" then
				desc = opts.description
			elseif type(opts.desc) == "string" then
				desc = opts.desc
			end
		end
		local action = format_action(dispatcher)
		if desc == "" then
			desc = action
		end
		local rec = {
			category = active_category,
			keys = tostring(keys or ""),
			description = desc,
			action = action,
			submap = current_submap,
			flags = extract_flags(opts),
			sourceFile = active_source_name,
			line = resolve_caller_line(active_file),
		}
		records[#records + 1] = rec
		return rec
	end,
	dsp = make_dsp_node(""),
}

local ok_helpers = pcall(require, "modules.helpers")
if not ok_helpers or type(m) ~= "table" then
	m = {
		bind = function(keys, description, action, opts)
			local bind_opts = {}
			if type(opts) == "table" then
				for k, v in pairs(opts) do
					bind_opts[k] = v
				end
			end
			if type(description) == "string" and description ~= "" then
				bind_opts.description = description
			end
			local dispatcher = type(action) == "string" and hl.dsp.exec_cmd(action) or action
			return hl.bind(keys, dispatcher, bind_opts)
		end,
		rebind = function(keys, description, action, opts)
			pcall(hl.unbind, keys)
			return m.bind(keys, description, action, opts)
		end,
	}
end

for i = 2, #arg do
	local entry = arg[i]
	local sep = entry:find("=", 1, true)
	if sep then
		active_category = entry:sub(1, sep - 1)
		active_file = entry:sub(sep + 1)
		active_source_name = active_file:match("([^/]+)$") or active_file
		current_submap = ""

		local chunk, load_err = loadfile(active_file)
		if not chunk then
			errors[#errors + 1] = active_source_name .. ": " .. tostring(load_err)
		else
			local ok_run, run_err = pcall(chunk)
			if not ok_run then
				errors[#errors + 1] = active_source_name .. ": " .. tostring(run_err)
			end
		end
	end
end

io.write(json_encode({
	shortcuts = records,
	errors = errors,
}))
io.write("\n")
