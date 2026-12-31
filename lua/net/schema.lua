-- JSON Schema as net.service_types, for all that describes itself with it: OpenAPI, MCP, OpenRPC, Google's discovery documents. Its drafts
-- 4 to 2020-12, and what OpenAPI 2.0 and 3.0 made of it, are read alike, as no keyword means two different things in them but
-- exclusiveMinimum, which is told apart by its value.
--
--   schema.reader(document, gaps, among) -> reader; document: what "#/..." leads into; gaps: a list that what isn't understood is added to
--     among: for JSON Schema by itself, which can refer to other documents: address: that of this one. other(address) -> that document, or nil: it isn't there. unchecked: gets the keywords that say something which a Type can't
--   reader.type(value, place) -> a Type. place: for gaps
--   reader.names -> the Names that these types use, by the last part of a reference, or all of it if that is taken
--   reader.finish(): reads what is only referred to. Before it, names isn't complete
--   reader.follow(value) -> what a { "$ref" } leads to, for other parts of a document; value itself if it's none; or nil
--   schema.at(document, pointer) -> what is there (RFC 6901), or nil
local json = require("web.json")
local addresses = require("net.urls")
local types = require("net.service_types")

local M = {}

--: local Json = json.Json
--: local Type = types.Type
--: local Field = types.Field
--: Gap = { place = String, what = String }
--: Fields = Map(String, Json)
--: Among = { address = String, find_document = Function({ String }, { Optional(Json) }), unchecked = Set(String) }

function M.fields(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Fields))
	if type(value) == "table" and value.discriminator == "object" then return value.fields end
	return nil
end
function M.items(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Json)))
	if type(value) == "table" and value.discriminator == "list" then return value.items end
	return nil
end
function M.text(value)
	--: is(value, Optional(Json))
	--: returns(Optional(String))
	return type(value) == "string" and value or nil
end
function M.number(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Number))
	return type(value) == "number" and value or nil
end
local NONE = {}
--: is(NONE, Fields)
local fields_of, items_of, text_of, number_of = M.fields, M.items, M.text, M.number

-- In the order of their names, so that a description always gives the same.
function M.sorted(fields)
	--: is(fields, Fields)
	--: returns(List(String))
	local names = {}
	--: is(names, List(String))
	for name in pairs(fields) do names[#names + 1] = name end
	table.sort(names)
	return names
end

function M.resolve_json_pointer(document, pointer)
	--: is(document, Json)
	--: is(pointer, String)
	--: returns(Optional(Json))
	local value = document
	for part in pointer:gsub("^#", ""):gmatch("/([^/]*)") do
		--: is(part, String)
		part = part:gsub("%%(%x%x)", function(digits)
			--: is(digits, String)
			return string.char(tonumber(digits, 16) or 0)
		end):gsub("~1", "/"):gsub("~0", "~")
		local fields, items = fields_of(value), items_of(value)
		local inner = fields and fields[part] or items and items[(tonumber(part) or -1) + 1]
		if inner == nil then return nil end
		value = inner
	end
	return value
end

-- As the text had them, if that is known (json.read_in_order).
local function in_order(value)
	--: is(value, Optional(Json))
	--: returns(List(String))
	if type(value) ~= "table" or value.discriminator ~= "object" then return {} end
	return value.field_order or M.sorted(value.fields)
end

-- What a Type doesn't have. Whoever checks by it alone finds less than there may be wrong.
local UNCHECKED = { "if", "not", "contains", "multipleOf", "uniqueItems", "pattern", "propertyNames", "dependencies", "dependentRequired", "dependentSchemas", "minProperties", "maxProperties" }
-- Beside "$ref", these say more than it does.
local SAYS_MORE = { "type", "properties", "required", "additionalProperties", "patternProperties", "enum", "const", "items", "prefixItems", "allOf", "anyOf", "oneOf", "minimum", "maximum" }
-- Within these is no schema.
local VALUES = { default = true, enum = true, const = true, examples = true, example = true } --: is(VALUES, Set(String))

function M.reader(document, gaps, among)
	--: is(document, Json)
	--: is(gaps, List(Gap))
	--: is(among, Optional(Among))
	local names, taken, waiting = {}, {}, {}
	--: is(names, types.Names)
	--: is(taken, Map(String, String))
	--: is(waiting, List(String))
	local R = { names = names }

	local function gap(place, what)
		--: is(place, String); is(what, String)
		--: returns()
		gaps[#gaps + 1] = { place = place, what = what }
	end

	-- The name for what a reference leads to. Two that end alike get their whole path.
	local given = {}
	--: is(given, Map(String, String))
	local function name_of(pointer)
		--: is(pointer, String)
		--: returns(String)
		local known = given[pointer]
		if known then return known end
		-- With several documents, readers of others give names, too, which all have to differ.
		local short = among and pointer or pointer:match("([^/#]+)$") or pointer
		if taken[short] then short = pointer end
		taken[short], given[pointer] = pointer, short
		waiting[#waiting + 1] = pointer
		return short
	end

	-- Several documents: what is at which address, by "$id" as well, what an anchor names, and which address relative ones in it go by.
	local resources, anchors, base_of, found_at = {}, {}, {}, {}
	--: is(resources, Map(String, Json)); is(anchors, Map(String, Json)); is(base_of, Map(Json, String)); is(found_at, Map(String, Json))
	local function inside(base, text)
		--: is(base, String); is(text, String)
		--: returns(String, String)
		local from = addresses.parse_url(base)
		local to = from and addresses.resolve_reference(from, text) or addresses.parse_url(text)
		if not to then return base, text:match("#(.*)$") or "" end
		local fragment = to.fragment or ""
		to.fragment = nil
		return addresses.serialize_url(to), fragment
	end
	local function index(value, base)
		--: is(value, Json); is(base, String)
		--: returns()
		if type(value) ~= "table" then return end
		if value.discriminator == "list" then
			for _, one in ipairs(value.items) do index(one, base) end
			return
		end
		if value.discriminator ~= "object" then return end
		local own = value.fields
		local id = text_of(own["$id"]) or text_of(own.id)
		if id then
			local at, fragment = inside(base, id)
			if fragment ~= "" then anchors[at .. "#" .. fragment] = value
			else base, resources[at] = at, value end
		end
		for _, word in ipairs({ "$anchor", "$dynamicAnchor" }) do
			local name = text_of(own[word])
			if name then anchors[base .. "#" .. name] = value end
		end
		base_of[value] = base
		for name, one in pairs(own) do if not VALUES[name] then index(one, base) end end
	end
	if among then
		resources[among.address] = document
		index(document, among.address)
	end
	-- The name for what a reference in value leads to, or nil and where that would be.
	local function lead(value, reference, all)
		--: is(value, Json); is(reference, String); is(all, Among)
		--: returns(Optional(String), Optional(String))
		local at, fragment = inside(base_of[value] or all.address, reference)
		local whole = resources[at]
		if whole == nil then
			whole = all.find_document(at)
			if whole == nil then return nil, at end
			resources[at] = whole
			index(whole, at)
		end
		local there = nil --: is(there, Optional(Json))
		if fragment == "" then there = whole elseif fragment:sub(1, 1) == "/" then there = M.resolve_json_pointer(whole, "#" .. fragment) else there = anchors[at .. "#" .. fragment] end
		if there == nil then return nil, at .. "#" .. fragment end
		local pointer = at .. "#" .. fragment
		found_at[pointer] = there
		return name_of(pointer), nil
	end

	local read

	local function choices_of(value, place)
		--: is(value, Fields)
		--: is(place, String)
		--: returns(Optional(Type))
		local list = items_of(value.enum)
		if value.const ~= nil then list = { value.const or false } end
		if not list then return nil end
		local texts, numbers, others = {}, {}, {}
		--: is(texts, List(String)); is(numbers, List(Number)); is(others, List(Type))
		for _, one in ipairs(list) do
			if type(one) == "string" then texts[#texts + 1] = one
			elseif type(one) == "number" then numbers[#numbers + 1] = one
			elseif type(one) == "boolean" then others[1] = { discriminator = "boolean" }
			elseif one.discriminator == "null" then others[#others + 1] = { discriminator = "null" }
			else gap(place, "a choice that is a list or a record") return types.anything("one of several lists or records") end
		end
		-- Some write the choices of a text as numbers.
		if #numbers > 0 and value.type == "string" then
			for _, n in ipairs(numbers) do texts[#texts + 1] = json.serialize_number(n) end
			return { discriminator = "text", choices = texts }
		end
		if #texts > 0 then others[#others + 1] = { discriminator = "text", choices = texts, format = text_of(value.format) } end
		if #numbers > 0 then others[#others + 1] = { discriminator = "number", is_integer = value.type == "integer", choices = numbers } end
		if #others == 1 then return others[1] end
		if #others == 0 then
			gap(place, "a choice of nothing")
			return types.anything("a choice of nothing")
		end
		return { discriminator = "either", types = others }
	end

	local function limit(value, name, exclusive, is_whole, step)
		--: is(value, Fields)
		--: is(name, String)
		--: is(exclusive, String)
		--: is(is_whole, Boolean)
		--: is(step, Number)
		--: returns(Optional(Number))
		-- A limit that isn't allowed itself can only be said exactly for whole numbers. For others it stays, as the service says it anyway.
		local own, other = number_of(value[name]), value[exclusive]
		if type(other) == "number" then return is_whole and other + step or other end
		if own and other == true and is_whole then return own + step end
		return own
	end

	local function read_record(value, place)
		--: is(value, Fields)
		--: is(place, String)
		--: returns(Type)
		local required, own = {}, {}
		--: is(required, Set(String)); is(own, List(Field))
		for _, one in ipairs(items_of(value.required) or {}) do
			if type(one) == "string" then required[one] = true end
		end
		local properties = fields_of(value.properties) or {}
		for _, name in ipairs(in_order(value.properties)) do
			local property = fields_of(properties[name]) or NONE
			local marks = fields_of(property.xml)
			-- Google and draft 3 say it at the field.
			local is_required = required[name] or property.required == true
			required[name] = nil
			local usual = property.default
			local xml = nil
			--: is(xml, Optional(types.Xml))
			local inner = fields_of(property.items)
			local inner_marks = inner and fields_of(inner.xml)
			if marks or inner_marks then
				local item = inner_marks and text_of(inner_marks.name)
				local is_wrapped = marks and marks.wrapped == true
				xml = { name = marks and text_of(marks.name) or not is_wrapped and item or name, space = marks and text_of(marks.namespace), is_attribute = marks and marks.attribute == true or false,
					is_flat = not is_wrapped, item = item or name }
			end
			own[#own + 1] = { name = name, data_type = read(properties[name] or false, place .. "." .. name), is_required = is_required or false,
				description = text_of(property.description) or text_of(property.title), default_value = usual, is_answer_only = property.readOnly == true, xml = xml }
		end
		-- Required but not described.
		local left = {}
		--: is(left, List(String))
		for name in pairs(required) do left[#left + 1] = name end
		table.sort(left)
		for _, name in ipairs(left) do
			gap(place, "a required field that isn't described: " .. name)
			own[#own + 1] = { name = name, data_type = types.anything("it isn't described"), is_required = true }
		end
		local others = value.additionalProperties
		if others == nil then others = value.unevaluatedProperties end
		-- What it then is could have more.
		if among and value.additionalProperties == nil and value["if"] ~= nil then others = nil end
		local rest = nil
		--: is(rest, Optional(Type))
		if others == nil or others == true then rest = types.anything("other fields aren't ruled out")
		elseif others ~= false then rest = read(others, place .. ".*") end
		if among and value.patternProperties ~= nil then
			-- Which pattern a name fits isn't told here, so each of them may be meant.
			local each = {} --: is(each, List(Type))
			for _, pattern in ipairs(in_order(value.patternProperties)) do
				local inner = (fields_of(value.patternProperties) or NONE)[pattern]
				if inner ~= nil then each[#each + 1] = read(inner, place .. "." .. pattern) end
			end
			if rest then each[#each + 1] = rest end
			if #each > 1 then among.unchecked.patternProperties = true end
			return { discriminator = "record", fields = own, additional_fields_type = #each > 1 and { discriminator = "either", types = each } or each[1] }
		end
		for _, pattern in ipairs(M.sorted(fields_of(value.patternProperties) or {})) do
			local inner = (fields_of(value.patternProperties) or NONE)[pattern]
			local is_open = not rest or rest.discriminator == "anything"
			if inner ~= nil and is_open then rest = read(inner, place .. "." .. pattern) end
		end
		return { discriminator = "record", fields = own, additional_fields_type = rest }
	end

	local function read_plain(value, kind, place)
		--: is(value, Fields)
		--: is(kind, String)
		--: is(place, String)
		--: returns(Type)
		local format = text_of(value.format)
		if kind == "string" then
			-- "byte" is Base64 in OpenAPI 2.0 and 3.0, contentEncoding in 3.1. It stays a text, as it is one on its way.
			if format == "binary" then return { discriminator = "bytes" } end
			return { discriminator = "text", format = format or text_of(value.contentEncoding), pattern = text_of(value.pattern),
				min_length = number_of(value.minLength), max_length = number_of(value.maxLength) }
		elseif kind == "integer" or kind == "number" then
			local is_whole = kind == "integer"
			return { discriminator = "number", is_integer = is_whole, format = format, min_value = limit(value, "minimum", "exclusiveMinimum", is_whole, 1),
				max_value = limit(value, "maximum", "exclusiveMaximum", is_whole, -1) }
		elseif kind == "boolean" then return { discriminator = "boolean" }
		elseif kind == "null" then return { discriminator = "null" }
		elseif kind == "file" then return { discriminator = "bytes" }
		elseif kind == "array" then
			local of = nil
			--: is(of, Optional(Type))
			local list = items_of(value.prefixItems) or items_of(value.items)
			if list then
				local each = {}
				--: is(each, List(Type))
				for i, one in ipairs(list) do each[#each + 1] = read(one, place .. "[" .. i .. "]") end
				of = #each == 1 and each[1] or #each > 0 and { discriminator = "either", types = each } or types.anything("items without a type")
			elseif value.items ~= nil then of = read(value.items or false, place .. "[]")
			else of = types.anything("items without a type") end
			return { discriminator = "list", element_type = of, min_items = number_of(value.minItems), max_items = number_of(value.maxItems) }
		elseif kind == "object" then return read_record(value, place) end
		if kind == "any" then return types.anything("any") end
		gap(place, "an unknown type: " .. kind)
		return types.anything("an unknown type: " .. kind)
	end

	local function guess(value)
		--: is(value, Fields)
		--: returns(Optional(String))
		if value.properties ~= nil or value.additionalProperties ~= nil or value.required ~= nil or value.patternProperties ~= nil then return "object" end
		if value.items ~= nil or value.prefixItems ~= nil then return "array" end
		if value.pattern ~= nil or value.minLength ~= nil or value.maxLength ~= nil then return "string" end
		if value.minimum ~= nil or value.maximum ~= nil then return "number" end
		return nil
	end

	function read(given_value, place)
		--: is(given_value, Json)
		--: is(place, String)
		--: returns(Type)
		if type(given_value) == "boolean" then return types.anything(given_value and "anything" or "nothing fits") end
		local value = fields_of(given_value)
		if not value then
			gap(place, "a schema that isn't one")
			return types.anything("a schema that isn't one")
		end
		local parts = {}
		--: is(parts, List(Type))
		local reference = text_of(value["$ref"])
		if among then
			reference = reference or text_of(value["$dynamicRef"]) or text_of(value["$recursiveRef"])
			for _, word in ipairs(UNCHECKED) do if value[word] ~= nil then among.unchecked[word] = true end end
			if reference then
				local name, where = lead(given_value, reference, among)
				if not name then
					gap(place, "a reference to what isn't there: " .. (where or reference))
					return types.anything("it's described in " .. (where or reference))
				end
				local more, says_more = {}, false --: is(more, Fields)
				for key, one in pairs(value) do if key ~= "$ref" and key ~= "$dynamicRef" and key ~= "$recursiveRef" then more[key] = one end end
				for _, word in ipairs(SAYS_MORE) do says_more = says_more or more[word] ~= nil end
				local named = { discriminator = "named", name = name } --: is(named, Type)
				if not says_more then return named end
				local rest = { discriminator = "object", fields = more } --: is(rest, Json)
				base_of[rest] = base_of[given_value]
				return { discriminator = "all", types = { named, read(rest, place) } }
			end
		end
		if reference then
			-- Google's: only the name of another schema.
			if not reference:find("[#/]") and not reference:find("%.%a+$") then reference = "#/schemas/" .. reference end
			if reference:sub(1, 1) ~= "#" then
				gap(place, "a reference to another document: " .. reference)
				return types.anything("it's described in " .. reference)
			end
			if M.resolve_json_pointer(document, reference) == nil then
				gap(place, "a reference to nothing: " .. reference)
				return types.anything("a reference to nothing: " .. reference)
			end
			return { discriminator = "named", name = reference == "#" and name_of("#/itself") or name_of(reference) }
		end
		local is_nullable = value.nullable == true or value["x-nullable"] == true
		local chosen = choices_of(value, place)
		local kinds = items_of(value.type)
		if chosen then parts[#parts + 1] = chosen
		elseif kinds then
			local each = {}
			--: is(each, List(Type))
			for _, kind in ipairs(kinds) do
				if type(kind) == "string" then each[#each + 1] = read_plain(value, kind, place) end
			end
			parts[#parts + 1] = #each == 1 and each[1] or { discriminator = "either", types = each }
		else
			local kind = text_of(value.type) or guess(value)
			if kind then parts[#parts + 1] = read_plain(value, kind, place) end
		end
		local is_record = value.properties ~= nil
		for _, one in ipairs(items_of(value.allOf) or {}) do parts[#parts + 1] = read(one, place) end
		for _, word in ipairs({ "oneOf", "anyOf" }) do
			local list = items_of(value[word])
			if list and #list > 0 then
				local each = {}
				--: is(each, List(Type))
				for i, one in ipairs(list) do
					-- { "required": [...] } alone only says which fields go together.
					local own = fields_of(one)
					local says_only_required = own and own.required ~= nil and own.properties == nil and own["$ref"] == nil and own.type == nil and own.allOf == nil
					if not says_only_required then each[#each + 1] = read(one, place .. " (" .. i .. ")") elseif among then among.unchecked[word] = true end
				end
				if #each == 1 then parts[#parts + 1] = each[1]
				elseif #each > 0 then parts[#parts + 1] = { discriminator = "either", types = each } end
			end
		end
		local result = types.anything("no type is given")
		--: is(result, Type)
		if #parts == 1 then result = parts[1] or result
		elseif #parts > 1 then
			-- `type: object` next to allOf says nothing of its own.
			local first = parts[1]
			local is_empty = first and first.discriminator == "record" and #first.fields == 0 and not is_record
			if is_empty then table.remove(parts, 1) end
			if #parts == 1 then result = parts[1] or result else result = { discriminator = "all", types = parts } end
		end
		if is_nullable then
			local either = { result, { discriminator = "null" } }
			--: is(either, List(Type))
			return { discriminator = "either", types = either }
		end
		return result
	end
	R.read_type = read

	function R.finish()
		while #waiting > 0 do
			local pointer = table.remove(waiting) or ""
			local value = found_at[pointer]
			if value == nil then value = M.resolve_json_pointer(document, pointer == "#/itself" and "#" or pointer) end
			local name = given[pointer] or pointer
			if value ~= nil then names[name] = read(value, name) end
		end
	end

	function R.follow(value)
		--: is(value, Json)
		--: returns(Optional(Json))
		for _ = 1, 16 do
			local own = fields_of(value)
			local reference = own and text_of(own["$ref"])
			if not reference then return value end
			if reference:sub(1, 1) ~= "#" then return nil end
			local inner = M.resolve_json_pointer(document, reference)
			if inner == nil then return nil end
			value = inner
		end
		return nil
	end

	return R
end

return M
