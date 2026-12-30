-- What a locked process and the program that started it say to each other
-- (sandboxed_process.process): messages of a fixed size, so that nothing in one says how
-- long it is. The other side may be in the hands of whoever made the file it
-- reads, so read() believes nothing.
--
--   write(kind, numbers, text) -> the message, SIZE bytes
--   read(bytes) -> { kind, numbers, text }, or nil if these SIZE bytes aren't
--     what write makes
--   kind: a letter. numbers: at most COUNT whole ones, from -MOST to MOST; what
--     is left out is 0. text: printable ASCII; the end is cut off if it's
--     longer than there is room for, and what isn't printable becomes "?"
local M = {}

M.SIZE_BYTES = 256
M.MAX_NUMBER_COUNT = 8
M.MAX_INTEGER = 2 ^ 52 - 1

-- A number takes 7 bytes, the lowest first, and is stored with MOST added, so
-- that there are no signs. The kind takes one.
local BYTES_PER_NUMBER = 7
local TEXT_OFFSET = 1 + M.MAX_NUMBER_COUNT * BYTES_PER_NUMBER

--: Message = { message_type_letter = String, numbers = List(Number), text = String }

function M.serialize(message_type, numbers, text)
	--: is(message_type, String)
	--: is(numbers, List(Number))
	--: is(text, String)
	--: returns(String)
	assert(#message_type == 1 and #numbers <= M.MAX_NUMBER_COUNT, "a message has a letter and few numbers")
	local parts = { message_type }
	for i = 1, M.MAX_NUMBER_COUNT do
		local value = numbers[i] or 0
		assert(value % 1 == 0 and value >= -M.MAX_INTEGER and value <= M.MAX_INTEGER, "a message only takes whole numbers")
		value = value + M.MAX_INTEGER
		for _ = 1, BYTES_PER_NUMBER do
			parts[#parts + 1] = string.char(value % 256)
			value = math.floor(value / 256)
		end
	end
	local printable_text = text:sub(1, M.SIZE_BYTES - TEXT_OFFSET):gsub("[^\32-\126]", "?")
	return table.concat(parts) .. printable_text .. ("\0"):rep(M.SIZE_BYTES - TEXT_OFFSET - #printable_text)
end

function M.parse(bytes)
	--: is(bytes, String)
	--: returns(Optional(Message))
	if #bytes ~= M.SIZE_BYTES then return nil end
	local numbers = {}
	--: is(numbers, List(Number))
	for i = 1, M.MAX_NUMBER_COUNT do
		local value = 0
		for position = 1 + i * BYTES_PER_NUMBER, 2 + (i - 1) * BYTES_PER_NUMBER, -1 do
			value = value * 256 + (bytes:byte(position) or 0)
		end
		if value > 2 * M.MAX_INTEGER then return nil end
		numbers[i] = value - M.MAX_INTEGER
	end
	local text, padding = bytes:sub(TEXT_OFFSET + 1):match("^([\32-\126]*)(%z*)$")
	if not text or not padding or #text + #padding ~= M.SIZE_BYTES - TEXT_OFFSET then return nil end
	return { message_type_letter = bytes:sub(1, 1), numbers = numbers, text = text }
end

return M
