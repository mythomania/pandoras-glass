-- The JSON Schemas that files with data go by, as data.description takes them. Nothing here goes to the network but when somebody calls `get`, with the addresses that the person has seen and agreed to.
--
--   schemas.new({ settings, may, list, home, read_local, kept, keep, fetch }) -> Schemas
--     may(address): whether it's downloaded without asking
--     settings() -> data.schema_settings' Settings, another table once they change. list() -> the list that ships (data.schema_names), or nil. read_local(path) -> the text of an ordinary file, or nil and why
--     kept(address) -> the text that was downloaded from there, or nil. keep(address, text) -> why it can't be kept, or nil
--     fetch(address, is_entered, follows, told): told(text), or told(nil, why, leads_to). is_entered: the person wrote this address themselves, so that it may be on this computer or the local network. follows(address): whether it may go on
--       there; if not, leads_to is that address
--   schemas.pattern_of(path) -> the pattern for that one file
--   find(format, path, text, named) -> a Found; path: where the file is, or nil. text, named: as names.in_file has them
--     description: nil: there is none, or not yet. needs: what has to be downloaded for it, or for the rest of it, as whole addresses. uses: what was downloaded for it. origin: whether the "file" names it, the "settings", or the "list"
--     why: what is wrong with it. unchecked: rules in it that nobody checks here
--   get(all, told): downloads these; told(nil), or told(why). is_always(address): whether it's downloaded without asking. site(address) -> its host
local addresses = require("net.urls")
local descriptions = require("data.description")
local dns = require("net.dns")
local http = require("net.http")
local json = require("web.json")
local percent = require("web.percent_encoding")
local readers = require("net.json_schema")
local schema_names = require("data.schema_names")
local schema_settings = require("data.schema_settings")
local types = require("net.service_types")

local M = {}

--: local Json = json.Json
--: local Settings = schema_settings.Settings
--: Fetched = Function({ Optional(String), Optional(String), Optional(String) }, {})
--: Options = { settings = Function({}, { Settings }), is_downloaded_automatically = Function({ String }, { Boolean }), list = Function({}, { Optional(String) }), home_folder_path = String, read_local = Function({ String }, { Optional(String), Optional(String) }), read_cached_schema = Function({ String }, { Optional(String) }), write_cached_schema = Function({ String, String }, { Optional(String) }), fetch = Function({ String, Boolean, Function({ String }, { Boolean }), Fetched }, {}) }
--: is_data_type(Options)
--: Origin = OneOf("file", "settings", "list")
--: SchemaLookupResult = { origin = Optional(Origin), description = Optional(descriptions.Description), missing_schema_urls = List(String), downloaded_schema_urls = List(String), error_message = Optional(String), unchecked = List(String) }
--: Schemas = { find_schema = Function({ String, Optional(String), String, Optional(String) }, { SchemaLookupResult }), download_schemas = Function({ List(String), Function({ Optional(String) }, {}) }, {}), is_always = Function({ String }, { Boolean }), site = Function({ String }, { String }) }

-- Of one schema (bytes), and how deep it may be.
M.MOST_BYTES = 10 * 2 ^ 20
local DEEPEST = 400

-- Whether that is a name or an address of this computer or the local network, as far as it can be told without asking anybody. The rest is told once it's resolved.
local function is_near(host)
	--: is(host, String)
	--: returns(Boolean)
	local bare = host:gsub("^%[", ""):gsub("%]$", ""):gsub("%.$", "")
	local written = dns.parse_ip_address(bare)
	if written then return not dns.is_public_address(written) end
	return not bare:find(".", 1, true) or bare:find("%.local$") ~= nil or bare:find("%.localhost$") ~= nil or bare:find("%.internal$") ~= nil or bare:find("%.home%.arpa$") ~= nil or bare:find("^[%d.]+$") ~= nil
end
M.is_near = is_near

-- The pattern that only the file at this path fits.
function M.pattern_of(path)
	--: is(path, String)
	--: returns(String)
	return (path:gsub("[%[%]{}*!]", "?"))
end

function M.new(o)
	--: is(o, Options)
	--: returns(Schemas)
	local built, built_with = {}, nil --: is(built, Map(String, SchemaLookupResult)); is(built_with, Optional(Settings))
	-- Where what was asked for leads to instead, which has to be agreed to as well.
	local leads = {} --: is(leads, Map(String, String))

	-- The whole address of what a file or the settings name, or nil and why it isn't one.
	local function whole(said, folder, is_entered)
		--: is(said, String); is(folder, Optional(String)); is(is_entered, Boolean)
		--: returns(Optional(String), Optional(String))
		local read = addresses.parse_url(said)
		if not read then
			local path = said:gsub("^~/", function() return o.home_folder_path .. "/" end)
			if path:sub(1, 1) ~= "/" then
				if not folder then return nil, "Enter the full path of the schema." end
				path = folder .. "/" .. path
			end
			local base = addresses.parse_url("file:///")
			local at = base and addresses.resolve_reference(base, http.percent_encode(path, "/"))
			return at and addresses.serialize_url(at), nil
		end
		read.fragment = nil
		if read.scheme == "file" then return addresses.serialize_url(read), nil end
		if read.scheme ~= "https" and read.scheme ~= "http" then return nil, "Can't open schemas from URLs that begin with " .. read.scheme .. ":." end
		if is_near(read.host) and not is_entered then return nil, "The schema is on this computer or the local network: " .. said .. ". To use it, choose it with “Choose schema…”." end
		-- What a stranger could change on the way isn't taken; most sites have both.
		if read.scheme == "http" and not (is_entered and is_near(read.host)) then
			read.scheme = "https"
			if read.port == 80 then read.port = 443 end
		end
		return addresses.serialize_url(read), nil
	end
	local function path_of(address)
		--: is(address, String)
		--: returns(Optional(String))
		local path = address:match("^file://(/.*)$")
		return path and percent.decode(path) or nil
	end

	local function read(text)
		--: is(text, String)
		--: returns(Optional(Json), Optional(String))
		text = text:gsub("^\239\187\191", "")
		if not json.is_utf8(text) then return nil, "it isn't UTF-8" end
		local value, why = json.parse_with_field_order(text, DEEPEST)
		if value == nil then return nil, "it isn't valid JSON: " .. (why or "") end
		if type(value) ~= "table" or value.discriminator ~= "object" then return nil, "it isn't a schema" end
		return value, nil
	end

	local function build(all, origin)
		--: is(all, List(String)); is(origin, Origin)
		--: returns(SchemaLookupResult)
		local out = { origin = origin, missing_schema_urls = {}, downloaded_schema_urls = {}, unchecked = {} } --: is(out, SchemaLookupResult)
		local parts, names, unchecked, seen, docs = {}, {}, {}, {}, {} --: is(parts, List(types.DataType)); is(names, types.NamedTypes); is(unchecked, Set(String)); is(seen, Set(String)); is(docs, Map(String, Json))
		local function get(address, is_local)
			--: is(address, String); is(is_local, Boolean)
			--: returns(Optional(Json))
			if seen[address] then return docs[address] end
			seen[address] = true
			local path, text, why = path_of(address), nil, nil --: is(text, Optional(String)); is(why, Optional(String))
			if path then
				-- A schema from elsewhere has nothing to look for on this computer.
				if not is_local then return nil end
				text, why = o.read_local(path)
			else
				text = o.read_cached_schema(address)
				if not text then
					out.missing_schema_urls[#out.missing_schema_urls + 1] = leads[address] or address
					return nil
				end
				out.downloaded_schema_urls[#out.downloaded_schema_urls + 1] = address
			end
			local value = nil --: is(value, Optional(Json))
			if text then value, why = read(text) end
			if value == nil then out.error_message = "Can't read the schema " .. (path or address) .. ": " .. (why or "") end
			docs[address] = value
			return value
		end
		for _, address in ipairs(all) do
			local is_local = path_of(address) ~= nil
			local document = get(address, is_local)
			if document == nil then continue end
			local reader = readers.create_type_reader(document, {}, { document_url = address, unchecked_keywords = unchecked, find_document = function(at)
				local own, why = whole(at, nil, false)
				if not own then
					out.error_message = out.error_message or why
					return nil
				end
				return get(own, is_local)
			end })
			parts[#parts + 1] = reader.read_type(document, "")
			reader.read_referenced_types()
			for name, one in pairs(reader.referenced_types) do names[name] = one end
		end
		for word in pairs(unchecked) do out.unchecked[#out.unchecked + 1] = word end
		table.sort(out.unchecked)
		if #parts > 0 then out.description = { data_type = #parts == 1 and parts[1] or { discriminator = "all_of", member_types = parts }, names = names, find_default_text = function() return nil end, initially_expanded_paths = {}, has_all = false, unchecked = out.unchecked } end
		return out
	end

	local NONE = { missing_schema_urls = {}, downloaded_schema_urls = {}, unchecked = {} } --: is(NONE, SchemaLookupResult)
	local function find(format, path, text, named)
		--: is(format, String); is(path, Optional(String)); is(text, String); is(named, Optional(String))
		--: returns(SchemaLookupResult)
		local now = o.settings()
		if built_with ~= now then built, built_with = {}, now end
		if now.disabled_formats[format] then return NONE end
		local said, all, origin = schema_names.in_file(format, text, named), {}, "file" --: is(all, List(String)); is(origin, Origin)
		if said == "none" then return NONE end
		if said then
			-- What the person entered for themselves is allowed, whoever names it as well.
			local is_entered = false
			for _, one in ipairs(now.files) do is_entered = is_entered or one.address == said end
			local address, why = whole(said, path and path:match("^(.*)/"), is_entered)
			if not address then return { origin = "file", missing_schema_urls = {}, downloaded_schema_urls = {}, error_message = why, unchecked = {} } end
			all[1] = address
		elseif path then
			for _, one in ipairs(now.files) do
				if schema_names.fits({ one.pattern }, path) then
					if one.address == "none" then return NONE end
					local address, why = whole(one.address, nil, true)
					if not address then return { origin = "settings", missing_schema_urls = {}, downloaded_schema_urls = {}, error_message = why, unchecked = {} } end
					all[#all + 1], origin = address, "settings"
				end
			end
			if #all == 0 then
				local list = o.list()
				all, origin = list and schema_names.find_listed_schema_urls(list, path) or {}, "list"
			end
		end
		if #all == 0 then return NONE end
		local key = origin .. " " .. table.concat(all, " ")
		local there = built[key]
		if there then return there end
		local new = build(all, origin)
		-- Files on this computer are read again, as they may be what is being worked on.
		if not key:find("file://", 1, true) then built[key] = new end
		return new
	end

	local function site(address)
		--: is(address, String)
		--: returns(String)
		local read = addresses.parse_url(address)
		return read and read.host or address
	end
	local function is_always(address)
		--: is(address, String)
		--: returns(Boolean)
		return o.is_downloaded_automatically(address) and not is_near(site(address))
	end
	return { find_schema = find, site = site, is_always = is_always, download_schemas = function(all, told)
		--: is(all, List(String)); is(told, Function({ Optional(String) }, {}))
		local left, trouble = #all, nil --: is(trouble, Optional(String))
		if left == 0 then return told(nil) end
		local agreed = {} --: is(agreed, Set(String))
		for _, one in ipairs(all) do agreed[one] = true end
		for _, one in ipairs(all) do
			local first = one
			for from, to in pairs(leads) do if to == one then first = from end end
			local is_entered = false
			for _, each in ipairs(o.settings().files) do is_entered = is_entered or whole(each.address, nil, true) == one end
			if is_near(site(one)) and not is_entered then
				trouble, left = "The schema is on this computer or the local network.", left - 1
				continue
			end
			o.fetch(one, is_entered, function(address) return agreed[address] == true or is_always(address) end, function(text, why, leads_to)
				local no = why
				if text then
					local value, wrong = read(text)
					no = value == nil and "Can't read the schema " .. one .. ": " .. (wrong or "") or o.write_cached_schema(first, text)
				elseif leads_to then
					local to, not_so = whole(leads_to, nil, false)
					if to and o.read_cached_schema(first) then no = "The schema has moved to " .. to .. "." elseif to then leads[first], no = to, nil else no = not_so end
				else no = "Can't download " .. one .. ": " .. (why or "") end
				trouble, left = trouble or no, left - 1
				built = {}
				if left == 0 then told(trouble) end
			end)
		end
		if left == 0 then told(trouble) end
	end }
end

return M
