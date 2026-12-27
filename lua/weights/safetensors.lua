-- The header of a safetensors file: what `__metadata__` has, and each tensor's dtype, shape and size, without the tensor data.
-- From the format's description (github.com/huggingface/safetensors, README): 8 bytes with the header's length, little-endian, then that many bytes of JSON.
--
--   safetensors.read(size, need, told): told(Header), or told(nil, why) for another format, a damaged or a truncated file. size: of the file, in bytes
--     need(at, count, give): give(the bytes from `at`, counted from 0; fewer or "" if they can't be read). It may give at once
--   safetensors.matches(begins) -> whether a file that begins like this can be one
--   Header: metadata: the pairs of `__metadata__`, in the file's order; a value that isn't a text, which the format forbids, is its JSON. tensors: in the file's order
--     ends_at: how many bytes the file has if all tensor data is there
--
-- A file from a stranger: the length is compared with the file's size and with MOST before the header is read, and nothing of the header
-- decides how much is read or made. The library itself refuses headers over 100 MB.
local json = require("web.json")
local tensors = require("weights.tensor")

local M = {}

--: Pair = { key = String, value = String }
--: Header = {
--:   metadata = List(Pair),
--:   tensors = List(tensors.Tensor),
--:   ends_at = Number,
--: }

-- Bytes: of a header at most, and what is read first.
local MOST, FIRST = 2 ^ 26, 2 ^ 16
M.MOST = MOST

local CUT, OTHER, WRONG = "the file is truncated", "not a safetensors file", "the header is damaged"

function M.matches(begins)
	--: is(begins, String)
	if #begins < 10 or not begins:find('^{%s*["}]', 9) then return false end
	local length = 0
	for i = 8, 1, -1 do length = length * 256 + (begins:byte(i) or 0) end
	return length >= 2 and length <= MOST
end
--: is_function(M.matches, { String }, { Boolean })

-- A whole number that isn't negative, or an error.
local function read_whole(value)
	--: is(value, Optional(json.Json))
	if type(value) ~= "number" or value < 0 or value ~= math.floor(value) or value >= 2 ^ 53 then return error(WRONG, 0) end
	return value
end
--: is_function(read_whole, { Optional(json.Json) }, { Number })

local function parse(text, data_at)
	--: is(text, String); is(data_at, Number)
	if not json.is_utf8(text) then error(WRONG, 0) end
	local all = json.read_in_order(text)
	if type(all) ~= "table" or all.is ~= "object" then return error(WRONG, 0) end
	local header = { metadata = {}, tensors = {}, ends_at = data_at } --: is(header, Header)
	for _, name in ipairs(all.order or {}) do
		local one = all.fields[name]
		if type(one) ~= "table" or one.is ~= "object" then return error(WRONG, 0) end
		if name == "__metadata__" then
			for _, key in ipairs(one.order or {}) do
				local value = one.fields[key]
				if value ~= nil then header.metadata[#header.metadata + 1] = { key = key, value = type(value) == "string" and value or json.write(value) } end
			end
			continue
		end
		local dtype, dimensions, offsets = one.fields.dtype, one.fields.shape, one.fields.data_offsets
		if type(dtype) ~= "string" or type(dimensions) ~= "table" or dimensions.is ~= "list" or type(offsets) ~= "table" or offsets.is ~= "list" then return error(WRONG, 0) end
		local shape, parameters = {}, 1 --: is(shape, List(Number))
		for i, n in ipairs(dimensions.items) do
			local whole = read_whole(n)
			shape[i], parameters = whole, parameters * whole
		end
		-- So that sums of them stay whole numbers.
		if parameters >= 2 ^ 50 then error("a tensor with more than 2^50 values", 0) end
		local from, to = read_whole(offsets.items[1]), read_whole(offsets.items[2])
		if to < from then error(WRONG, 0) end
		header.tensors[#header.tensors + 1] = { name = name, type = dtype, shape = shape, parameters = parameters, size_bytes = to - from }
		header.ends_at = math.max(header.ends_at, data_at + to)
	end
	return header
end
--: is_function(parse, { String, Number }, { Header })

function M.read(size, need, told)
	--: is(size, Number); is(need, tensors.Need); is(told, Function({ Optional(Header), Optional(String) }, {}))
	if size < 10 then return told(nil, OTHER) end
	local first = math.min(size, FIRST)
	need(0, first, function(begins)
		if #begins < first then return told(nil, CUT) end
		-- The upper half first, as all 64 bits don't fit a Number.
		local high, low = 0, 0
		for i = 8, 5, -1 do high = high * 256 + (begins:byte(i) or 0) end
		for i = 4, 1, -1 do low = low * 256 + (begins:byte(i) or 0) end
		if begins:sub(9, 9) ~= "{" or high == 0 and low < 2 then return told(nil, OTHER) end
		if high > 0 or low > size - 8 then return told(nil, "the header is longer than the file") end
		if low > MOST then return told(nil, ("the header is larger than %d MiB"):format(MOST / 2 ^ 20)) end
		local function finish(text)
			--: is(text, String)
			local header, why = attempt(function() return parse(text, 8 + low) end)
			told(header, not header and (why == WRONG and WRONG or why and why:find("^a tensor") and why or WRONG) or nil)
		end
		--: is_function(finish, { String }, {})
		if 8 + low <= #begins then return finish(begins:sub(9, 8 + low)) end
		local missing = 8 + low - #begins
		need(#begins, missing, function(rest)
			if #rest < missing then return told(nil, CUT) end
			finish(begins:sub(9) .. rest)
		end)
	end)
end
--: is_function(M.read, { Number, tensors.Need, Function({ Optional(Header), Optional(String) }, {}) }, {})

return M
