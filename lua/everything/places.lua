-- Where a window is: a thing at its address, or what a function that only reads gives there. It can be written down, and leads to the same again after a new start.
--
--   Place: at: a way (web.reaching) without its hash, so that it's what is there by then; "" for the start page. name, given: of the function whose value it is, or nil: the thing itself.
--     inside: from there into the value, by the names of fields and the numbers of what is in lists, for what has no address of its own
--   Crumb: one of the things on the way there. place: nil for what can't be shown by itself
--
--   places.start: the start page
--   places.of(address) -> the Place of a thing
--   places.key(place) -> a text that is the same for the same place
--   places.crumbs(place, types, begins) -> List(Crumb), the last one is the place. begins: which type is at the beginning of a way: { open = "everything.opener.Opener" }
--   places.write(place), places.read(json) -> a Place, or nil
local described = require("web.described")
local http = require("web.http")
local json = require("web.json")
local values = require("web.values")
local words = require("everything.words")

local M = {}

--: local Json = json.Json
--: local Kind = described.Kind
--: Place = { at = String, name = Optional(String), given = Optional(Json), inside = List(String) }
--: Crumb = { text = String, place = Optional(Place) }

M.start = { at = "", inside = {} } --: is(M.start, Place)

function M.of(address)
	--: is(address, String)
	local inside = {} --: is(inside, List(String))
	return { at = address:match("^[^#]*") or "", inside = inside }
end
--: is_function(M.of, { String }, { Place })

function M.key(place)
	--: is(place, Place)
	local given = place.given
	return table.concat({ place.at, place.name or "", given ~= nil and json.write_any(given) or "", table.concat(place.inside, "/") }, " ")
end
--: is_function(M.key, { Place }, { String })

-- The first text in what a function was given, which is what a person typed there.
local function first_text(given)
	--: is(given, Json)
	if type(given) == "string" then return given end
	if type(given) ~= "table" then return nil end
	if given.is == "object" then
		local names = {} --: is(names, List(String))
		for name in pairs(given.fields) do names[#names + 1] = name end
		table.sort(names)
		for _, name in ipairs(names) do
			local one = given.fields[name]
			local text = one ~= nil and name ~= "at" and name ~= "is" and first_text(one) or nil
			if text then return text end
		end
		return nil
	elseif given.is == "list" then
		for _, one in ipairs(given.items) do
			local text = first_text(one)
			if text then return text end
		end
		return nil
	else return nil end
end
--: is_function(first_text, { Json }, { Optional(String) })

local function called(name, given)
	--: is(name, String)
	--: is(given, Optional(Json))
	local text = given ~= nil and first_text(given) or nil
	return text and words.line(text) or words.label(name)
end
--: is_function(called, { String, Optional(Json) }, { String })

-- What is around the one that matters: whether it's there, and what was lost.
local function bare(kind)
	--: is(kind, Optional(Kind))
	while kind and (kind.is == "optional" or kind.is == "with losses") do kind = kind.of end
	return kind
end
--: is_function(bare, { Optional(Kind) }, { Optional(Kind) })
M.bare = bare

-- The records that a type can be.
local function records(types, name, all)
	--: is(types, described.Types)
	--: is(name, String)
	--: is(all, List(described.Record))
	local own = types[name]
	if not own then return all end
	if own.is == "record" then all[#all + 1] = own
	elseif own.is == "cases" then for _, one in ipairs(own.of) do records(types, one, all) end
	else return all end
	return all
end
--: is_function(records, { described.Types, String, List(described.Record) }, { List(described.Record) })

function M.crumbs(place, types, begins)
	--: is(place, Place)
	--: is(types, described.Types)
	--: is(begins, Map(String, String))
	local all = {} --: is(all, List(Crumb))
	if place.at == "" then return all end
	local kind, way, pending = nil, "", nil
	--: is(kind, Optional(Kind)); is(way, String); is(pending, Optional(String))
	local function add(text)
		--: is(text, String)
		all[#all + 1] = { text = text, place = M.of(way) }
		pending = nil
	end
	for part in (place.at .. "/"):gmatch("([^/]*)/") do
		local before = way
		way = way == "" and part or way .. "/" .. part
		local now = bare(kind)
		if before == "" then
			local begin = begins[part]
			kind = begin and { is = "type", name = begin } or nil
			if not begin then pending = "What came of it" end
		elseif now and (now.is == "list" or now.is == "part") then
			local text = http.decoded(part)
			add(part:sub(1, 1) == "~" and "No. " .. part:sub(2) or words.line(text))
			kind = now.of
		elseif now and now.is == "type" then
			local name, given_text = part:match("^[%w_]*") or "", part:match("=(.*)$")
			kind = nil
			for _, record in ipairs(records(types, now.name, {})) do
				for _, field in ipairs(record.fields) do if field.name == name then kind = field.kind end end
				for _, one in ipairs(record.functions) do if one.name == name then kind = one.gives end end
				if kind then break end
			end
			local given = given_text and json.read_any(http.decoded(given_text)) or nil
			if given_text then add(called(name, given)) else pending = words.label(name) end
		else kind, pending = nil, nil end
	end
	if pending then add(pending) end
	local name = place.name
	if name then
		all[#all + 1] = { text = called(name, place.given), place = { at = place.at, name = name, given = place.given, inside = {} } }
	end
	for _, step in ipairs(place.inside) do
		if step ~= "items" then all[#all + 1] = { text = step:find("^%d+$") and "No. " .. step or words.label(step), place = nil } end
	end
	return all
end
--: is_function(M.crumbs, { Place, described.Types, Map(String, String) }, { List(Crumb) })

function M.write(place)
	--: is(place, Place)
	local inside = {} --: is(inside, List(Json))
	for i, one in ipairs(place.inside) do inside[i] = one end
	local fields = { at = place.at, inside = { is = "list", items = inside } } --: is(fields, Map(String, Json))
	if place.name then fields.name = place.name end
	if place.given ~= nil then fields.given = place.given end
	return { is = "object", fields = fields }
end
--: is_function(M.write, { Place }, { Json })

function M.read(value)
	--: is(value, Optional(Json))
	if type(value) ~= "table" or value.is ~= "object" then return nil end
	local at, name, inside, steps = value.fields.at, value.fields.name, value.fields.inside, {}
	--: is(steps, List(String))
	if type(at) ~= "string" then return nil end
	for _, one in ipairs(values.is_list(inside) and values.items(inside) or {}) do if type(one) == "string" then steps[#steps + 1] = one end end
	return { at = at, name = type(name) == "string" and name or nil, given = value.fields.given, inside = steps }
end
--: is_function(M.read, { Optional(Json) }, { Optional(Place) })

return M
