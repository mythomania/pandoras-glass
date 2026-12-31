-- A list with multiple selection: ARIA's listbox, or its grid, whose items are rows of cells that can contain
-- controls. The keyboard behavior is from its Authoring Practices, in the variant where moving also selects, as in file managers. It doesn't define the appearance.
--
--   list.new(options) -> list; create one for each UI, outside of its parts
--   list:is(): for the view; list:option(key): for the element of an item that only contains text
--   list:grid(), list:row(key): the same if the items have cells; with `level`, ARIA's treegrid
--   Keys move the active item, which has the focus and can be selected or not. If it's removed, the item that
--   took its place is active, until it reappears or the user moves on.
--   Pressing an empty area clears the selection, and so does Escape
--   list:ask(): requests the focus; list.asks: true until it has it
--   Actions apply to the selected items, never to one that is only active. list:chosen() -> the keys of the selected items that are currently in the list, in its order
local asking = require("ui.item_queries")
local choices = require("ui.choice")
local controls = require("ui.control")
local type_ahead = require("ui.type_ahead")

local M = {}

local huge = math.huge

-- asked: ui.item_queries for source. Actions of keys and presses are processed in order. open(keys): called for Enter, with the selected items, if there are any; or for a double press, with that item. key(e): called for keys that
-- the list doesn't use; returns whether it was handled.
-- first(e): called before the list processes a key; returns whether it was handled. keeps(e): as in controls.Is. copy, paste: for the selected items, as in controls.Is.
-- level(key) -> the level of a row in the tree, and whether it's open; nil if it can't be opened. pressed(key, press): called before the list processes a press on a row; returns whether it was handled.
-- does(key, press) -> whether a press with Ctrl or Shift on this item did something else than choosing, such as opening it elsewhere; nil: none does.
-- opens(press): whether this press on an item opens it; nil: a double press does. opens_at_once: a single press opens, too, as in what is only there for something to be picked from.
-- frames(how): whether a drag from between the items chooses with a frame, as controls.Frame's begins; nil: it doesn't. With "ctrl+" or "shift+", what is chosen already stays so.
--: Options = {
--:   frames = Optional(Function({ String }, { Boolean })), should_open_on_press = Optional(Function({ controls.PressEvent }, { Boolean })),
--:   opens_at_once = Optional(Boolean), on_modified_press = Optional(Function({ String, controls.PressEvent }, { Boolean })),
--:   name = String, source = controls.ItemSource, source_queries = asking.ItemQueries, choice = choices.ListSelection,
--:   open = Function({ List(String) }, {}), key = Optional(Function({ controls.Key }, { Boolean })),
--:   on_key_before_list = Optional(Function({ controls.Key }, { Boolean })),
--:   should_capture_key = Optional(Function({ controls.Key }, { Boolean })), copy = Optional(Function({ Boolean }, { Optional(String) })),
--:   paste = Optional(Function({ String }, {})), level = Optional(Function({ String }, { Optional(controls.TreePosition), Optional(Boolean) })),
--:   on_press_before_list = Optional(Function({ String, controls.PressEvent }, { Boolean })),
--: }

local ListBox = {}
ListBox.__index = ListBox

function M.new(o)
	--: is(o, Options)
	--: returns(ListBox)
	return setmetatable({ list_options = o, ahead = type_ahead.new(), is_focus_requested = false, framed_with = {} }, ListBox)
end

local function active_now(self)
	--: is(self, ListBox)
	--: returns(Optional(String))
	local source, active = self.list_options.source, self.list_options.choice.active_key
	if not active then return nil end
	local index, there = source.find_index_of(active)
	-- Assumes that it exists until that is known.
	return (there or not index) and active or source.find_key_at(math.min(index or 1, source.count_items()))
end

-- The selected keys, without order, including those that aren't in the list.
local function all_chosen(self)
	--: is(self, ListBox)
	--: returns(List(String))
	local keys = {}
	--: is(keys, List(String))
	for key in pairs(self.list_options.choice:get_selected_key_set()) do keys[#keys + 1] = key end
	return keys
end

-- Selects exactly the range from the last individually selected item to key.
local function up_to(self, key)
	--: is(self, ListBox)
	--: is(key, String)
	--: returns()
	local choice = self.list_options.choice
	self.list_options.source_queries.list_keys_between(choice.range_start_key or key, key, function(keys)
		choice:set_selected_keys(keys)
		choice:set_active_key(key)
	end)
end

-- by: how many items to move from the active one, or from before the first if is_from_start.
local function go(self, e, is_from_start, by)
	--: is(self, ListBox)
	--: is(e, controls.Key)
	--: is(is_from_start, Boolean)
	--: is(by, Number)
	--: returns()
	local choice = self.list_options.choice
	local from = nil
	--: is(from, Optional(String))
	if not is_from_start then from = active_now(self) end
	self.list_options.source_queries.find_key_at_delta(from, by, function(key)
		if not key then return end
		if e.is_shift_pressed then up_to(self, key) elseif e.is_ctrl_pressed then choice:set_active_key(key) else choice:set_selected_keys_and_activate_first({ key }) end
	end)
end

function ListBox:ask()
	self.is_focus_requested = true
	self.list_options.choice.changes:record_change("active")
end

function ListBox:list_selected_keys()
	--: returns(List(String))
		return asking.create_immediate_queries(self.list_options.source).list_existing_keys(all_chosen(self))
end

local function key_down(self, e)
	--: is(self, ListBox)
	--: is(e, controls.Key)
	--: returns(Boolean)
	local first = self.list_options.on_key_before_list
	if first and first(e) then return true end
	-- Lists don't use Alt, so those keys go to the elements around it, such as Alt+Up for the parent.
	if e.is_alt_pressed then return false end
	local o = self.list_options
	local choice, turn, by, other, typed = o.choice, o.source_queries.run_after_pending_queries, e.item_delta, o.key, type_ahead.typed_text_from_key_event(e)
	if by then
		turn(function()
			local now = e.compute_item_delta_from and e.compute_item_delta_from(active_now(self)) or by
			if now ~= 0 then go(self, e, false, now) end
		end)
	elseif e.key_name == "home" then turn(function() go(self, e, true, 1) end)
	elseif e.key_name == "end" then turn(function() go(self, e, true, huge) end)
	elseif e.is_ctrl_pressed and e.key_name == "a" then
		o.source_queries.list_all_keys(function(keys) choice:set_selected_keys(keys) end)
	elseif e.key_name == "enter" and not e.is_repeat then
		turn(function()
			o.source_queries.list_existing_keys(all_chosen(self), function(keys)
				if #keys > 0 then o.open(keys) end
			end)
		end)
	elseif e.text == " " and (e.is_ctrl_pressed or e.is_shift_pressed or not self.ahead:is_typing(e.time_ms)) then
		turn(function()
			local active = active_now(self)
			if not active then return end
			if e.is_shift_pressed then up_to(self, active) elseif e.is_ctrl_pressed then choice:toggle_key(active) else choice:set_selected_keys_and_activate_first({ active }) end
		end)
	elseif e.key_name == "escape" and not o.opens_at_once and choice.selected_count > 0 then turn(function() choice:set_selected_keys({}) end)
	elseif other and other(e) then return true
	elseif typed then
		local text, later = self.ahead:add_typed_text(typed, e.time_ms)
		turn(function()
			o.source_queries.find_next_by_name_prefix(text, active_now(self), later, function(found)
				if found then choice:set_selected_keys_and_activate_first({ found }) end
			end)
		end)
	else return false end
	return true
end

function ListBox:is()
	--: returns(controls.ControlProperties)
	local o = self.list_options
	local source, choice = o.source, o.choice
	local _, asked = choice:get_active_key()
	local active = active_now(self)
	local press = nil --: is(press, Optional(Function({ controls.PressEvent }, {})))
	-- With Shift or Ctrl, the user wanted to extend the selection and missed the item, so it's kept.
	if not o.opens_at_once then press = function(p) if not p.is_shift_pressed and not p.is_ctrl_pressed then o.source_queries.run_after_pending_queries(function() choice:set_selected_keys({}) end) end end end
	return {
		press = press, role = "listbox", name = o.name, is_focusable = true, active_item_key = active, scroll_request_id = asked, is_focus_requested = self.is_focus_requested, should_capture_key = o.should_capture_key, get_copied_text = o.copy, paste_text = o.paste,
		item_selection = { is_multiple = true, list_selected_keys = function() return self:list_selected_keys() end, set_selected_keys = function(keys) choice:set_selected_keys(keys) end },
		-- Only if the focus came by key: a press on an item already determines the start, and the list must not scroll under the pointer.
		on_focus_change = function(got, by_key)
			if got then self.is_focus_requested = false end
			if not got or not by_key or choice.active_key then return end
			o.source_queries.list_existing_keys(all_chosen(self), function(keys)
				--: is(keys, List(String))
				if not choice.active_key then choice:set_active_key(keys[1] or source.find_key_at(1)) end
			end)
		end,
		on_key = function(e) return key_down(self, e) end,
	}
end

function ListBox:option(key)
	--: is(key, String)
	--: returns(controls.ControlProperties)
	local o = self.list_options
	local source, choice = o.source, o.choice
	return {
		role = "option", name = source.get_name(key), is_selected = choice:is_key_selected(key),
		press = function(p)
			local pressed = o.on_press_before_list
			if pressed and pressed(key, p) then return end
			o.source_queries.run_after_pending_queries(function()
				local opens, does = o.should_open_on_press, o.on_modified_press
				if (p.is_shift_pressed or p.is_ctrl_pressed) and does then
					-- The first click of a double click with Ctrl has toggled it: what the double click does leaves the choice as it was.
					local toggled = p.is_ctrl_pressed and not p.is_shift_pressed and p.press_count == 2
					if toggled then choice:toggle_key(key) end
					if does(key, p) then return end
					if toggled then choice:toggle_key(key) end
				end
				if (o.opens_at_once or opens and opens(p) or not opens and p.press_count == 2) and not p.is_shift_pressed and not p.is_ctrl_pressed then o.open({ key })
				elseif p.is_shift_pressed then up_to(self, key)
				elseif p.is_ctrl_pressed then choice:toggle_key(key)
				else choice:set_selected_keys_and_activate_first({ key }) end
			end)
		end,
	}
end

-- For the view, in these colors, or nil.
function ListBox:frame(fill, line, halo)
	--: is(fill, Number); is(line, Number); is(halo, Optional(Number))
	--: returns(Optional(controls.SelectionFrame))
	local choice, frames, stays = self.list_options.choice, self.list_options.frames, false
	if not frames then return nil end
	-- What was chosen before the frame began, for when it's canceled.
	local before = {} --: is(before, List(String))
	return { fill_color = fill, line_color = line, inner_line_color = halo, should_start = function(how)
		stays = how ~= ""
		return frames(how)
	end, on_keys_changed = function(keys, is_start)
		if is_start then
			before = all_chosen(self)
			self.framed_with = stays and before or {}
		end
		local all, has = {}, {} --: is(all, List(String)); is(has, Set(String))
		for _, some in ipairs({ self.framed_with, keys }) do
			for _, key in ipairs(some) do if not has[key] then all[#all + 1], has[key] = key, true end end
		end
		choice:set_selected_keys(all)
	end, on_cancel = function() choice:set_selected_keys(before) end }
end

function ListBox:grid()
	--: returns(controls.ControlProperties)
	local is = self:is()
	is.role = self.list_options.level and "treegrid" or "grid"
	return is
end

function ListBox:row(key)
	--: is(key, String)
	--: returns(controls.ControlProperties)
	local is = self:option(key)
	is.role = "row"
	local level = self.list_options.level
	if level then is.tree_position, is.is_expanded = level(key) end
	return is
end

M.ListBox = ListBox

return M
