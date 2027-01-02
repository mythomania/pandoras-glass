-- A list in which several items can be selected, like `listbox` in ARIA, or like `grid` if its items are rows with cells that can contain
-- controls. The keyboard behavior is from the ARIA Authoring Practices, in the variant where moving also selects, as in file managers. It
-- doesn't define the appearance. Create it once for each UI, outside of parts.
--
-- Keys move the active item, which has the focus and can be selected or not. If it's removed, the item that took its place is active until
-- it appears again or the user moves on. A press on an empty area and Escape clear the selection. Actions apply to the selected items, and
-- never to one that is only active.
local item_queries = require("ui.item_queries")
local list_selections = require("ui.choice")
local controls = require("ui.control")
local type_ahead = require("ui.type_ahead")

local M = {}

local huge = math.huge

-- source_queries: those of ui.item_queries for item_source. Keys and presses are handled in order.
-- open_items(keys): called for Enter with the selected items if there are any, or for a double press with this item.
-- on_key_before_list(key): called before the list handles a key. on_unhandled_key(key): called for keys that the list doesn't use. Both
-- return whether they handled it.
-- on_press_before_list(key, press): called before the list handles a press on a row. on_modified_press(key, press): called for a press with
-- Ctrl or Shift, for example to open the item somewhere else. Both return whether they handled it.
-- should_capture_key, get_copied_text, paste_text: as in ControlProperties, for the selected items.
-- get_tree_position(key): returns the position of a row in the tree, and whether it's expanded or nil if it can't be. With it, the rows are
-- a `treegrid`.
-- should_open_on_press(press): returns whether a press opens the item. nil: a double press does. should_open_on_single_press: a single
-- press opens the item, for lists from which the user picks something.
-- can_start_selection_frame(modifiers): returns whether a drag from an empty area draws a selection frame, as SelectionFrame.should_start.
-- nil: it never does. With "ctrl+" or "shift+", the previous selection is kept.
--: ListBoxOptions = {
--:   can_start_selection_frame = Optional(Function({ String }, { Boolean })), should_open_on_press = Optional(Function({ controls.PressEvent }, { Boolean })),
--:   should_open_on_single_press = Optional(Boolean), on_modified_press = Optional(Function({ String, controls.PressEvent }, { Boolean })),
--:   name = String, item_source = controls.ItemSource, source_queries = item_queries.ItemQueries, list_selection = list_selections.ListSelection,
--:   open_items = Function({ List(String) }, {}), on_unhandled_key = Optional(Function({ controls.Key }, { Boolean })),
--:   on_key_before_list = Optional(Function({ controls.Key }, { Boolean })),
--:   should_capture_key = Optional(Function({ controls.Key }, { Boolean })), get_copied_text = Optional(Function({ Boolean }, { Optional(String) })),
--:   paste_text = Optional(Function({ String }, {})), get_tree_position = Optional(Function({ String }, { Optional(controls.TreePosition), Optional(Boolean) })),
--:   on_press_before_list = Optional(Function({ String, controls.PressEvent }, { Boolean })),
--: }
--: is_data_type(ListBoxOptions)

local ListBox = {}
ListBox.__index = ListBox

function M.new(options)
	--: is(options, ListBoxOptions)
	--: returns(ListBox)
	return setmetatable({ list_options = options, type_ahead = type_ahead.new(), is_focus_requested = false, does_list_have_focus = false, keys_selected_before_frame = {} }, ListBox)
end

local function get_current_active_key(self)
	--: is(self, ListBox)
	--: returns(Optional(String))
	local source, active_key = self.list_options.item_source, self.list_options.list_selection.active_key
	if not active_key then return nil end
	local index, is_known = source.find_index_of(active_key)
	-- Assume that the item exists until this is known.
	return (is_known or not index) and active_key or source.find_key_at(math.min(index or 1, source.count_items()))
end

-- Returns the selected keys without a defined order, including those that aren't in the list.
local function list_individually_selected_keys(self)
	--: is(self, ListBox)
	--: returns(List(String))
	local keys = {}
	--: is(keys, List(String))
	for key in pairs(self.list_options.list_selection:get_selected_key_set()) do keys[#keys + 1] = key end
	return keys
end

-- Selects only the range from the last item that was selected individually to this one.
local function select_range_to(self, key)
	--: is(self, ListBox)
	--: is(key, String)
	--: returns()
	local choice = self.list_options.list_selection
	self.list_options.source_queries.list_keys_between(choice.range_start_key or key, key, function(keys)
		choice:set_selected_keys(keys)
		choice:set_active_key(key)
	end)
end

-- item_delta: how many items to move from the active one, or from before the first one if is_from_start is true.
local function move_active_item(self, key_event, is_from_start, item_delta)
	--: is(self, ListBox)
	--: is(key_event, controls.Key)
	--: is(is_from_start, Boolean)
	--: is(item_delta, Number)
	--: returns()
	local choice = self.list_options.list_selection
	local start_key = nil
	--: is(start_key, Optional(String))
	if not is_from_start then start_key = get_current_active_key(self) end
	self.list_options.source_queries.find_key_at_delta(start_key, item_delta, function(key)
		if not key then return end
		if key_event.is_shift_pressed then select_range_to(self, key) elseif key_event.is_ctrl_pressed then choice:set_active_key(key) else choice:set_selected_keys_and_activate_first({ key }) end
	end)
end

function ListBox:request_focus()
	--: returns()
	self.is_focus_requested = true
	self.list_options.list_selection.changes:record_change("active")
end

-- For a view that shows something else instead of the list, such as that there are no items. If the list had the focus, it gets it again
-- once it's shown again. Elements that are removed aren't told that they lose the focus.
function ListBox:restore_list_focus_when_list_reappears()
	--: returns()
	if self.does_list_have_focus then self.is_focus_requested, self.does_list_have_focus = true, false end
end

-- Returns the selected items that are currently in the list, in its order.
function ListBox:list_selected_keys()
	--: returns(List(String))
		return item_queries.create_immediate_queries(self.list_options.item_source).list_existing_keys(list_individually_selected_keys(self))
end

local function handle_key(self, key_event)
	--: is(self, ListBox)
	--: is(key_event, controls.Key)
	--: returns(Boolean)
	local on_key_before_list = self.list_options.on_key_before_list
	if on_key_before_list and on_key_before_list(key_event) then return true end
	-- Lists don't use Alt. The elements around the list receive these keys, such as Alt+Up for the parent folder.
	if key_event.is_alt_pressed then return false end
	local options = self.list_options
	local list_selection, run_after_pending_queries, item_delta, on_unhandled_key, typed_text = options.list_selection, options.source_queries.run_after_pending_queries, key_event.item_delta, options.on_unhandled_key, type_ahead.typed_text_from_key_event(key_event)
	if item_delta then
		run_after_pending_queries(function()
			local current_item_delta = key_event.compute_item_delta_from and key_event.compute_item_delta_from(get_current_active_key(self)) or item_delta
			if current_item_delta ~= 0 then move_active_item(self, key_event, false, current_item_delta) end
		end)
	elseif key_event.key_name == "home" then run_after_pending_queries(function() move_active_item(self, key_event, true, 1) end)
	elseif key_event.key_name == "end" then run_after_pending_queries(function() move_active_item(self, key_event, true, huge) end)
	elseif key_event.is_ctrl_pressed and key_event.key_name == "a" then
		options.source_queries.list_all_keys(function(keys) list_selection:set_selected_keys(keys) end)
	elseif key_event.key_name == "enter" and not key_event.is_repeat then
		run_after_pending_queries(function()
			options.source_queries.list_existing_keys(list_individually_selected_keys(self), function(keys)
				if #keys > 0 then options.open_items(keys) end
			end)
		end)
	elseif key_event.text == " " and (key_event.is_ctrl_pressed or key_event.is_shift_pressed or not self.type_ahead:is_typing(key_event.time_ms)) then
		run_after_pending_queries(function()
			local active = get_current_active_key(self)
			if not active then return end
			if key_event.is_shift_pressed then select_range_to(self, active) elseif key_event.is_ctrl_pressed then list_selection:toggle_key(active) else list_selection:set_selected_keys_and_activate_first({ active }) end
		end)
	elseif key_event.key_name == "escape" and not options.should_open_on_single_press and list_selection.selected_count > 0 then run_after_pending_queries(function() list_selection:set_selected_keys({}) end)
	elseif on_unhandled_key and on_unhandled_key(key_event) then return true
	elseif typed_text then
		local text, should_try_active_last = self.type_ahead:add_typed_text(typed_text, key_event.time_ms)
		run_after_pending_queries(function()
			options.source_queries.find_next_by_name_prefix(text, get_current_active_key(self), should_try_active_last, function(found_key)
				if found_key then list_selection:set_selected_keys_and_activate_first({ found_key }) end
			end)
		end)
	else return false end
	return true
end

-- Returns the control for the view of a list whose items only contain text.
function ListBox:get_list_control()
	--: returns(controls.ControlProperties)
	local options = self.list_options
	local source, choice = options.item_source, options.list_selection
	local _, scroll_request_id = choice:get_active_key()
	local active = get_current_active_key(self)
	local press = nil --: is(press, Optional(Function({ controls.PressEvent }, {})))
	-- With Shift or Ctrl, the user wanted to extend the selection and missed the item, so keep the selection.
	if not options.should_open_on_single_press then press = function(press_event) if not press_event.is_shift_pressed and not press_event.is_ctrl_pressed then options.source_queries.run_after_pending_queries(function() choice:set_selected_keys({}) end) end end end
	return {
		press = press, role = "listbox", name = options.name, is_focusable = true, active_item_key = active, scroll_request_id = scroll_request_id, is_focus_requested = self.is_focus_requested, should_capture_key = options.should_capture_key, get_copied_text = options.get_copied_text, paste_text = options.paste_text,
		item_selection = { is_multiple = true, list_selected_keys = function() return self:list_selected_keys() end, set_selected_keys = function(keys) choice:set_selected_keys(keys) end },
		-- Only if the focus was moved with the keyboard. A press on an item already determines the start, and the list must not scroll
		-- under the pointer.
		on_focus_change = function(focus_change)
			self.does_list_have_focus = focus_change.is_focused
			if focus_change.is_focused then self.is_focus_requested = false end
			if not focus_change.is_focused or not focus_change.is_by_keyboard or choice.active_key then return end
			options.source_queries.list_existing_keys(list_individually_selected_keys(self), function(keys)
				--: is(keys, List(String))
				if not choice.active_key then choice:set_active_key(keys[1] or source.find_key_at(1)) end
			end)
		end,
		on_key = function(key_event) return handle_key(self, key_event) end,
	}
end

-- Returns the control for the element of an item that only contains text.
function ListBox:get_option_control(key)
	--: is(key, String)
	--: returns(controls.ControlProperties)
	local options = self.list_options
	local source, choice = options.item_source, options.list_selection
	return {
		role = "option", name = source.get_name(key), is_selected = choice:is_key_selected(key),
		press = function(press_event)
			local on_press_before_list = options.on_press_before_list
			if on_press_before_list and on_press_before_list(key, press_event) then return end
			options.source_queries.run_after_pending_queries(function()
				local should_open_on_press, on_modified_press = options.should_open_on_press, options.on_modified_press
				if (press_event.is_shift_pressed or press_event.is_ctrl_pressed) and on_modified_press then
					-- The first click of a double click with Ctrl has toggled the item. The double click must leave the selection as it was
					-- before.
					local must_undo_toggle = press_event.is_ctrl_pressed and not press_event.is_shift_pressed and press_event.press_count == 2
					if must_undo_toggle then choice:toggle_key(key) end
					if on_modified_press(key, press_event) then return end
					if must_undo_toggle then choice:toggle_key(key) end
				end
				if (options.should_open_on_single_press or should_open_on_press and should_open_on_press(press_event) or not should_open_on_press and press_event.press_count == 2) and not press_event.is_shift_pressed and not press_event.is_ctrl_pressed then options.open_items({ key })
				elseif press_event.is_shift_pressed then select_range_to(self, key)
				elseif press_event.is_ctrl_pressed then choice:toggle_key(key)
				else choice:set_selected_keys_and_activate_first({ key }) end
			end)
		end,
	}
end

-- Returns the selection frame for the view with these colors, or nil if the list doesn't support it.
function ListBox:create_selection_frame(fill, line, halo)
	--: is(fill, Number); is(line, Number); is(halo, Optional(Number))
	--: returns(Optional(controls.SelectionFrame))
	local list_selection, can_start_selection_frame, should_keep_selection = self.list_options.list_selection, self.list_options.can_start_selection_frame, false
	if not can_start_selection_frame then return nil end
	-- The selection before the frame, which is restored if the user cancels.
	local previous_keys = {} --: is(previous_keys, List(String))
	return { fill_color = fill, line_color = line, inner_line_color = halo, should_start = function(modifiers)
		should_keep_selection = modifiers ~= ""
		return can_start_selection_frame(modifiers)
	end, on_keys_changed = function(keys, is_start)
		if is_start then
			previous_keys = list_individually_selected_keys(self)
			self.keys_selected_before_frame = should_keep_selection and previous_keys or {}
		end
		local selected_keys, is_listed = {}, {} --: is(selected_keys, List(String)); is(is_listed, Set(String))
		for _, keys_ in ipairs({ self.keys_selected_before_frame, keys }) do
			for _, key in ipairs(keys_) do if not is_listed[key] then selected_keys[#selected_keys + 1], is_listed[key] = key, true end end
		end
		list_selection:set_selected_keys(selected_keys)
	end, on_cancel = function() list_selection:set_selected_keys(previous_keys) end }
end

-- Returns the control for the view of a list whose items have cells.
function ListBox:get_grid_control()
	--: returns(controls.ControlProperties)
	local list_control = self:get_list_control()
	list_control.role = self.list_options.get_tree_position and "treegrid" or "grid"
	return list_control
end

-- Returns the control for the element of an item that has cells.
function ListBox:get_row_control(key)
	--: is(key, String)
	--: returns(controls.ControlProperties)
	local option_control = self:get_option_control(key)
	option_control.role = "row"
	local level = self.list_options.get_tree_position
	if level then option_control.tree_position, option_control.is_expanded = level(key) end
	return option_control
end

M.ListBox = ListBox

return M
