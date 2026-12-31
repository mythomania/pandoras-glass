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

local ListBox = {}
ListBox.__index = ListBox

function M.new(options)
	--: is(options, ListBoxOptions)
	--: returns(ListBox)
	return setmetatable({ list_options = options, type_ahead = type_ahead.new(), is_focus_requested = false, keys_selected_before_frame = {} }, ListBox)
end

local function get_current_active_key(self)
	--: is(self, ListBox)
	--: returns(Optional(String))
	local source, active = self.list_options.item_source, self.list_options.list_selection.active_key
	if not active then return nil end
	local index, there = source.find_index_of(active)
	-- Assume that the item exists until this is known.
	return (there or not index) and active or source.find_key_at(math.min(index or 1, source.count_items()))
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

-- by: how many items to move from the active one, or from before the first one if is_from_start is true.
local function move_active_item(self, key_event, is_from_start, by)
	--: is(self, ListBox)
	--: is(key_event, controls.Key)
	--: is(is_from_start, Boolean)
	--: is(by, Number)
	--: returns()
	local choice = self.list_options.list_selection
	local from = nil
	--: is(from, Optional(String))
	if not is_from_start then from = get_current_active_key(self) end
	self.list_options.source_queries.find_key_at_delta(from, by, function(key)
		if not key then return end
		if key_event.is_shift_pressed then select_range_to(self, key) elseif key_event.is_ctrl_pressed then choice:set_active_key(key) else choice:set_selected_keys_and_activate_first({ key }) end
	end)
end

function ListBox:request_focus()
	--: returns()
	self.is_focus_requested = true
	self.list_options.list_selection.changes:record_change("active")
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
	local choice, turn, item_delta, on_unhandled_key, typed = options.list_selection, options.source_queries.run_after_pending_queries, key_event.item_delta, options.on_unhandled_key, type_ahead.typed_text_from_key_event(key_event)
	if item_delta then
		turn(function()
			local now = key_event.compute_item_delta_from and key_event.compute_item_delta_from(get_current_active_key(self)) or item_delta
			if now ~= 0 then move_active_item(self, key_event, false, now) end
		end)
	elseif key_event.key_name == "home" then turn(function() move_active_item(self, key_event, true, 1) end)
	elseif key_event.key_name == "end" then turn(function() move_active_item(self, key_event, true, huge) end)
	elseif key_event.is_ctrl_pressed and key_event.key_name == "a" then
		options.source_queries.list_all_keys(function(keys) choice:set_selected_keys(keys) end)
	elseif key_event.key_name == "enter" and not key_event.is_repeat then
		turn(function()
			options.source_queries.list_existing_keys(list_individually_selected_keys(self), function(keys)
				if #keys > 0 then options.open_items(keys) end
			end)
		end)
	elseif key_event.text == " " and (key_event.is_ctrl_pressed or key_event.is_shift_pressed or not self.type_ahead:is_typing(key_event.time_ms)) then
		turn(function()
			local active = get_current_active_key(self)
			if not active then return end
			if key_event.is_shift_pressed then select_range_to(self, active) elseif key_event.is_ctrl_pressed then choice:toggle_key(active) else choice:set_selected_keys_and_activate_first({ active }) end
		end)
	elseif key_event.key_name == "escape" and not options.should_open_on_single_press and choice.selected_count > 0 then turn(function() choice:set_selected_keys({}) end)
	elseif on_unhandled_key and on_unhandled_key(key_event) then return true
	elseif typed then
		local text, later = self.type_ahead:add_typed_text(typed, key_event.time_ms)
		turn(function()
			options.source_queries.find_next_by_name_prefix(text, get_current_active_key(self), later, function(found)
				if found then choice:set_selected_keys_and_activate_first({ found }) end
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
	local _, asked = choice:get_active_key()
	local active = get_current_active_key(self)
	local press = nil --: is(press, Optional(Function({ controls.PressEvent }, {})))
	-- With Shift or Ctrl, the user wanted to extend the selection and missed the item, so keep the selection.
	if not options.should_open_on_single_press then press = function(p) if not p.is_shift_pressed and not p.is_ctrl_pressed then options.source_queries.run_after_pending_queries(function() choice:set_selected_keys({}) end) end end end
	return {
		press = press, role = "listbox", name = options.name, is_focusable = true, active_item_key = active, scroll_request_id = asked, is_focus_requested = self.is_focus_requested, should_capture_key = options.should_capture_key, get_copied_text = options.get_copied_text, paste_text = options.paste_text,
		item_selection = { is_multiple = true, list_selected_keys = function() return self:list_selected_keys() end, set_selected_keys = function(keys) choice:set_selected_keys(keys) end },
		-- Only if the focus was moved with the keyboard. A press on an item already determines the start, and the list must not scroll
		-- under the pointer.
		on_focus_change = function(got, by_key)
			if got then self.is_focus_requested = false end
			if not got or not by_key or choice.active_key then return end
			options.source_queries.list_existing_keys(list_individually_selected_keys(self), function(keys)
				--: is(keys, List(String))
				if not choice.active_key then choice:set_active_key(keys[1] or source.find_key_at(1)) end
			end)
		end,
		on_key = function(e) return handle_key(self, e) end,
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
		press = function(p)
			local pressed = options.on_press_before_list
			if pressed and pressed(key, p) then return end
			options.source_queries.run_after_pending_queries(function()
				local opens, does = options.should_open_on_press, options.on_modified_press
				if (p.is_shift_pressed or p.is_ctrl_pressed) and does then
					-- The first click of a double click with Ctrl has toggled the item. The double click must leave the selection as it was
					-- before.
					local toggled = p.is_ctrl_pressed and not p.is_shift_pressed and p.press_count == 2
					if toggled then choice:toggle_key(key) end
					if does(key, p) then return end
					if toggled then choice:toggle_key(key) end
				end
				if (options.should_open_on_single_press or opens and opens(p) or not opens and p.press_count == 2) and not p.is_shift_pressed and not p.is_ctrl_pressed then options.open_items({ key })
				elseif p.is_shift_pressed then select_range_to(self, key)
				elseif p.is_ctrl_pressed then choice:toggle_key(key)
				else choice:set_selected_keys_and_activate_first({ key }) end
			end)
		end,
	}
end

-- Returns the selection frame for the view with these colors, or nil if the list doesn't support it.
function ListBox:create_selection_frame(fill, line, halo)
	--: is(fill, Number); is(line, Number); is(halo, Optional(Number))
	--: returns(Optional(controls.SelectionFrame))
	local choice, frames, stays = self.list_options.list_selection, self.list_options.can_start_selection_frame, false
	if not frames then return nil end
	-- The selection before the frame, which is restored if the user cancels.
	local before = {} --: is(before, List(String))
	return { fill_color = fill, line_color = line, inner_line_color = halo, should_start = function(how)
		stays = how ~= ""
		return frames(how)
	end, on_keys_changed = function(keys, is_start)
		if is_start then
			before = list_individually_selected_keys(self)
			self.keys_selected_before_frame = stays and before or {}
		end
		local all, has = {}, {} --: is(all, List(String)); is(has, Set(String))
		for _, some in ipairs({ self.keys_selected_before_frame, keys }) do
			for _, key in ipairs(some) do if not has[key] then all[#all + 1], has[key] = key, true end end
		end
		choice:set_selected_keys(all)
	end, on_cancel = function() choice:set_selected_keys(before) end }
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
