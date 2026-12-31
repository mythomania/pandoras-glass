-- The messages between a sandboxed process and its parent (sandboxed_process.process). All have the same size, so none contains a length.
-- An attacker who made the input file may control the other side, so parse() validates everything.
--
-- Message types: "p": the shared memory is attached. "r": ready for requests; its first number is 1 if the process is fully sandboxed. "q":
--   a request. "a": the answer. "e": an error, with its text.
local M = {}

M.SIZE_BYTES = 256
M.MAX_NUMBER_COUNT = 8
M.MAX_INTEGER = 2 ^ 52 - 1

-- A message is its type letter, the numbers and the text, filled with zero bytes. Numbers are little-endian, with MAX_INTEGER added so that
-- they are never negative.
local BYTES_PER_NUMBER = 7
local TEXT_OFFSET = 1 + M.MAX_NUMBER_COUNT * BYTES_PER_NUMBER

--: Message = { message_type_letter = String, numbers = List(Number), text = String }

-- Returns a message of SIZE_BYTES bytes.
-- message_type: One letter.
-- numbers: At most MAX_NUMBER_COUNT integers from -MAX_INTEGER to MAX_INTEGER. Missing ones become 0. Raises an error for others.
-- text: Characters other than printable ASCII become "?". Text that is too long is truncated.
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

-- Returns nil if serialize() can't have produced these bytes.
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
