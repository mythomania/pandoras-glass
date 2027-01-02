-- A notice in its own small window, for when there's no window to show it beside. It closes on a click, with the shortcut that closes the search window, and after some time.
--
--   notice.open(options, text, clicked) -> close, or nil and why no window could be opened. clicked: nil: the notice is about something in progress, and stays until close() is called
local bindings = require("ui.input_bindings")
local window_borders = require("ui.window_border")
local elements = require("ui.elements")
local keeping = require("ui.persistent_state")
local seens = require("pdog.theme")
local shown = require("ui.window_renderer")
local ui_windows = require("ui.window")

local M = {}

--: Options = { seen = Function({}, { seens.Theme }), bindings = bindings.BindingIndex, windows = ui_windows.Windows, person = elements.UserPreferences, now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Number }, {}), log = Function({ String }, {}) }
--: is_data_type(Options)

-- The assumed maximum average width of a letter, the padding, and the height with one line and of each further line, in logical pixels.
local LETTER, AROUND, MOST_WIDE, HIGH, LINE = 10, 64, 720, 72, 26
-- The usual average width of a letter, for how many lines a text takes.
local USUAL = 8.5
local STAYS_MS = 10000

function M.open(o, text, clicked)
	--: is(o, Options); is(text, String); is(clicked, Optional(Function({}, {})))
	--: returns(Optional(Function({}, {})), Optional(String))
	local opened, is_over = nil, false --: is(opened, Optional(ui_windows.WindowContentHandle))
	local function finish()
		--: returns()
		if opened and not is_over then opened.close() end
		is_over = true
	end
	-- The window has to be as high as the text when that wraps: nothing in it scrolls. A long word, such as a path, can break a line early, which the last line is for.
	local wide, lines = 0, 0
	for part in (text .. "\n"):gmatch("([^\n]*)\n") do
		local own = #part * LETTER
		wide, lines = math.max(wide, own), lines + math.max(1, math.ceil(#part * USUAL / (MOST_WIDE - AROUND)))
	end
	if lines > 1 then lines = lines + 1 end
	local kept = keeping.new(nil)
	local window, why = o.windows:open_window({ title = "Pandora's Glass", user_preferences = o.person, ui_state = kept, is_undecorated = true, prefers_floating = true, compute_size = function() return math.min(MOST_WIDE, wide + AROUND), HIGH + (lines - 1) * LINE end, min_width = 120, min_height = 32,
		wrap_in_border = window_borders.create_border_wrapper(function()
			local seen = o.seen()
			return seen.line, seen.corner_radii_px.window
		end), wrap_in_frame = function(root) return root end, on_focus_lost = function() end, log = o.log, create_root_element = shown.new({ user_preferences = o.person, ui_state = kept, get_page = function()
			return { title = "Pandora's Glass", style_sheet = o.seen().unknown, header_elements = {}, main_element = { discriminator = "button", key = "go", text = text, press = function()
				if clicked then clicked() end
				finish()
			end } }
		end, find_picture = function() return nil end }),
		create_extension = function()
			return { handle_event = function(e)
				if e.discriminator ~= "key" then return false end
				local name = bindings.input_from_key_event({ key_name = e.key_name, text = e.text, is_shift_pressed = e.is_shift_pressed, is_ctrl_pressed = e.is_ctrl_pressed, is_alt_pressed = e.is_alt_pressed, is_super_pressed = e.is_super_pressed, is_repeat = e.is_repeat or false, time_ms = e.time_ms })
				return name ~= nil and bindings.run_bound_command(o.bindings, { ["palette close"] = bindings.command_from_function(finish) }, "palette", name, true, { pointer_x = nil, pointer_y = nil, is_button_pressed = false, control_id = nil })
			end, on_unhandled_event = function() end, draw_if_changed = function() end, is_drawn = function() return true end, get_ms_until_next_event = function() return nil end, close = function() end, get_focused_text_field = function() return nil, 0, 0, nil end }
		end, on_closed = function() is_over = true end })
	if not window then return nil, why or "there is no window" end
	opened = window
	if clicked then o.wake(finish, o.now_ms() + STAYS_MS) end
	return finish
end

return M
