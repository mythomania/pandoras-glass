-- The windows of all programs, as compositors tell them over their own sockets to anybody of the session: for saying which window a program's sound belongs to.
--
--   other_windows.of_sway(text) -> the windows in the answer to sway's GET_TREE (sway-ipc(7)); other_windows.of_hyprland(text) -> those in Hyprland's answer to "j/clients"
--   Window: title. process_number: of the program that has it. application_id: as the program gave it (Wayland's app_id, or the class of an X11 window); nil where there is none
local json = require("web.json")
local values = require("web.values")

local M = {}

--: local Json = json.Json
--: Window = {
--:   title = String,
--:   process_number = Optional(Number),
--:   application_id = Optional(String),
--: }

function M.of_sway(text)
	--: is(text, String)
	local out = {} --: is(out, List(Window))
	local function gather(node)
		--: is(node, Optional(Json))
		if type(node) ~= "table" or node.is ~= "object" then return end
		local f = node.fields
		local pid, name, id, kind = f.pid, f.name, f.app_id, f.type
		-- Only views have a pid.
		if type(pid) == "number" and type(name) == "string" and (kind == "con" or kind == "floating_con") then
			local properties = f.window_properties
			local class = type(properties) == "table" and properties.is == "object" and properties.fields.class or nil
			out[#out + 1] = { title = name, process_number = pid, application_id = type(id) == "string" and id or type(class) == "string" and class or nil }
		end
		for _, part in ipairs({ f.nodes, f.floating_nodes }) do
			if values.is_list(part) then for _, one in ipairs(values.items(part)) do gather(one) end end
		end
	end
	--: is_function(gather, { Optional(Json) }, {})
	gather(json.read_any(text))
	return out
end
--: is_function(M.of_sway, { String }, { List(Window) })

function M.of_hyprland(text)
	--: is(text, String)
	local out, all = {}, json.read_any(text) --: is(out, List(Window))
	for _, one in ipairs(values.is_list(all) and values.items(all) or {}) do
		local f = type(one) == "table" and one.is == "object" and one.fields or nil
		local title, pid, class = f and f.title, f and f.pid, f and f.class
		if type(title) == "string" then out[#out + 1] = { title = title, process_number = type(pid) == "number" and pid > 0 and pid or nil, application_id = type(class) == "string" and class ~= "" and class or nil } end
	end
	return out
end
--: is_function(M.of_hyprland, { String }, { List(Window) })

return M
