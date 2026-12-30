-- The values in PipeWire's messages ("POD", spa/pod/pod.h of PipeWire 1.6): a size, a type, the content, and zeros up to a multiple of 8 bytes; numbers have the
-- lowest byte first, as on every machine that PipeWire and this program run on together.
--
--   int(v), id(v), text(s), none, struct(parts): each the bytes of one value. dict(map): a struct of a count and that many keys and texts, as protocol-native writes properties
--   reader(bytes) -> a Reader at the first value in them; it fails with an error where the bytes aren't what is asked for
--     Reader:int() (also for an Id), long(), text() (nil for None), struct() -> a Reader of what is inside, dict() -> Map(String, String), skip(), is_over()
local char, floor = string.char, math.floor

local M = {}

local NONE, ID, INT, LONG, STRING, STRUCT = 1, 3, 4, 5, 8, 14

local function word(v)
	--: is(v, Number)
	--: returns(String)
	v = v % 4294967296
	return char(v % 256, floor(v / 256) % 256, floor(v / 65536) % 256, floor(v / 16777216))
end
M.word = word

local function pod(kind, body)
	--: is(kind, Number); is(body, String)
	--: returns(String)
	return word(#body) .. word(kind) .. body .. ("\0"):rep(-#body % 8)
end

function M.int(v) return pod(INT, word(v)) end
function M.id(v) return pod(ID, word(v)) end
function M.text(s)
	--: is(s, String)
	--: returns(String)
	return pod(STRING, s .. "\0")
end
M.none = pod(NONE, "")
function M.struct(parts)
	--: is(parts, List(String))
	--: returns(String)
	return pod(STRUCT, table.concat(parts))
end
function M.dict(map)
	--: is(map, Map(String, String))
	--: returns(String)
	local parts, count = {}, 0 --: is(parts, List(String))
	for key, text in pairs(map) do
		count = count + 1
		parts[#parts + 1] = M.text(key) .. M.text(text)
	end
	return M.struct({ M.int(count), table.concat(parts) })
end

local Reader = {}
Reader.__index = Reader

-- The number in the four bytes from pos.
local function read_word(s, pos)
	--: is(s, String); is(pos, Number)
	--: returns(Number)
	local a, b, c, d = s:byte(pos, pos + 3)
	if not (a and b and c and d) then error("a message is incomplete") end
	return a + b * 256 + c * 65536 + d * 16777216
end
M.read_word = read_word

-- Where the content of the next value begins and how long it is, if it is of this kind (nil: of any), and goes past it.
function Reader:take(kind)
	--: is(kind, Optional(Number))
	--: returns(Number, Number, Number)
	local s, pos = self.bytes, self.pos
	local size, own = read_word(s, pos), read_word(s, pos + 4)
	if kind and own ~= kind or pos + 8 + size - 1 > self.last then error("a message isn't as the protocol says") end
	self.pos = pos + 8 + size + (-size % 8)
	return pos + 8, size, own
end

function Reader:is_over() return self.pos > self.last end
function Reader:skip() self:take(nil) end
function Reader:int()
	local s, pos = self.bytes, self.pos
	local from, size, kind = self:take(nil)
	if kind ~= INT and kind ~= ID or size < 4 then error("a message has no number at " .. pos) end
	local v = read_word(s, from)
	return v >= 2147483648 and kind == INT and v - 4294967296 or v
end
function Reader:long()
	local from, size = self:take(LONG)
	if size < 8 then error("a message isn't as the protocol says") end
	return read_word(self.bytes, from) + read_word(self.bytes, from + 4) * 4294967296
end
function Reader:text()
	--: returns(Optional(String))
	local from, size, kind = self:take(nil)
	if kind == NONE then return nil end
	if kind ~= STRING or size < 1 then error("a message has no text where one belongs") end
	return self.bytes:sub(from, from + size - 2)
end
function Reader:struct()
	--: returns(Reader)
	local from, size = self:take(STRUCT)
	return setmetatable({ bytes = self.bytes, pos = from, last = from + size - 1 }, Reader)
end
function Reader:dict()
	local inside, map = self:struct(), {} --: is(map, Map(String, String))
	for _ = 1, inside:int() do
		local key, text = inside:text(), inside:text()
		if key and text then map[key] = text end
	end
	return map
end

function M.reader(bytes)
	--: is(bytes, String)
	--: returns(Reader)
	return setmetatable({ bytes = bytes, pos = 1, last = #bytes }, Reader)
end

return M
