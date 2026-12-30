-- The frames of a WebSocket (RFC 6455, section 5), as a server reads and writes them.
--
--   frames.new(memory, most) -> reader; most: how many bytes a message may have, else it's refused
--   reader:add(bytes): what came, in pieces of any size
--   reader:next() -> the next that is whole: { discriminator = "text", text }, valid UTF-8; { discriminator = "ping", data }; { discriminator = "pong" };
--     { discriminator = "close" }. nil: more has to come. An error: this is no such connection.
--   frames.text(s), frames.pong(data), frames.close(code): a frame to send
local bit = require("bit")
local json = require("web.json")
local memories = require("bind.memory")

local M = {}

local bxor, byte, char, floor = bit.bxor, string.byte, string.char, math.floor

local CONTINUED, TEXT, CLOSE, PING, PONG = 0, 1, 8, 9, 10
-- A message may come in several frames, but not in thousands without end.
local MOST_FRAMES = 4096

--: Got = OneOf({ discriminator = "text", text = String }, { discriminator = "ping", data = String }, { discriminator = "pong" }, { discriminator = "close" })

local Reader = {}
Reader.__index = Reader

function M.new(memory, most)
	--: is(memory, memories.Memory)
	--: is(most, Number)
	--: returns(Reader)
	local more, pieces = {}, {}
	--: is(more, List(String))
	--: is(pieces, List(String))
	-- text, at: what came and where the next frame begins in it. more: what came after that, put together only when there
	-- is enough for a step. pieces: of a message whose last frame hasn't come.
	return setmetatable({ memory = memory, most = most, text = "", at = 1, more = more, waiting = 0, pieces = pieces, length = 0 }, Reader)
end

function Reader:add(bytes)
	--: is(bytes, String)
	--: returns()
	self.more[#self.more + 1] = bytes
	self.waiting = self.waiting + #bytes
end

-- Whether n bytes from self.at on are here.
local function has(self, n)
	--: is(self, Reader)
	--: is(n, Number)
	--: returns(Boolean)
	local here = #self.text - self.at + 1
	if here >= n then return true end
	if here + self.waiting < n then return false end
	table.insert(self.more, 1, (self.text:sub(self.at)))
	self.text, self.at, self.more, self.waiting = table.concat(self.more), 1, {}, 0
	return true
end

local function unmasked(self, from, length)
	--: is(self, Reader)
	--: is(from, Number)
	--: is(length, Number)
	if length == 0 then return "" end
	local data, out = self.memory.view(self.text), self.memory.Bytes(length)
	local mask = {}
	--: is(mask, Map(Number, Number))
	for i = 0, 3 do mask[i] = data:get(from - 1 + i) end
	for i = 0, length - 1 do out:set(i, bxor(data:get(from + 3 + i), mask[i % 4] or 0)) end
	return out:text(0, length)
end

function Reader:next()
	--: returns(Optional(Got))
	while true do
		if not has(self, 2) then return nil end
		local first, second = byte(self.text, self.at) or 0, byte(self.text, self.at + 1) or 0
		local kind, last = first % 16, first >= 128
		if floor(first / 16) % 8 ~= 0 then error("a frame with an extension", 0) end
		if second < 128 then error("a frame that isn't masked", 0) end
		local length, head = second - 128, 2
		if length == 126 then
			head = 4
			if not has(self, head) then return nil end
			length = (byte(self.text, self.at + 2) or 0) * 256 + (byte(self.text, self.at + 3) or 0)
		elseif length == 127 then
			head = 10
			if not has(self, head) then return nil end
			length = 0
			for i = 2, 9 do length = length * 256 + (byte(self.text, self.at + i) or 0) end
		end
		local is_control = kind >= 8
		if is_control and (length > 125 or not last) then error("a control frame that is too long", 0) end
		if not is_control and self.length + length > self.most then error("a message that is too long", 0) end
		if kind ~= CONTINUED and kind ~= TEXT and kind ~= CLOSE and kind ~= PING and kind ~= PONG then error("an unknown kind of frame", 0) end
		if kind == TEXT and #self.pieces > 0 or kind == CONTINUED and #self.pieces == 0 then error("frames out of order", 0) end
		if not has(self, head + 4 + length) then return nil end
		local data = unmasked(self, self.at + head, length)
		self.at = self.at + head + 4 + length
		if kind == CLOSE then return { discriminator = "close" } end
		if kind == PING then return { discriminator = "ping", data = data } end
		if kind == PONG then return { discriminator = "pong" } end
		self.pieces[#self.pieces + 1] = data
		self.length = self.length + length
		if #self.pieces > MOST_FRAMES then error("a message in too many frames", 0) end
		if last then
			local text = table.concat(self.pieces)
			self.pieces, self.length = {}, 0
			if not json.is_utf8(text) then error("a message that isn't valid UTF-8", 0) end
			return { discriminator = "text", text = text }
		end
	end
end

local function frame(kind, data)
	--: is(kind, Number)
	--: is(data, String)
	--: returns(String)
	local n = #data
	local length = char(n % 256)
	if n > 65535 then
		length = "\127\0\0\0\0" .. char(floor(n / 2 ^ 24) % 256, floor(n / 65536) % 256, floor(n / 256) % 256, n % 256)
	elseif n > 125 then
		length = "\126" .. char(floor(n / 256), n % 256)
	end
	return char(128 + kind) .. length .. data
end

function M.text(s)
	--: is(s, String)
	--: returns(String)
	return frame(TEXT, s)
end
function M.pong(data)
	--: is(data, String)
	--: returns(String)
	return frame(PONG, data)
end
function M.close(code)
	--: is(code, Number)
	--: returns(String)
	return frame(CLOSE, char(floor(code / 256), code % 256))
end

M.Reader = Reader

return M
