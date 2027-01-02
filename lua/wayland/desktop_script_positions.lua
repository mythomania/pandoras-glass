-- Reads and sets window positions through this program's own JavaScript inside the desktop: data/kwin/placing.js in KWin, and the extension
-- in data/gnome in GNOME Shell. The caller provides the transport.
--
-- Requests and answers are JSON objects. An answer with "problem" means that the request failed.
--   { "do": "look" }: Returns the fields of window_positions.DesktopState under the names that parse_desktop_state reads.
--   { "do": "put", "id", "to" }: Changes the window. `to` has the fields of window_positions.WindowChange under the names that
--     change_window writes.
--   { "do": "focus", "id" }
--   { "do": "front" }: Returns { "program" }, the app id of the focused window.
--   { "do": "hide" }: Minimizes the program's windows that aren't minimized. Returns { "hidden" }: these windows and the one that was used
--     last, in a format of the script's own.
--   { "do": "show", "hidden" }: Reverts that, and focuses the window that was used last if it's on the visible workspace.
local display_lists = require("draw.display_list")
local json = require("web.json")
local values = require("web.json_validation")
local window_positions = require("wayland.window_positions")

local M = {}

--: local DesktopState = window_positions.DesktopState
--: local Json = json.Json
-- Receives a request, and a callback that is called once: with the answer, or with nil and an error message if there was none.
--: DesktopScriptRequestFunction = Function({ String, Function({ Optional(String), Optional(String) }, {}) }, {})
-- name, has_*: As in window_positions.DesktopAdapter.
-- can_report_focused_app: Whether the script supports "front".
--: DesktopScriptOptions = {
--:   name = String, can_report_focused_app = Boolean, has_press_relative_pointer_positions = Boolean,
--:   has_popups_above_pinned_windows = Boolean, has_popups_above_all_windows = Boolean, send_request = DesktopScriptRequestFunction,
--:   log = Function({ String }, {}),
--: }
--: is_data_type(DesktopScriptOptions)

local function parse_rect(value)
	--: is(value, Optional(Json))
	--: returns(display_lists.LogicalRect)
	local fields = values.expect_fields(value)
	return { x = values.expect_number(fields.x), y = values.expect_number(fields.y), width = values.expect_number(fields.w),
		height = values.expect_number(fields.h) }
end

local function get_optional_text(value)
	--: is(value, Optional(Json))
	--: returns(Optional(String))
	return type(value) == "string" and value or nil
end

-- Raises an error if the answer is invalid.
local function parse_desktop_state(answer)
	--: is(answer, Json)
	--: returns(DesktopState)
	local fields = values.expect_fields(answer)
	local state = { screens = {}, screen_name_by_workspace = nil, visible_workspaces = {}, windows = {} } --: is(state, DesktopState)
	for _, screen in ipairs(values.expect_items(fields.screens)) do
		local screen_fields, rect = values.expect_fields(screen), parse_rect(screen)
		state.screens[#state.screens + 1] = { name = values.expect_text(screen_fields.name),
			monitor_description = values.expect_text(screen_fields.about), x = rect.x, y = rect.y, width = rect.width, height = rect.height,
			work_area = parse_rect(screen_fields.work), is_active = screen_fields.is_active == true }
	end
	for _, workspace in ipairs(values.expect_items(fields.visible)) do state.visible_workspaces[values.expect_text(workspace)] = true end
	for _, window in ipairs(values.expect_items(fields.windows)) do
		local window_fields, rect = values.expect_fields(window), parse_rect(window)
		state.windows[#state.windows + 1] = { id = values.expect_text(window_fields.id), title = values.expect_text(window_fields.title),
			tag = get_optional_text(window_fields.tag), is_own = window_fields.is_own == true, is_visible = window_fields.is_visible == true,
			x = rect.x, y = rect.y, width = rect.width, height = rect.height, screen_name = get_optional_text(window_fields.at),
			workspace = get_optional_text(window_fields.workspace), is_floating = window_fields.floats == true,
			is_sticky = window_fields.is_sticky == true, is_maximized_or_fullscreen = window_fields.is_full == true }
	end
	return state
end

function M.create_desktop_adapter(options)
	--: is(options, DesktopScriptOptions)
	--: returns(window_positions.DesktopAdapter)
	local logged_messages = {} --: is(logged_messages, Set(String))
	-- callback receives nil if the request failed.
	local function send_request(action, parameters, callback)
		--: is(action, String); is(parameters, Map(String, Json)); is(callback, Function({ Optional(Json) }, {}))
		--: returns()
		parameters["do"] = action
		options.send_request(json.serialize({ discriminator = "object", fields = parameters }), function(answer_json, transport_error)
			--: is(answer_json, Optional(String)); is(transport_error, Optional(String))
			local answer = answer_json and json.is_utf8(answer_json) and json.parse(answer_json) or nil
			local error_message = answer == nil and (transport_error or "no answer")
				or type(answer) == "table" and answer.discriminator == "object" and get_optional_text(answer.fields.problem) or nil
			-- Log each message only once, because requests are frequent.
			if error_message and not logged_messages[error_message] then
				logged_messages[error_message] = true
				options.log(options.name .. ": " .. error_message)
			end
			callback(not error_message and answer or nil)
		end)
	end

	local function read_state(callback)
		--: is(callback, Function({ Optional(DesktopState) }, {}))
		--: returns()
		send_request("look", {}, function(answer)
			--: is(answer, Optional(Json))
			if answer == nil then return callback(nil) end
			local is_valid, state = pcall(function() return parse_desktop_state(answer) end)
			callback(is_valid and state or nil)
		end)
	end

	local function change_window(window, change, on_done)
		--: is(window, window_positions.DesktopWindowState); is(change, window_positions.WindowChange); is(on_done, Function({}, {}))
		--: returns()
		local box, screen = change.box, change.screen
		local fields = { workspace = change.workspace, floats = change.is_floating, is_sticky = change.is_sticky, on = screen and screen.name }
		--: is(fields, Map(String, Json))
		if box then
			fields.box = { discriminator = "object", fields = { x = box.x, y = box.y, w = box.width, h = box.height } }
		end
		send_request("put", { id = window.id, to = { discriminator = "object", fields = fields } }, function() on_done() end)
	end

	local function read_focused_program(callback)
		--: is(callback, Function({ Optional(String) }, {}))
		--: returns()
		send_request("front", {}, function(answer)
			callback(answer ~= nil and get_optional_text(values.expect_fields(answer).program) or nil)
		end)
	end

	-- What "hide" has returned, until "show" has reverted it.
	local hidden_windows = nil --: is(hidden_windows, Optional(Json))
	local function set_windows_hidden(is_hidden, callback)
		--: is(is_hidden, Boolean); is(callback, Function({ Boolean }, {}))
		--: returns()
		local windows_to_show = hidden_windows
		if is_hidden == (windows_to_show ~= nil) then return callback(true) end
		if windows_to_show then
			return send_request("show", { hidden = windows_to_show }, function(answer)
				--: is(answer, Optional(Json))
				if answer == nil then return callback(false) end
				hidden_windows = nil
				callback(true)
			end)
		end
		send_request("hide", {}, function(answer)
			--: is(answer, Optional(Json))
			if answer == nil then return callback(false) end
			hidden_windows = values.expect_fields(answer).hidden
			callback(hidden_windows ~= nil)
		end)
	end

	return { name = options.name, has_press_relative_pointer_positions = options.has_press_relative_pointer_positions,
		has_popups_above_pinned_windows = options.has_popups_above_pinned_windows,
		has_popups_above_all_windows = options.has_popups_above_all_windows, set_windows_hidden = set_windows_hidden, read_state = read_state,
		change_window = change_window, focus_window = function(window_id) send_request("focus", { id = window_id }, function() end) end,
		read_focused_program = options.can_report_focused_app and read_focused_program or nil }
end

return M
