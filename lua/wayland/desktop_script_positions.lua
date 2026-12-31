-- Reads and sets window positions through our own JavaScript inside the desktop: data/kwin/placing.js in KWin, or the extension in data/gnome in GNOME Shell. Both use the same JSON format; the transport is provided by the caller.
--
--   scripted.new({ name, tells_front, keeps_press, popups_above, popups_over_windows, ask, log }) -> placing.Desktop. ask(request, told): both are JSON. told(answer) is called once; told(nil, why) if there was none
-- Requests: { "do": "look" }, { "do": "put", "id", "to" } { "do": "focus", "id" } or, if tells_front, { "do": "front" }, whose answer is { "program" }: the app id of the window that has the focus. to: placing.To, where `on` is the name of the screen. The answer to "look" is placing.Seen, where `visible` is a list. The others return {}. In case of an error, the answer is
-- { "problem" }
-- For set_hidden: { "do": "hide" } minimizes the program's windows that aren't minimized, and answers { "hidden" }: which ones, and the one used last, in a form of the script's own.
-- { "do": "show", "hidden" } takes that back and gives the one used last the keyboard, if it's on the workspace that is shown.
local display_lists = require("draw.display_list")
local json = require("web.json")
local placed = require("window.saved_position")
local placing = require("wayland.window_positions")
local values = require("web.json_validation")

local M = {}

--: local Json = json.Json
--: local Seen = placing.Seen
--: DesktopScriptRequestFunction = Function({ String, Function({ Optional(String), Optional(String) }, {}) }, {})
--: Options = { name = String, tells_front = Boolean, has_press_relative_pointer_positions = Boolean, popups_above = Boolean, popups_over_windows = Boolean, ask = DesktopScriptRequestFunction, log = Function({ String }, {}) }

local function box_of(value)
	--: is(value, Optional(Json))
	--: returns(display_lists.LogicalRect)
	local f = values.expect_fields(value)
	return { x = values.expect_number(f.x), y = values.expect_number(f.y), width = values.expect_number(f.w), height = values.expect_number(f.h) }
end
local function text_or_nil(value)
	--: is(value, Optional(Json))
	--: returns(Optional(String))
	return type(value) == "string" and value or nil
end

local function seen_of(answer)
	--: is(answer, Json)
	--: returns(Seen)
	local f = values.expect_fields(answer)
	local out = { screens = {}, on = nil, visible = {}, windows = {} } --: is(out, Seen)
	for _, each in ipairs(values.expect_items(f.screens)) do
		local s, box = values.expect_fields(each), box_of(each)
		out.screens[#out.screens + 1] = { name = values.expect_text(s.name), monitor_description = values.expect_text(s.about), x = box.x, y = box.y, width = box.width, height = box.height, work_area = box_of(s.work), is_active = s.is_active == true }
	end
	for _, name in ipairs(values.expect_items(f.visible)) do out.visible[values.expect_text(name)] = true end
	for _, each in ipairs(values.expect_items(f.windows)) do
		local w, box = values.expect_fields(each), box_of(each)
		local new = { id = values.expect_text(w.id), title = values.expect_text(w.title), tag = text_or_nil(w.tag), is_own = w.is_own == true, is_visible = w.is_visible == true, x = box.x, y = box.y, width = box.width, height = box.height, at = text_or_nil(w.at), workspace = text_or_nil(w.workspace), floats = w.floats == true,
			is_sticky = w.is_sticky == true, is_full = w.is_full == true } --: is(new, placing.Shown)
		out.windows[#out.windows + 1] = new
	end
	return out
end

function M.new(o)
	--: is(o, Options)
	--: returns(placing.Desktop)
	local complained = {} --: is(complained, Set(String))
	local function ask(what, more, told)
		--: is(what, String); is(more, Map(String, Json)); is(told, Function({ Optional(Json) }, {}))
		--: returns()
		more["do"] = what
		o.ask(json.serialize({ discriminator = "object", fields = more }), function(answer, why)
			--: is(answer, Optional(String)); is(why, Optional(String))
			local read = answer and json.is_utf8(answer) and json.parse(answer) or nil
			local problem = read == nil and (why or "no answer") or type(read) == "table" and read.discriminator == "object" and text_or_nil(read.fields.problem) or nil
			-- Log each reason only once, because requests are frequent.
			if problem and not complained[problem] then
				complained[problem] = true
				o.log(o.name .. ": " .. problem)
			end
			told(not problem and read or nil)
		end)
	end

	-- What "hide" answered, until "show" took it back.
	local hidden = nil --: is(hidden, Optional(Json))
	local function set_hidden(so, done)
		--: is(so, Boolean); is(done, Function({ Boolean }, {}))
		--: returns()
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
			hidden = values.expect_fields(answer).hidden
			done(hidden ~= nil)
		end)
	end

	return { name = o.name, keeps_press = o.has_press_relative_pointer_positions, popups_above = o.popups_above, popups_over_windows = o.popups_over_windows, set_hidden = set_hidden, look = function(told)
		ask("look", {}, function(answer)
			--: is(answer, Optional(Json))
			if answer == nil then return told(nil) end
			local worked, seen = pcall(function() return seen_of(answer) end)
			told(worked and seen or nil)
		end)
	end, put = function(own, to, done)
		local box, on = to.box, to.on
		local fields = { workspace = to.workspace, floats = to.floats, is_sticky = to.is_sticky, on = on and on.name } --: is(fields, Map(String, Json))
		if box then fields.box = { discriminator = "object", fields = { x = box.x, y = box.y, w = box.width, h = box.height } } end
		ask("put", { id = own.id, to = { discriminator = "object", fields = fields } }, function() done() end)
	end, focus = function(id) ask("focus", { id = id }, function() end) end, in_front = o.tells_front and function(told)
		ask("front", {}, function(answer) told(text_or_nil(values.expect_fields(answer).program)) end)
	end or nil }
end

return M
