-- Where windows are in sway, over its IPC (sway-ipc(7)).
--
--   sway.new({ ask, pid, log }) -> window.stands' Stands. pid: of this program
--     ask(message, size_of, told): sends that to $SWAYSOCK. size_of(so far) -> how long the answer is as a whole, or nil: not known yet. told(answer); nil: there was none
local json = require("web.json")
local stands = require("window.stands")
local values = require("web.values")
local wire = require("wayland.wire")

local M = {}

--: local Json = json.Json
--: Size = Function({ String }, { Optional(Number) })
--: Ask = Function({ String, Size, Function({ Optional(String) }, {}) }, {})
--: Options = { ask = Ask, pid = Number, log = Function({ String }, {}) }

local MAGIC, HEADER = "i3-ipc", 14
local RUN_COMMAND, GET_TREE = 0, 4

local function size_of(answer)
	--: is(answer, String)
	if #answer < HEADER then return nil end
	return HEADER + wire.read_u32(answer, #MAGIC)
end
--: is(size_of, Size)

local function box_of(value)
	--: is(value, Optional(Json))
	local f = values.fields(value)
	return values.number(f.x), values.number(f.y), values.number(f.width), values.number(f.height)
end
--: is_function(box_of, { Optional(Json) }, { Number, Number, Number, Number })

function M.new(o)
	--: is(o, Options)
	local has_complained = false
	local function ask(kind, payload, told)
		--: is(kind, Number); is(payload, String); is(told, Function({ Optional(String) }, {}))
		o.ask(MAGIC .. wire.u32(#payload) .. wire.u32(kind) .. payload, size_of, function(answer)
			--: is(answer, Optional(String))
			told(answer and answer:sub(1, #MAGIC) == MAGIC and answer:sub(HEADER + 1) or nil)
		end)
	end
	--: is_function(ask, { Number, String, Function({ Optional(String) }, {}) }, {})

	-- The containers of the windows of this program, by tag.
	local ids = {} --: is(ids, Map(String, Number))

	-- Those with a window in or below it, to all; one that fills the screen to full instead.
	local function collect(node, all, full)
		--: is(node, Json); is(all, List(stands.Stand)); is(full, List(stands.Stand))
		local f = values.fields(node)
		for _, each in ipairs(values.items(f.nodes)) do collect(each, all, full) end
		-- Only views have a pid and are visible or not.
		if type(f.pid) == "number" and f.visible == true then
			local x, y = box_of(f.rect)
			local dx, dy, w, h = box_of(f.window_rect)
			local tag = nil --: is(tag, Optional(String))
			local given = f.tag
			if f.pid == o.pid and type(given) == "string" then
				tag = given
				ids[given] = values.number(f.id)
			end
			local to = f.fullscreen_mode ~= 0 and full or all
			to[#to + 1] = { tag = tag, x = x + dx, y = y + dy, w = w, h = h }
		end
	end
	--: is_function(collect, { Json, List(stands.Stand), List(stands.Stand) }, {})

	local function standing_in(tree)
		--: is(tree, Json)
		local standing = { screens = {}, windows = {} } --: is(standing, stands.Standing)
		ids = {}
		for _, output in ipairs(values.items(values.fields(tree).nodes)) do
			local f = values.fields(output)
			-- "__i3" has the scratchpad, and isn't a screen.
			if f.active == true then
				local x, y, w, h = box_of(f.rect)
				standing.screens[#standing.screens + 1] = { name = values.text(f.name), x = x, y = y, w = w, h = h }
				for _, workspace in ipairs(values.items(f.nodes)) do
					local inside, full = values.fields(workspace), {} --: is(full, List(stands.Stand))
					if inside.name == f.current_workspace then
						for _, each in ipairs(values.items(inside.nodes)) do collect(each, standing.windows, full) end
						for _, each in ipairs(values.items(inside.floating_nodes)) do collect(each, standing.windows, full) end
						for _, each in ipairs(full) do standing.windows[#standing.windows + 1] = each end
					end
				end
			end
		end
		return standing
	end
	--: is_function(standing_in, { Json }, { stands.Standing })

	return { pointer = nil, keeps_press = true, popups_above = true, look = function(told)
		ask(GET_TREE, "", function(answer)
			--: is(answer, Optional(String))
			local tree = answer and json.is_utf8(answer) and json.read(answer) or nil
			local standing = tree ~= nil and attempt(function() return standing_in(tree) end) or nil
			if not standing and not has_complained then
				has_complained = true
				o.log("sway: where its windows are can't be read")
			end
			told(standing)
		end)
	end, focus = function(tag)
		local id = ids[tag]
		if id then ask(RUN_COMMAND, ("[con_id=%d] focus"):format(id), function() end) end
	end }
end
--: is_function(M.new, { Options }, { stands.Stands })

return M
