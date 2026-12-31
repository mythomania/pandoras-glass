-- The current state of a window that can affect its look: pointer position, focus and
-- width. ui.element_tree updates it. Parts that read it are described again when it changes. Get it from
-- ui.persistent_state. It isn't saved for the next start.
--
--   state:hovered(name), state:pressed(name): whether the pointer is over, or pressing, the element with that name or something in it
--   state:active(name) -> whether it has the focus, and whether it got it by Tab; also for the active item of a view
--   state:holds(name): whether it or something in it has the focus
--   state:ask(name): requests the focus for it; state.wanted: the name until it gets the focus. In a guest (ui.elements), "" is the first element in it that can have the focus
--   state:bring_into_view(name, is_start): scrolls what is around that element until it's seen, as little as that takes; is_start: until it begins at the top. state.sought: the name until then
--   state:below(w): whether the page has less width than w logical pixels. That is less than the window has if something is beside it
--   Names are those of ui.element_tree's nodes: the keys from the outermost element on, each with "/" before it.
local changes = require("object_store.change_tracking")
local texts = require("unicode.text_operations")

local M = {}

local State = {}
State.__index = State

--: Names = Set(String)

local function lies_in(name, outer)
	--: is(name, String)
	--: is(outer, String)
	--: returns(Boolean)
	return name == outer or texts.starts(name, outer .. "/")
end

function M.new()
	local over, down, asked = {}, {}, {}
	--: is(over, Names)
	--: is(down, Names)
	--: is(asked, Set(Number))
	return setmetatable({ over = over, down = down, asked = asked, w = 0, focused_path = nil, by_key = false, wanted = nil, sought = nil, sought_start = false, changes = changes.new() }, State)
end

-- Requests the focus for an element, which gets it if it exists after the next update.
function State:ask(name)
	--: is(name, String)
	--: returns()
	self.wanted = name
end

function State:bring_into_view(name, is_start)
	--: is(name, String); is(is_start, Boolean)
	--: returns()
	self.sought, self.sought_start = name, is_start
end

function State:hovered(name)
	--: is(name, String)
	--: returns(Boolean)
	self.changes:read("over " .. name)
	return self.over[name] == true
end

function State:pressed(name)
	--: is(name, String)
	--: returns(Boolean)
	self.changes:read("down " .. name)
	return self.down[name] == true
end

function State:active(name)
	--: is(name, String)
	--: returns(Boolean, Boolean)
	self.changes:read("at " .. name)
	local active = self.focused_path == name
	return active, active and self.by_key
end

function State:has_focus_within(name)
	--: is(name, String)
	--: returns(Boolean)
	self.changes:read("in " .. name)
	return self.focused_path ~= nil and lies_in(self.focused_path, name)
end

function State:below(w)
	--: is(w, Number)
	--: returns(Boolean)
	self.changes:read(("w %d"):format(w))
	self.asked[w] = true
	return self.w < w
end

-- For ui.element_tree ------------------------------------------------------------------------------------

local function other(self, word, before, now)
	--: is(self, State)
	--: is(word, String)
	--: is(before, Names)
	--: is(now, Names)
	--: returns()
	for name in pairs(before) do
		if not now[name] then self.changes:record_change(word .. name) end
	end
	for name in pairs(now) do
		if not before[name] then self.changes:record_change(word .. name) end
	end
end

function State:point(over, down)
	--: is(over, Names)
	--: is(down, Names)
	--: returns()
	local was_over, was_down = self.over, self.down
	self.over, self.down = over, down
	other(self, "over ", was_over, over)
	other(self, "down ", was_down, down)
end

-- Notifies the ancestors of a that aren't ancestors of b.
local function moved(self, a, b)
	--: is(self, State)
	--: is(a, Optional(String))
	--: is(b, Optional(String))
	--: returns()
	local outer = a
	while outer and outer ~= "" and not (b and lies_in(b, outer)) do
		self.changes:record_change("in " .. outer)
		outer = outer:match("^(.*)/")
	end
end

function State:go(name, by_key)
	--: is(name, Optional(String))
	--: is(by_key, Boolean)
	--: returns()
	local before = self.focused_path
	if before == name and self.by_key == by_key then return end
	self.focused_path, self.by_key = name, by_key
	if before then self.changes:record_change("at " .. before) end
	if name and name ~= before then self.changes:record_change("at " .. name) end
	if name ~= before then
		moved(self, before, name)
		moved(self, name, before)
	end
end

function State:resize(w)
	--: is(w, Number)
	--: returns()
	local before = self.w
	self.w = w
	for edge in pairs(self.asked) do
		if (before < edge) ~= (w < edge) then self.changes:record_change(("w %d"):format(edge)) end
	end
end

M.State = State

return M
