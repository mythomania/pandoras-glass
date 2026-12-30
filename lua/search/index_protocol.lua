-- The protocol between the program and the indexing process (search.index_file): lists of texts. Records in the index file use the same format.
--
--   telling.packed(list) -> the list as one text. telling.unpacked(text) -> the list
--   telling.reader() -> read(bytes) -> the packed texts that are now complete, regardless of how the bytes were split
--   telling.put_properties(out, properties), telling.put_conditions(out, conditions): append to the list `out`
--   telling.taker(list, from) -> { text(), number(), properties(), conditions() }: read the next value. Throws an error if it's missing
local property = require("search.property")

local M = {}

--: Taker = { text = Function({}, { String }), number = Function({}, { Number }), properties = Function({}, { List(property.Property) }), conditions = Function({}, { List(property.Condition) }) }

function M.packed(list)
	--: is(list, List(String))
	--: returns(String)
	local out = {}
	--: is(out, List(String))
	for _, one in ipairs(list) do out[#out + 1], out[#out + 2] = ("%d:"):format(#one), one end
	return table.concat(out)
end

-- The complete texts from `at` on, and the position of the first incomplete one.
local function whole(text, at)
	--: is(text, String); is(at, Number)
	--: returns(List(String), Number, Number)
	local list = {}
	--: is(list, List(String))
	while true do
		local count, after = text:match("^(%d+):()", at)
		local size, from = tonumber(count), tonumber(after)
		if not size or not from then return list, at, 0 end
		if from + size - 1 > #text then return list, at, from + size - at end
		list[#list + 1] = text:sub(from, from + size - 1)
		at = from + size
	end
end

function M.unpacked(text)
	--: is(text, String)
	--: returns(List(String))
	return (whole(text, 1))
end

function M.reader()
	--: returns(Function({ String }, { List(String) }))
	-- needed: the minimum number of bytes until something is complete, so that a large text isn't concatenated again for each chunk.
	local parts, size, needed = {}, 0, 0
	--: is(parts, List(String))
	return function(bytes)
		--: is(bytes, String)
		parts[#parts + 1], size = bytes, size + #bytes
		if size < needed then return {} end
		local text = table.concat(parts)
		local list, at, next_size = whole(text, 1)
		local rest = text:sub(at)
		parts, size, needed = { rest }, #rest, next_size
		return list
	end
end

local function digits(number)
	--: is(number, Number)
	--: returns(String)
	return ("%.17g"):format(number)
end

function M.put_properties(out, properties)
	--: is(out, List(String)); is(properties, List(property.Property))
	--: returns()
	out[#out + 1] = digits(#properties)
	for _, one in ipairs(properties) do
		out[#out + 1], out[#out + 2] = one.discriminator, one.name
		if one.discriminator == "text" then out[#out + 1] = one.text
		elseif one.discriminator == "number" then out[#out + 1] = digits(one.number)
		elseif one.discriminator == "time" then out[#out + 1] = digits(one.unix_seconds)
		else out[#out + 1] = one.is_true and "yes" or "no" end
	end
end

-- Condition names and limits can be missing: "" stands for that, and values have the prefix "=".
local function put_optional(out, value)
	--: is(out, List(String)); is(value, Optional(String))
	--: returns()
	out[#out + 1] = value and "=" .. value or ""
end

local function put_condition(out, one)
	--: is(out, List(String)); is(one, property.Condition)
	--: returns()
	out[#out + 1] = one.discriminator
	if one.discriminator == "not" then return put_condition(out, one.condition) end
	if one.discriminator == "any of" then return M.put_conditions(out, one.conditions) end
	put_optional(out, one.name)
	if one.discriminator == "has" then return end
	if one.discriminator == "text has" then out[#out + 1] = one.text
	elseif one.discriminator == "text is" then out[#out + 1] = one.text
	elseif one.discriminator == "number from to" then
		put_optional(out, one.min_number and digits(one.min_number))
		put_optional(out, one.max_number and digits(one.max_number))
	elseif one.discriminator == "time from before" then
		put_optional(out, one.from_unix_seconds and digits(one.from_unix_seconds))
		put_optional(out, one.before_unix_seconds and digits(one.before_unix_seconds))
	else out[#out + 1] = one.is_true and "yes" or "no" end
end

function M.put_conditions(out, conditions)
	--: is(out, List(String)); is(conditions, List(property.Condition))
	--: returns()
	out[#out + 1] = digits(#conditions)
	for _, one in ipairs(conditions) do put_condition(out, one) end
end

function M.taker(list, from)
	--: is(list, List(String)); is(from, Number)
	--: returns(Taker)
	local at = from - 1
	local function text()
		--: returns(String)
		at = at + 1
		return list[at] or error("something is missing in what was said", 0)
	end
	local function number()
		--: returns(Number)
		return tonumber(text()) or error("no number", 0)
	end
	local function optional()
		--: returns(Optional(String))
		local own = text()
		return own ~= "" and own:sub(2) or nil
	end
	local function properties()
		--: returns(List(property.Property))
		local all = {}
		--: is(all, List(property.Property))
		for i = 1, number() do
			local kind, name = text(), text()
			if kind == "text" then all[i] = { discriminator = "text", name = name, text = text() }
			elseif kind == "number" then all[i] = { discriminator = "number", name = name, number = number() }
			elseif kind == "time" then all[i] = { discriminator = "time", name = name, unix_seconds = number() }
			else all[i] = { discriminator = "yes or no", name = name, is_true = text() == "yes" } end
		end
		return all
	end
	local conditions
	local function condition()
		--: returns(property.Condition)
		local kind = text()
		if kind == "not" then
			local own = { discriminator = "not", condition = condition() } --: is(own, property.Condition)
			return own
		elseif kind == "any of" then
			local own = { discriminator = "any of", conditions = conditions() } --: is(own, property.Condition)
			return own
		end
		local name = optional()
		local own = { discriminator = "has", name = name or "" } --: is(own, property.Condition)
		if kind == "text has" then own = { discriminator = "text has", name = name, text = text() }
		elseif kind == "text is" then own = { discriminator = "text is", name = name, text = text() }
		elseif kind == "number from to" then
			local low, high = tonumber(optional() or ""), tonumber(optional() or "")
			own = { discriminator = "number from to", name = name, min_number = low, max_number = high }
		elseif kind == "time from before" then
			local low, high = tonumber(optional() or ""), tonumber(optional() or "")
			own = { discriminator = "time from before", name = name, from_unix_seconds = low, before_unix_seconds = high }
		elseif kind == "is so" then own = { discriminator = "is so", name = name, is_true = text() == "yes" } end
		return own
	end
	conditions = function()
		local all = {}
		--: is(all, List(property.Condition))
		for i = 1, number() do all[i] = condition() end
		return all
	end
	return { text = text, number = number, properties = properties, conditions = conditions }
end

return M
