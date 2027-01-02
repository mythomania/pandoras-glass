-- The state of a window that its style can depend on: the pointer, the focus and the width. Elements are identified by their path in
-- ui.element_tree: the keys from the outermost element on, each after a "/". A part that reads the state is created again when what it read
-- changes. The state isn't saved.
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
	return path == outer_path or text_operations.starts_with(path, outer_path .. "/")
end

-- hovered_paths, pressed_paths: include all elements around the one under the pointer. queried_widths: the arguments of is_narrower_than so
-- far.
-- requested_focus_path: the element that gets the focus as soon as it exists. In a nested UI (ui.elements' NestedUiContext), "" is its
-- first focusable element.
-- requested_visible_path: the element that the next update scrolls into view. must_requested_path_be_at_top: whether it's scrolled to the
-- top of the views around it, instead of only as far as needed.
-- changes: records "over ", "down ", "at " and "in " with a path, for the pointer over it, a press, the focus, and the focus within it; "w
-- " with a width.
function M.new()
	--: returns(InteractionState)
	local hovered_paths, pressed_paths, queried_widths = {}, {}, {}
	--: is(hovered_paths, PathSet)
	--: is(pressed_paths, PathSet)
	--: is(queried_widths, Set(Number))
	return setmetatable({ hovered_paths = hovered_paths, pressed_paths = pressed_paths, queried_widths = queried_widths, width = 0, focused_path = nil, is_focused_by_keyboard = false, requested_focus_path = nil, requested_visible_path = nil, must_requested_path_be_at_top = false, changes = change_tracking.create_change_log() }, InteractionState)
end

-- Requests the focus for the element, which gets it if it exists after the next update.
function InteractionState:request_focus(path)
	--: is(path, String)
	--: returns()
	self.requested_focus_path = path
end

function InteractionState:request_scroll_into_view(path, must_be_at_top)
	--: is(path, String); is(must_be_at_top, Boolean)
	--: returns()
	self.requested_visible_path, self.must_requested_path_be_at_top = path, must_be_at_top
end

-- Returns whether the pointer is over the element or something in it.
function InteractionState:is_hovered(path)
	--: is(path, String)
	--: returns(Boolean)
	self.changes:record_read("over " .. path)
	return self.hovered_paths[path] == true
end

-- Returns whether the pointer presses the element or something in it.
function InteractionState:is_pressed(path)
	--: is(path, String)
	--: returns(Boolean)
	self.changes:record_read("down " .. path)
	return self.pressed_paths[path] == true
end

-- Returns whether the element has the focus, and whether it got the focus by Tab. Also applies to the active item of a view.
function InteractionState:is_focused(path)
	--: is(path, String)
	--: returns(Boolean, Boolean)
	self.changes:record_read("at " .. path)
	local is_focused = self.focused_path == path
	return is_focused, is_focused and self.is_focused_by_keyboard
end

function InteractionState:has_focus_within(path)
	--: is(path, String)
	--: returns(Boolean)
	self.changes:record_read("in " .. path)
	return self.focused_path ~= nil and is_at_or_inside(self.focused_path, path)
end

-- Returns whether the page is narrower than this width in logical pixels. A page is narrower than its window if something is beside it.
function InteractionState:is_narrower_than(width)
	--: is(width, Number)
	--: returns(Boolean)
	self.changes:record_read(("w %d"):format(width))
	self.queried_widths[width] = true
	return self.width < width
end

-- Updates by ui.element_tree -----------------------------------------------------------------------------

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

-- Records a change for the ancestors of left_path that aren't ancestors of entered_path.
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

M.InteractionState = InteractionState

return M
