-- What undo and redo mean where the focus is. The layer fills it in; whoever wants to show it asks, and is asked again
-- when it is something else.
local changes = require("things.changes")

local M = {}

-- back, forth: in words, what undo would take back and what redo would do again; nil: nothing. run(redo): does it.
--: Undo = { back = Optional(String), forth = Optional(String), run = Function({ Boolean }, {}) }

local Here = {}
Here.__index = Here

function M.new() return setmetatable({ undo = nil, changes = changes.new() }, Here) end

function Here:set(undo)
	--: is(undo, Optional(Undo))
	local before = self.undo
	self.undo = undo
	if (before and before.back) ~= (undo and undo.back) or (before and before.forth) ~= (undo and undo.forth) then
		self.changes:wrote("")
	end
end

function Here:says(redo)
	--: is(redo, Boolean)
	self.changes:read("")
	local undo = self.undo
	if not undo then return nil end
	if redo then return undo.forth end
	return undo.back
end

function Here:run(redo)
	--: is(redo, Boolean)
	local undo = self.undo
	if not undo then return end
	if redo and undo.forth or not redo and undo.back then undo.run(redo) end
end

M.Here = Here

return M
