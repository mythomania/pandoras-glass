-- What is so in one window at the moment and can change what a look says: where the pointer is, where the keys go, how wide it
-- is. ui.tree says it, and whoever describes the UI asks, and is then described again when the answer is another. Get it from
-- ui.kept. Nothing of it is kept for the next start.
--
--   state:hovered(name), state:pressed(name): the pointer is over the element of that name, or something in it
--   state:active(name) -> whether the keys go there, and whether they came there by Tab; also for the active item of a view
--   state:holds(name): the keys go there or to something in it
--   state:ask(name): the keys are to go there; state.wanted: until they do
--   state:below(w): whether the window is narrower than that, logical pixels
--   A name is that of ui.tree's nodes: the keys from the outermost element on, with "/" before each.
local changes = require("things.changes")
local texts = require("unicode.texts")

local M = {}

local State = {}
State.__index = State

--: Names = Set(String)

local function lies_in(name, outer)
	--: is(name, String)
	--: is(outer, String)
	return name == outer or texts.starts(name, outer .. "/")
end
--: is_function(lies_in, { String, String }, { Boolean })

function M.new()
	local over, down, asked = {}, {}, {}
	--: is(over, Names)
	--: is(down, Names)
	--: is(asked, Set(Number))
	return setmetatable({ over = over, down = down, asked = asked, w = 0, at = nil, by_key = false, wanted = nil, changes = changes.new() }, State)
end

-- Has the keys go there, if it is there once all is described again.
function State:ask(name)
	--: is(name, String)
	self.wanted = name
end

function State:hovered(name)
	--: is(name, String)
	self.changes:read("over " .. name)
	return self.over[name] == true
end

function State:pressed(name)
	--: is(name, String)
	self.changes:read("down " .. name)
	return self.down[name] == true
end

function State:active(name)
	--: is(name, String)
	self.changes:read("at " .. name)
	local active = self.at == name
	return active, active and self.by_key
end

function State:holds(name)
	--: is(name, String)
	self.changes:read("in " .. name)
	return self.at ~= nil and lies_in(self.at, name)
end

function State:below(w)
	--: is(w, Number)
	self.changes:read(("w %d"):format(w))
	self.asked[w] = true
	return self.w < w
end

-- For ui.tree ------------------------------------------------------------------------------------

local function other(self, word, before, now)
	--: is(self, State)
	--: is(word, String)
	--: is(before, Names)
	--: is(now, Names)
	for name in pairs(before) do
		if not now[name] then self.changes:wrote(word .. name) end
	end
	for name in pairs(now) do
		if not before[name] then self.changes:wrote(word .. name) end
	end
end

function State:point(over, down)
	--: is(over, Names)
	--: is(down, Names)
	local was_over, was_down = self.over, self.down
	self.over, self.down = over, down
	other(self, "over ", was_over, over)
	other(self, "down ", was_down, down)
end

-- Tells those around a that aren't around b.
local function moved(self, a, b)
	--: is(self, State)
	--: is(a, Optional(String))
	--: is(b, Optional(String))
	local outer = a
	while outer and outer ~= "" and not (b and lies_in(b, outer)) do
		self.changes:wrote("in " .. outer)
		outer = outer:match("^(.*)/")
	end
end
--: is_function(moved, { State, Optional(String), Optional(String) }, {})

function State:go(name, by_key)
	--: is(name, Optional(String))
	--: is(by_key, Boolean)
	local before = self.at
	if before == name and self.by_key == by_key then return end
	self.at, self.by_key = name, by_key
	if before then self.changes:wrote("at " .. before) end
	if name and name ~= before then self.changes:wrote("at " .. name) end
	if name ~= before then
		moved(self, before, name)
		moved(self, name, before)
	end
end

function State:resize(w)
	--: is(w, Number)
	local before = self.w
	self.w = w
	for edge in pairs(self.asked) do
		if (before < edge) ~= (w < edge) then self.changes:wrote(("w %d"):format(edge)) end
	end
end

M.State = State

return M
