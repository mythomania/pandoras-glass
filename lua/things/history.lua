-- What was done to things, so that it can be taken back. A thing works the same without one: what it is now never depends
-- on its history, which can be cut short or thrown away at any time.
--
--   history.new(limit, saved) -> history. limit: about how many bytes it may take, nil for no limit; then the oldest
--     steps go first, but never the last one. saved: what out() gave some time
--   history:did(step): what was just done. What could be done again until now can't be any more
--   history:back(), history:forth() -> the step that is taken back or done again, for the thing to do, or nil
--   history:instead(redo, step): only this much of the step that back or, with redo, forth has just given was done; nil: nothing
--   history:says() -> what back() would take back and forth() do again, in words, or nil
--   history:forget(); history:out() -> plain data
--   history.bytes: about how much it takes; history.changes: "" is written when it says something else
local changes = require("things.changes")
local texts = require("unicode.texts")

local M = {}

-- Fields of a thing: the names and the values are the thing's own.
--: Fields = Map(String, OneOf(String, Number, Boolean))
-- The fields that were changed to after in all these keys, and what they were.
--: Change = { keys = List(String), before = Fields, after = Fields }
-- says: in words, such as: rename “Blue Garden” to “New title”.
--: Step = { says = String, changes = List(Change) }
--: Saved = { done = List(Step), undone = List(Step) }

local History = {}
History.__index = History

-- About what tables take in LuaJIT with 64-bit addresses.
local TABLE, FIELD, ITEM = 64, 40, 16

local function size_of(step)
	--: is(step, Step)
	local bytes = 3 * TABLE + texts.size(step.says)
	for _, change in ipairs(step.changes) do
		-- The keys themselves are the thing's anyway.
		bytes = bytes + 4 * TABLE + #change.keys * ITEM
		for _, fields in ipairs({ change.before, change.after }) do
			for _, value in pairs(fields) do bytes = bytes + FIELD + (type(value) == "string" and texts.size(value) or 0) end
		end
	end
	return bytes
end

function M.new(limit, saved)
	--: is(limit, Optional(Number))
	--: is(saved, Optional(Saved))
	local done, undone, bytes = {}, {}, 0
	--: is(done, List(Step))
	--: is(undone, List(Step))
	for i, step in ipairs(saved and saved.done or {}) do done[i], bytes = step, bytes + size_of(step) end
	for i, step in ipairs(saved and saved.undone or {}) do undone[i], bytes = step, bytes + size_of(step) end
	return setmetatable({ limit = limit, done = done, undone = undone, bytes = bytes, changes = changes.new() }, History)
end

function History:did(step)
	--: is(step, Step)
	for _, other in ipairs(self.undone) do self.bytes = self.bytes - size_of(other) end
	self.undone = {}
	local done, limit = self.done, self.limit
	done[#done + 1] = step
	self.bytes = self.bytes + size_of(step)
	if limit and self.bytes > limit then
		-- A tenth more than has to go, so that not every step moves all the others.
		local gone = 0
		while self.bytes > limit * 0.9 and gone < #done - 1 do
			gone = gone + 1
			local oldest = done[gone]
			if oldest then self.bytes = self.bytes - size_of(oldest) end
		end
		local left = {}
		--: is(left, List(Step))
		for i = gone + 1, #done do left[#left + 1] = done[i] end
		self.done = left
	end
	self.changes:wrote("")
end

function History:back()
	local step = table.remove(self.done)
	if step then
		self.undone[#self.undone + 1] = step
		self.changes:wrote("")
	end
	return step
end

function History:forth()
	local step = table.remove(self.undone)
	if step then
		self.done[#self.done + 1] = step
		self.changes:wrote("")
	end
	return step
end

function History:instead(redo, step)
	--: is(redo, Boolean)
	--: is(step, Optional(Step))
	local list = redo and self.done or self.undone
	local whole = table.remove(list)
	if whole then self.bytes = self.bytes - size_of(whole) end
	if step then
		list[#list + 1] = step
		self.bytes = self.bytes + size_of(step)
	end
	self.changes:wrote("")
end

function History:says()
	self.changes:read("")
	local done, undone = self.done[#self.done], self.undone[#self.undone]
	return done and done.says, undone and undone.says
end

function History:forget()
	self.done, self.undone, self.bytes = {}, {}, 0
	self.changes:wrote("")
end

function History:out()
	local done, undone = {}, {}
	--: is(done, List(Step))
	--: is(undone, List(Step))
	for i, step in ipairs(self.done) do done[i] = step end
	for i, step in ipairs(self.undone) do undone[i] = step end
	local saved = { done = done, undone = undone }
	--: is(saved, Saved)
	return saved
end

M.History = History

return M
