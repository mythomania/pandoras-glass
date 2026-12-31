-- Reads and writes WebSocket frames (RFC 6455, section 5) on the side of the server.
local bit = require("bit")
local json = require("web.json")
local memories = require("bind.memory")

local M = {}

local bxor, byte, char, floor = bit.bxor, string.byte, string.char, math.floor

local CONTINUATION, TEXT, CLOSE, PING, PONG = 0, 1, 8, 9, 10
-- Limits how many frames a message can be split into, as each frame uses memory even if it is empty.
local MAX_FRAMES_PER_MESSAGE = 4096

--: WebSocketMessage = OneOf({ discriminator = "text", text = String }, { discriminator = "ping", data = String }, { discriminator = "pong" }, { discriminator = "close" })

local FrameReader = {}
FrameReader.__index = FrameReader

-- max_message_bytes: Longer messages are an error.
function M.create_frame_reader(memory, max_message_bytes)
	--: is(memory, memories.Memory)
	--: is(max_message_bytes, Number)
	--: returns(FrameReader)
	local unread_chunks, payload_parts = {}, {}
	--: is(unread_chunks, List(String))
	--: is(payload_parts, List(String))
	-- buffered_bytes: The next frame begins at frame_position.
	-- unread_chunks: Received after buffered_bytes. Only joined when there are enough bytes for the next step.
	-- payload_parts: The frames so far of a message that isn't complete.
	return setmetatable({ memory = memory, max_message_bytes = max_message_bytes, buffered_bytes = "", frame_position = 1, unread_chunks = unread_chunks, unread_byte_count = 0, payload_parts = payload_parts, message_length = 0 }, FrameReader)
end

function FrameReader:add_bytes(bytes)
	--: is(bytes, String)
	--: returns()
	self.unread_chunks[#self.unread_chunks + 1] = bytes
	self.unread_byte_count = self.unread_byte_count + #bytes
end

-- Returns whether byte_count bytes from frame_position have been received, and joins them in buffered_bytes if so.
local function ensure_buffered(self, byte_count)
	--: is(self, FrameReader)
	--: is(byte_count, Number)
	--: returns(Boolean)
	local buffered_count = #self.buffered_bytes - self.frame_position + 1
	if buffered_count >= byte_count then return true end
	if buffered_count + self.unread_byte_count < byte_count then return false end
	table.insert(self.unread_chunks, 1, (self.buffered_bytes:sub(self.frame_position)))
	self.buffered_bytes, self.frame_position, self.unread_chunks, self.unread_byte_count = table.concat(self.unread_chunks), 1, {}, 0
	return true
end

local function unmask_payload(self, mask_position, length)
	--: is(self, FrameReader)
	--: is(mask_position, Number)
	--: is(length, Number)
	if length == 0 then return "" end
	local masked_data, payload = self.memory.view(self.buffered_bytes), self.memory.Bytes(length)
	local mask = {}
	--: is(mask, Map(Number, Number))
	for index = 0, 3 do mask[index] = masked_data:get(mask_position - 1 + index) end
	for index = 0, length - 1 do payload:set(index, bxor(masked_data:get(mask_position + 3 + index), mask[index % 4] or 0)) end
	return payload:text(0, length)
end

-- Returns the next complete message, or nil if more bytes have to arrive. A text is valid UTF-8. Raises an error if the bytes violate the
-- protocol; the connection has to be closed then.
function FrameReader:read_next_message()
	--: returns(Optional(WebSocketMessage))
	while true do
		if not ensure_buffered(self, 2) then return nil end
		local first_byte, second_byte = byte(self.buffered_bytes, self.frame_position) or 0, byte(self.buffered_bytes, self.frame_position + 1) or 0
		local opcode, is_final = first_byte % 16, first_byte >= 128
		if floor(first_byte / 16) % 8 ~= 0 then error("a frame with an extension", 0) end
		if second_byte < 128 then error("a frame that isn't masked", 0) end
		local payload_length, header_length = second_byte - 128, 2
		if payload_length == 126 then
			header_length = 4
			if not ensure_buffered(self, header_length) then return nil end
			payload_length = (byte(self.buffered_bytes, self.frame_position + 2) or 0) * 256 + (byte(self.buffered_bytes, self.frame_position + 3) or 0)
		elseif payload_length == 127 then
			header_length = 10
			if not ensure_buffered(self, header_length) then return nil end
			payload_length = 0
			for index = 2, 9 do payload_length = payload_length * 256 + (byte(self.buffered_bytes, self.frame_position + index) or 0) end
		end
		local is_control = opcode >= 8
		if is_control and (payload_length > 125 or not is_final) then error("a control frame that is too long", 0) end
		if not is_control and self.message_length + payload_length > self.max_message_bytes then error("a message that is too long", 0) end
		if opcode ~= CONTINUATION and opcode ~= TEXT and opcode ~= CLOSE and opcode ~= PING and opcode ~= PONG then error("an unknown kind of frame", 0) end
		if opcode == TEXT and #self.payload_parts > 0 or opcode == CONTINUATION and #self.payload_parts == 0 then error("frames out of order", 0) end
		if not ensure_buffered(self, header_length + 4 + payload_length) then return nil end
		local payload = unmask_payload(self, self.frame_position + header_length, payload_length)
		self.frame_position = self.frame_position + header_length + 4 + payload_length
		if opcode == CLOSE then return { discriminator = "close" } end
		if opcode == PING then return { discriminator = "ping", data = payload } end
		if opcode == PONG then return { discriminator = "pong" } end
		self.payload_parts[#self.payload_parts + 1] = payload
		self.message_length = self.message_length + payload_length
		if #self.payload_parts > MAX_FRAMES_PER_MESSAGE then error("a message in too many frames", 0) end
		if is_final then
			local message_text = table.concat(self.payload_parts)
			self.payload_parts, self.message_length = {}, 0
			if not json.is_utf8(message_text) then error("a message that isn't valid UTF-8", 0) end
			return { discriminator = "text", text = message_text }
		end
	end
end

local function encode_frame(opcode, payload)
	--: is(opcode, Number)
	--: is(payload, String)
	--: returns(String)
	local payload_length = #payload
	local length_bytes = char(payload_length % 256)
	if payload_length > 65535 then
		length_bytes = "\127\0\0\0\0" .. char(floor(payload_length / 2 ^ 24) % 256, floor(payload_length / 65536) % 256, floor(payload_length / 256) % 256, payload_length % 256)
	elseif payload_length > 125 then
		length_bytes = "\126" .. char(floor(payload_length / 256), payload_length % 256)
	end
	return char(128 + opcode) .. length_bytes .. payload
end

function M.encode_text_frame(text)
	--: is(text, String)
	--: returns(String)
	return encode_frame(TEXT, text)
end
function M.encode_pong_frame(payload)
	--: is(payload, String)
	--: returns(String)
	return encode_frame(PONG, payload)
end
function M.encode_close_frame(close_code)
	--: is(close_code, Number)
	--: returns(String)
	return encode_frame(CLOSE, char(floor(close_code / 256), close_code % 256))
end

M.FrameReader = FrameReader

return M
