-- The protocol between the program and the indexing process (search.index_file): lists of texts. Records in the index file use the same format.
--
--   telling.packed(list) -> the list as one text. telling.unpacked(text) -> the list
--   telling.reader() -> read(bytes) -> the packed texts that are now complete, regardless of how the bytes were split
--   telling.put_properties(out, properties), telling.put_conditions(out, conditions): append to the list `out`
--   telling.taker(list, from) -> { text(), number(), properties(), conditions() }: read the next value. Throws an error if it's missing
local property = require("search.property")

local M = {}

--: MessageReader = { read_next_text = Function({}, { String }), read_next_number = Function({}, { Number }), read_next_properties = Function({}, { List(property.Property) }), read_next_conditions = Function({}, { List(property.Condition) }) }

function M.encode_texts(texts)
	--: is(texts, List(String))
	--: returns(String)
	local parts = {}
	--: is(parts, List(String))
	for _, text in ipairs(texts) do parts[#parts + 1], parts[#parts + 2] = ("%d:"):format(#text), text end
	return table.concat(parts)
end

-- The complete texts from `at` on, and the position of the first incomplete one.
local function decode_complete_texts(text, position)
	--: is(text, String); is(position, Number)
	--: returns(List(String), Number, Number)
	local texts = {}
	--: is(texts, List(String))
	while true do
		local size_text, content_position = text:match("^(%d+):()", position)
		local size, start_position = tonumber(size_text), tonumber(content_position)
		if not size or not start_position then return texts, position, 0 end
		if start_position + size - 1 > #text then return texts, position, start_position + size - position end
		texts[#texts + 1] = text:sub(start_position, start_position + size - 1)
		position = start_position + size
	end
end

function M.decode_texts(text)
	--: is(text, String)
	--: returns(List(String))
	return (decode_complete_texts(text, 1))
end

function M.create_decoder()
	--: returns(Function({ String }, { List(String) }))
	-- needed: the minimum number of bytes until something is complete, so that a large text isn't concatenated again for each chunk.
	local parts, size, min_bytes = {}, 0, 0
	--: is(parts, List(String))
	return function(bytes)
		--: is(bytes, String)
		parts[#parts + 1], size = bytes, size + #bytes
		if size < min_bytes then return {} end
		local text = table.concat(parts)
		local texts, position, next_size = decode_complete_texts(text, 1)
		local remaining_text = text:sub(position)
		parts, size, min_bytes = { remaining_text }, #remaining_text, next_size
		return texts
	end
end

local function text_from_number(number)
	--: is(number, Number)
	--: returns(String)
	return ("%.17g"):format(number)
end

function M.append_properties(texts, properties)
	--: is(texts, List(String)); is(properties, List(property.Property))
	--: returns()
	texts[#texts + 1] = text_from_number(#properties)
	for _, item_property in ipairs(properties) do
		texts[#texts + 1], texts[#texts + 2] = item_property.discriminator, item_property.name
		if item_property.discriminator == "text" then texts[#texts + 1] = item_property.text
		elseif item_property.discriminator == "number" then texts[#texts + 1] = text_from_number(item_property.number)
		elseif item_property.discriminator == "time" then texts[#texts + 1] = text_from_number(item_property.unix_seconds)
		else texts[#texts + 1] = item_property.is_true and "yes" or "no" end
	end
end

-- Condition names and limits can be missing: "" stands for that, and values have the prefix "=".
local function append_optional(texts, value)
	--: is(texts, List(String)); is(value, Optional(String))
	--: returns()
	texts[#texts + 1] = value and "=" .. value or ""
end

local function append_condition(texts, condition)
	--: is(texts, List(String)); is(condition, property.Condition)
	--: returns()
	texts[#texts + 1] = condition.discriminator
	if condition.discriminator == "not" then return append_condition(texts, condition.condition) end
	if condition.discriminator == "any of" then return M.append_conditions(texts, condition.conditions) end
	append_optional(texts, condition.name)
	if condition.discriminator == "has" then return end
	if condition.discriminator == "text has" then texts[#texts + 1] = condition.text
	elseif condition.discriminator == "text is" then texts[#texts + 1] = condition.text
	elseif condition.discriminator == "number from to" then
		append_optional(texts, condition.min_number and text_from_number(condition.min_number))
		append_optional(texts, condition.max_number and text_from_number(condition.max_number))
	elseif condition.discriminator == "time from before" then
		append_optional(texts, condition.from_unix_seconds and text_from_number(condition.from_unix_seconds))
		append_optional(texts, condition.before_unix_seconds and text_from_number(condition.before_unix_seconds))
	else texts[#texts + 1] = condition.is_true and "yes" or "no" end
end

function M.append_conditions(texts, conditions)
	--: is(texts, List(String)); is(conditions, List(property.Condition))
	--: returns()
	texts[#texts + 1] = text_from_number(#conditions)
	for _, condition in ipairs(conditions) do append_condition(texts, condition) end
end

function M.create_reader(texts, start_index)
	--: is(texts, List(String)); is(start_index, Number)
	--: returns(MessageReader)
	local index = start_index - 1
	local function read_text()
		--: returns(String)
		index = index + 1
		return texts[index] or error("something is missing in what was said", 0)
	end
	local function read_number()
		--: returns(Number)
		return tonumber(read_text()) or error("no number", 0)
	end
	local function read_optional_text()
		--: returns(Optional(String))
		local encoded_value = read_text()
		return encoded_value ~= "" and encoded_value:sub(2) or nil
	end
	local function read_properties()
		--: returns(List(property.Property))
		local decoded_properties = {}
		--: is(decoded_properties, List(property.Property))
		for i = 1, read_number() do
			local discriminator, name = read_text(), read_text()
			if discriminator == "text" then decoded_properties[i] = { discriminator = "text", name = name, text = read_text() }
			elseif discriminator == "number" then decoded_properties[i] = { discriminator = "number", name = name, number = read_number() }
			elseif discriminator == "time" then decoded_properties[i] = { discriminator = "time", name = name, unix_seconds = read_number() }
			else decoded_properties[i] = { discriminator = "yes or no", name = name, is_true = read_text() == "yes" } end
		end
		return decoded_properties
	end
	local read_conditions
	local function read_condition()
		--: returns(property.Condition)
		local discriminator = read_text()
		if discriminator == "not" then
			local decoded_condition = { discriminator = "not", condition = read_condition() } --: is(decoded_condition, property.Condition)
			return decoded_condition
		elseif discriminator == "any of" then
			local decoded_condition = { discriminator = "any of", conditions = read_conditions() } --: is(decoded_condition, property.Condition)
			return decoded_condition
		end
		local name = read_optional_text()
		local decoded_condition = { discriminator = "has", name = name or "" } --: is(decoded_condition, property.Condition)
		if discriminator == "text has" then decoded_condition = { discriminator = "text has", name = name, text = read_text() }
		elseif discriminator == "text is" then decoded_condition = { discriminator = "text is", name = name, text = read_text() }
		elseif discriminator == "number from to" then
			local min_number, max_number = tonumber(read_optional_text() or ""), tonumber(read_optional_text() or "")
			decoded_condition = { discriminator = "number from to", name = name, min_number = min_number, max_number = max_number }
		elseif discriminator == "time from before" then
			local from_unix_seconds, before_unix_seconds = tonumber(read_optional_text() or ""), tonumber(read_optional_text() or "")
			decoded_condition = { discriminator = "time from before", name = name, from_unix_seconds = from_unix_seconds, before_unix_seconds = before_unix_seconds }
		elseif discriminator == "is so" then decoded_condition = { discriminator = "is so", name = name, is_true = read_text() == "yes" } end
		return decoded_condition
	end
	read_conditions = function()
		local decoded_conditions = {}
		--: is(decoded_conditions, List(property.Condition))
		for i = 1, read_number() do decoded_conditions[i] = read_condition() end
		return decoded_conditions
	end
	return { read_next_text = read_text, read_next_number = read_number, read_next_properties = read_properties, read_next_conditions = read_conditions }
end

return M
