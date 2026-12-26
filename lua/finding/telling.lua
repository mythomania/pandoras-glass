-- How the program and the process that files things (finding.filed) say to each other what is known and what is wanted: lists of texts. A record in the file is one of these, too.
--
--   telling.packed(list) -> all of them as one text. telling.unpacked(text) -> the list
--   telling.reader() -> read(bytes) -> the texts that `packed` was given and that are whole now, however the bytes were cut
--   telling.put_properties(out, properties), telling.put_conditions(out, conditions): behind what is in the list `out`
--   telling.taker(list, from) -> { text(), number(), properties(), conditions() }: what comes next. An error if it isn't there
local property = require("finding.property")

local M = {}

--: Taker = { text = Function({}, { String }), number = Function({}, { Number }), properties = Function({}, { List(property.Property) }), conditions = Function({}, { List(property.Condition) }) }

function M.packed(list)
	--: is(list, List(String))
	local out = {}
	--: is(out, List(String))
	for _, one in ipairs(list) do out[#out + 1], out[#out + 2] = ("%d:"):format(#one), one end
	return table.concat(out)
end
--: is_function(M.packed, { List(String) }, { String })

-- The texts from `at` on, and where the first one begins that isn't whole.
local function whole(text, at)
	--: is(text, String); is(at, Number)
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
--: is_function(whole, { String, Number }, { List(String), Number, Number })

function M.unpacked(text)
	--: is(text, String)
	return (whole(text, 1))
end
--: is_function(M.unpacked, { String }, { List(String) })

function M.reader()
	-- needed: how many bytes it takes at least until something is whole, so that a large one isn't put together again for each piece of it.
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
--: is_function(M.reader, {}, { Function({ String }, { List(String) }) })

local function digits(number)
	--: is(number, Number)
	return ("%.17g"):format(number)
end

function M.put_properties(out, properties)
	--: is(out, List(String)); is(properties, List(property.Property))
	out[#out + 1] = digits(#properties)
	for _, one in ipairs(properties) do
		out[#out + 1], out[#out + 2] = one.is, one.name
		if one.is == "text" then out[#out + 1] = one.text
		elseif one.is == "number" then out[#out + 1] = digits(one.number)
		elseif one.is == "time" then out[#out + 1] = digits(one.unix_seconds)
		else out[#out + 1] = one.is_so and "yes" or "no" end
	end
end
--: is_function(M.put_properties, { List(String), List(property.Property) }, {})

-- The name of a condition can be missing, and so can a limit: "" then, or what is there behind "=".
local function put_optional(out, value)
	--: is(out, List(String)); is(value, Optional(String))
	out[#out + 1] = value and "=" .. value or ""
end
--: is_function(put_optional, { List(String), Optional(String) }, {})

local function put_condition(out, one)
	--: is(out, List(String)); is(one, property.Condition)
	out[#out + 1] = one.is
	if one.is == "not" then return put_condition(out, one.condition) end
	if one.is == "any of" then return M.put_conditions(out, one.conditions) end
	put_optional(out, one.name)
	if one.is == "has" then return end
	if one.is == "text has" then out[#out + 1] = one.text
	elseif one.is == "text is" then out[#out + 1] = one.text
	elseif one.is == "number from to" then
		put_optional(out, one.from and digits(one.from))
		put_optional(out, one.to and digits(one.to))
	elseif one.is == "time from before" then
		put_optional(out, one.from_unix_seconds and digits(one.from_unix_seconds))
		put_optional(out, one.before_unix_seconds and digits(one.before_unix_seconds))
	else out[#out + 1] = one.is_so and "yes" or "no" end
end
--: is_function(put_condition, { List(String), property.Condition }, {})

function M.put_conditions(out, conditions)
	--: is(out, List(String)); is(conditions, List(property.Condition))
	out[#out + 1] = digits(#conditions)
	for _, one in ipairs(conditions) do put_condition(out, one) end
end
--: is_function(M.put_conditions, { List(String), List(property.Condition) }, {})

function M.taker(list, from)
	--: is(list, List(String)); is(from, Number)
	local at = from - 1
	local function text()
		at = at + 1
		return list[at] or error("something is missing in what was said", 0)
	end
	--: is_function(text, {}, { String })
	local function number() return tonumber(text()) or error("no number", 0) end
	--: is_function(number, {}, { Number })
	local function optional()
		local own = text()
		return own ~= "" and own:sub(2) or nil
	end
	--: is_function(optional, {}, { Optional(String) })
	local function properties()
		local all = {}
		--: is(all, List(property.Property))
		for i = 1, number() do
			local kind, name = text(), text()
			if kind == "text" then all[i] = { is = "text", name = name, text = text() }
			elseif kind == "number" then all[i] = { is = "number", name = name, number = number() }
			elseif kind == "time" then all[i] = { is = "time", name = name, unix_seconds = number() }
			else all[i] = { is = "yes or no", name = name, is_so = text() == "yes" } end
		end
		return all
	end
	--: is_function(properties, {}, { List(property.Property) })
	local conditions
	local function condition()
		local kind = text()
		if kind == "not" then
			local own = { is = "not", condition = condition() } --: is(own, property.Condition)
			return own
		elseif kind == "any of" then
			local own = { is = "any of", conditions = conditions() } --: is(own, property.Condition)
			return own
		end
		local name = optional()
		local own = { is = "has", name = name or "" } --: is(own, property.Condition)
		if kind == "text has" then own = { is = "text has", name = name, text = text() }
		elseif kind == "text is" then own = { is = "text is", name = name, text = text() }
		elseif kind == "number from to" then
			local low, high = tonumber(optional() or ""), tonumber(optional() or "")
			own = { is = "number from to", name = name, from = low, to = high }
		elseif kind == "time from before" then
			local low, high = tonumber(optional() or ""), tonumber(optional() or "")
			own = { is = "time from before", name = name, from_unix_seconds = low, before_unix_seconds = high }
		elseif kind == "is so" then own = { is = "is so", name = name, is_so = text() == "yes" } end
		return own
	end
	--: is_function(condition, {}, { property.Condition })
	conditions = function()
		local all = {}
		--: is(all, List(property.Condition))
		for i = 1, number() do all[i] = condition() end
		return all
	end
	return { text = text, number = number, properties = properties, conditions = conditions }
end
--: is_function(M.taker, { List(String), Number }, { Taker })

return M
