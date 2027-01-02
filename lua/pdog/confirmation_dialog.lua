-- Asks before something that can't be undone, in a small window: a question, what will happen, and two buttons. Closing the window means no.
--
--   confirm.open(options, { question, about, yes, run }) -> nil, or why there's no window. yes: what the button says that does it, a verb. no: what the other says; nil: Cancel. run(): it was pressed.
--     is_destructive: "yes" is in the color `danger`
--     field: a line to type into, above the buttons: label; is_password: what is typed isn't shown. Enter in it is "yes". typed(text): called before run() with what it has
--     other: a third button for another way to go on: its text, run() when it was pressed, and is_destructive as for "yes"; nil: there are two
--     about: a text, or a function that is called again when something it reads changes. is_ready(): nil or false: "yes" can't be pressed yet, likewise. closed(): the window is gone, after run() if that was called
local bindings = require("ui.input_bindings")
local window_borders = require("ui.window_border")
local elements = require("ui.elements")
local keeping = require("ui.persistent_state")
local seens = require("pdog.theme")
local shown = require("ui.window_renderer")
local things = require("ui.page_description")
local ui_windows = require("ui.window")

local M = {}

--: Field = { label = String, is_password = Boolean }
--: Options = { now_ms = Optional(Function({}, { Number })), seen = Function({}, { seens.Theme }), bindings = bindings.BindingIndex, windows = ui_windows.Windows, person = elements.UserPreferences, log = Function({ String }, {}) }
--: is_data_type(Options)
--: Other = {
--:   text = String,
--:   is_destructive = Optional(Boolean),
--:   run = Function({}, {}),
--: }
--: is_data_type(Other)
--: Asked = { field = Optional(Field), typed = Optional(Function({ String }, {})), other = Optional(Other), is_destructive = Optional(Boolean), is_ready = Optional(Function({}, { Boolean })), closed = Optional(Function({}, {})), question = String, description = OneOf(String, Function({}, { String })), yes = String, no = Optional(String), run = Function({}, {}) }
--: is_data_type(Asked)

local WIDE, HIGH = 460, 290

function M.open(o, asked)
	--: is(o, Options); is(asked, Asked)
	--: returns(Optional(String))
	local opened, is_over = nil, false --: is(opened, Optional(ui_windows.WindowContentHandle))
	-- Once, however it ends: by a button, a key, or from outside.
	local function over(is_agreed, run)
		--: is(is_agreed, Boolean); is(run, Optional(Function({}, {})))
		--: returns()
		if is_over then return end
		is_over = true
		if opened then opened.close() end
		if run then run() elseif is_agreed then asked.run() end
		if asked.closed then asked.closed() end
	end
	local function finish() over(false) end
	local kept = keeping.new(nil)
	local wanted, now_ms = asked.field, o.now_ms
	local field = wanted and now_ms and kept:get_text_field("answer", { is_password = wanted.is_password, now_ms = now_ms }) or nil
	-- Typing goes there from the start.
	if field then field:request_focus() end
	local function agree()
		local typed = asked.typed
		if field and typed then typed(field:get_text()) end
		over(true)
	end
	local window, why = o.windows:open_window({ title = asked.question, user_preferences = o.person, ui_state = kept, is_undecorated = true, prefers_floating = true, compute_size = function() return WIDE, HIGH end, min_width = 280, min_height = 120,
		wrap_in_border = window_borders.create_border_wrapper(function()
			local seen = o.seen()
			return seen.line, seen.corner_radii_px.window
		end), wrap_in_frame = function(root) return root end, on_focus_lost = function() end, log = o.log, create_root_element = shown.new({ user_preferences = o.person, ui_state = kept, get_page = function()
			local about, is_ready, other = asked.description, asked.is_ready, asked.other
			local buttons = {
				{ discriminator = "button", key = "no", text = asked.no or "Cancel", press = finish },
				{ discriminator = "button", key = "yes", state_names = asked.is_destructive and { "destructive" } or nil, text = asked.yes, is_disabled = is_ready ~= nil and not is_ready(), press = function()
					agree()
				end },
			} --: is(buttons, List(things.PageElement))
			if other then buttons[3] = { discriminator = "button", key = "other", state_names = other.is_destructive and { "destructive" } or nil, text = other.text, press = function() over(true, other.run) end } end
			local children = {
				{ discriminator = "heading", key = "question", text = asked.question },
				{ discriminator = "text", key = "about", text = type(about) == "string" and about or type(about) ~= "string" and about() or "" },
			} --: is(children, List(things.PageElement))
			if field and wanted then children[3] = { discriminator = "field", key = "answer", accessible_name = wanted.label, text_field = field, on_editing_ended = function(how) if how == "enter" then agree() end end } end
			children[#children + 1] = { discriminator = "group", key = "buttons", style_rule = { layout = { discriminator = "across", gap_rem = 0.5 } }, children = buttons }
			return { title = asked.question, style_sheet = o.seen().table(1), header_elements = {}, main_element = { discriminator = "group", key = "all", style_rule = { padding_inline_rem = 1, padding_block_rem = 1, layout = { discriminator = "down", gap_rem = 0.75 } }, children = children } }
		end, find_picture = function() return nil end }),
		create_extension = function()
			return { handle_event = function(e)
				if e.discriminator ~= "key" then return false end
				local name = bindings.input_from_key_event({ key_name = e.key_name, text = e.text, is_shift_pressed = e.is_shift_pressed, is_ctrl_pressed = e.is_ctrl_pressed, is_alt_pressed = e.is_alt_pressed, is_super_pressed = e.is_super_pressed, is_repeat = e.is_repeat or false, time_ms = e.time_ms })
				return name ~= nil and bindings.run_bound_command(o.bindings, { ["palette close"] = bindings.command_from_function(finish) }, "palette", name, true, { pointer_x = nil, pointer_y = nil, is_button_pressed = false, control_id = nil })
			end, on_unhandled_event = function() end, draw_if_changed = function() end, is_drawn = function() return true end, get_ms_until_next_event = function() return nil end, close = function() end, get_focused_text_field = function() return nil, 0, 0, nil end }
		end, on_closed = finish })
	if not window then
		finish()
		return why or "there is no window"
	end
	opened = window
	return nil
end

return M
