-- What has scrolled away in a terminal, as Lines, however wide the terminal was then or is now.
--
--   history.new(most_bytes) -> a History, which forgets the oldest beyond that, as far as sizes can be told
--   History: first, last: numbers of the lines that there are; none if last < first. A line keeps its number, and none is used twice
--     add(line, goes_on): its number is last + 1 then. goes_on: the next one is still the same line, and becomes one with it
--     take_back() -> the last one, which isn't in it any more, or nil
--     get(number), clear(), has_open()
local rows = require("terminals.rows")

local M = {}

--: local Line = rows.Line

-- What a table with a few fields takes besides its text (LuaJIT 2.1, 64 bits), measured.
local PER_LINE, PER_STRETCH = 350, 220
-- A line without an end, such as from /dev/zero, is cut so that it can be shown and searched.
local LONGEST = 100000

local History = {}
History.__index = History

function M.new(most_bytes)
	--: is(most_bytes, Number)
	local self = setmetatable({ lines = {}, first = 1, last = 0, bytes = 0, most_bytes = most_bytes, is_open = false }, History)
	--: is(self.lines, Map(Number, Line))
	--: is(self.is_open, Boolean)
	return self
end

local function size_of(line)
	--: is(line, Line)
	local size = PER_LINE + (#line.marks + #line.pictures) * PER_STRETCH
	for _, one in ipairs(line.stretches) do size = size + PER_STRETCH + #one.text end
	return size
end

function History:get(number)
	--: is(number, Number)
	return self.lines[number]
end

-- Whether the last one goes on with what is added next.
function History:has_open() return self.is_open and self.last >= self.first end

function History:take_back()
	local line = self.lines[self.last]
	if not line or self.last < self.first then return nil end
	self.lines[self.last] = nil
	self.bytes = self.bytes - size_of(line)
	self.last, self.is_open = self.last - 1, false
	return line
end
--: is_function(History.take_back, { History }, { Optional(Line) })

function History:add(line, goes_on)
	--: is(line, Line)
	--: is(goes_on, Boolean)
	local before = self:has_open() and self:take_back()
	if before then line = rows.join(before, line) end
	line.number = self.last + 1
	self.last = line.number
	self.lines[line.number] = line
	self.bytes = self.bytes + size_of(line)
	self.is_open = goes_on and line.columns < LONGEST
	while self.bytes > self.most_bytes and self.first <= self.last do
		local oldest = self.lines[self.first]
		if oldest then self.bytes = self.bytes - size_of(oldest) end
		self.lines[self.first] = nil
		self.first = self.first + 1
	end
end

function History:clear()
	self.lines = {}
	self.first, self.bytes, self.is_open = self.last + 1, 0, false
end

return M
