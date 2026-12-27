-- Reads and sets window positions through our own JavaScript inside the desktop: data/kwin/placing.js in KWin, or the extension in data/gnome in GNOME Shell. Both use the same JSON format; the transport is provided by the caller.
--
--   scripted.new({ name, tells_front, keeps_press, popups_above, popups_over_windows, ask, log }) -> placing.Desktop. ask(request, told): both are JSON. told(answer) is called once; told(nil, why) if there was none
-- Requests: { "do": "look" }, { "do": "put", "id", "to" } { "do": "focus", "id" } or, if tells_front, { "do": "front" }, whose answer is { "program" }: the app id of the window that has the focus. to: placing.To, where `on` is the name of the screen. The answer to "look" is placing.Seen, where `visible` is a list. The others return {}. In case of an error, the answer is
-- { "problem" }
-- For set_hidden: { "do": "hide" } minimizes the program's windows that aren't minimized, and answers { "hidden" }: which ones, and the one used last, in a form of the script's own.
-- { "do": "show", "hidden" } takes that back and gives the one used last the keyboard, if it's on the workspace that is shown.
local json = require("web.json")
local placed = require("window.placed")
local placing = require("wayland.placing")
local values = require("web.values")

local M = {}

--: local Json = json.Json
--: local Seen = placing.Seen
--: Ask = Function({ String, Function({ Optional(String), Optional(String) }, {}) }, {})
--: Options = { name = String, tells_front = Boolean, keeps_press = Boolean, popups_above = Boolean, popups_over_windows = Boolean, ask = Ask, log = Function({ String }, {}) }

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
			-- Log each reason only once, because requests are frequent.
			if problem and not complained[problem] then
				complained[problem] = true
				o.log(o.name .. ": " .. problem)
			end
			told(not problem and read or nil)
		end)
	end
	--: is_function(ask, { String, Map(String, Json), Function({ Optional(Json) }, {}) }, {})

	-- What "hide" answered, until "show" took it back.
	local hidden = nil --: is(hidden, Optional(Json))
	local function set_hidden(so, done)
		--: is(so, Boolean); is(done, Function({ Boolean }, {}))
		local before = hidden
		if so == (before ~= nil) then return done(true) end
		if before then
			return ask("show", { hidden = before }, function(answer)
				--: is(answer, Optional(Json))
				if answer == nil then return done(false) end
				hidden = nil
				done(true)
			end)
		end
		ask("hide", {}, function(answer)
			--: is(answer, Optional(Json))
			hidden = values.fields(answer).hidden
			done(hidden ~= nil)
		end)
	end
	--: is_function(set_hidden, { Boolean, Function({ Boolean }, {}) }, {})

	return { name = o.name, keeps_press = o.keeps_press, popups_above = o.popups_above, popups_over_windows = o.popups_over_windows, set_hidden = set_hidden, look = function(told)
		ask("look", {}, function(answer)
			--: is(answer, Optional(Json))
			told(answer ~= nil and attempt(function() return seen_of(answer) end) or nil)
		end)
	end, put = function(own, to, done)
		local box, on = to.box, to.on
		local fields = { workspace = to.workspace, floats = to.floats, is_sticky = to.is_sticky, on = on and on.name } --: is(fields, Map(String, Json))
		if box then fields.box = { is = "object", fields = { x = box.x, y = box.y, w = box.w, h = box.h } } end
		ask("put", { id = own.id, to = { is = "object", fields = fields } }, function() done() end)
	end, focus = function(id) ask("focus", { id = id }, function() end) end, in_front = o.tells_front and function(told)
		ask("front", {}, function(answer) told(text_or_nil(values.fields(answer).program)) end)
	end or nil }
end
--: is_function(M.new, { Options }, { placing.Desktop })

return M
