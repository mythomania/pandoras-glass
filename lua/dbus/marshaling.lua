-- The bytes of D-Bus messages ("D-Bus Specification", "Marshaling"). What reads or writes a value of some type is made of these
-- functions, one for each part, so that its result has the types of Lua: dbus.variant_values does it for types known only while the
-- program runs, and generated modules (dbus.made) for those that are known before.
--
--   wire.reader(memory, data, is_little, fds) -> a Reader; data starts at a multiple of 8 in its message. What doesn't fit is an
--     error, for `pcall`
--   wire.writer(memory) -> a Writer. What D-Bus doesn't allow is an error, as the bus would end the connection over it
--
-- The methods of both are named after the letters of the types. The rest:
--   ay: an array of bytes, as a String
--   struct(): what comes next is a struct or an entry of a dictionary
--   h: a file descriptor. One that was read is the caller's to close
--   wire.items(reader, size, read), wire.write_items(writer, size, list, write): any other array. size: wire.alignment of its items
--   wire.map(reader, read_key, read), wire.write_map(writer, map, write_key, write): a dictionary whose keys Lua tells apart
local libc = require("c.libc")
local memories = require("bind.memory")
local types = require("dbus.signature_types")

local floor, char, byte = math.floor, string.char, string.byte
local M = {}

-- A number of 64 bits. Where a Number can't hold it exactly, its decimal digits: many services write "no limit" as
-- 18446744073709551615, and what is rounded would be written back as something else.
--: Integer64 = OneOf(Number, String)

-- "Marshaling": bytes in an array, and in a message.
M.LONGEST_ARRAY, M.LONGEST = 2 ^ 26, 2 ^ 27

local ALIGN = { y = 1, g = 1, v = 1, n = 2, q = 2, x = 8, t = 8, d = 8, ["("] = 8, ["{"] = 8 }
--: is(ALIGN, Map(String, Number))
-- What the values of a type start at a multiple of, by its first letter.
function M.alignment(code)
	--: is(code, String)
	--: returns(Number)
	return ALIGN[code] or 4
end

-- Unicode 18, table 3-7, without U+0000: "Valid string" in the specification of D-Bus.
local function is_text(text)
	--: is(text, String)
	--: returns(Boolean)
	if not text:find("[%z\128-\255]") then return true end
	if text:find("%z") then return false end
	local at, length = 1, #text
	while at <= length do
		local a, b, c, d = byte(text, at, at + 3)
		b, c, d = b or 0, c or 0, d or 0
		if not a then return false end
		local function follows(x) return x >= 0x80 and x <= 0xBF end
		if a < 0x80 then
			at = at + 1
		elseif a >= 0xC2 and a <= 0xDF and follows(b) then
			at = at + 2
		elseif a >= 0xE0 and a <= 0xEF and follows(b) and follows(c) and not (a == 0xE0 and b < 0xA0) and not (a == 0xED and b > 0x9F) then
			at = at + 3
		elseif a >= 0xF0 and a <= 0xF4 and follows(b) and follows(c) and follows(d) and not (a == 0xF0 and b < 0x90)
			and not (a == 0xF4 and b > 0x8F) then
			at = at + 4
		else
			return false
		end
	end
	return true
end
M.is_text = is_text

-- "Valid Object Paths"
function M.is_path(text)
	--: is(text, String)
	--: returns(Boolean)
	return text == "/" or text:find("^/[%w_/]+$") ~= nil and not text:find("//", 1, true) and text:sub(-1) ~= "/"
end

-- Whole numbers -------------------------------------------------------------

local EXACT = 2 ^ 53

-- The decimal digits of high * 2 ^ 32 + low.
local function digits(high, low)
	local out = ""
	while high > 0 or low > 0 do
		-- By 16 bits at a time, so that everything in between is exact.
		local rest, new = 0, { 0, 0 }
		for place, part in ipairs({ high, low }) do
			local upper = rest * 2 ^ 16 + floor(part / 2 ^ 16)
			local lower = upper % 1e7 * 2 ^ 16 + part % 2 ^ 16
			new[place] = floor(upper / 1e7) * 2 ^ 16 + floor(lower / 1e7)
			rest = lower % 1e7
		end
		high, low = new[1] or 0, new[2] or 0
		out = ("%07d"):format(rest) .. out
	end
	return (out:gsub("^0+", ""))
end

local function whole(high, low, is_signed)
	--: is(is_signed, Boolean)
	--: is(high, Number); is(low, Number)
	--: returns(Integer64)
	local is_negative = is_signed and high >= 2 ^ 31
	if is_negative then
		high, low = 2 ^ 32 - 1 - high, 2 ^ 32 - low
		if low == 2 ^ 32 then high, low = high + 1, 0 end
	end
	if high < 2 ^ 21 then
		local value = high * 2 ^ 32 + low
		return is_negative and -value or value
	end
	return (is_negative and "-" or "") .. digits(high, low)
end

-- The two halves of a number that is written, or an error.
local function halves(value, is_signed)
	--: is(value, Integer64)
	--: is(is_signed, Boolean)
	--: returns(Number, Number)
	local high, low, is_negative = 0, 0, false
	if type(value) == "number" then
		if value % 1 ~= 0 or value ~= value then error("a whole number is needed, not " .. value, 0) end
		is_negative = value < 0
		local size = math.abs(value)
		if size >= 2 ^ 64 then error(("%.0f is too large"):format(value), 0) end
		high, low = floor(size / 2 ^ 32), size % 2 ^ 32
	else
		local sign, rest = value:match("^(%-?)0*(%d+)$")
		if not sign or not rest or #rest > 20 then error("a whole number is needed, not " .. value, 0) end
		is_negative = sign == "-"
		for digit in rest:gmatch("%d") do
			low = low * 10 + (tonumber(digit) or 0)
			high = high * 10 + floor(low / 2 ^ 32)
			low = low % 2 ^ 32
		end
	end
	local limit = is_signed and (is_negative and (low == 0 and 2 ^ 31 + 1 or 2 ^ 31) or 2 ^ 31) or 2 ^ 32
	if high >= limit or is_negative and not is_signed and (high > 0 or low > 0) then error(value .. " is out of range", 0) end
	if is_negative and (high > 0 or low > 0) then
		high, low = 2 ^ 32 - 1 - high, 2 ^ 32 - low
		if low == 2 ^ 32 then high, low = high + 1, 0 end
	end
	return high, low
end

-- Reading -------------------------------------------------------------------

--: local Descriptor = libc.Descriptor
-- fds: those that came with the message. taken: which of them are somebody's now.
--: Fds = { list = List(Descriptor), taken = Set(Number) }

local Reader = {}
Reader.__index = Reader

function M.reader(memory, data, is_little, fds)
	--: is(memory, memories.Memory)
	--: is(data, String)
	--: is(is_little, Boolean)
	--: is(fds, Fds)
	--: returns(Reader)
	local self = setmetatable({ memory = memory, data = data, at = 0, is_little = is_little, fds = fds, depth = 0 }, Reader)
	return self
end

local function short() error("a message is incomplete", 0) end

function Reader:align(size)
	--: is(size, Number)
	--: returns()
	self.at = self.at + (size - self.at % size) % size
end

function Reader:y()
	local value = byte(self.data, self.at + 1)
	if not value then
		short()
		return 0
	end
	self.at = self.at + 1
	return value
end

local function two(self)
	--: is(self, Reader)
	--: returns(Number)
	self:align(2)
	local a, b = byte(self.data, self.at + 1, self.at + 2)
	if not a or not b then
		short()
		return 0
	end
	self.at = self.at + 2
	return self.is_little and a + b * 256 or a * 256 + b
end

local function four(self)
	--: is(self, Reader)
	--: returns(Number)
	self:align(4)
	local a, b, c, d = byte(self.data, self.at + 1, self.at + 4)
	if not a or not b or not c or not d then
		short()
		return 0
	end
	self.at = self.at + 4
	if self.is_little then return a + b * 2 ^ 8 + c * 2 ^ 16 + d * 2 ^ 24 end
	return a * 2 ^ 24 + b * 2 ^ 16 + c * 2 ^ 8 + d
end

local function eight(self)
	--: is(self, Reader)
	--: returns(Number, Number)
	self:align(8)
	local first, second = four(self), four(self)
	if self.is_little then return second, first end
	return first, second
end

function Reader:q() return two(self) end
function Reader:u() return four(self) end
function Reader:n()
	local value = two(self)
	return value >= 2 ^ 15 and value - 2 ^ 16 or value
end
function Reader:i()
	local value = four(self)
	return value >= 2 ^ 31 and value - 2 ^ 32 or value
end
function Reader:t()
	--: returns(Integer64)
	local high, low = eight(self)
	return whole(high, low, false)
end
function Reader:x()
	--: returns(Integer64)
	local high, low = eight(self)
	return whole(high, low, true)
end

function Reader:b()
	local value = four(self)
	if value > 1 then error("a boolean is neither 0 nor 1", 0) end
	return value == 1
end

function Reader:d()
	self:align(8)
	local bytes = self.data:sub(self.at + 1, self.at + 8)
	if #bytes < 8 then short() end
	self.at = self.at + 8
	local room = self.memory.Doubles(1)
	room:bytes():write_string(0, self.is_little and bytes or bytes:reverse())
	return room:get(0)
end

local function counted(self, length)
	--: is(self, Reader)
	--: is(length, Number)
	local from = self.at + 1
	if byte(self.data, from + length) ~= 0 then error("a text doesn't end where it should", 0) end
	self.at = self.at + length + 1
	return self.data:sub(from, from + length - 1)
end

function Reader:s() return counted(self, four(self)) end
function Reader:o() return counted(self, four(self)) end
function Reader:g() return counted(self, self:y()) end

-- A message can name a descriptor twice, but only one can close it.
function Reader:h()
	--: returns(Descriptor)
	local index = four(self) + 1
	local descriptor = self.fds.list[index]
	if not descriptor then error("a message names a file descriptor that didn't come with it", 0) end
	if self.fds.taken[index] then error("a message names a file descriptor twice", 0) end
	self.fds.taken[index] = true
	return descriptor
end

function Reader:struct() self:align(8) end

-- Where the array whose items start at multiples of `size` ends.
function Reader:array(size)
	--: is(size, Number)
	--: returns(Number)
	local length = four(self)
	if length > M.LONGEST_ARRAY then error("an array is longer than 64 MiB", 0) end
	self:align(size)
	local stop = self.at + length
	if stop > #self.data then short() end
	return stop
end

function Reader:ay()
	local stop = self:array(1)
	local bytes = self.data:sub(self.at + 1, stop)
	self.at = stop
	return bytes
end

local function ended(self, stop)
	--: is(self, Reader)
	--: is(stop, Number)
	--: returns()
	if self.at ~= stop then error("an array doesn't end where it should", 0) end
end

-- size: what the items start at a multiple of. read(self) reads one.
function M.items(self, size, read)
	--: is(self, Reader)
	--: is(size, Number)
	--: returns(List(T))
	local stop, list = self:array(size), {}
	while self.at < stop do list[#list + 1] = read(self) end
	ended(self, stop)
	return list
end

function M.map(self, read_key, read)
	--: is(self, Reader)
	--: returns(Map(T, U))
	local stop, map = self:array(8), {}
	while self.at < stop do
		self:align(8)
		local key = read_key(self)
		map[key] = read(self)
	end
	ended(self, stop)
	return map
end

-- Whether all of it was read.
function Reader:is_done() return self.at == #self.data end

-- Writing -------------------------------------------------------------------

local Writer = {}
Writer.__index = Writer

function M.writer(memory)
	--: is(memory, memories.Memory)
	--: returns(Writer)
	local parts, fds = {}, {}
	--: is(parts, List(String))
	--: is(fds, List(Descriptor))
	return setmetatable({ memory = memory, parts = parts, size = 0, fds = fds }, Writer)
end

function Writer:raw(bytes)
	--: is(bytes, String)
	--: returns()
	self.parts[#self.parts + 1] = bytes
	self.size = self.size + #bytes
end

function Writer:align(size)
	--: is(size, Number)
	--: returns()
	local gap = (size - self.size % size) % size
	if gap > 0 then self:raw(("\0"):rep(gap)) end
end

local function in_range(value, low, high)
	--: is(value, Number)
	--: returns(Number)
	if not (value >= low and value <= high and value % 1 == 0) then
		error(("a whole number from %.0f to %.0f is needed, not %s"):format(low, high, value), 0)
	end
	return value
end

local function four_bytes(v)
	return char(v % 256, floor(v / 2 ^ 8) % 256, floor(v / 2 ^ 16) % 256, floor(v / 2 ^ 24))
end

function Writer:y(value) self:raw(char(in_range(value, 0, 255))) end
function Writer:q(value)
	in_range(value, 0, 2 ^ 16 - 1)
	self:align(2)
	self:raw(char(value % 256, floor(value / 256)))
end
function Writer:n(value)
	in_range(value, -2 ^ 15, 2 ^ 15 - 1)
	self:q(value % 2 ^ 16)
end
function Writer:u(value)
	in_range(value, 0, 2 ^ 32 - 1)
	self:align(4)
	self:raw(four_bytes(value))
end
function Writer:i(value)
	in_range(value, -2 ^ 31, 2 ^ 31 - 1)
	self:u(value % 2 ^ 32)
end
function Writer:t(value)
	--: is(value, Integer64)
	--: returns()
	local high, low = halves(value, false)
	self:align(8)
	self:raw(four_bytes(low) .. four_bytes(high))
end
function Writer:x(value)
	--: is(value, Integer64)
	--: returns()
	local high, low = halves(value, true)
	self:align(8)
	self:raw(four_bytes(low) .. four_bytes(high))
end
function Writer:b(value)
	--: is(value, Boolean)
	--: returns()
	self:u(value and 1 or 0)
end
function Writer:d(value)
	--: is(value, Number)
	--: returns()
	self:align(8)
	local room = self.memory.Doubles(1)
	room:set(0, value)
	self:raw(room:bytes():text(0, 8))
end
function Writer:s(value)
	--: is(value, String)
	--: returns()
	if not is_text(value) then error("a text for D-Bus has to be UTF-8 without a zero byte", 0) end
	self:u(#value)
	self:raw(value .. "\0")
end
function Writer:o(value)
	--: is(value, String)
	--: returns()
	if not M.is_path(value) then error(("%q isn't the path of an object"):format(value), 0) end
	self:s(value)
end
function Writer:g(value)
	--: is(value, String)
	--: returns()
	local list, why = types.parse(value)
	if not list then error(why or "", 0) end
	self:y(#value)
	self:raw(value .. "\0")
end
-- The descriptor stays the caller's, who closes it once the message was sent, or never if it is still needed.
function Writer:h(value)
	--: is(value, Descriptor)
	--: returns()
	self.fds[#self.fds + 1] = value
	self:u(#self.fds - 1)
end
function Writer:struct() self:align(8) end

-- write() writes the items, which start at multiples of size.
function Writer:array(size, write)
	--: is(size, Number)
	--: is(write, Function({}, {}))
	--: returns()
	self:align(4)
	local place = #self.parts + 1
	self:raw("\0\0\0\0")
	self:align(size)
	local from = self.size
	write()
	local length = self.size - from
	if length > M.LONGEST_ARRAY then error("an array is longer than 64 MiB", 0) end
	self.parts[place] = four_bytes(length)
end
function Writer:ay(value)
	--: is(value, String)
	--: returns()
	self:array(1, function() self:raw(value) end)
end

function M.write_items(self, size, list, write)
	--: is(self, Writer)
	--: is(size, Number)
	--: returns()
	self:array(size, function()
		for _, item in ipairs(list) do write(self, item) end
	end)
end

function M.write_map(self, map, write_key, write)
	--: is(self, Writer)
	--: returns()
	self:array(8, function()
		for key, value in pairs(map) do
			self:align(8)
			write_key(self, key)
			write(self, value)
		end
	end)
end

function Writer:bytes() return table.concat(self.parts) end

return M
