-- What has scrolled away in a terminal, as Lines, however wide the terminal was then or is now.
--
--   history.new(most_bytes) -> a History, which forgets the oldest beyond that, as far as sizes can be told
--   History: first, last: numbers of the lines that there are; none if last < first. A line keeps its number, and none is used twice
--     add_row(row), add(line, goes_on): its number is last + 1 then. goes_on, or that of the row: the next one is still the same line, and becomes one
--       with it. The row can be used for something else afterwards
--     take_back() -> the last one, which isn't in it any more, or nil
--     get(number), clear(), has_open()
local rows = require("terminals.cell_rows")

local M = {}

--: local Line = rows.Line
--: local Row = rows.Row

-- What a string, and tables with a few fields, take besides their text (LuaJIT 2.1, 64 bits), measured.
local PER_PACKED, PER_LINE, PER_STRETCH = 48, 350, 220
-- A line without an end, such as from /dev/zero, is cut so that it can be shown and searched.
local LONGEST = 100000

local History = {}
History.__index = History

function M.new(most_bytes)
	--: is(most_bytes, Number)
	--: returns(History)
	local self = setmetatable({ packed = {}, lines = {}, packer = rows.packer(), parts = {}, columns = 0, last_size = 0, first = 1, last = 0, bytes = 0, most_bytes = most_bytes, is_open = false }, History)
	--: is(self.packed, Map(Number, String)); is(self.lines, Map(Number, Line)); is(self.parts, List(Line))
	--: is(self.is_open, Boolean)
	return self
end

local function size_of(line)
	--: is(line, Line)
	--: returns(Number)
	local size = PER_LINE + (#line.marks + #line.pictures) * PER_STRETCH
	for _, one in ipairs(line.stretches) do size = size + PER_STRETCH + #one.text end
	return size
end

-- What came one after the other for the last line is only put together when somebody wants it.
function History:whole()
	if #self.parts > 1 then
		local line = rows.join(self.parts)
		self.lines[self.last], self.parts = line, { line }
	end
end

function History:get(number)
	--: is(number, Number)
	--: returns(Optional(Line))
	if number == self.last then self:whole() end
	local packed = self.packed[number]
	return packed and self.packer:line(packed, number) or self.lines[number]
end

-- Whether the last one goes on with what is added next.
function History:has_open() return self.is_open and self.last >= self.first end

function History:take_back()
	--: returns(Optional(Line))
	local line = self:get(self.last)
	if not line or self.last < self.first then return nil end
	self.lines[self.last], self.packed[self.last], self.parts = nil, nil, {}
	self.bytes = self.bytes - self.last_size
	self.last, self.is_open = self.last - 1, false
	local packed, before = self.packed[self.last], self.lines[self.last]
	self.last_size = packed and #packed + PER_PACKED or before and size_of(before) or 0
	return line
end

function History:forget_oldest()
	while self.bytes > self.most_bytes and self.first < self.last do
		local packed, oldest = self.packed[self.first], self.lines[self.first]
		if packed then
			self.bytes = self.bytes - #packed - PER_PACKED
			self.packed[self.first] = nil
		elseif oldest then
			self.bytes = self.bytes - size_of(oldest)
			self.lines[self.first] = nil
		end
		self.first = self.first + 1
	end
end

function History:add_row(row)
	--: is(row, Row)
	--: returns()
	local packed = not row.goes_on and not self:has_open() and self.packer:pack(row, rows.columns_of(row)) or nil
	if packed then
		self.last, self.parts, self.is_open = self.last + 1, {}, false
		self.packed[self.last], self.last_size = packed, #packed + PER_PACKED
		self.bytes = self.bytes + self.last_size
		return self:forget_oldest()
	end
	self:add(rows.line_of({ row }, 0), row.goes_on)
end

function History:add(line, goes_on)
	--: is(line, Line)
	--: is(goes_on, Boolean)
	--: returns()
	local size = size_of(line)
	if self:has_open() then
		-- One that was packed is open again if somebody took back what came after it.
		local before = self:get(self.last)
		if #self.parts == 0 and before then self.parts, self.packed[self.last], self.lines[self.last], self.columns = { before }, nil, before, before.columns end
		self.parts[#self.parts + 1] = line
		self.columns, self.last_size = self.columns + line.columns, self.last_size + size
	else
		self.last = self.last + 1
		line.number = self.last
		self.lines[self.last], self.parts = line, { line }
		self.columns, self.last_size = line.columns, size
	end
	self.bytes = self.bytes + size
	self.is_open = goes_on and self.columns < LONGEST
	if not self.is_open and #self.parts > 1 then
		self:whole()
		local whole = self.lines[self.last]
		local now = whole and size_of(whole) or 0
		self.bytes, self.last_size = self.bytes - self.last_size + now, now
	end
	self:forget_oldest()
end

function History:clear()
	self.packed, self.lines, self.parts, self.last_size, self.packer = {}, {}, {}, 0, rows.packer()
	self.first, self.bytes, self.is_open = self.last + 1, 0, false
end

return M
