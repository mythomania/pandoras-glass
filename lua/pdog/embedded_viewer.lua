-- A thing shown by its Way in a part of another thing's window: a presentation (pdog.presentation) whose Window is that part, for pdog.resource_window. The preview beside a folder is one; several can be in one window.
--
--   nested.new({ person, is_quiet, window, close }) -> Nested
--     person: as for the presentation of the window. is_quiet: it only gets the focus through the user. window(): the window that it's in, nil while there is none
--     close(): something was done in it that closes its window
--   Nested: presentation: for the `inside` of thing_window.open, for one thing
--     element() -> what shows it, nil until it's open. Whoever describes it is told when that changes. It takes the room it's given; clipping it is up to whoever does
--     has_focus(). use(): the user does something in it other than by pressing it, so it gets the focus once it asks. close(is_lost): also if it's still opening
--   nested.route(options, all) -> the Options of the window that they are in: input goes to the one that it's about, and otherwise to the window's thing. all(): those that there are now
--     What one says and asks, its toolbar, and the buttons for editing and saving appear at or below the lower edge of its part, instead of the window's own of that kind. Of several, that of the one with the focus
local changes = require("object_store.change_tracking")
local controls = require("ui.control")
local elements = require("ui.elements")
local presentations = require("pdog.presentation")
local selections = require("window.data_exchange")
local formatted_text_view = require("ui.formatted_text_view")
local shown = require("ui.window_renderer")
local texts = require("unicode.text_operations")
local way = require("pdog.viewer")
local bindings = require("ui.input_bindings")

local M = {}

--: local Control = presentations.Control
--: Options = { formatted_text_view_constructor = formatted_text_view.CreateFormattedTextView, person = elements.UserPreferences, is_quiet = Boolean, window = Function({}, { Optional(presentations.Window) }), close = Function({}, {}) }
--: is_data_type(Options); extends(Options, formatted_text_view.FormattedTextViewDependency)
-- within(path): the path in it, "" for all of it, or nil if that is outside. box(): in the window.
--: Nested = { presentation = presentations.Presentation, element = Function({}, { Optional(elements.Element) }), has_focus = Function({}, { Boolean }), use = Function({}, {}), close = Function({ Boolean }, {}), given = Function({}, { Optional(presentations.WindowOptions) }), within = Function({ String }, { Optional(String) }), outside = Function({ String }, { String }), box = Function({}, { Optional(controls.Box) }), controls = Function({}, { List(Control) }) }

local count = 0

function M.new(o)
	--: is(o, Options)
	--: returns(Nested)
	count = count + 1
	local key, noted, is_over = "nested " .. count, changes.create_change_log(), false
	local given, guest, element, chooser = nil, nil, nil, nil
	--: is(given, Optional(presentations.WindowOptions)); is(guest, Optional(elements.NestedUiContext)); is(element, Optional(elements.Element)); is(chooser, Optional(String))
	local function within(path)
		--: is(path, String)
		--: returns(Optional(String))
		local at = guest and guest.part_path
		if not at then return nil end
		if path == at then return "" end
		return texts.starts_with(path, at .. "/") and path:sub(#at + 1) or nil
	end
	local function box_of(is_it)
		--: is(is_it, Function({ String }, { Boolean }))
		--: returns(Optional(controls.Box))
		local window = o.window()
		return window and window.box(function(path)
			local inner = within(path)
			return inner ~= nil and is_it(inner)
		end)
	end
	local function box()
		--: returns(Optional(controls.Box))
		return box_of(function(path) return path == "" end)
	end
	local function open(options)
		--: is(options, presentations.WindowOptions)
		--: returns(Optional(presentations.Window), Optional(String))
		if is_over then return nil, "it isn't wanted any more" end
		local view = options.view
		local new = elements.create_part(key, shown.new({ user_preferences = options.person or o.person, ui_state = options.ui_state, get_page = options.page, find_large_image = view.find_large_image, find_picture = view.pictures, get_document_view = view.documents, create_formatted_text_view = o.formatted_text_view_constructor }))
		local own = options.ui_state:create_nested_ui_context(o.is_quiet)
		new.nested_ui_context = own
		given, guest, element = options, own, new
		noted:record_change("element")
		return { close = o.close, forget = way.do_nothing, switch_to_window = function()
			local window = o.window()
			if window then window.switch_to_window() end
		end, request_activation = function()
			local window = o.window()
			if window then window.request_activation() end
		end, set_title = way.do_nothing, size = function()
			local now = box()
			if not now then return 0, 0 end
			return now.width, now.height
		end, move_and_resize = function(_, cannot) cannot() end, copy = function(offered)
			local window = o.window()
			if window then window.copy(offered) end
		end, read_clipboard = function(hear)
			local window = o.window()
			if window then window.read_clipboard(hear) end
		end, clipboard = function()
			local window = o.window()
			return window and window.clipboard()
		end, list_element_paths_at = function(x, y)
			local window, out = o.window(), {} --: is(out, List(String))
			for _, path in ipairs(window and window.list_element_paths_at(x, y) or {}) do
				local inner = within(path)
				if inner and inner ~= "" then out[#out + 1] = inner end
			end
			return out
		end, box = box_of, open_menu = function(x, y, is_held, items, others, chosen)
			local window = o.window()
			if window then window.open_menu(x, y, is_held, items, others, chosen) end
		end, open_chooser = function(id)
			local window = o.window()
			chooser = id
			if window then window.open_chooser(key .. " " .. id) end
		end, pan = function(is_on)
			local window = o.window()
			local pan = window and window.pan
			return pan ~= nil and pan(is_on)
		end, hide_controls = function()
			local window = o.window()
			return window ~= nil and window.hide_controls()
		end, move = function()
			local window = o.window()
			return window ~= nil and window.move()
		end, drag = function(offered)
			local window = o.window()
			return window ~= nil and window.drag(offered, nil)
		end, presentation_actions = {} }, nil
	end
	return { presentation = { preview_beside = nil, REMEMBERED = {}, open = open, open_palette = function() return nil, "there is no room for it here" end }, element = function()
		noted:record_read("element")
		return element
	end, has_focus = function()
		local is_in = guest ~= nil and guest.interaction_state.focused_path ~= nil
		if is_in and guest then guest.is_quiet = o.is_quiet end
		return is_in
	end, use = function() if guest then guest.is_quiet = false end end, close = function(is_lost)
		if is_over then return end
		is_over = true
		local options = given
		given, element = nil, nil
		noted:record_change("element")
		if options then options.on_closed(is_lost) end
	end, given = function() return given end, within = within, outside = function(path) return (guest and guest.part_path or "") .. path end, box = box, controls = function()
		local out, at = {}, box() --: is(out, List(Control))
		if not given or not at then return out end
		for _, one in ipairs(given.controls()) do
			local is_chooser = one.chooser ~= nil and one.id == chooser
			if one.id == "name" and one.is_kept then
				out[#out + 1] = { id = "said", label = one.label .. (one.lines[1] and " · " .. table.concat(one.lines, " · ") or ""), lines = {}, is_kept = true, at = at }
			elseif one.id == "said" or one.id == "typed" or one.id == "changes" or one.id == "tools" or one.toolbar or is_chooser then
				out[#out + 1] = { id = is_chooser and key .. " " .. one.id or one.id, label = one.label, lines = one.lines, is_kept = one.is_kept, at = one.at or at, is_wide = one.is_wide, field = one.field, on_editing_finished = one.on_editing_finished, offer_ends = one.offer_ends, buttons = one.buttons, toolbar = one.toolbar, run = one.run, chooser = one.chooser }
			end
		end
		return out
	end }
end

function M.route(options, all)
	--: is(options, presentations.WindowOptions); is(all, Function({}, { List(Nested) }))
	--: returns(presentations.WindowOptions)
	-- The one that what lies there is in, from the inside out, and the same paths in it.
	local function in_one(paths)
		--: is(paths, List(String))
		--: returns(Optional(Nested), List(String))
		for _, one in ipairs(all()) do
			local inner = {} --: is(inner, List(String))
			for _, path in ipairs(paths) do
				local there = one.within(path)
				if there and there ~= "" then inner[#inner + 1] = there end
				if there and one.given() and (there == "" or #inner == #paths) then return one, inner end
			end
		end
		return nil, paths
	end
	-- held: what is dragged over the window is over this one. taker: the one that was asked last whether it takes something.
	local held, taker = nil, nil --: is(held, Optional(Nested)); is(taker, Optional(Nested))
	local own = options.passing
	local function passing_of(one)
		--: is(one, Optional(Nested))
		--: returns(presentations.Passing)
		local there = one and one.given()
		return there and there.passing or own
	end
	return {
		window_closing_would_stop_playback_or_program = function()
			for _, one in ipairs(all()) do
				local there = one.given()
				local nested_check = there and there.window_closing_would_stop_playback_or_program
				if nested_check and nested_check() then return true end
			end
			local own_check = options.window_closing_would_stop_playback_or_program
			return own_check ~= nil and own_check()
		end,
		drop_beside = options.drop_beside,
		spot = options.spot,
		person = options.person,
		title = options.title,
		ui_state = options.ui_state,
		view = options.view,
		initial_size = options.initial_size,
		page = options.page,
		get_theme = options.get_theme,
		around = options.around,
		saved_presentation_state = options.saved_presentation_state,
		remember = options.remember,
		restored = options.restored,
		on_focused = options.on_focused,
		move_refused = options.move_refused,
		on_user_interaction = options.on_user_interaction,
		controls = function()
			local out, has = {}, {} --: is(out, List(Control)); is(has, Set(String))
			local ones = {} --: is(ones, List(Nested))
			for _, one in ipairs(all()) do if one.has_focus() then ones[1] = one end end
			for _, one in ipairs(all()) do if one ~= ones[1] then ones[#ones + 1] = one end end
			for _, one in ipairs(ones) do
				for _, each in ipairs(one.controls()) do if not has[each.id] then out[#out + 1], has[each.id] = each, true end end
			end
			for _, each in ipairs(options.controls()) do if not has[each.id] then out[#out + 1] = each end end
			return out
		end,
		-- While the focus is in one, a key is its own first, then its content's, and only then the window's: Ctrl+F in a text searches the text, and doesn't filter the folder around it.
		press = function(name, is_in_text, event)
			--: is(name, String); is(is_in_text, Boolean); is(event, bindings.CommandEvent)
			local is_inside = false
			for _, one in ipairs(all()) do
				local there, box = one.given(), one.box()
				if not there or not box then continue end
				local x, y, is_asking, is_on = event.pointer_x, event.pointer_y, false, false
				for _, each in ipairs(one.controls()) do
					is_asking = is_asking or each.id == "typed"
					is_on = is_on or each.id == event.control_id
					for _, part in ipairs(each.toolbar and each.toolbar.list_items() or {}) do is_on = is_on or part.id == event.control_id end
				end
				if event.control_id then
					if is_on then return there.press(name, is_in_text, event) end
				elseif x and y then
					if x >= box.x and y >= box.y and x < box.x + box.width and y < box.y + box.height then return there.press(name, is_in_text, event) end
				else
					if (is_asking or one.has_focus()) and there.press(name, is_in_text, event) then return true end
					is_inside = is_inside or one.has_focus()
				end
			end
			if not is_inside then return options.press(name, is_in_text, event) end
			if not event.is_fallback_pass then return false end
			if options.press(name, is_in_text, event) then return true end
			event.is_fallback_pass = false
			local is_taken = options.press(name, is_in_text, event)
			event.is_fallback_pass = true
			return is_taken
		end,
		handle_pick_click = function(paths)
			local one, inner = in_one(paths)
			local there = one and one.given()
			if there then return there.handle_pick_click(inner) end
			return options.handle_pick_click(paths)
		end,
		hover = function(paths)
			local one, inner = in_one(paths)
			local there = one and one.given() or options
			local ask = there.hover
			return ask and ask(one and inner or paths) or nil
		end,
		passing = { on_drag_moved = function(paths, x, y)
			local one, inner = in_one(paths)
			if one ~= held then passing_of(held).on_drag_over_changed(false, false) end
			held = one
			local under = passing_of(one).on_drag_moved
			if under then under(inner, x, y) end
		end, find_draggable_content = function(paths)
			local one, inner = in_one(paths)
			local offered, where = passing_of(one).find_draggable_content(inner)
			return offered, where and one and one.outside(where) or where
		end, copied = own.copied, find_accepted_media_type = function(given, is_dragged)
			taker = is_dragged and held or nil
			return passing_of(taker).find_accepted_media_type(given, is_dragged)
		end, on_drag_over_changed = function(is_acceptable_data_over_window, is_any_data_over_window)
			passing_of(held).on_drag_over_changed(is_acceptable_data_over_window, is_any_data_over_window)
			if not is_any_data_over_window then held = nil end
		end, on_drop_or_paste = function(given, spot)
			-- It has left the window by then.
			if taker then taker.use() end
			passing_of(taker).on_drop_or_paste(given, spot)
		end },
		on_closed = function(is_lost)
			for _, one in ipairs(all()) do one.close(is_lost) end
			options.on_closed(is_lost)
		end,
	}
end

return M
