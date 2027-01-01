-- Reads and sets window positions through our own JavaScript inside the desktop: data/kwin/placing.js in KWin, or the extension in data/gnome in GNOME Shell. Both use the same JSON format; the transport is provided by the caller.
--
--   scripted.new({ name, tells_front, keeps_press, popups_above, popups_over_windows, ask, log }) -> placing.Desktop. ask(request, told): both are JSON. told(answer) is called once; told(nil, why) if there was none
-- Requests: { "do": "look" }, { "do": "put", "id", "to" } { "do": "focus", "id" } or, if tells_front, { "do": "front" }, whose answer is { "program" }: the app id of the window that has the focus. to: placing.To, where `on` is the name of the screen. The answer to "look" is placing.Seen, where `visible` is a list. The others return {}. In case of an error, the answer is
-- { "problem" }
-- For set_hidden: { "do": "hide" } minimizes the program's windows that aren't minimized, and answers { "hidden" }: which ones, and the one used last, in a form of the script's own.
-- { "do": "show", "hidden" } takes that back and gives the one used last the keyboard, if it's on the workspace that is shown.
local display_lists = require("draw.display_list")
local json = require("web.json")
local placing = require("wayland.window_positions")
local values = require("web.json_validation")

local M = {}

--: local Json = json.Json
--: local Seen = placing.DesktopState
--: DesktopScriptRequestFunction = Function({ String, Function({ Optional(String), Optional(String) }, {}) }, {})
--: DesktopScriptOptions = { name = String, can_report_focused_app = Boolean, has_press_relative_pointer_positions = Boolean, has_popups_above_pinned_windows = Boolean, has_popups_above_all_windows = Boolean, send_request = DesktopScriptRequestFunction, log = Function({ String }, {}) }

local function parse_rect(value)
	--: is(value, Optional(Json))
	--: returns(display_lists.LogicalRect)
	local f = values.expect_fields(value)
	return { x = values.expect_number(f.x), y = values.expect_number(f.y), width = values.expect_number(f.w), height = values.expect_number(f.h) }
end
local function get_optional_text(value)
	--: is(value, Optional(Json))
	--: returns(Optional(String))
	return type(value) == "string" and value or nil
end

local function parse_desktop_state(answer)
	--: is(answer, Json)
	--: returns(Seen)
	local f = values.expect_fields(answer)
	local out = { screens = {}, screen_name_by_workspace = nil, visible_workspaces = {}, windows = {} } --: is(out, Seen)
	for _, each in ipairs(values.expect_items(f.screens)) do
		local s, box = values.expect_fields(each), parse_rect(each)
		out.screens[#out.screens + 1] = { name = values.expect_text(s.name), monitor_description = values.expect_text(s.about), x = box.x, y = box.y, width = box.width, height = box.height, work_area = parse_rect(s.work), is_active = s.is_active == true }
	end
	for _, name in ipairs(values.expect_items(f.visible)) do out.visible_workspaces[values.expect_text(name)] = true end
	for _, each in ipairs(values.expect_items(f.windows)) do
		local w, box = values.expect_fields(each), parse_rect(each)
		local new = { id = values.expect_text(w.id), title = values.expect_text(w.title), tag = get_optional_text(w.tag), is_own = w.is_own == true, is_visible = w.is_visible == true, x = box.x, y = box.y, width = box.width, height = box.height, screen_name = get_optional_text(w.at), workspace = get_optional_text(w.workspace), is_floating = w.floats == true,
			is_sticky = w.is_sticky == true, is_maximized_or_fullscreen = w.is_full == true } --: is(new, placing.DesktopWindowState)
		out.windows[#out.windows + 1] = new
	end
	return out
end

function M.create_desktop_adapter(options)
	--: is(options, DesktopScriptOptions)
	--: returns(placing.DesktopAdapter)
	local complained = {} --: is(complained, Set(String))
	local function ask(what, more, told)
		--: is(what, String); is(more, Map(String, Json)); is(told, Function({ Optional(Json) }, {}))
		--: returns()
		more["do"] = what
		options.send_request(json.serialize({ discriminator = "object", fields = more }), function(answer, why)
			--: is(answer, Optional(String)); is(why, Optional(String))
			local read = answer and json.is_utf8(answer) and json.parse(answer) or nil
			local problem = read == nil and (why or "no answer") or type(read) == "table" and read.discriminator == "object" and get_optional_text(read.fields.problem) or nil
			-- Log each reason only once, because requests are frequent.
			if problem and not complained[problem] then
				complained[problem] = true
				options.log(options.name .. ": " .. problem)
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
			if answer == nil then return done(false) end
			hidden = values.expect_fields(answer).hidden
			done(hidden ~= nil)
		end)
	end

	return { name = options.name, has_press_relative_pointer_positions = options.has_press_relative_pointer_positions, has_popups_above_pinned_windows = options.has_popups_above_pinned_windows, has_popups_above_all_windows = options.has_popups_above_all_windows, set_windows_hidden = set_hidden, read_state = function(told)
		ask("look", {}, function(answer)
			--: is(answer, Optional(Json))
			if answer == nil then return told(nil) end
			local worked, seen = pcall(function() return parse_desktop_state(answer) end)
			told(worked and seen or nil)
		end)
	end, change_window = function(own, to, done)
		local box, on = to.box, to.screen
		local fields = { workspace = to.workspace, floats = to.is_floating, is_sticky = to.is_sticky, on = on and on.name } --: is(fields, Map(String, Json))
		if box then fields.box = { discriminator = "object", fields = { x = box.x, y = box.y, w = box.width, h = box.height } } end
		ask("put", { id = own.id, to = { discriminator = "object", fields = fields } }, function() done() end)
	end, focus_window = function(id) ask("focus", { id = id }, function() end) end, read_focused_program = options.can_report_focused_app and function(told)
		ask("front", {}, function(answer) told(answer ~= nil and get_optional_text(values.expect_fields(answer).program) or nil) end)
	end or nil }
end

return M
