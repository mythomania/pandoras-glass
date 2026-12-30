-- Values of net.service_types written as XML, and read from it, by the names that a field's `xml` gives, or else its own.
--
--   xml_values.write(value, type, names, name, space) -> an Element of that name
--   xml_values.read(element, type, names) -> a value. What isn't as described stays as it is: a text where a number should be
--   xml_values.free(element) -> a value without any description: a text if there is nothing but text in it, otherwise a record of its attributes
--     ("@name"), its elements by name (a list if there are several) and its text ("")
local json = require("web.json")
local schema = require("net.schema")
local types = require("net.service_types")
local xml = require("net.xml")

local M = {}

--: local Json = json.Json
--: local Type = types.Type
--: local Element = xml.Element
local NO_NAMES = {}
--: is(NO_NAMES, types.Names)

local function word(value)
	--: is(value, Json)
	--: returns(String)
	if type(value) == "string" then return value end
	if type(value) == "number" then return json.serialize_number(value) end
	if type(value) == "boolean" then return value and "true" or "false" end
	return value.discriminator == "null" and "" or json.serialize(value)
end
M.word = word

-- What "either" and nullable types are at heart, as XML has no null.
local function heart(type_, names)
	--: is(type_, Type)
	--: is(names, types.Names)
	--: returns(Type)
	local own = types.flat(type_, names)
	local either = types.as_either(own)
	if either then
		local real = {}
		--: is(real, List(Type))
		for _, each in ipairs(either.types) do
			local is_null = each.discriminator == "null"
			if not is_null then real[#real + 1] = each end
		end
		local first = real[1]
		if #real == 1 and first then return types.flat(first, names) end
	end
	return own
end

local function name_of(field)
	--: is(field, types.Field)
	--: returns(String)
	local own = field.xml
	return own and own.name or field.name
end

function M.write(value, type_, names, name, space)
	--: is(value, Json)
	--: is(type_, Type)
	--: is(names, types.Names)
	--: is(name, String)
	--: is(space, String)
	--: returns(Element)
	local element = xml.element(name, space)
	local own = heart(type_, names)
	if type(value) ~= "table" or value.discriminator == "null" then
		local said = word(value)
		if said ~= "" then xml.append_text(element, said) end
		return element
	end
	if value.discriminator == "list" then
		local of = own.discriminator == "list" and own.element_type or types.anything("")
		for _, item in ipairs(value.items) do xml.append_element(element, M.write(item, of, names, "member", space)) end
		return element
	end
	local fields, is_known = value.fields, {}
	--: is(is_known, Set(String))
	local record = types.as_record(own)
	if record then
		for _, field in ipairs(record.fields) do
			is_known[field.name] = true
			local item, marks = fields[field.name], field.xml
			local called, inner_space = name_of(field), marks and marks.space or space
			if item ~= nil then
				if marks and marks.is_attribute then element.attributes[marks.space and "{" .. marks.space .. "}" .. called or called] = word(item)
				elseif type(item) == "table" and item.discriminator == "list" then
					local kind = heart(field.data_type, names)
					local of = kind.discriminator == "list" and kind.element_type or types.anything("")
					local into = element
					if not marks or not marks.is_flat then
						into = xml.element(called, inner_space)
						xml.append_element(element, into)
					end
					for _, one in ipairs(item.items) do
						xml.append_element(into, M.write(one, of, names, marks and marks.is_flat and called or marks and marks.item or "member", inner_space))
					end
				elseif called == "" then xml.append_text(element, word(item))
				else xml.append_element(element, M.write(item, field.data_type, names, called, inner_space)) end
			end
		end
	end
	for key, item in pairs(fields) do
		if not is_known[key] then
			if key == "" then xml.append_text(element, word(item))
			elseif key:sub(1, 1) == "@" then element.attributes[key:sub(2)] = word(item)
			else xml.append_element(element, M.write(item, types.anything(""), names, key, space)) end
		end
	end
	return element
end

function M.free(element)
	--: is(element, Element)
	--: returns(Json)
	-- lists: of the names that come more than once.
	local fields, lists, is_plain = {}, {}, true
	--: is(fields, Map(String, Json)); is(lists, Map(String, List(Json)))
	for key, value in pairs(element.attributes) do fields["@" .. key] = value is_plain = false end
	local inner = xml.children(element)
	for _, one in ipairs(inner) do
		is_plain = false
		local value, before, list = M.free(one), fields[one.name], lists[one.name]
		if before == nil then fields[one.name] = value
		elseif list then list[#list + 1] = value
		else
			local both = { before, value } --: is(both, List(Json))
			lists[one.name], fields[one.name] = both, { discriminator = "list", items = both }
		end
	end
	if is_plain then return xml.text(element) end
	if #inner == 0 then
		local text = xml.text(element)
		if text ~= "" then fields[""] = text end
	end
	return { discriminator = "object", fields = fields }
end

local function read_word(text, own)
	--: is(text, String)
	--: is(own, Type)
	--: returns(Json)
	if own.discriminator == "number" then return tonumber(text) or text end
	local is_boolean = own.discriminator == "boolean"
	if is_boolean and (text == "true" or text == "1") then return true end
	if is_boolean and (text == "false" or text == "0") then return false end
	return text
end
M.read_word = read_word

function M.read(element, type_, names)
	--: is(element, Element)
	--: is(type_, Type)
	--: is(names, types.Names)
	--: returns(Json)
	local own = heart(type_, names)
	if own.discriminator == "list" then
		local items = {}
		--: is(items, List(Json))
		for _, one in ipairs(xml.children(element)) do items[#items + 1] = M.read(one, own.element_type, names) end
		return { discriminator = "list", items = items }
	end
	if own.discriminator ~= "record" then
		if own.discriminator == "anything" then return M.free(element) end
		return read_word(xml.text(element), own)
	end
	local fields, is_taken = {}, {}
	--: is(fields, Map(String, Json)); is(is_taken, Set(String))
	for _, field in ipairs(own.fields) do
		local marks, called = field.xml, name_of(field)
		local kind = heart(field.data_type, names)
		local list = types.as_list(kind)
		if marks and marks.is_attribute then
			local said = element.attributes[marks.space and "{" .. marks.space .. "}" .. called or called]
			if said then fields[field.name] = read_word(said, kind) end
		elseif called == "" then fields[field.name] = read_word(xml.text(element), kind)
		else
			local found = xml.children(element, called)
			is_taken[called] = true
			if list then
				local items = {}
				--: is(items, List(Json))
				if marks and marks.is_flat then
					for _, one in ipairs(found) do items[#items + 1] = M.read(one, list.element_type, names) end
				else
					for _, around in ipairs(found) do
						for _, one in ipairs(xml.children(around)) do items[#items + 1] = M.read(one, list.element_type, names) end
					end
				end
				if #found > 0 then fields[field.name] = { discriminator = "list", items = items } end
			elseif found[1] then fields[field.name] = M.read(found[1], field.data_type, names) end
		end
	end
	-- What the description doesn't have isn't lost.
	local rest = xml.element(element.name, element.space)
	for _, one in ipairs(xml.children(element)) do
		if not is_taken[one.name] then xml.append_element(rest, one) end
	end
	local free = M.free(rest)
	for key, value in pairs(schema.fields(free) or fields) do
		if fields[key] == nil then fields[key] = value end
	end
	return { discriminator = "object", fields = fields }
end

return M
