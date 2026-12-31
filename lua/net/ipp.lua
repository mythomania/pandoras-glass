-- A client for printers and CUPS over the Internet Printing Protocol (RFC 8010 and RFC 8011). The names and types of the attributes, the
-- operations and the status codes come from IANA's registry, extracted to data/net/ipp.txt. What a particular printer supports is asked
-- from the printer.
--
-- An operation takes its attributes as arguments; the attributes of a job are in "job-attributes", and the data to print is in "document".
-- The result has { status, message } and a list for each group of attributes in the response, such as "job-attributes" and
-- "printer-attributes".
--
-- The registry doesn't say which attributes an operation requires, only the text of RFC 8011 does. The printer rejects a request that lacks
-- one.
local http = require("net.http")
local results = require("results")
local json = require("web.json")
local ssh_packets = require("net.ssh_packets")
local routes = require("net.routes")
local schema = require("net.json_schema")
local services = require("net.service")
local streams = require("net.streams")
local types = require("net.service_types")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: local Type = types.DataType
-- One of the syntaxes that an attribute allows, such as "integer" with its limits or "keyword".
--: AttributeSyntax = { name = String, lower_bound = Optional(Number), upper_bound = Optional(Number) }
--: IppAttribute = { is_set = Boolean, syntaxes = List(AttributeSyntax), members = Map(String, IppAttribute) }
--: AttributeByName = Map(String, IppAttribute)
--: IppRegistry = { attributes_by_collection = Map(String, AttributeByName), keyword_by_number = Map(String, Map(Number, String)), tag_by_syntax = Map(String, Number), group_by_tag = Map(Number, String), keyword_by_status = Map(Number, String) }
-- path: "/ipp/print" for most printers. printer_uri: The printer's own address, such as "ipp://host/ipp/print". user_name: The name shown
-- in the printer's list of jobs, or nil.
--: IppOptions = { path = String, printer_uri = String, user_name = Optional(String) }
--: IppConnectCallback = Function({ Optional(services.Connection), Optional(String) }, {})

local NO_FIELDS, NULL_VALUE = {}, { discriminator = "null" }
--: is(NO_FIELDS, Fields); is(NULL_VALUE, Json)
local TEXT_TYPE = { discriminator = "text" }
--: is(TEXT_TYPE, Type)

-- Parses a syntax such as "1setOf (type2 keyword | name(MAX))".
local function parse_syntax(syntax)
	--: is(syntax, String)
	--: returns(IppAttribute)
	local syntaxes, attribute = {}, nil
	--: is(syntaxes, List(AttributeSyntax))
	for alternative in (syntax:gsub("1setOf", ""):gsub("type%d", "") .. "|"):gmatch("(.-)|") do
		local name, min_text, max_text = alternative:match("([%a-]+)%((%-?%w+):(%w+)%)")
		if not name then name, max_text = alternative:match("([%a-]+)%((%-?%w+)%)") end
		if not name then name = alternative:match("%a[%a-]+") end
		if name then syntaxes[#syntaxes + 1] = { name = name, lower_bound = tonumber(min_text or ""), upper_bound = tonumber(max_text or "") } end
	end
	attribute = { is_set = syntax:find("1setOf", 1, true) ~= nil, syntaxes = syntaxes, members = {} }
	--: is(attribute, IppAttribute)
	return attribute
end

function M.parse_registry(text)
	--: is(text, String)
	--: returns(IppRegistry)
	local registry = { attributes_by_collection = {}, keyword_by_number = {}, tag_by_syntax = {}, group_by_tag = {}, keyword_by_status = {} }
	--: is(registry, IppRegistry)
	-- Attributes that have the same members as another attribute.
	local attributes_with_shared_members = {}
	--: is(attributes_with_shared_members, List({ IppAttribute, String, String }))
	for line in text:gmatch("[^\n]+") do
		local parts = {}
		--: is(parts, List(String))
		for column in (line .. "\t"):gmatch("(.-)\t") do parts[#parts + 1] = column end
		local entry_kind, column_2, column_3, column_4, column_5 = parts[1], parts[2] or "", parts[3] or "", parts[4] or "", parts[5]
		if entry_kind == "attribute" and column_5 then
			local group = registry.attributes_by_collection[column_2] or {}
			local attribute = parse_syntax(column_5)
			if column_4 == "-" then group[column_3] = group[column_3] or attribute
			elseif column_4 == "=" then
				local collection_attribute = group[column_3]
				if collection_attribute then attributes_with_shared_members[#attributes_with_shared_members + 1] = { collection_attribute, column_2, column_5 } end
			else
				local collection_attribute, member, inner = group[column_3], column_4:match("^([^/]*)/?(.*)$")
				if collection_attribute and inner and inner ~= "" then collection_attribute = collection_attribute.members[member or ""] end
				if collection_attribute then collection_attribute.members[inner ~= "" and inner or column_4] = attribute end
			end
			registry.attributes_by_collection[column_2] = group
		elseif entry_kind == "enum" then
			local keyword_by_number = registry.keyword_by_number[column_2] or {}
			local number = tonumber(column_3:match("^(%w+)%f[^%w-]") or "")
			if number and not column_4:find(" ", 1, true) then keyword_by_number[number] = column_4 end
			registry.keyword_by_number[column_2] = keyword_by_number
		elseif entry_kind == "group" then registry.group_by_tag[tonumber(column_2) or 0] = (column_3:gsub("%-tag$", ""))
		elseif entry_kind == "syntax" then registry.tag_by_syntax[column_3:match("^%S+") or column_3] = tonumber(column_2) or 0
		elseif entry_kind == "status" then
			-- Other entries are ranges of status codes.
			local number = tonumber(column_2)
			if number then registry.keyword_by_status[number] = column_3 end
		end
	end
	for _, shared in ipairs(attributes_with_shared_members) do
		local attribute, attribute_name = shared[1], shared[3]
		-- If the attribute isn't in the same collection, it is in one of the collections for jobs.
		local source_attribute = (registry.attributes_by_collection[shared[2]] or {})[attribute_name] or (registry.attributes_by_collection["Job Template"] or {})[attribute_name] or (registry.attributes_by_collection.Operation or {})[attribute_name]
		if source_attribute then for name, member in pairs(source_attribute.members) do attribute.members[name] = attribute.members[name] or member end end
	end
	return registry
end

-- Finds the enum of an attribute. "finishings-supported" has the numbers of "finishings".
local function find_enum(registry, name)
	--: is(registry, IppRegistry)
	--: is(name, String)
	--: returns(Optional(Map(Number, String)))
	return registry.keyword_by_number[name] or registry.keyword_by_number[(name:gsub("%-supported$", ""):gsub("%-default$", ""):gsub("%-ready$", ""):gsub("%-actual$", ""))]
		or registry.keyword_by_number[(name:gsub("%-default$", ""):gsub("%-ready$", "")) .. "-supported"]
end

-- The names of the tags whose name differs from that of the syntax (RFC 8010, section 3.9).
local TAG_NAME_BY_SYNTAX = { text = "textWithoutLanguage", name = "nameWithoutLanguage", octetString = "octetString", collection = "begCollection" }
--: is(TAG_NAME_BY_SYNTAX, Map(String, String))
local TEXT_SYNTAXES = { text = true, name = true, keyword = true, uri = true, uriScheme = true, charset = true, naturalLanguage = true, mimeMediaType = true, textWithLanguage = true, nameWithLanguage = true }
--: is(TEXT_SYNTAXES, Set(String))

local function type_from_attribute(registry, name, attribute)
	--: is(registry, IppRegistry)
	--: is(name, String)
	--: is(attribute, IppAttribute)
	--: returns(Type)
	local alternatives = {}
	--: is(alternatives, List(Type))
	local function create_integer_type(syntax)
		--: is(syntax, AttributeSyntax)
		--: returns(Type)
		return { discriminator = "number", is_integer = true, min_value = syntax.lower_bound, max_value = syntax.upper_bound }
	end
	local has_text_type = false
	for _, value_syntax in ipairs(attribute.syntaxes) do
		local syntax_name = value_syntax.name
		if TEXT_SYNTAXES[syntax_name] then
			if not has_text_type then alternatives[#alternatives + 1] = TEXT_TYPE end
			has_text_type = true
		elseif syntax_name == "integer" then alternatives[#alternatives + 1] = create_integer_type(value_syntax)
		elseif syntax_name == "boolean" then alternatives[#alternatives + 1] = { discriminator = "boolean" }
		elseif syntax_name == "enum" then
			local choices = {}
			--: is(choices, List(String))
			for _, keyword in pairs(find_enum(registry, name) or {}) do choices[#choices + 1] = keyword end
			table.sort(choices)
			if #choices > 0 then alternatives[#alternatives + 1] = { discriminator = "text", choices = choices } end
			-- A printer can have additional values.
			alternatives[#alternatives + 1] = { discriminator = "number", is_integer = true }
		elseif syntax_name == "rangeOfInteger" then alternatives[#alternatives + 1] = { discriminator = "record", fields = { { name = "from", data_type = create_integer_type(value_syntax), is_required = true }, { name = "to", data_type = create_integer_type(value_syntax), is_required = true } }, additional_fields_type = nil }
		elseif syntax_name == "resolution" then
			local number = { discriminator = "number", is_integer = true }
			--: is(number, Type)
			alternatives[#alternatives + 1] = { discriminator = "record", fields = { { name = "x", data_type = number, is_required = true }, { name = "y", data_type = number, is_required = true }, { name = "per", data_type = { discriminator = "text", choices = { "inch", "cm" } }, is_required = true } }, additional_fields_type = nil }
		elseif syntax_name == "dateTime" then alternatives[#alternatives + 1] = { discriminator = "text", format = "date-time" }
		elseif syntax_name == "octetString" then alternatives[#alternatives + 1] = { discriminator = "bytes" }
		elseif syntax_name == "collection" then
			local fields = {}
			--: is(fields, List(types.Field))
			for member, member_attribute in pairs(attribute.members) do fields[#fields + 1] = { name = member, data_type = type_from_attribute(registry, member, member_attribute), is_required = false } end
			table.sort(fields, function(x, y) return x.name < y.name end)
			alternatives[#alternatives + 1] = { discriminator = "record", fields = fields, additional_fields_type = types.create_any_type("a printer can have more") }
		elseif syntax_name == "no-value" or syntax_name == "unknown" then alternatives[#alternatives + 1] = { discriminator = "null" }
		else alternatives[#alternatives + 1] = types.create_any_type("a syntax that isn't known: " .. syntax_name) end
	end
	local any_of_type = { discriminator = "any_of", member_types = alternatives }
	--: is(any_of_type, Type)
	local value_type = #alternatives > 1 and any_of_type or alternatives[1] or types.create_any_type("no syntax")
	if attribute.is_set then return { discriminator = "list", element_type = value_type } end
	return value_type
end

-- Encoding (RFC 8010, section 3).
local function encode_with_length(text)
	--: is(text, String)
	--: returns(String)
	return ssh_packets.encode_integer(#text, 2) .. text
end
local function encode_signed_integer(value)
	--: is(value, Number)
	return ssh_packets.encode_integer(value % 2 ^ 32, 4)
end
local encode_attribute
-- Encodes the value in the first syntax that fits. Returns the tag, the bytes of the value and, for a collection, the bytes of its members.
-- The tag is nil if no syntax fits.
local function encode_value(registry, name, attribute, value)
	--: is(registry, IppRegistry)
	--: is(name, String)
	--: is(attribute, Optional(IppAttribute))
	--: is(value, Json)
	--: returns(Optional(Number), String, String)
	local function get_tag(syntax_name)
		--: is(syntax_name, String)
		--: returns(Number)
		return registry.tag_by_syntax[TAG_NAME_BY_SYNTAX[syntax_name] or syntax_name] or 0
	end
	local syntaxes = attribute and attribute.syntaxes or {}
	if #syntaxes == 0 then
		local default_syntax = type(value) == "number" and "integer" or type(value) == "boolean" and "boolean" or type(value) == "string" and "keyword" or "collection"
		syntaxes = { { name = default_syntax, least = nil, most = nil } }
	end
	local record_fields, is_null = schema.fields_from_json(value), type(value) == "table" and value.discriminator == "null"
	for _, value_syntax in ipairs(syntaxes) do
		local syntax_name = value_syntax.name
		if is_null then
			if syntax_name == "no-value" or syntax_name == "unknown" then return get_tag(syntax_name), "", "" end
		elseif syntax_name == "integer" and type(value) == "number" then return get_tag(syntax_name), encode_signed_integer(value), ""
		elseif syntax_name == "boolean" and type(value) == "boolean" then return get_tag(syntax_name), value and "\1" or "\0", ""
		elseif syntax_name == "enum" and type(value) == "number" then return get_tag(syntax_name), encode_signed_integer(value), ""
		elseif syntax_name == "enum" and type(value) == "string" then
			for number, keyword in pairs(find_enum(registry, name) or {}) do if keyword == value then return get_tag(syntax_name), encode_signed_integer(number), "" end end
		-- Keywords consist of lowercase letters. If names are allowed as well, any other text is a name.
		elseif syntax_name == "keyword" and type(value) == "string" and (#syntaxes == 1 or not value:find("[^%l%d._-]")) then return get_tag(syntax_name), value, ""
		elseif syntax_name ~= "keyword" and (TEXT_SYNTAXES[syntax_name] or syntax_name == "octetString") and type(value) == "string" then return get_tag(syntax_name), value, ""
		elseif syntax_name == "rangeOfInteger" and record_fields then
			local from, to = record_fields.from, record_fields.to
			if type(from) == "number" and type(to) == "number" then return get_tag(syntax_name), encode_signed_integer(from) .. encode_signed_integer(to), "" end
		elseif syntax_name == "resolution" and record_fields then
			local x, y = record_fields.x, record_fields.y
			if type(x) == "number" and type(y) == "number" then return get_tag(syntax_name), encode_signed_integer(x) .. encode_signed_integer(y) .. (record_fields.per == "cm" and "\4" or "\3"), "" end
		elseif syntax_name == "collection" and record_fields then
			local encoded_members = {}
			--: is(encoded_members, List(String))
			for _, member in ipairs(schema.list_sorted_names(record_fields)) do
				local member_attribute, member_value = attribute and attribute.members[member], record_fields[member]
				if member_value ~= nil then encoded_members[#encoded_members + 1] = encode_attribute(registry, member, member_attribute, member_value, true) end
			end
			return get_tag(syntax_name), "", table.concat(encoded_members) .. string.char(get_tag("endCollection")) .. "\0\0\0\0"
		elseif syntax_name == "dateTime" and type(value) == "string" then
			local year, month, day, hour, minute, second, zone = value:match("^(%d+)-(%d+)-(%d+)T(%d+):(%d+):(%d+)[%.%d]*(.*)$")
			if year then
				local sign, zone_hour, zone_minute = (zone or ""):match("^([+-])(%d%d):?(%d%d)$")
				local bytes = ssh_packets.encode_integer(tonumber(year) or 0, 2) .. string.char(tonumber(month) or 1, tonumber(day) or 1, tonumber(hour) or 0, tonumber(minute) or 0, tonumber(second) or 0, 0)
				return get_tag(syntax_name), bytes .. (sign or "+") .. string.char(tonumber(zone_hour) or 0, tonumber(zone_minute) or 0), ""
			end
		end
	end
	return nil, "", ""
end

function encode_attribute(registry, name, attribute, value, is_member)
	--: is(registry, IppRegistry)
	--: is(name, String)
	--: is(attribute, Optional(IppAttribute))
	--: is(value, Json)
	--: is(is_member, Boolean)
	--: returns(String)
	local items = schema.items_from_json(value) or { value }
	local parts = {}
	--: is(parts, List(String))
	-- The name of a member is a value of its own (section 3.1.7).
	if is_member then parts[1] = string.char(registry.tag_by_syntax.memberAttrName or 0x4A) .. "\0\0" .. encode_with_length(name) end
	for i, item in ipairs(items) do
		local tag, bytes, collection_bytes = encode_value(registry, name, attribute, item)
		if not tag then error(name .. ": this value can't be written", 0) end
		parts[#parts + 1] = string.char(tag) .. encode_with_length(i == 1 and not is_member and name or "") .. encode_with_length(bytes) .. collection_bytes
	end
	return table.concat(parts)
end

-- Decoding. The tag of each value determines its type.
--: IppReader = { text = String, position = Number, registry = IppRegistry }
local function read_value(reader, tag, name, length, attribute)
	--: is(reader, IppReader)
	--: is(tag, Number)
	--: is(name, String)
	--: is(length, Number)
	--: is(attribute, Optional(IppAttribute))
	--: returns(Json)
	local text, start, tag_by_syntax = reader.text, reader.position, reader.registry.tag_by_syntax
	local bytes = text:sub(start, start + length - 1)
	reader.position = start + length
	local function read_signed_integer(byte_position)
		--: is(byte_position, Number)
		--: returns(Number)
		local unsigned_value = ssh_packets.decode_integer(bytes, byte_position, 4) or 0
		return unsigned_value >= 2 ^ 31 and unsigned_value - 2 ^ 32 or unsigned_value
	end
	if tag == tag_by_syntax.integer then return read_signed_integer(1)
	elseif tag == tag_by_syntax.enum then
		local keyword_by_number = find_enum(reader.registry, name)
		return keyword_by_number and keyword_by_number[read_signed_integer(1)] or read_signed_integer(1)
	elseif tag == tag_by_syntax.boolean then return bytes == "\1"
	elseif tag == tag_by_syntax.rangeOfInteger then return { discriminator = "object", fields = { from = read_signed_integer(1), to = read_signed_integer(5) } }
	elseif tag == tag_by_syntax.resolution then return { discriminator = "object", fields = { x = read_signed_integer(1), y = read_signed_integer(5), per = bytes:byte(9) == 4 and "cm" or "inch" } }
	elseif tag == tag_by_syntax.dateTime and #bytes >= 11 then
		local function format_two_digits(i)
			--: is(i, Number)
			--: returns(String)
			return ("%02d"):format(bytes:byte(i) or 0)
		end
		return ("%04d"):format(ssh_packets.decode_integer(bytes, 1, 2) or 0) .. "-" .. format_two_digits(3) .. "-" .. format_two_digits(4) .. "T" .. format_two_digits(5) .. ":" .. format_two_digits(6) .. ":" .. format_two_digits(7) .. bytes:sub(9, 9) .. format_two_digits(10) .. ":" .. format_two_digits(11)
	elseif tag == tag_by_syntax.textWithLanguage or tag == tag_by_syntax.nameWithLanguage then
		local language_length = ssh_packets.decode_integer(bytes, 1, 2) or 0
		return bytes:sub(5 + language_length)
	elseif tag == tag_by_syntax.begCollection then
		-- items_by_member: The items of the members that have several values.
		local fields, items_by_member, member_name = {}, {}, nil
		--: is(fields, Fields); is(items_by_member, Map(String, List(Json))); is(member_name, Optional(String))
		while reader.position + 4 <= #text do
			local member_tag = text:byte(reader.position) or 0
			local name_length = ssh_packets.decode_integer(text, reader.position + 1, 2) or 0
			local value_length = ssh_packets.decode_integer(text, reader.position + 3 + name_length, 2) or 0
			reader.position = reader.position + 5 + name_length
			if member_tag == tag_by_syntax.endCollection then
				reader.position = reader.position + value_length
				break
			end
			if member_tag == tag_by_syntax.memberAttrName then
				member_name = text:sub(reader.position, reader.position + value_length - 1)
				reader.position = reader.position + value_length
			else
				local member_key = member_name or "?"
				local member_attribute = attribute and attribute.members[member_key]
				local value, earlier_value = read_value(reader, member_tag, member_key, value_length, member_attribute), fields[member_key]
				local items = items_by_member[member_key]
				if items then items[#items + 1] = value
				elseif earlier_value ~= nil or member_attribute and member_attribute.is_set then
					local new_items = earlier_value ~= nil and { earlier_value, value } or { value } --: is(new_items, List(Json))
					items_by_member[member_key], fields[member_key] = new_items, { discriminator = "list", items = new_items }
				else fields[member_key] = value end
			end
		end
		return { discriminator = "object", fields = fields }
	elseif tag < 0x20 then return NULL_VALUE end
	return bytes
end

-- The collections of the registry that describe the attributes of each group.
local COLLECTIONS_BY_GROUP = { ["operation-attributes"] = { "Operation" }, ["job-attributes"] = { "Job Status", "Job Template", "Job Description" }, ["printer-attributes"] = { "Printer Description", "Printer Status", "Job Template" },
	["subscription-attributes"] = { "Subscription Template", "Subscription Status" }, ["event-notification-attributes"] = { "Event Notifications", "Subscription Status" }, ["document-attributes"] = { "Document Status", "Document Template" },
	["resource-attributes"] = { "Resource Status", "Resource Description" }, ["system-attributes"] = { "System Status", "System Description" } }
--: is(COLLECTIONS_BY_GROUP, Map(String, List(String)))
local function find_attribute(registry, group, name)
	--: is(registry, IppRegistry)
	--: is(group, String)
	--: is(name, String)
	--: returns(Optional(IppAttribute))
	for _, collection in ipairs(COLLECTIONS_BY_GROUP[group] or {}) do
		local attribute = (registry.attributes_by_collection[collection] or {})[name]
		if attribute then return attribute end
	end
	return nil
end

-- Returns the status code and, for each group, a list of records. Returns nil if the text isn't a valid response.
function M.parse_response(registry, text)
	--: is(registry, IppRegistry)
	--: is(text, String)
	--: returns(Optional(Number), Optional(Map(String, List(Json))))
	local status = ssh_packets.decode_integer(text, 3, 2)
	if not status or #text < 9 then return nil end
	local self = { text = text, position = 9, registry = registry }
	--: is(self, IppReader)
	local groups = {}
	--: is(groups, Map(String, List(Fields)))
	-- items_by_name: The items of those attributes in current_fields that have several values.
	local group, current_fields, last_name, items_by_name = "", nil, "", {}
	--: is(current_fields, Optional(Fields)); is(items_by_name, Map(String, List(Json)))
	while self.position <= #text do
		local tag = text:byte(self.position) or 3
		if tag == 3 then break end
		if tag < 0x10 then
			group = registry.group_by_tag[tag] or "unknown"
			local list = groups[group] or {}
			list[#list + 1] = {}
			groups[group], current_fields, items_by_name = list, list[#list], {}
			self.position = self.position + 1
		else
			local name_length = ssh_packets.decode_integer(text, self.position + 1, 2)
			local value_length = name_length and ssh_packets.decode_integer(text, self.position + 3 + name_length, 2)
			if not name_length or not value_length or self.position + 4 + name_length + value_length > #text then return nil end
			local name = text:sub(self.position + 3, self.position + 2 + name_length)
			self.position = self.position + 5 + name_length
			local is_additional_value = name == ""
			if is_additional_value then name = last_name end
			last_name = name
			local attribute = find_attribute(registry, group, name)
			local value = read_value(self, tag, name, value_length, attribute)
			if current_fields then
				local earlier_value = current_fields[name]
				local items = is_additional_value and items_by_name[name]
				if items then items[#items + 1] = value
				elseif is_additional_value and earlier_value ~= nil or attribute and attribute.is_set and tag >= 0x20 then
					local new_items = is_additional_value and earlier_value ~= nil and { earlier_value, value } or { value } --: is(new_items, List(Json))
					items_by_name[name], current_fields[name] = new_items, { discriminator = "list", items = new_items }
				else items_by_name[name], current_fields[name] = nil, value end
			end
		end
	end
	local values_by_group = {} --: is(values_by_group, Map(String, List(Json)))
	for name, list in pairs(groups) do
		local group_values = {} --: is(group_values, List(Json))
		for i, fields in ipairs(list) do group_values[i] = { discriminator = "object", fields = fields } end
		values_by_group[name] = group_values
	end
	return status, values_by_group
end

-- What RFC 8011, section 4, and its extensions say about individual operations.
local DOCUMENT_OPERATIONS = { ["Print-Job"] = true, ["Send-Document"] = true, ["Validate-Job"] = false }
--: is(DOCUMENT_OPERATIONS, Map(String, Boolean))
local JOB_ATTRIBUTE_OPERATIONS = { ["Print-Job"] = true, ["Print-URI"] = true, ["Validate-Job"] = true, ["Create-Job"] = true, ["Set-Job-Attributes"] = true }
--: is(JOB_ATTRIBUTE_OPERATIONS, Set(String))
local SUBSCRIPTION_OPERATIONS = { ["Create-Printer-Subscriptions"] = true, ["Create-Job-Subscriptions"] = true, ["Create-Job"] = true, ["Print-Job"] = true }
--: is(SUBSCRIPTION_OPERATIONS, Set(String))

-- Returns the service and the number of each operation. printer_attributes: What the printer supports, or nil for everything in the
-- registry.
local function service_from_registry(registry, printer_attributes)
	--: is(registry, IppRegistry)
	--: is(printer_attributes, Optional(Fields))
	--: returns(services.Service, Map(String, Number))
	local printer_fields = printer_attributes or NO_FIELDS
	local function create_group_type(group, is_narrowed)
		--: is(group, String)
		--: is(is_narrowed, Boolean)
		--: returns(types.RecordDataType)
		local fields = {}
		--: is(fields, List(types.Field))
		for name, attribute in pairs(registry.attributes_by_collection[group] or {}) do
			local attribute_type = type_from_attribute(registry, name, attribute)
			local supported_values = printer_fields[name .. "-supported"]
			if not is_narrowed or not printer_attributes or supported_values ~= nil then
				-- A job attribute only allows what the printer's "-supported" attribute lists, if that is a list of keywords or a range.
				local supported_texts, supported_range = {}, is_narrowed and schema.items_from_json(supported_values) and nil or schema.fields_from_json(supported_values)
				--: is(supported_texts, List(String))
				for _, supported_value in ipairs(is_narrowed and schema.items_from_json(supported_values) or {}) do if type(supported_value) == "string" then supported_texts[#supported_texts + 1] = supported_value end end
				local narrowed_type = nil
				--: is(narrowed_type, Optional(Type))
				local from, to = (supported_range or NO_FIELDS).from, (supported_range or NO_FIELDS).to
				if #supported_texts > 0 and attribute.syntaxes[1] and (attribute.syntaxes[1].name == "keyword" or attribute.syntaxes[1].name == "enum") then narrowed_type = { discriminator = "text", choices = supported_texts }
				elseif is_narrowed and type(from) == "number" and type(to) == "number" then narrowed_type = { discriminator = "number", is_integer = true, min_value = from, max_value = to } end
				local is_narrowed_set = narrowed_type and attribute.is_set
				local list_type = { discriminator = "list", element_type = narrowed_type or attribute_type }
				--: is(list_type, Type)
				fields[#fields + 1] = { name = name, data_type = is_narrowed_set and list_type or narrowed_type or attribute_type, is_required = false, default_value = is_narrowed and printer_fields[name .. "-default"] or nil }
			end
		end
		table.sort(fields, function(a, b) return a.name < b.name end)
		return { discriminator = "record", fields = fields, additional_fields_type = types.create_any_type("a printer can have more") }
	end
	local named_types, operation_ids, operations = {}, {}, {}
	--: is(named_types, types.NamedTypes); is(operation_ids, Map(String, Number)); is(operations, List(services.Operation))
	named_types["Job"] = create_group_type("Job Template", true)
	named_types["Subscription"] = create_group_type("Subscription Template", false)
	local result_fields = { { name = "status", data_type = TEXT_TYPE, is_required = true }, { name = "message", data_type = TEXT_TYPE, is_required = true } }
	--: is(result_fields, List(types.Field))
	for _, group in pairs(registry.group_by_tag) do
		if COLLECTIONS_BY_GROUP[group] and group ~= "operation-attributes" then
			local fields, used_names = {}, {}
			--: is(fields, List(types.Field)); is(used_names, Set(String))
			for _, collection in ipairs(COLLECTIONS_BY_GROUP[group] or {}) do
				for _, field in ipairs(create_group_type(collection, false).fields) do
					if not used_names[field.name] then
						used_names[field.name] = true
						fields[#fields + 1] = field
					end
				end
			end
			named_types[group] = { discriminator = "record", fields = fields, additional_fields_type = types.create_any_type("a printer can have more") }
			local group_type = { discriminator = "named", name = group }
			--: is(group_type, Type)
			result_fields[#result_fields + 1] = { name = group, data_type = { discriminator = "list", element_type = group_type }, is_required = false }
		end
	end
	table.sort(result_fields, function(a, b) return a.name < b.name end)
	named_types["Answer"] = { discriminator = "record", fields = result_fields, additional_fields_type = types.create_any_type("") }
	local supported_operations = {}
	--: is(supported_operations, Set(String))
	for _, keyword in ipairs(schema.items_from_json(printer_fields["operations-supported"]) or {}) do if type(keyword) == "string" then supported_operations[keyword] = true end end
	-- encode_request() adds the required attributes.
	local common_fields = {}
	--: is(common_fields, List(types.Field))
	for _, field in ipairs(create_group_type("Operation", false).fields) do
		if field.name ~= "attributes-charset" and field.name ~= "attributes-natural-language" then common_fields[#common_fields + 1] = field end
	end
	for operation_id, name in pairs(registry.keyword_by_number["operations-supported"] or {}) do
		local is_supported = not name:find("%s") and (not printer_attributes or supported_operations[name])
		if is_supported then
			local fields = {}
			--: is(fields, List(types.Field))
			for _, field in ipairs(common_fields) do fields[#fields + 1] = field end
			if JOB_ATTRIBUTE_OPERATIONS[name] then fields[#fields + 1] = { name = "job-attributes", data_type = { discriminator = "named", name = "Job" }, is_required = false } end
			if SUBSCRIPTION_OPERATIONS[name] then fields[#fields + 1] = { name = "subscription-attributes", data_type = { discriminator = "named", name = "Subscription" }, is_required = false } end
			if DOCUMENT_OPERATIONS[name] then fields[#fields + 1] = { name = "document", data_type = { discriminator = "bytes" }, is_required = true } end
			operation_ids[name] = operation_id
			local effect = (name:find("^Get%-") or name:find("^Validate%-")) and "read_only" or (name:find("^Cancel%-") or name:find("^Set%-")) and "idempotent" or name:find("^Print%-") and "non_idempotent" or "unknown"
			--: is(effect, OneOf("read_only", "idempotent", "non_idempotent", "unknown"))
			operations[#operations + 1] = { name = name, documentation = "", argument_data_type = { discriminator = "record", fields = fields, additional_fields_type = types.create_any_type("a printer can have more") }, result_data_type = { discriminator = "named", name = "Answer" }, effect = effect, has_partial_results = false, is_deprecated = false }
		end
	end
	table.sort(operations, function(a, b) return a.name < b.name end)
	local printer_name = printer_fields["printer-name"]
	return { name = type(printer_name) == "string" and printer_name or "IPP", description = "", operations = operations, named_types = named_types, gaps = {} }, operation_ids
end
M.service_from_registry = service_from_registry

function M.encode_request(registry, operation_id, options, arguments)
	--: is(registry, IppRegistry)
	--: is(operation_id, Number)
	--: is(options, IppOptions)
	--: is(arguments, services.Arguments)
	--: returns(String)
	local parts = { "\2\0", ssh_packets.encode_integer(operation_id, 2), "\0\0\0\1", "\1" }
	--: is(parts, List(String))
	local function add_attribute(group, name, value)
		--: is(group, String)
		--: is(name, String)
		--: is(value, Json)
		--: returns()
		parts[#parts + 1] = encode_attribute(registry, name, find_attribute(registry, group, name), value, false)
	end
	-- The first attributes have a fixed order (RFC 8011, section 4.1.4).
	local operation_attributes = { ["printer-uri"] = options.printer_uri, ["requesting-user-name"] = options.user_name }
	--: is(operation_attributes, Fields)
	for name, value in pairs(arguments) do operation_attributes[name] = value end
	-- A request that identifies the job by "job-uri" is sent without "printer-uri".
	if operation_attributes["job-uri"] ~= nil then operation_attributes["printer-uri"] = nil end
	add_attribute("operation-attributes", "attributes-charset", "utf-8")
	add_attribute("operation-attributes", "attributes-natural-language", "en")
	for _, name in ipairs({ "printer-uri", "job-uri", "job-id" }) do
		local value = operation_attributes[name]
		if value ~= nil then add_attribute("operation-attributes", name, value) end
		operation_attributes[name] = nil
	end
	local groups = { "job-attributes", "subscription-attributes" }
	for _, name in ipairs(schema.list_sorted_names(operation_attributes)) do
		local value = operation_attributes[name]
		if value ~= nil and name ~= "document" and name ~= groups[1] and name ~= groups[2] then add_attribute("operation-attributes", name, value) end
	end
	for i, group in ipairs(groups) do
		local group_fields = schema.fields_from_json(operation_attributes[group])
		if group_fields then
			parts[#parts + 1] = i == 1 and "\2" or "\6"
			for _, name in ipairs(schema.list_sorted_names(group_fields)) do
				local value = group_fields[name]
				if value ~= nil then add_attribute(group, name, value) end
			end
		end
	end
	local document = operation_attributes.document
	return table.concat(parts) .. "\3" .. (type(document) == "string" and document or "")
end

-- Asks the printer for its attributes, then calls callback(connection) or callback(nil, error_message). The service has only the operations
-- that this printer supports. Returns a function that cancels.
function M.connect(dependencies, connector, registry, options, callback)
	--: is(dependencies, routes.HttpServiceDependencies)
	--: is(connector, streams.Connector)
	--: is(registry, IppRegistry)
	--: is(options, IppOptions)
	--: is(callback, IppConnectCallback)
	--: returns(Function({}, {}))
	local BYTES_TYPE = { discriminator = "bytes" }
	--: is(BYTES_TYPE, Type)
	local http_service = { name = "", description = "", operations = { { name = "ask", documentation = "", argument_data_type = { discriminator = "record", fields = { { name = "body", data_type = BYTES_TYPE, is_required = true } }, additional_fields_type = nil }, result_data_type = BYTES_TYPE, effect = "unknown", has_partial_results = false, is_deprecated = false } }, named_types = {}, gaps = {} }
	--: is(http_service, services.Service)
	local http_connection = routes.connect(dependencies, connector, http_service, { ask = { method = "POST", path_template = options.path, parameter_locations = {}, request_body = { argument_name = "body", media_type = "application/ipp", data_type = BYTES_TYPE },
		response_descriptions = { { status = "2XX", media_type = "application/ipp", data_type = BYTES_TYPE, header_locations = {} } }, security_requirements = {}, headers = {} } }, { base_path = "", headers = {} })
	local function send_operation(operation_id, arguments, handlers)
		--: is(operation_id, Number)
		--: is(arguments, services.Arguments)
		--: is(handlers, services.CallHandlers)
		--: returns(results.Operation)
		local is_valid, text_or_why = pcall(function() return M.encode_request(registry, operation_id, options, arguments) end)
		if not is_valid then
			dependencies.schedule(function() handlers.on_ended({ discriminator = "wrong", problems = { text_or_why } }) end, dependencies.now_ms())
			return { cancel = function() end }
		end
		return http_connection.call("ask", { body = text_or_why }, { on_progress = handlers.on_progress, on_ended = function(outcome)
			if outcome.discriminator ~= "answer" then return handlers.on_ended(outcome) end
			local body = outcome.value
			local status, groups = M.parse_response(registry, type(body) == "string" and body or "")
			if not status or not groups then return handlers.on_ended({ discriminator = "broken", error_message = "an answer that isn't IPP" }) end
			local name = registry.keyword_by_status[status] or ("0x%04x"):format(status)
			local fields = { status = name, message = "" }
			--: is(fields, Fields)
			for group, list in pairs(groups) do if group ~= "operation-attributes" then fields[group] = { discriminator = "list", items = list } end end
			local operation_values = groups["operation-attributes"]
			local status_message = (schema.fields_from_json(operation_values and operation_values[1]) or NO_FIELDS)["status-message"]
			if type(status_message) == "string" then fields.message = status_message end
			local value = { discriminator = "object", fields = fields }
			--: is(value, Json)
			if status < 0x400 then return handlers.on_ended({ discriminator = "answer", value = value, deviations = {} }) end
			local reason = type(status_message) == "string" and status_message or name
			-- The printer is temporarily busy or unavailable, or another job is in the way.
			if name:find("busy") or name:find("unavailable") or name:find("temporary") or name:find("not%-accepting") then return handlers.on_ended({ discriminator = "not now", error_message = reason, retry_after_ms = nil }) end
			handlers.on_ended({ discriminator = "refused", code = name, error_message = reason, value = value })
		end })
	end
	local printer_request = send_operation(0x000B, { ["requested-attributes"] = { discriminator = "list", items = { "all", "media-col-database" } } }, { on_ended = function(outcome)
		if outcome.discriminator ~= "answer" then
			local error_message = outcome.discriminator
			if outcome.discriminator == "refused" then error_message = outcome.error_message elseif outcome.discriminator == "not now" then error_message = outcome.error_message elseif outcome.discriminator == "unclear" then error_message = outcome.error_message elseif outcome.discriminator == "broken" then error_message = outcome.error_message else error_message = "stopped" end
			return callback(nil, error_message)
		end
		local printers = schema.items_from_json((schema.fields_from_json(outcome.value) or NO_FIELDS)["printer-attributes"])
		local service_description, operation_ids = service_from_registry(registry, schema.fields_from_json(printers and printers[1]))
		callback({ service_description = service_description, call = function(name, arguments, handlers)
			--: is(name, String)
			--: is(arguments, services.Arguments)
			--: is(handlers, services.CallHandlers)
			local problems = services.check_arguments(service_description, name, arguments)
			if problems then
				local has_ended = false
				local function finish(final_outcome)
					--: is(final_outcome, services.CallOutcome)
					--: returns()
					if not has_ended then has_ended = true handlers.on_ended(final_outcome) end
				end
				dependencies.schedule(function() finish({ discriminator = "wrong", problems = problems }) end, dependencies.now_ms())
				return { cancel = function() finish({ discriminator = "stopped", was_sent = false }) end }
			end
			return send_operation(operation_ids[name] or 0, arguments, handlers)
		end }, nil)
	end })
	return printer_request.cancel
end

return M
