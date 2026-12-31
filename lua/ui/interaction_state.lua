-- The current state of a window that can affect its look: pointer position, focus and
-- width. ui.element_tree updates it. Parts that read it are described again when it changes. Get it from
-- ui.persistent_state. It isn't saved for the next start.
--
--   state:hovered(name), state:pressed(name): whether the pointer is over, or pressing, the element with that name or something in it
--   state:active(name) -> whether it has the focus, and whether it got it by Tab; also for the active item of a view
--   state:holds(name): whether it or something in it has the focus
--   state:ask(name): requests the focus for it; state.wanted: the name until it gets the focus. In a guest (ui.elements), "" is the first element in it that can have the focus
--   state:below(w): whether the page has less width than w logical pixels. That is less than the window has if something is beside it
--   Names are those of ui.element_tree's nodes: the keys from the outermost element on, each with "/" before it.
local change_tracking = require("object_store.change_tracking")
local text_operations = require("unicode.text_operations")

local M = {}

local InteractionState = {}
InteractionState.__index = InteractionState

--: PathSet = Set(String)

local function is_at_or_inside(path, outer_path)
	--: is(path, String)
	--: is(outer_path, String)
	--: returns(Boolean)
	return path == outer_path or text_operations.starts(path, outer_path .. "/")
end

function M.new()
	local hovered_paths, pressed_paths, queried_widths = {}, {}, {}
	--: is(hovered_paths, PathSet)
	--: is(pressed_paths, PathSet)
	--: is(queried_widths, Set(Number))
	return setmetatable({ hovered_paths = hovered_paths, pressed_paths = pressed_paths, queried_widths = queried_widths, width = 0, focused_path = nil, is_focused_by_keyboard = false, requested_focus_path = nil, changes = change_tracking.new() }, InteractionState)
end

-- Requests the focus for an element, which gets it if it exists after the next update.
function InteractionState:request_focus(path)
	--: is(path, String)
	--: returns()
	self.requested_focus_path = path
end

function InteractionState:is_hovered(path)
	--: is(path, String)
	--: returns(Boolean)
	self.changes:read("over " .. path)
	return self.hovered_paths[path] == true
end

function InteractionState:is_pressed(path)
	--: is(path, String)
	--: returns(Boolean)
	self.changes:read("down " .. path)
	return self.pressed_paths[path] == true
end

function InteractionState:is_focused(path)
	--: is(path, String)
	--: returns(Boolean, Boolean)
	self.changes:read("at " .. path)
	local is_focused = self.focused_path == path
	return is_focused, is_focused and self.is_focused_by_keyboard
end

function InteractionState:has_focus_within(path)
	--: is(path, String)
	--: returns(Boolean)
	self.changes:read("in " .. path)
	return self.focused_path ~= nil and is_at_or_inside(self.focused_path, path)
end

function InteractionState:is_narrower_than(width)
	--: is(width, Number)
	--: returns(Boolean)
	self.changes:read(("w %d"):format(width))
	self.queried_widths[width] = true
	return self.width < width
end

-- For ui.element_tree ------------------------------------------------------------------------------------

local function record_path_set_changes(self, key_prefix, previous_paths, current_paths)
	--: is(self, InteractionState)
	--: is(key_prefix, String)
	--: is(previous_paths, PathSet)
	--: is(current_paths, PathSet)
	--: returns()
	for path in pairs(previous_paths) do
		if not current_paths[path] then self.changes:record_change(key_prefix .. path) end
	end
	for path in pairs(current_paths) do
		if not previous_paths[path] then self.changes:record_change(key_prefix .. path) end
	end
end

function InteractionState:set_hovered_and_pressed(hovered_paths, pressed_paths)
	--: is(hovered_paths, PathSet)
	--: is(pressed_paths, PathSet)
	--: returns()
	local previous_hovered_paths, previous_pressed_paths = self.hovered_paths, self.pressed_paths
	self.hovered_paths, self.pressed_paths = hovered_paths, pressed_paths
	record_path_set_changes(self, "over ", previous_hovered_paths, hovered_paths)
	record_path_set_changes(self, "down ", previous_pressed_paths, pressed_paths)
end

-- Notifies the ancestors of a that aren't ancestors of b.
local function record_focus_within_changes(self, left_path, entered_path)
	--: is(self, InteractionState)
	--: is(left_path, Optional(String))
	--: is(entered_path, Optional(String))
	--: returns()
	local ancestor_path = left_path
	while ancestor_path and ancestor_path ~= "" and not (entered_path and is_at_or_inside(entered_path, ancestor_path)) do
		self.changes:record_change("in " .. ancestor_path)
		ancestor_path = ancestor_path:match("^(.*)/")
	end
end

function InteractionState:set_focused_path(path, is_by_keyboard)
	--: is(path, Optional(String))
	--: is(is_by_keyboard, Boolean)
	--: returns()
	local previous_path = self.focused_path
	if previous_path == path and self.is_focused_by_keyboard == is_by_keyboard then return end
	self.focused_path, self.is_focused_by_keyboard = path, is_by_keyboard
	if previous_path then self.changes:record_change("at " .. previous_path) end
	if path and path ~= previous_path then self.changes:record_change("at " .. path) end
	if path ~= previous_path then
		record_focus_within_changes(self, previous_path, path)
		record_focus_within_changes(self, path, previous_path)
	end
end

function InteractionState:set_width(width)
	--: is(width, Number)
	--: returns()
	local previous_width = self.width
	self.width = width
	for queried_width in pairs(self.queried_widths) do
		if (previous_width < queried_width) ~= (width < queried_width) then self.changes:record_change(("w %d"):format(queried_width)) end
	end
end

M.State = InteractionState

return M
