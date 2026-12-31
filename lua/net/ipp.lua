-- Printing (IPP, RFC 8010 and RFC 8011), which nearly every printer of the last twenty years speaks, and CUPS. The names of all attributes, with their
-- types, and of operations and errors come from IANA's registry, which data/net/ipp.txt has. What a printer itself can do, it says.
--
--   ipp.read(text) -> a Registry: what data/net/ipp.txt says
--   ipp.connect(tools, reach, registry, options, done) -> cancel(). options: { path, uri, user }: path: "/ipp/print" for most printers. uri: what the printer
--     is called, "ipp://host/ipp/print". user: a name for its list of jobs, or nil. done(connection, why): the operations are
--     those that this printer has, and what a job can ask for is what it has said it supports
--
-- An operation takes its attributes by name, those of a job as "job-attributes", and for some the "document". It gives { status, message }, and all
-- groups of attributes that came, each as a list: "job-attributes", "printer-attributes".
-- Which attributes an operation needs the registry doesn't have; it's in the text of the RFC. The printer refuses what lacks one.
local http = require("net.http")
local json = require("web.json")
local packets = require("net.ssh_packets")
local routes = require("net.routes")
local schema = require("net.schema")
local services = require("net.service")
local streams = require("net.streams")
local types = require("net.service_types")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: local Type = types.Type
-- One way to write a value: "integer" with its limits, "keyword", ...
--: Kind = { name = String, least = Optional(Number), most = Optional(Number) }
--: Attribute = { is_many = Boolean, kinds = List(Kind), members = Map(String, Attribute) }
--: Attributes = Map(String, Attribute)
--: Registry = { groups = Map(String, Attributes), enums = Map(String, Map(Number, String)), tags = Map(String, Number), group_tags = Map(Number, String), statuses = Map(Number, String) }
--: Options = { path = String, uri = String, user = Optional(String) }
--: Done = Function({ Optional(services.Connection), Optional(String) }, {})

local NONE, NULL = {}, { discriminator = "null" }
--: is(NONE, Fields); is(NULL, Json)
local TEXT = { discriminator = "text" }
--: is(TEXT, Type)

-- "1setOf (type2 keyword | name(MAX))"
local function parse(syntax)
	--: is(syntax, String)
	--: returns(Attribute)
	local kinds, attribute = {}, nil
	--: is(kinds, List(Kind))
	for one in (syntax:gsub("1setOf", ""):gsub("type%d", "") .. "|"):gmatch("(.-)|") do
		local name, least, most = one:match("([%a-]+)%((%-?%w+):(%w+)%)")
		if not name then name, most = one:match("([%a-]+)%((%-?%w+)%)") end
		if not name then name = one:match("%a[%a-]+") end
		if name then kinds[#kinds + 1] = { name = name, least = tonumber(least or ""), most = tonumber(most or "") } end
	end
	attribute = { is_many = syntax:find("1setOf", 1, true) ~= nil, kinds = kinds, members = {} }
	--: is(attribute, Attribute)
	return attribute
end

function M.read(text)
	--: is(text, String)
	--: returns(Registry)
	local registry = { groups = {}, enums = {}, tags = {}, group_tags = {}, statuses = {} }
	--: is(registry, Registry)
	-- Which has the members of which.
	local same = {}
	--: is(same, List({ Attribute, String, String }))
	for line in text:gmatch("[^\n]+") do
		local parts = {}
		--: is(parts, List(String))
		for one in (line .. "\t"):gmatch("(.-)\t") do parts[#parts + 1] = one end
		local kind, a, b, c, d = parts[1], parts[2] or "", parts[3] or "", parts[4] or "", parts[5]
		if kind == "attribute" and d then
			local group = registry.groups[a] or {}
			local own = parse(d)
			if c == "-" then group[b] = group[b] or own
			elseif c == "=" then
				local whole = group[b]
				if whole then same[#same + 1] = { whole, a, d } end
			else
				local whole, member, inner = group[b], c:match("^([^/]*)/?(.*)$")
				if whole and inner and inner ~= "" then whole = whole.members[member or ""] end
				if whole then whole.members[inner ~= "" and inner or c] = own end
			end
			registry.groups[a] = group
		elseif kind == "enum" then
			local values = registry.enums[a] or {}
			local number = tonumber(b:match("^(%w+)%f[^%w-]") or "")
			if number and not c:find(" ", 1, true) then values[number] = c end
			registry.enums[a] = values
		elseif kind == "group" then registry.group_tags[tonumber(a) or 0] = (b:gsub("%-tag$", ""))
		elseif kind == "syntax" then registry.tags[b:match("^%S+") or b] = tonumber(a) or 0
		elseif kind == "status" then
			-- The rest are ranges.
			local number = tonumber(a)
			if number then registry.statuses[number] = b end
		end
	end
	for _, one in ipairs(same) do
		local attribute, called = one[1], one[3]
		-- What isn't in the same collection is in that of jobs.
		local other = (registry.groups[one[2]] or {})[called] or (registry.groups["Job Template"] or {})[called] or (registry.groups.Operation or {})[called]
		if other then for name, member in pairs(other.members) do attribute.members[name] = attribute.members[name] or member end end
	end
	return registry
end

-- "finishings-supported" has the numbers of "finishings".
local function enum_of(registry, name)
	--: is(registry, Registry)
	--: is(name, String)
	--: returns(Optional(Map(Number, String)))
	return registry.enums[name] or registry.enums[(name:gsub("%-supported$", ""):gsub("%-default$", ""):gsub("%-ready$", ""):gsub("%-actual$", ""))]
		or registry.enums[(name:gsub("%-default$", ""):gsub("%-ready$", "")) .. "-supported"]
end

-- Tags by the names that the syntaxes have, where the two differ (RFC 8010, section 3.9).
local TAGS = { text = "textWithoutLanguage", name = "nameWithoutLanguage", octetString = "octetString", collection = "begCollection" }
--: is(TAGS, Map(String, String))
local IS_TEXT = { text = true, name = true, keyword = true, uri = true, uriScheme = true, charset = true, naturalLanguage = true, mimeMediaType = true, textWithLanguage = true, nameWithLanguage = true }
--: is(IS_TEXT, Set(String))

local function type_of(registry, name, attribute)
	--: is(registry, Registry)
	--: is(name, String)
	--: is(attribute, Attribute)
	--: returns(Type)
	local list = {}
	--: is(list, List(Type))
	local function whole(kind)
		--: is(kind, Kind)
		--: returns(Type)
		return { discriminator = "number", is_integer = true, min_value = kind.least, max_value = kind.most }
	end
	local has_text = false
	for _, kind in ipairs(attribute.kinds) do
		local called = kind.name
		if IS_TEXT[called] then
			if not has_text then list[#list + 1] = TEXT end
			has_text = true
		elseif called == "integer" then list[#list + 1] = whole(kind)
		elseif called == "boolean" then list[#list + 1] = { discriminator = "boolean" }
		elseif called == "enum" then
			local choices = {}
			--: is(choices, List(String))
			for _, one in pairs(enum_of(registry, name) or {}) do choices[#choices + 1] = one end
			table.sort(choices)
			if #choices > 0 then list[#list + 1] = { discriminator = "text", choices = choices } end
			-- A printer can have its own.
			list[#list + 1] = { discriminator = "number", is_integer = true }
		elseif called == "rangeOfInteger" then list[#list + 1] = { discriminator = "record", fields = { { name = "from", data_type = whole(kind), is_required = true }, { name = "to", data_type = whole(kind), is_required = true } }, additional_fields_type = nil }
		elseif called == "resolution" then
			local number = { discriminator = "number", is_integer = true }
			--: is(number, Type)
			list[#list + 1] = { discriminator = "record", fields = { { name = "x", data_type = number, is_required = true }, { name = "y", data_type = number, is_required = true }, { name = "per", data_type = { discriminator = "text", choices = { "inch", "cm" } }, is_required = true } }, additional_fields_type = nil }
		elseif called == "dateTime" then list[#list + 1] = { discriminator = "text", format = "date-time" }
		elseif called == "octetString" then list[#list + 1] = { discriminator = "bytes" }
		elseif called == "collection" then
			local fields = {}
			--: is(fields, List(types.Field))
			for member, own in pairs(attribute.members) do fields[#fields + 1] = { name = member, data_type = type_of(registry, member, own), is_required = false } end
			table.sort(fields, function(x, y) return x.name < y.name end)
			list[#list + 1] = { discriminator = "record", fields = fields, additional_fields_type = types.anything("a printer can have more") }
		elseif called == "no-value" or called == "unknown" then list[#list + 1] = { discriminator = "null" }
		else list[#list + 1] = types.anything("a syntax that isn't known: " .. called) end
	end
	local several = { discriminator = "either", types = list }
	--: is(several, Type)
	local own = #list > 1 and several or list[1] or types.anything("no syntax")
	if attribute.is_many then return { discriminator = "list", element_type = own } end
	return own
end

-- Writing (RFC 8010, section 3).
local function short(text)
	--: is(text, String)
	--: returns(String)
	return packets.encode_integer(#text, 2) .. text
end
local function signed(value)
	--: is(value, Number)
	return packets.encode_integer(value % 2 ^ 32, 4)
end
local write_attribute
-- The first way that fits: its tag, the bytes, and whatever follows it.
local function encode(registry, name, attribute, value)
	--: is(registry, Registry)
	--: is(name, String)
	--: is(attribute, Optional(Attribute))
	--: is(value, Json)
	--: returns(Optional(Number), String, String)
	local function tag(called)
		--: is(called, String)
		--: returns(Number)
		return registry.tags[TAGS[called] or called] or 0
	end
	local kinds = attribute and attribute.kinds or {}
	if #kinds == 0 then
		local usual = type(value) == "number" and "integer" or type(value) == "boolean" and "boolean" or type(value) == "string" and "keyword" or "collection"
		kinds = { { name = usual, least = nil, most = nil } }
	end
	local record, is_null = schema.fields(value), type(value) == "table" and value.discriminator == "null"
	for _, kind in ipairs(kinds) do
		local called = kind.name
		if is_null then
			if called == "no-value" or called == "unknown" then return tag(called), "", "" end
		elseif called == "integer" and type(value) == "number" then return tag(called), signed(value), ""
		elseif called == "boolean" and type(value) == "boolean" then return tag(called), value and "\1" or "\0", ""
		elseif called == "enum" and type(value) == "number" then return tag(called), signed(value), ""
		elseif called == "enum" and type(value) == "string" then
			for number, one in pairs(enum_of(registry, name) or {}) do if one == value then return tag(called), signed(number), "" end end
		-- A keyword is only in small letters; whatever else is a name, if both are allowed.
		elseif called == "keyword" and type(value) == "string" and (#kinds == 1 or not value:find("[^%l%d._-]")) then return tag(called), value, ""
		elseif called ~= "keyword" and (IS_TEXT[called] or called == "octetString") and type(value) == "string" then return tag(called), value, ""
		elseif called == "rangeOfInteger" and record then
			local from, to = record.from, record.to
			if type(from) == "number" and type(to) == "number" then return tag(called), signed(from) .. signed(to), "" end
		elseif called == "resolution" and record then
			local x, y = record.x, record.y
			if type(x) == "number" and type(y) == "number" then return tag(called), signed(x) .. signed(y) .. (record.per == "cm" and "\4" or "\3"), "" end
		elseif called == "collection" and record then
			local parts = {}
			--: is(parts, List(String))
			for _, member in ipairs(schema.sorted(record)) do
				local own, one = attribute and attribute.members[member], record[member]
				if one ~= nil then parts[#parts + 1] = write_attribute(registry, member, own, one, true) end
			end
			return tag(called), "", table.concat(parts) .. string.char(tag("endCollection")) .. "\0\0\0\0"
		elseif called == "dateTime" and type(value) == "string" then
			local year, month, day, hour, minute, second, zone = value:match("^(%d+)-(%d+)-(%d+)T(%d+):(%d+):(%d+)[%.%d]*(.*)$")
			if year then
				local sign, zone_hour, zone_minute = (zone or ""):match("^([+-])(%d%d):?(%d%d)$")
				local bytes = packets.encode_integer(tonumber(year) or 0, 2) .. string.char(tonumber(month) or 1, tonumber(day) or 1, tonumber(hour) or 0, tonumber(minute) or 0, tonumber(second) or 0, 0)
				return tag(called), bytes .. (sign or "+") .. string.char(tonumber(zone_hour) or 0, tonumber(zone_minute) or 0), ""
			end
		end
	end
	return nil, "", ""
end

function write_attribute(registry, name, attribute, value, is_member)
	--: is(registry, Registry)
	--: is(name, String)
	--: is(attribute, Optional(Attribute))
	--: is(value, Json)
	--: is(is_member, Boolean)
	--: returns(String)
	local items = schema.items(value) or { value }
	local parts = {}
	--: is(parts, List(String))
	-- A member has its name as a value of its own (section 3.1.7).
	if is_member then parts[1] = string.char(registry.tags.memberAttrName or 0x4A) .. "\0\0" .. short(name) end
	for i, one in ipairs(items) do
		local tag, bytes, after = encode(registry, name, attribute, one)
		if not tag then error(name .. ": this value can't be written", 0) end
		parts[#parts + 1] = string.char(tag) .. short(i == 1 and not is_member and name or "") .. short(bytes) .. after
	end
	return table.concat(parts)
end

-- Reading. A value says itself what it is.
--: Reader = { text = String, at = Number, registry = Registry }
local function value_at(self, tag, name, length, attribute)
	--: is(self, Reader)
	--: is(tag, Number)
	--: is(name, String)
	--: is(length, Number)
	--: is(attribute, Optional(Attribute))
	--: returns(Json)
	local text, at, tags = self.text, self.at, self.registry.tags
	local bytes = text:sub(at, at + length - 1)
	self.at = at + length
	local function whole(from)
		--: is(from, Number)
		--: returns(Number)
		local n = packets.decode_integer(bytes, from, 4) or 0
		return n >= 2 ^ 31 and n - 2 ^ 32 or n
	end
	if tag == tags.integer then return whole(1)
	elseif tag == tags.enum then
		local names = enum_of(self.registry, name)
		return names and names[whole(1)] or whole(1)
	elseif tag == tags.boolean then return bytes == "\1"
	elseif tag == tags.rangeOfInteger then return { discriminator = "object", fields = { from = whole(1), to = whole(5) } }
	elseif tag == tags.resolution then return { discriminator = "object", fields = { x = whole(1), y = whole(5), per = bytes:byte(9) == 4 and "cm" or "inch" } }
	elseif tag == tags.dateTime and #bytes >= 11 then
		local function at_(i)
			--: is(i, Number)
			--: returns(String)
			return ("%02d"):format(bytes:byte(i) or 0)
		end
		return ("%04d"):format(packets.decode_integer(bytes, 1, 2) or 0) .. "-" .. at_(3) .. "-" .. at_(4) .. "T" .. at_(5) .. ":" .. at_(6) .. ":" .. at_(7) .. bytes:sub(9, 9) .. at_(10) .. ":" .. at_(11)
	elseif tag == tags.textWithLanguage or tag == tags.nameWithLanguage then
		local skipped = packets.decode_integer(bytes, 1, 2) or 0
		return bytes:sub(5 + skipped)
	elseif tag == tags.begCollection then
		-- lists: the items of those fields that have several.
		local fields, lists, member = {}, {}, nil
		--: is(fields, Fields); is(lists, Map(String, List(Json))); is(member, Optional(String))
		while self.at + 4 <= #text do
			local own_tag = text:byte(self.at) or 0
			local name_length = packets.decode_integer(text, self.at + 1, 2) or 0
			local value_length = packets.decode_integer(text, self.at + 3 + name_length, 2) or 0
			self.at = self.at + 5 + name_length
			if own_tag == tags.endCollection then
				self.at = self.at + value_length
				break
			end
			if own_tag == tags.memberAttrName then
				member = text:sub(self.at, self.at + value_length - 1)
				self.at = self.at + value_length
			else
				local key = member or "?"
				local own = attribute and attribute.members[key]
				local value, before = value_at(self, own_tag, key, value_length, own), fields[key]
				local items = lists[key]
				if items then items[#items + 1] = value
				elseif before ~= nil or own and own.is_many then
					local new = before ~= nil and { before, value } or { value } --: is(new, List(Json))
					lists[key], fields[key] = new, { discriminator = "list", items = new }
				else fields[key] = value end
			end
		end
		return { discriminator = "object", fields = fields }
	elseif tag < 0x20 then return NULL end
	return bytes
end

-- By the group that an attribute comes in: where the registry has it.
local COLLECTIONS = { ["operation-attributes"] = { "Operation" }, ["job-attributes"] = { "Job Status", "Job Template", "Job Description" }, ["printer-attributes"] = { "Printer Description", "Printer Status", "Job Template" },
	["subscription-attributes"] = { "Subscription Template", "Subscription Status" }, ["event-notification-attributes"] = { "Event Notifications", "Subscription Status" }, ["document-attributes"] = { "Document Status", "Document Template" },
	["resource-attributes"] = { "Resource Status", "Resource Description" }, ["system-attributes"] = { "System Status", "System Description" } }
--: is(COLLECTIONS, Map(String, List(String)))
local function attribute_of(registry, group, name)
	--: is(registry, Registry)
	--: is(group, String)
	--: is(name, String)
	--: returns(Optional(Attribute))
	for _, one in ipairs(COLLECTIONS[group] or {}) do
		local own = (registry.groups[one] or {})[name]
		if own then return own end
	end
	return nil
end

-- The status, and the groups by name, each a list of records.
function M.parse(registry, text)
	--: is(registry, Registry)
	--: is(text, String)
	--: returns(Optional(Number), Optional(Map(String, List(Json))))
	local status = packets.decode_integer(text, 3, 2)
	if not status or #text < 9 then return nil end
	local self = { text = text, at = 9, registry = registry }
	--: is(self, Reader)
	local groups = {}
	--: is(groups, Map(String, List(Fields)))
	-- lists: the items of those fields of `now` that have several.
	local group, now, last, lists = "", nil, "", {}
	--: is(now, Optional(Fields)); is(lists, Map(String, List(Json)))
	while self.at <= #text do
		local tag = text:byte(self.at) or 3
		if tag == 3 then break end
		if tag < 0x10 then
			group = registry.group_tags[tag] or "unknown"
			local list = groups[group] or {}
			list[#list + 1] = {}
			groups[group], now, lists = list, list[#list], {}
			self.at = self.at + 1
		else
			local name_length = packets.decode_integer(text, self.at + 1, 2)
			local value_length = name_length and packets.decode_integer(text, self.at + 3 + name_length, 2)
			if not name_length or not value_length or self.at + 4 + name_length + value_length > #text then return nil end
			local name = text:sub(self.at + 3, self.at + 2 + name_length)
			self.at = self.at + 5 + name_length
			local is_more = name == ""
			if is_more then name = last end
			last = name
			local own = attribute_of(registry, group, name)
			local value = value_at(self, tag, name, value_length, own)
			if now then
				local before = now[name]
				local items = is_more and lists[name]
				if items then items[#items + 1] = value
				elseif is_more and before ~= nil or own and own.is_many and tag >= 0x20 then
					local new = is_more and before ~= nil and { before, value } or { value } --: is(new, List(Json))
					lists[name], now[name] = new, { discriminator = "list", items = new }
				else lists[name], now[name] = nil, value end
			end
		end
	end
	local out = {} --: is(out, Map(String, List(Json)))
	for name, list in pairs(groups) do
		local all = {} --: is(all, List(Json))
		for i, fields in ipairs(list) do all[i] = { discriminator = "object", fields = fields } end
		out[name] = all
	end
	return status, out
end

-- What the text of RFC 8011, section 4, and its extensions say of single operations. Everything else is unknown.
local HAS_DOCUMENT = { ["Print-Job"] = true, ["Send-Document"] = true, ["Validate-Job"] = false }
--: is(HAS_DOCUMENT, Map(String, Boolean))
local HAS_JOB = { ["Print-Job"] = true, ["Print-URI"] = true, ["Validate-Job"] = true, ["Create-Job"] = true, ["Set-Job-Attributes"] = true }
--: is(HAS_JOB, Set(String))
local HAS_SUBSCRIPTION = { ["Create-Printer-Subscriptions"] = true, ["Create-Job-Subscriptions"] = true, ["Create-Job"] = true, ["Print-Job"] = true }
--: is(HAS_SUBSCRIPTION, Set(String))

-- Operations by name, with the number of each. can: what the printer has said of itself, or nil for all that the registry has.
local function describe(registry, can)
	--: is(registry, Registry)
	--: is(can, Optional(Fields))
	--: returns(services.Service, Map(String, Number))
	local own = can or NONE
	local function record(group, narrow)
		--: is(group, String)
		--: is(narrow, Boolean)
		--: returns(types.Record)
		local fields = {}
		--: is(fields, List(types.Field))
		for name, attribute in pairs(registry.groups[group] or {}) do
			local type_ = type_of(registry, name, attribute)
			local supported = own[name .. "-supported"]
			if not narrow or not can or supported ~= nil then
				-- What a job can ask for is what "-supported" lists, where that is a list of words or a range.
				local texts, limits = {}, narrow and schema.items(supported) and nil or schema.fields(supported)
				--: is(texts, List(String))
				for _, one in ipairs(narrow and schema.items(supported) or {}) do if type(one) == "string" then texts[#texts + 1] = one end end
				local narrowed = nil
				--: is(narrowed, Optional(Type))
				local from, to = (limits or NONE).from, (limits or NONE).to
				if #texts > 0 and attribute.kinds[1] and (attribute.kinds[1].name == "keyword" or attribute.kinds[1].name == "enum") then narrowed = { discriminator = "text", choices = texts }
				elseif narrow and type(from) == "number" and type(to) == "number" then narrowed = { discriminator = "number", is_integer = true, min_value = from, max_value = to } end
				local whole = narrowed and attribute.is_many
				local listed = { discriminator = "list", element_type = narrowed or type_ }
				--: is(listed, Type)
				fields[#fields + 1] = { name = name, data_type = whole and listed or narrowed or type_, is_required = false, default_value = narrow and own[name .. "-default"] or nil }
			end
		end
		table.sort(fields, function(a, b) return a.name < b.name end)
		return { discriminator = "record", fields = fields, additional_fields_type = types.anything("a printer can have more") }
	end
	local names, numbers, operations = {}, {}, {}
	--: is(names, types.Names); is(numbers, Map(String, Number)); is(operations, List(services.Operation))
	names["Job"] = record("Job Template", true)
	names["Subscription"] = record("Subscription Template", false)
	local gives = { { name = "status", data_type = TEXT, is_required = true }, { name = "message", data_type = TEXT, is_required = true } }
	--: is(gives, List(types.Field))
	for _, group in pairs(registry.group_tags) do
		if COLLECTIONS[group] and group ~= "operation-attributes" then
			local fields, seen = {}, {}
			--: is(fields, List(types.Field)); is(seen, Set(String))
			for _, one in ipairs(COLLECTIONS[group] or {}) do
				for _, field in ipairs(record(one, false).fields) do
					if not seen[field.name] then
						seen[field.name] = true
						fields[#fields + 1] = field
					end
				end
			end
			names[group] = { discriminator = "record", fields = fields, additional_fields_type = types.anything("a printer can have more") }
			local of = { discriminator = "named", name = group }
			--: is(of, Type)
			gives[#gives + 1] = { name = group, data_type = { discriminator = "list", element_type = of }, is_required = false }
		end
	end
	table.sort(gives, function(a, b) return a.name < b.name end)
	names["Answer"] = { discriminator = "record", fields = gives, additional_fields_type = types.anything("") }
	local supported = {}
	--: is(supported, Set(String))
	for _, one in ipairs(schema.items(own["operations-supported"]) or {}) do if type(one) == "string" then supported[one] = true end end
	-- Those that have to be there are filled in by connect.
	local base = {}
	--: is(base, List(types.Field))
	for _, field in ipairs(record("Operation", false).fields) do
		if field.name ~= "attributes-charset" and field.name ~= "attributes-natural-language" then base[#base + 1] = field end
	end
	for number, name in pairs(registry.enums["operations-supported"] or {}) do
		local is_there = not name:find("%s") and (not can or supported[name])
		if is_there then
			local fields = {}
			--: is(fields, List(types.Field))
			for _, field in ipairs(base) do fields[#fields + 1] = field end
			if HAS_JOB[name] then fields[#fields + 1] = { name = "job-attributes", data_type = { discriminator = "named", name = "Job" }, is_required = false } end
			if HAS_SUBSCRIPTION[name] then fields[#fields + 1] = { name = "subscription-attributes", data_type = { discriminator = "named", name = "Subscription" }, is_required = false } end
			if HAS_DOCUMENT[name] then fields[#fields + 1] = { name = "document", data_type = { discriminator = "bytes" }, is_required = true } end
			numbers[name] = number
			local effect = (name:find("^Get%-") or name:find("^Validate%-")) and "none" or (name:find("^Cancel%-") or name:find("^Set%-")) and "once" or name:find("^Print%-") and "each" or "unknown"
			--: is(effect, OneOf("none", "once", "each", "unknown"))
			operations[#operations + 1] = { name = name, about = "", takes = { discriminator = "record", fields = fields, additional_fields_type = types.anything("a printer can have more") }, gives = { discriminator = "named", name = "Answer" }, effect = effect, is_in_parts = false, is_old = false }
		end
	end
	table.sort(operations, function(a, b) return a.name < b.name end)
	local called = own["printer-name"]
	return { name = type(called) == "string" and called or "IPP", description = "", operations = operations, names = names, gaps = {} }, numbers
end
M.describe = describe

function M.request(registry, number, options, arguments)
	--: is(registry, Registry)
	--: is(number, Number)
	--: is(options, Options)
	--: is(arguments, services.Arguments)
	--: returns(String)
	local parts = { "\2\0", packets.encode_integer(number, 2), "\0\0\0\1", "\1" }
	--: is(parts, List(String))
	local function add(group, name, value)
		--: is(group, String)
		--: is(name, String)
		--: is(value, Json)
		--: returns()
		parts[#parts + 1] = write_attribute(registry, name, attribute_of(registry, group, name), value, false)
	end
	-- The first ones have an order (RFC 8011, section 4.1.4).
	local rest = { ["printer-uri"] = options.uri, ["requesting-user-name"] = options.user }
	--: is(rest, Fields)
	for name, value in pairs(arguments) do rest[name] = value end
	-- Whoever names a job by its address has no use for the printer's.
	if rest["job-uri"] ~= nil then rest["printer-uri"] = nil end
	add("operation-attributes", "attributes-charset", "utf-8")
	add("operation-attributes", "attributes-natural-language", "en")
	for _, name in ipairs({ "printer-uri", "job-uri", "job-id" }) do
		local value = rest[name]
		if value ~= nil then add("operation-attributes", name, value) end
		rest[name] = nil
	end
	local groups = { "job-attributes", "subscription-attributes" }
	for _, name in ipairs(schema.sorted(rest)) do
		local value = rest[name]
		if value ~= nil and name ~= "document" and name ~= groups[1] and name ~= groups[2] then add("operation-attributes", name, value) end
	end
	for i, group in ipairs(groups) do
		local own = schema.fields(rest[group])
		if own then
			parts[#parts + 1] = i == 1 and "\2" or "\6"
			for _, name in ipairs(schema.sorted(own)) do
				local value = own[name]
				if value ~= nil then add(group, name, value) end
			end
		end
	end
	local document = rest.document
	return table.concat(parts) .. "\3" .. (type(document) == "string" and document or "")
end

function M.connect(tools, reach, registry, options, done)
	--: is(tools, routes.HttpServiceDependencies)
	--: is(reach, streams.Connector)
	--: is(registry, Registry)
	--: is(options, Options)
	--: is(done, Done)
	--: returns(Function({}, {}))
	local BYTES = { discriminator = "bytes" }
	--: is(BYTES, Type)
	local inner = { name = "", description = "", operations = { { name = "ask", about = "", takes = { discriminator = "record", fields = { { name = "body", data_type = BYTES, is_required = true } }, additional_fields_type = nil }, gives = BYTES, effect = "unknown", is_in_parts = false, is_old = false } }, names = {}, gaps = {} }
	--: is(inner, services.Service)
	local below = routes.connect(tools, reach, inner, { ask = { method = "POST", path = options.path, places = {}, body = { field = "body", media = "application/ipp", type = BYTES },
		answers = { { status = "2XX", media = "application/ipp", type = BYTES, headers = {} } }, keys = {}, headers = {} } }, { base = "", headers = {} })
	local function ask(number, arguments, hearing)
		--: is(number, Number)
		--: is(arguments, services.Arguments)
		--: is(hearing, services.Hearing)
		--: returns(services.Call)
		local worked, text_or_why = pcall(function() return M.request(registry, number, options, arguments) end)
		if not worked then
			tools.schedule(function() hearing.on_ended({ discriminator = "wrong", problems = { text_or_why } }) end, tools.now_ms())
			return { cancel = function() end }
		end
		return below.call("ask", { body = text_or_why }, { progress = hearing.progress, on_ended = function(outcome)
			if outcome.discriminator ~= "answer" then return hearing.on_ended(outcome) end
			local body = outcome.value
			local status, groups = M.parse(registry, type(body) == "string" and body or "")
			if not status or not groups then return hearing.on_ended({ discriminator = "broken", error_message = "an answer that isn't IPP" }) end
			local name = registry.statuses[status] or ("0x%04x"):format(status)
			local fields = { status = name, message = "" }
			--: is(fields, Fields)
			for group, list in pairs(groups) do if group ~= "operation-attributes" then fields[group] = { discriminator = "list", items = list } end end
			local own = groups["operation-attributes"]
			local message = (schema.fields(own and own[1]) or NONE)["status-message"]
			if type(message) == "string" then fields.message = message end
			local value = { discriminator = "object", fields = fields }
			--: is(value, Json)
			if status < 0x400 then return hearing.on_ended({ discriminator = "answer", value = value, notes = {} }) end
			local reason = type(message) == "string" and message or name
			-- The printer is busy or away for a moment, or another job is in its way.
			if name:find("busy") or name:find("unavailable") or name:find("temporary") or name:find("not%-accepting") then return hearing.on_ended({ discriminator = "not now", error_message = reason, after_ms = nil }) end
			hearing.on_ended({ discriminator = "refused", code = name, error_message = reason, value = value })
		end })
	end
	local call = ask(0x000B, { ["requested-attributes"] = { discriminator = "list", items = { "all", "media-col-database" } } }, { on_ended = function(outcome)
		if outcome.discriminator ~= "answer" then
			local why = outcome.discriminator
			if outcome.discriminator == "refused" then why = outcome.error_message elseif outcome.discriminator == "not now" then why = outcome.error_message elseif outcome.discriminator == "unclear" then why = outcome.error_message elseif outcome.discriminator == "broken" then why = outcome.error_message else why = "stopped" end
			return done(nil, why)
		end
		local printers = schema.items((schema.fields(outcome.value) or NONE)["printer-attributes"])
		local service_description, numbers = describe(registry, schema.fields(printers and printers[1]))
		done({ service_description = service_description, call = function(name, arguments, hearing)
			--: is(name, String)
			--: is(arguments, services.Arguments)
			--: is(hearing, services.Hearing)
			local problems = services.check_arguments(service_description, name, arguments)
			if problems then
				local is_over = false
				local function ended(own)
					--: is(own, services.CallOutcome)
					--: returns()
					if not is_over then is_over = true hearing.on_ended(own) end
				end
				tools.schedule(function() ended({ discriminator = "wrong", problems = problems }) end, tools.now_ms())
				return { cancel = function() ended({ discriminator = "stopped", was_sent = false }) end }
			end
			return ask(numbers[name] or 0, arguments, hearing)
		end }, nil)
	end })
	return call.cancel
end

return M
