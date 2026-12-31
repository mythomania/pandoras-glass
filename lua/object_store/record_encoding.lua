-- How values, records and changes are written into the tables of a store (object_store.store_database).
--
--   A number is written in groups of 7 bits, the lowest first, each but the last with 128 added.
--   A value is a letter and what it needs: s text; n number; t, f; l number of the linked thing; c size and hash of a content; - "there is nothing";
--     o: it's in the table `long`; d: a text, as the difference from the one that came after it
--   A record is all that a thing says in single fields: for each statement its field, its source, the change that wrote it, how many
--     differences lead back from it to a whole value, the length of the value, and the value.
--   What a change wrote: 0 and a thing; then field + 1, source, item for each statement about it
local M = {}

local byte, char, floor, sub = string.byte, string.char, math.floor, string.sub

--: Plain = OneOf(String, Number, Boolean)
--: Statement = { field = Number, source = Number, made = Number, steps = Number, bytes = String }
-- item: the thing that is in a set, or 0 for a single value
--: Address = { thing = Number, field = Number, source = Number, item = Number }

-- Texts shorter than this are kept whole.
local MIN_DIFFERENCE_SOURCE_BYTES = 64
-- How much is compared at once.
local COMPARED_BLOCK_BYTES = 4096

M.ENCODED_NULL = "-"

-- n: whole, from 0 up to 2^53
function M.encode_leb128(n)
	--: is(n, Number)
	--: returns(String)
	if n < 128 then return char(n) end
	-- Most are small, and each value that's written has several.
	if n < 16384 then return char(n % 128 + 128, floor(n / 128)) end
	local bytes = {}
	--: is(bytes, List(String))
	while n >= 128 do
		bytes[#bytes + 1] = char(n % 128 + 128)
		n = floor(n / 128)
	end
	bytes[#bytes + 1] = char(n)
	return table.concat(bytes)
end

-- -> the number at `at`, and where the next thing begins
function M.decode_leb128(bytes, at)
	--: is(bytes, String)
	--: is(at, Number)
	--: returns(Number, Number)
	local n, scale = 0, 1
	while true do
		local b = byte(bytes, at)
		if not b then error("the stored data is incomplete", 0) end
		at = at + 1
		if b < 128 then return n + b * scale, at end
		n, scale = n + (b - 128) * scale, scale * 128
	end
end

local number, read = M.encode_leb128, M.decode_leb128

-- Whether a text is UTF-8 (RFC 3629): only that can be shown, searched and written into an export.
local function is_utf8(s)
	--: is(s, String)
	--: returns(Boolean)
	local at = string.find(s, "[\128-\255]")
	while at do
		local b, c, d, e = byte(s, at, at + 3)
		local function follows(x)
			--: is(x, Optional(Number))
			--: returns(Boolean)
			return x ~= nil and x >= 128 and x < 192
		end
		if not b or not c or not follows(c) then return false end
		if b >= 194 and b < 224 then
			at = at + 2
		elseif b >= 224 and b < 240 and follows(d) and not (b == 224 and c < 160) and not (b == 237 and c >= 160) then
			at = at + 3
		elseif b >= 240 and b < 245 and follows(d) and follows(e) and not (b == 240 and c < 144) and not (b == 244 and c >= 144) then
			at = at + 4
		else
			return false
		end
		at = string.find(s, "[\128-\255]", at)
	end
	return true
end

M.is_utf8 = is_utf8

function M.encode_value(value)
	--: is(value, Plain)
	--: returns(String)
	if type(value) == "string" then
		if not is_utf8(value) then error("not a text: it isn't UTF-8", 0) end
		return "s" .. value
	end
	if type(value) == "boolean" then return value and "t" or "f" end
	-- Neither an export nor another program could say what they are.
	if value ~= value or value == math.huge or value == -math.huge then error("not a number that can be kept", 0) end
	return "n" .. ("%.17g"):format(value)
end

function M.encode_link(thing)
	--: is(thing, Number)
	--: returns(String)
	return "l" .. number(thing)
end

-- hash: 32 bytes
function M.encode_content_reference(hash, size)
	--: is(hash, String)
	--: is(size, Number)
	--: returns(String)
	return "c" .. number(size) .. hash
end

-- -> hash, size; nil if it isn't one
function M.decode_content_reference(bytes)
	--: is(bytes, String)
	--: returns(Optional(String), Number)
	if sub(bytes, 1, 1) ~= "c" then return nil, 0 end
	local size, at = read(bytes, 2)
	return sub(bytes, at), size
end

-- nil for a link, a content and nothing
function M.decode_plain_value(bytes)
	--: is(bytes, String)
	--: returns(Optional(Plain))
	local kind = sub(bytes, 1, 1)
	if kind == "s" then return sub(bytes, 2) end
	if kind == "n" then return tonumber(sub(bytes, 2)) end
	if kind == "t" then return true end
	if kind == "f" then return false end
	return nil
end

-- nil if it isn't one
function M.decode_link(bytes)
	--: is(bytes, String)
	--: returns(Optional(Number))
	if sub(bytes, 1, 1) ~= "l" then return nil end
	return (read(bytes, 2))
end

function M.decode_record(record)
	--: is(record, String)
	--: returns(List(Statement))
	local list, at = {}, 1
	--: is(list, List(Statement))
	while at <= #record do
		local field, source, made, steps, size
		field, at = read(record, at)
		source, at = read(record, at)
		made, at = read(record, at)
		steps, at = read(record, at)
		size, at = read(record, at)
		list[#list + 1] = { field = field, source = source, made = made, steps = steps, bytes = sub(record, at, at + size - 1) }
		at = at + size
	end
	return list
end

function M.encode_record(statements)
	--: is(statements, List(Statement))
	--: returns(String)
	local parts = {}
	--: is(parts, List(String))
	for _, one in ipairs(statements) do
		parts[#parts + 1] = number(one.field) .. number(one.source) .. number(one.made) .. number(one.steps) .. number(#one.bytes)
		parts[#parts + 1] = one.bytes
	end
	return table.concat(parts)
end

-- What one change wrote, one address after another -> to be put together. previous: the thing of the address before, 0 at first
function M.encode_address(one, previous)
	--: is(one, Address)
	--: is(previous, Number)
	--: returns(String)
	local start = one.thing ~= previous and "\0" .. number(one.thing) or ""
	return start .. number(one.field + 1) .. number(one.source) .. number(one.item)
end

-- Gives each address that was written, in that order; one can come twice. A change can have millions, so they aren't made into a list.
function M.for_each_address(wrote, f)
	--: is(wrote, String)
	--: is(f, Function({ Number, Number, Number, Number }, {}))
	--: returns()
	local at, thing = 1, 0
	while at <= #wrote do
		local field, source, item
		field, at = read(wrote, at)
		if field == 0 then
			thing, at = read(wrote, at)
		else
			source, at = read(wrote, at)
			item, at = read(wrote, at)
			f(thing, field - 1, source, item)
		end
	end
end

-- How many bytes two texts have in common at their starts (from 1), or at their ends, but at most `most`.
local function common(a, b, most, from_end)
	--: is(a, String); is(b, String)
	--: is(most, Number)
	--: is(from_end, Boolean)
	--: returns(Number)
	local same = 0
	while same + COMPARED_BLOCK_BYTES <= most do
		local one = from_end and sub(a, #a - same - COMPARED_BLOCK_BYTES + 1, #a - same) or sub(a, same + 1, same + COMPARED_BLOCK_BYTES)
		local other = from_end and sub(b, #b - same - COMPARED_BLOCK_BYTES + 1, #b - same) or sub(b, same + 1, same + COMPARED_BLOCK_BYTES)
		if one ~= other then break end
		same = same + COMPARED_BLOCK_BYTES
	end
	if from_end then
		while same < most and byte(a, #a - same) == byte(b, #b - same) do same = same + 1 end
	else
		while same < most and byte(a, same + 1) == byte(b, same + 1) do same = same + 1 end
	end
	return same
end

-- The value `old` as what is different from `new`, both whole; nil if that isn't worth it.
function M.encode_difference(old, new)
	--: is(old, String); is(new, String)
	--: returns(Optional(String))
	if #old < MIN_DIFFERENCE_SOURCE_BYTES or sub(old, 1, 1) ~= "s" or sub(new, 1, 1) ~= "s" then return nil end
	local most = math.min(#old, #new)
	local start = common(old, new, most, false)
	local rest = common(old, new, most - start, true)
	if #old - start - rest > #old / 2 then return nil end
	return "d" .. number(start) .. number(rest) .. sub(old, start + 1, #old - rest)
end

function M.is_difference(bytes)
	--: is(bytes, String)
	--: returns(Boolean)
	return sub(bytes, 1, 1) == "d"
end

-- difference, new -> old
function M.apply_difference(difference, new)
	--: is(difference, String); is(new, String)
	--: returns(String)
	local start, rest, at
	start, at = read(difference, 2)
	rest, at = read(difference, at)
	return sub(new, 1, start) .. sub(difference, at) .. sub(new, #new - rest + 1)
end

return M
