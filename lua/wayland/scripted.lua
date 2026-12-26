-- Where a desktop has the windows of this program, asked of a JavaScript of ours that runs inside of it: data/kwin/placing.js in KWin, and the extension data/gnome in GNOME Shell. Both speak the same JSON; how it gets there and back
-- is somebody else's.
--
--   scripted.new({ name, keeps_press, popups_above, ask, log }) -> placing.Desktop. ask(request, told): both are JSON; told(answer) comes once, nil and why: there was none
-- A request: { "do": "look" }, { "do": "put", "id", "to" } or { "do": "focus", "id" }. to: placing.To, where `on` is the name of the screen. The answer to "look" is placing.Seen, where `visible` is a list; to the others {}, or
-- { "problem" }
local json = require("web.json")
local placed = require("window.placed")
local placing = require("wayland.placing")
local values = require("web.values")

local M = {}

--: local Json = json.Json
--: local Seen = placing.Seen
--: Ask = Function({ String, Function({ Optional(String), Optional(String) }, {}) }, {})
--: Options = { name = String, keeps_press = Boolean, popups_above = Boolean, ask = Ask, log = Function({ String }, {}) }

local function box_of(value)
	--: is(value, Optional(Json))
	local f = values.fields(value)
	return { x = values.number(f.x), y = values.number(f.y), w = values.number(f.w), h = values.number(f.h) }
end
--: is_function(box_of, { Optional(Json) }, { placed.Box })
local function text_or_nil(value) return type(value) == "string" and value or nil end
--: is_function(text_or_nil, { Optional(Json) }, { Optional(String) })

local function seen_of(answer)
	--: is(answer, Json)
	local f = values.fields(answer)
	local out = { screens = {}, on = nil, visible = {}, windows = {} } --: is(out, Seen)
	for _, each in ipairs(values.items(f.screens)) do
		local s, box = values.fields(each), box_of(each)
		out.screens[#out.screens + 1] = { name = values.text(s.name), about = values.text(s.about), x = box.x, y = box.y, w = box.w, h = box.h, work = box_of(s.work), is_active = s.is_active == true }
	end
	for _, name in ipairs(values.items(f.visible)) do out.visible[values.text(name)] = true end
	for _, each in ipairs(values.items(f.windows)) do
		local w, box = values.fields(each), box_of(each)
		local new = { id = values.text(w.id), title = values.text(w.title), tag = text_or_nil(w.tag), is_own = w.is_own == true, is_visible = w.is_visible == true, x = box.x, y = box.y, w = box.w, h = box.h, at = text_or_nil(w.at), workspace = text_or_nil(w.workspace), floats = w.floats == true,
			is_sticky = w.is_sticky == true, is_full = w.is_full == true } --: is(new, placing.Shown)
		out.windows[#out.windows + 1] = new
	end
	return out
end
--: is_function(seen_of, { Json }, { Seen })

function M.new(o)
	--: is(o, Options)
	local complained = {} --: is(complained, Set(String))
	local function ask(what, more, told)
		--: is(what, String); is(more, Map(String, Json)); is(told, Function({ Optional(Json) }, {}))
		more["do"] = what
		o.ask(json.write({ is = "object", fields = more }), function(answer, why)
			--: is(answer, Optional(String)); is(why, Optional(String))
			local read = answer and json.is_utf8(answer) and json.read(answer) or nil
			local problem = read == nil and (why or "no answer") or type(read) == "table" and read.is == "object" and text_or_nil(read.fields.problem) or nil
			-- Once for each reason: it's asked again and again.
			if problem and not complained[problem] then
				complained[problem] = true
				o.log(o.name .. ": " .. problem)
			end
			told(not problem and read or nil)
		end)
	end
	--: is_function(ask, { String, Map(String, Json), Function({ Optional(Json) }, {}) }, {})

	return { name = o.name, keeps_press = o.keeps_press, popups_above = o.popups_above, look = function(told)
		ask("look", {}, function(answer)
			--: is(answer, Optional(Json))
			told(answer ~= nil and attempt(function() return seen_of(answer) end) or nil)
		end)
	end, put = function(own, to, done)
		local box, on = to.box, to.on
		local fields = { workspace = to.workspace, floats = to.floats, is_sticky = to.is_sticky, on = on and on.name } --: is(fields, Map(String, Json))
		if box then fields.box = { is = "object", fields = { x = box.x, y = box.y, w = box.w, h = box.h } } end
		ask("put", { id = own.id, to = { is = "object", fields = fields } }, function() done() end)
	end, focus = function(id) ask("focus", { id = id }, function() end) end }
end
--: is_function(M.new, { Options }, { placing.Desktop })

return M
