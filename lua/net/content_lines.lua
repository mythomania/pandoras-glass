-- Calendars (iCalendar, RFC 5545) and contacts (vCard, RFC 6350): text whose lines are "NAME;PARAMETER=...:value". Which properties there are, what is in them,
-- how often each comes and in which component comes from the grammars in the RFCs, as data/net/icalendar.abnf and data/net/vcard.abnf have them.
--
--   content_lines.read(text) -> a Format, from either of these files
--   content_lines.parse(format, text) -> values, notes, names. A list, one for each "VCALENDAR" or "VCARD" in it. notes: what isn't as the grammar says.
--     names: which component each of the values is, as some hand around a lone "VEVENT"
--   content_lines.write(format, value, name) -> text. name: which component it is, or nil for the outermost
--   Format: names: its Types (net.service_types), by the names of the components. top: which component is the outermost
--
-- A component is a record. Its properties are fields under their own names, { value, parameters }, and a list of these if there can be several; the
-- components in it are lists. The value is a text without its escapes, a number, or as it's written: "20260102T100000". What the grammar separates with
-- commas is a list, and with semicolons a list of its parts, in the order of the RFC. A recurrence is a record by its keywords.
-- Properties that the grammar doesn't have are kept, as lists.
local abnf = require("net.abnf")
local json = require("web.json")
local schema = require("net.schema")
local types = require("net.service_types")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: local Type = types.Type
--: Kind = OneOf("text", "number", "raw", "pairs")
-- parts: separated by ";". list: by ",".
--: Property = { kind = Kind, has_parts = Boolean, has_list = Boolean }
--: Often = { is_required = Boolean, is_many = Boolean }
--: Component = { properties = Map(String, Often), inner = Map(String, Boolean) }
--: Format = { top = String, properties = Map(String, Property), components = Map(String, Component), names = types.Names }

local NONE = {}
--: is(NONE, Fields)
local OTHER = { kind = "raw", has_parts = false, has_list = false }
--: is(OTHER, Property)
-- Rules behind which nothing has to be looked for, and what they are.
local LEAVES = { text = "text", component = "text", integer = "number", float = "number", ["date-time"] = "raw", date = "raw", time = "raw", uri = "raw", ["cal-address"] = "raw", ["dur-value"] = "raw",
	["utc-offset"] = "raw", timestamp = "raw", ["date-and-or-time"] = "raw", period = "raw", boolean = "raw", binary = "raw", ["language-tag"] = "raw", recur = "pairs", ["iana-token"] = "raw", ["x-name"] = "raw", language = "raw" }
--: is(LEAVES, Map(String, Kind))
-- A line is folded after so many bytes (RFC 5545, section 3.1; RFC 6350, section 3.2).
local WIDTH = 75

local function type_of(property)
	--: is(property, Property)
	--: returns(Type)
	local own = property.kind == "number" and { discriminator = "number", is_integer = false } or property.kind == "pairs" and { discriminator = "record", fields = {}, additional_fields_type = { discriminator = "text" } } or { discriminator = "text" }
	--: is(own, Type)
	if property.has_list then own = { discriminator = "list", element_type = own } end
	if property.has_parts then return { discriminator = "list", element_type = own } end
	return own
end

function M.read(text)
	--: is(text, String)
	--: returns(Format)
	local grammar = abnf.read(text)
	local rules = grammar.rules
	-- What a rule says in comments is lost in the grammar: whether its properties have to be there, and how often.
	local sources, name = {}, ""
	--: is(sources, Map(String, List(String)))
	local cardinality = {}
	--: is(cardinality, Map(String, String))
	for line in text:gmatch("[^\n]+") do
		--: is(line, String)
		local property, often = line:match("^; cardinality (%S+) (%S+)$")
		if property and often then cardinality[property] = often end
		local own, rest = line:match("^([%a][%w-]*)%s*=/?(.*)$")
		if own then
			name = own:lower()
			sources[name] = { rest or "" }
		else
			local list = sources[name]
			if list then list[#list + 1] = line end
		end
	end

	local function look(node, found, depth)
		--: is(node, abnf.Node)
		--: is(found, Property)
		--: is(depth, Number)
		--: returns()
		if node.discriminator == "text" then
			if node.text == ";" then found.has_parts = true elseif node.text == "," then found.has_list = true end
		elseif node.discriminator == "row" or node.discriminator == "one of" then for _, one in ipairs(node.nodes) do look(one, found, depth) end
		elseif node.discriminator == "again" then look(node.node, found, depth)
		elseif node.discriminator == "rule" then
			local leaf, own = LEAVES[node.name], rules[node.name]
			if leaf then
				-- One of several that is a text makes it one, as the others have nothing to escape.
				if found.kind == "raw" or leaf == "text" then found.kind = leaf end
			elseif own and depth < 6 then look(own, found, depth + 1) end
		else return end
	end
	local function property_of(node)
		--: is(node, abnf.Node)
		--: returns(Property)
		local found = { kind = "raw", has_parts = false, has_list = false }
		--: is(found, Property)
		look(node, found, 0)
		return found
	end
	local function text_in(node)
		--: is(node, Optional(abnf.Node))
		--: returns(Optional(String))
		if node and node.discriminator == "text" then return node.text else return nil end
	end
	-- "BEGIN" ":" "VEVENT"
	local function begun_by(rule)
		--: is(rule, String)
		--: returns(Optional(String))
		local node = rules[rule]
		if node and node.discriminator == "row" and text_in(node.nodes[1]) == "BEGIN" then return text_in(node.nodes[3]) else return nil end
	end
	local word_at
	function word_at(node)
		--: is(node, Optional(abnf.Node))
		--: returns(Optional(String), Optional(List(abnf.Node)))
		if not node then return nil end
		if node.discriminator == "one of" then return word_at(node.nodes[1]) elseif node.discriminator == "row" then
			local text = text_in(node.nodes[1])
			if text and text:find("^%u[%u-]+$") then return text, node.nodes end
			return nil
		else return nil end
	end

	local properties, components, by_rule = {}, {}, {}
	--: is(properties, Map(String, Property)); is(components, Map(String, Component)); is(by_rule, Map(String, String))
	local top = "VCALENDAR"
	if next(cardinality) then
		-- vCard: "FN-value = text", and no other components.
		top = "VCARD"
		local own = { properties = {}, inner = {} }
		--: is(own, Component)
		for called, often in pairs(cardinality) do
			local node = rules[called:lower() .. "-value"]
			if called ~= "BEGIN" and called ~= "END" then
				properties[called] = node and property_of(node) or OTHER
				own.properties[called] = { is_required = often:sub(1, 1) == "1", is_many = often:sub(-1) == "*" }
			end
		end
		components[top] = own
	else
		for _, rule in ipairs(grammar.order) do
			local called, nodes = word_at(rules[rule])
			if called and nodes and called ~= "BEGIN" and rule:sub(-5) ~= "param" then
				-- Where a parameter has "=", a property has ":".
				local at = nil
				--: is(at, Optional(Number))
				local is_property = false
				for i, one in ipairs(nodes) do
					if text_in(one) == ":" then at, is_property = i, true
					elseif one.discriminator == "rule" then is_property = is_property or one.name:find("param$") ~= nil
					else is_property = is_property end
				end
				if called == "TRIGGER" then is_property = true end
				if is_property then
					local rest = {}
					--: is(rest, List(abnf.Node))
					for i = (at or #nodes) + 1, #nodes do
						local one = nodes[i]
						if one then rest[#rest + 1] = one end
					end
					properties[called] = at and property_of({ discriminator = "row", nodes = rest }) or OTHER
					by_rule[rule] = called
				end
			end
		end
		local function often_in(rule, own)
			--: is(rule, String)
			--: is(own, Component)
			--: returns()
			local said, is_said = "", false
			-- One of these groups, as in "(audioprop / dispprop / emailprop)": only what all of them require is required.
			local groups = {}
			--: is(groups, List(Component))
			for _, line in ipairs(sources[rule] or {}) do
				local comment = line:match("^%s*;(.*)$")
				if comment then
					if is_said then said, is_said = "", false end
					said = said .. " " .. comment
				else
					for used in line:gsub('"[^"]*"', ""):gmatch("[%a][%w-]*") do
						--: is(used, String)
						local key = used:lower()
						local property, inner = by_rule[key], begun_by(key)
						if property then
							is_said = true
							own.properties[property] = { is_required = said:find("REQUIRED", 1, true) ~= nil and not said:find("OPTIONAL", 1, true) and not said:find(" if ", 1, true),
								is_many = said:find("MAY occur more", 1, true) ~= nil and not said:find("NOT occur more", 1, true) }
						elseif inner then own.inner[inner] = true
						elseif key ~= rule and rules[key] and (key == "component" or not LEAVES[key]) and key ~= "crlf" and key ~= "x-prop" and key ~= "iana-prop" then
							local group = { properties = {}, inner = {} }
							--: is(group, Component)
							often_in(key, group)
							groups[#groups + 1] = group
						end
					end
				end
			end
			local is_choice = #groups > 1 and rule ~= "icalobject" and rule ~= "icalbody"
			for _, group in ipairs(groups) do
				for inner in pairs(group.inner) do own.inner[inner] = true end
				for property, often in pairs(group.properties) do
					local is_required, is_many = often.is_required, often.is_many
					if is_choice then
						for _, other in ipairs(groups) do
							local its = other.properties[property]
							is_required, is_many = is_required and its ~= nil and its.is_required, is_many or its ~= nil and its.is_many
						end
					end
					own.properties[property] = { is_required = is_required, is_many = is_many }
				end
			end
		end
		for _, rule in ipairs(grammar.order) do
			local called = begun_by(rule)
			if called then
				local own = { properties = {}, inner = {} }
				--: is(own, Component)
				often_in(rule, own)
				components[called] = own
			end
		end
	end

	local names = {}
	--: is(names, types.Names)
	local PARAMETERS = { discriminator = "record", fields = {}, additional_fields_type = { discriminator = "either", types = { { discriminator = "text" }, { discriminator = "list", element_type = { discriminator = "text" } } } } }
	--: is(PARAMETERS, Type)
	names.parameters = PARAMETERS
	for called, component in pairs(components) do
		local fields = {}
		--: is(fields, List(types.Field))
		for property, often in pairs(component.properties) do
			local own = { discriminator = "record", fields = { { name = "value", data_type = type_of(properties[property] or OTHER), is_required = true }, { name = "parameters", data_type = { discriminator = "named", name = "parameters" }, is_required = false } }, additional_fields_type = nil }
			--: is(own, Type)
			local listed = { discriminator = "list", element_type = own }
			--: is(listed, Type)
			fields[#fields + 1] = { name = property, data_type = often.is_many and listed or own, is_required = often.is_required }
		end
		for inner in pairs(component.inner) do
			local own = { discriminator = "named", name = inner }
			--: is(own, Type)
			fields[#fields + 1] = { name = inner, data_type = { discriminator = "list", element_type = own }, is_required = false }
		end
		table.sort(fields, function(a, b) return a.name < b.name end)
		names[called] = { discriminator = "record", fields = fields, additional_fields_type = types.anything("properties that no RFC has") }
	end
	return { top = top, properties = properties, components = components, names = names }
end

-- At every `mark` without a "\" before it.
local function split(text, mark)
	--: is(text, String)
	--: is(mark, String)
	--: returns(List(String))
	local parts, from, at = {}, 1, 1
	--: is(parts, List(String))
	while true do
		local found = text:find("[\\" .. mark .. "]", at)
		if not found then break end
		if text:sub(found, found) == "\\" then at = found + 2
		else
			parts[#parts + 1] = text:sub(from, found - 1)
			from, at = found + 1, found + 1
		end
	end
	parts[#parts + 1] = text:sub(from)
	return parts
end
local PLAIN = { n = "\n", N = "\n" }
--: is(PLAIN, Map(String, String))

local function value_of(property, text)
	--: is(property, Property)
	--: is(text, String)
	--: returns(Json)
	local function one(own)
		--: is(own, String)
		--: returns(Json)
		if property.kind == "number" then return tonumber(own) or own end
		if property.kind == "text" then return (own:gsub("\\(.)", function(c)
			--: is(c, String)
			return PLAIN[c] or c
		end)) end
		return own
	end
	local function several(own)
		--: is(own, String)
		--: returns(Json)
		if not property.has_list then return one(own) end
		local items = {}
		--: is(items, List(Json))
		for _, each in ipairs(split(own, ",")) do items[#items + 1] = one(each) end
		return { discriminator = "list", items = items }
	end
	if property.kind == "pairs" then
		local fields = {}
		--: is(fields, Fields)
		for key, own in text:gmatch("([%w-]+)=([^;]*)") do fields[key:upper()] = own end
		return { discriminator = "object", fields = fields }
	end
	if not property.has_parts then return several(text) end
	local items = {}
	--: is(items, List(Json))
	for _, each in ipairs(split(text, ";")) do items[#items + 1] = several(each) end
	return { discriminator = "list", items = items }
end

function M.parse(format, text)
	--: is(format, Format)
	--: is(text, String)
	--: returns(List(Json), List(String), List(String))
	local notes, whole, called = {}, {}, {}
	--: is(notes, List(String)); is(whole, List(Json)); is(called, List(String))
	-- repeated: the items of those fields that can come more than once.
	--: Open = { name = String, fields = Fields, repeated = Map(String, List(Json)) }
	local stack = {}
	--: is(stack, List(Open))
	local number = 0
	local function note(what)
		--: is(what, String)
		--: returns()
		notes[#notes + 1] = "line " .. number .. ": " .. what
	end
	local function put(open, name, value, is_many)
		--: is(open, Open)
		--: is(name, String)
		--: is(value, Json)
		--: is(is_many, Boolean)
		--: returns()
		local items = open.repeated[name]
		if is_many and items then items[#items + 1] = value
		elseif is_many then
			local new = { value } --: is(new, List(Json))
			open.repeated[name], open.fields[name] = new, { discriminator = "list", items = new }
		else
			if open.fields[name] ~= nil then note(name .. " again in " .. open.name) end
			open.repeated[name], open.fields[name] = nil, value
		end
	end
	for line in (text:gsub("\r?\n[ \t]", "") .. "\n"):gmatch("([^\n]*)\n") do
		--: is(line, String)
		number = number + 1
		line = line:gsub("\r$", "")
		if line == "" then continue end
		-- "item1.EMAIL": what belongs together has the same group.
		local group, name, at = line:match("^([%w-]+)%.([%w-]+)()")
		if not group then name, at = line:match("^([%w-]+)()") end
		if not name or not at then note("no property") continue end
		name = name:upper()
		local parameters, has_some = {}, false
		--: is(parameters, Fields)
		if group then parameters.group, has_some = group, true end
		while line:sub(at, at) == ";" do
			local key, stop = line:match("^;([%w-]+)=?()", at)
			if not key or not stop then break end
			local values = {}
			--: is(values, List(Json))
			at = stop
			repeat
				local quoted, after = line:match('^"([^"]*)"()', at)
				if not quoted then quoted, after = line:match('^([^",;:]*)()', at) end
				values[#values + 1] = quoted or ""
				at = after or at
				local is_more = line:sub(at, at) == ","
				if is_more then at = at + 1 end
			until not is_more
			has_some = true
			-- "TYPE=home;TYPE=fax" is "TYPE=home,fax" (RFC 2426, section 4).
			local before = parameters[key:upper()]
			if before ~= nil then
				local all = {}
				--: is(all, List(Json))
				for _, one in ipairs(schema.items(before) or { before }) do all[#all + 1] = one end
				for _, one in ipairs(values) do all[#all + 1] = one end
				values = all
			end
			local first = values[1]
			if #values == 1 and first ~= nil then parameters[key:upper()] = first else parameters[key:upper()] = { discriminator = "list", items = values } end
		end
		if line:sub(at, at) ~= ":" then note("no value for " .. name) continue end
		local content = line:sub(at + 1)
		local open = stack[#stack]
		if name == "BEGIN" then
			stack[#stack + 1] = { name = content:upper(), fields = {}, repeated = {} }
		elseif name == "END" then
			if not open or open.name ~= content:upper() then note("END:" .. content .. " without its BEGIN") continue end
			table.remove(stack)
			local own, around = { discriminator = "object", fields = open.fields }, stack[#stack]
			--: is(own, Json)
			if around then put(around, open.name, own, true) else whole[#whole + 1], called[#called + 1] = own, open.name end
		elseif not open then note(name .. " outside of everything")
		else
			local property, component = format.properties[name], format.components[open.name]
			local often = component and component.properties[name]
			-- "VALUE=DATE" and the like say that it isn't the usual, and so nothing that has escapes.
			local own_property = property or OTHER
			local own = { value = value_of(own_property, content) }
			--: is(own, Fields)
			if has_some then own.parameters = { discriminator = "object", fields = parameters } end
			put(open, name, { discriminator = "object", fields = own }, not often or often.is_many)
		end
	end
	for _, one in ipairs(stack) do note(one.name .. " doesn't end") end
	return whole, notes, called
end

function M.write(format, value, name)
	--: is(format, Format)
	--: is(value, Json)
	--: is(name, Optional(String))
	--: returns(String)
	local lines = {}
	--: is(lines, List(String))
	local function add(line)
		--: is(line, String)
		--: returns()
		-- Not in the middle of a character, which RFC 6350 forbids.
		local at, width = 1, WIDTH
		while #line - at + 1 > width do
			local stop = at + width
			while stop > at + 1 and (line:byte(stop) or 0) >= 0x80 and (line:byte(stop) or 0) < 0xC0 do stop = stop - 1 end
			lines[#lines + 1] = (at > 1 and " " or "") .. line:sub(at, stop - 1)
			at, width = stop, WIDTH - 1
		end
		lines[#lines + 1] = (at > 1 and " " or "") .. line:sub(at)
	end
	local function text_of(property, own)
		--: is(property, Property)
		--: is(own, Json)
		--: returns(String)
		local function one(each)
			--: is(each, Json)
			--: returns(String)
			local text = type(each) == "number" and json.serialize_number(each) or type(each) == "string" and each or type(each) == "boolean" and tostring(each):upper() or ""
			if property.kind == "text" then return (text:gsub("[\\,;]", "\\%0"):gsub("\r?\n", "\\n")) end
			return (text:gsub("[\r\n]", ""))
		end
		local function several(each)
			--: is(each, Json)
			--: returns(String)
			local items, parts = schema.items(each), {}
			--: is(parts, List(String))
			if not items then return one(each) end
			for i, item in ipairs(items) do parts[i] = one(item) end
			return table.concat(parts, ",")
		end
		local fields, items, parts = schema.fields(own), schema.items(own), {}
		--: is(parts, List(String))
		if fields then
			-- FREQ has to come first (RFC 5545, section 3.3.10).
			if fields.FREQ ~= nil then parts[1] = "FREQ=" .. one(fields.FREQ or "") end
			for _, key in ipairs(schema.sorted(fields)) do if key ~= "FREQ" then parts[#parts + 1] = key .. "=" .. several(fields[key] or "") end end
			return table.concat(parts, ";")
		end
		if not items or not property.has_parts then return several(own) end
		for i, item in ipairs(items) do parts[i] = several(item) end
		return table.concat(parts, ";")
	end
	local function component(name, own)
		--: is(name, String)
		--: is(own, Fields)
		--: returns()
		add("BEGIN:" .. name)
		local keys, after = {}, {}
		--: is(keys, List(String)); is(after, List(String))
		-- VERSION comes right after BEGIN in a vCard, and what is in a component after its own properties.
		if own.VERSION ~= nil then keys[1] = "VERSION" end
		for _, key in ipairs(schema.sorted(own)) do
			local first = (schema.items(own[key]) or {})[1]
			local is_inner = format.components[key] ~= nil or first ~= nil and (schema.fields(first) or NONE).value == nil
			if key ~= "VERSION" then if is_inner then after[#after + 1] = key else keys[#keys + 1] = key end end
		end
		for _, key in ipairs(keys) do
			local property, all = format.properties[key] or OTHER, own[key]
			for _, each in ipairs(schema.items(all) or { all or false }) do
				local fields = schema.fields(each) or NONE
				local parameters, said = schema.fields(fields.parameters) or NONE, key
				local group = parameters.group
				if type(group) == "string" then said = group .. "." .. key end
				for _, called in ipairs(schema.sorted(parameters)) do
					if called ~= "group" then
						local values = {}
						--: is(values, List(String))
						for _, one in ipairs(schema.items(parameters[called]) or { parameters[called] or "" }) do
							local text = type(one) == "string" and one:gsub('["\r\n]', "") or ""
							values[#values + 1] = text:find("[,;:]") and '"' .. text .. '"' or text
						end
						said = said .. ";" .. called .. "=" .. table.concat(values, ",")
					end
				end
				add(said .. ":" .. text_of(property, fields.value or ""))
			end
		end
		for _, key in ipairs(after) do for _, each in ipairs(schema.items(own[key]) or {}) do component(key, schema.fields(each) or NONE) end end
		add("END:" .. name)
	end
	component(name or format.top, schema.fields(value) or NONE)
	return table.concat(lines, "\r\n") .. "\r\n"
end

return M
