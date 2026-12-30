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

M.SIZE = 256
M.COUNT = 8
M.MOST = 2 ^ 52 - 1

-- A number takes 7 bytes, the lowest first, and is stored with MOST added, so
-- that there are no signs. The kind takes one.
local WIDTH = 7
local TEXT_AT = 1 + M.COUNT * WIDTH

--: Message = { kind = String, numbers = List(Number), text = String }

function M.write(kind, numbers, text)
	--: is(kind, String)
	--: is(numbers, List(Number))
	--: is(text, String)
	--: returns(String)
	assert(#kind == 1 and #numbers <= M.COUNT, "a message has a letter and few numbers")
	local out = { kind }
	for i = 1, M.COUNT do
		local value = numbers[i] or 0
		assert(value % 1 == 0 and value >= -M.MOST and value <= M.MOST, "a message only takes whole numbers")
		value = value + M.MOST
		for _ = 1, WIDTH do
			out[#out + 1] = string.char(value % 256)
			value = math.floor(value / 256)
		end
	end
	local shown = text:sub(1, M.SIZE - TEXT_AT):gsub("[^\32-\126]", "?")
	return table.concat(out) .. shown .. ("\0"):rep(M.SIZE - TEXT_AT - #shown)
end

function M.read(bytes)
	--: is(bytes, String)
	--: returns(Optional(Message))
	if #bytes ~= M.SIZE then return nil end
	local numbers = {}
	--: is(numbers, List(Number))
	for i = 1, M.COUNT do
		local value = 0
		for at = 1 + i * WIDTH, 2 + (i - 1) * WIDTH, -1 do
			value = value * 256 + (bytes:byte(at) or 0)
		end
		if value > 2 * M.MOST then return nil end
		numbers[i] = value - M.MOST
	end
	local text, rest = bytes:sub(TEXT_AT + 1):match("^([\32-\126]*)(%z*)$")
	if not text or not rest or #text + #rest ~= M.SIZE - TEXT_AT then return nil end
	return { kind = bytes:sub(1, 1), numbers = numbers, text = text }
end

return M
