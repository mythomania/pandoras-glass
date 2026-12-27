-- A thing at an address, read from web.carried's JSON.
--
--   Thing:
--     at: its address without the version hash, which refers to whatever is there now
--     seen: the address with the hash of the version that was read, or `at` if there is none. Use it for changes, so that they fail if something else is there by then
--     type: its full type name. name: its display name, or "". value: its fields. can: the available functions
--
--   thing.read(types, name, json) -> a Thing of that type, or of the case that it specifies; nil if it isn't one
--   thing.part(types, thing, wanted) -> the thing itself, or the part of it, that has this type; nil if there is none. For example, an entry of a folder contains a file
--   thing.place(address) -> the address without the hash. thing.told_by(thing) -> what identifies its version, or nil
--   thing.record(types, thing) -> its type's definition, or nil
--   thing.place_of(at) -> the address of its folder and its name there, or nil
--   thing.list(reach, types, folder_at, told): told(all current entries), or told(nil, why)
--   thing.in_folder(reach, folder_at, name) -> the address of the entry with this name
local texts = require("unicode.texts")
local described = require("web.described")
local percent = require("web.percent")
local json = require("web.json")
local reaching = require("everything.reach")
local results = require("results")
local values = require("web.values")

local M = {}

--: local Json = json.Json
--: Thing = { at = String, seen = String, type = String, name = String, value = Map(String, Json), can = Set(String) }

local function record_of(types, name, value)
	--: is(types, described.Types)
	--: is(name, String)
	--: is(value, Map(String, Json))
	local own = types[name]
	if not own then return nil end
	if own.is == "record" then return own, name end
	if own.is == "cases" then
		local says = value[own.field]
		for _, one in ipairs(own.of) do
			local record = types[one]
			if record and record.is == "record" then
				for _, field in ipairs(record.fields) do
					local kind = field.kind
					if field.name == own.field and kind.is == "just" and kind.text == says then return record, one end
				end
			else return nil end
		end
	else return nil end
	return nil
end
--: is_function(record_of, { described.Types, String, Map(String, Json) }, { Optional(described.Record), Optional(String) })

-- The address without the version hash.
function M.place(at)
	--: is(at, String)
	return at:match("^[^#]*") or ""
end
--: is_function(M.place, { String }, { String })

-- folders.folder's told_by; nil: unknown. For a folder, it only identifies the folder; for a file, also its content.
function M.told_by(thing)
	--: is(thing, Thing)
	local own = thing.value.told_by
	return type(own) == "string" and own ~= "" and own or nil
end
--: is_function(M.told_by, { Thing }, { Optional(String) })

function M.read(types, name, value)
	--: is(types, described.Types)
	--: is(name, String)
	--: is(value, Json)
	if type(value) ~= "table" or value.is ~= "object" then return nil end
	local fields = value.fields
	local record, type_ = record_of(types, name, fields)
	local at, called, can = fields.at, fields.name, {}
	--: is(can, Set(String))
	if not record or not type_ or type(at) ~= "string" then return nil end
	for _, one in ipairs(values.is_list(fields.can) and values.items(fields.can) or {}) do if type(one) == "string" then can[one] = true end end
	local name_now = "" --: is(name_now, String)
	if type(called) == "string" then name_now = called end
	return { at = M.place(at), seen = at, type = type_, name = name_now, value = fields, can = can }
end
--: is_function(M.read, { described.Types, String, Json }, { Optional(Thing) })

function M.record(types, thing)
	--: is(types, described.Types)
	--: is(thing, Thing)
	local own = types[thing.type]
	return own and own.is == "record" and own or nil
end
--: is_function(M.record, { described.Types, Thing }, { Optional(described.Record) })

M.LINK = "folders.folder.Link"

function M.part(types, thing, wanted)
	--: is(types, described.Types)
	--: is(thing, Thing)
	--: is(wanted, String)
	if described.fits(types, thing.type, wanted) then return thing end
	local record = M.record(types, thing)
	for _, field in ipairs(record and record.fields or {}) do
		local kind, value = field.kind, thing.value[field.name]
		if kind.is == "type" and value ~= nil and described.fits(types, kind.name, wanted) then
			local inner = M.read(types, kind.name, value)
			if inner then
				inner.name = thing.name
				return inner
			end
		else continue end
	end
	return nil
end
--: is_function(M.part, { described.Types, Thing, String }, { Optional(Thing) })

function M.place_of(at)
	--: is(at, String)
	local folder, name = at:match("^(.*)/list/([^/]*)$")
	if not folder or not name then return nil end
	return folder, percent.decoded(name)
end
--: is_function(M.place_of, { String }, { Optional(String), Optional(String) })

function M.in_folder(reach, folder_at, name)
	--: is(reach, reaching.Reach)
	--: is(folder_at, String)
	--: is(name, String)
	return reach.way_beside(reach.way_of(folder_at, "list", nil) .. "/", name)
end
--: is_function(M.in_folder, { reaching.Reach, String, String }, { String })

-- All pages of the list, combined.
function M.list(reach, types, folder_at, told)
	--: is(reach, reaching.Reach)
	--: is(types, described.Types)
	--: is(folder_at, String)
	--: is(told, Function({ Optional(List(Thing)), String }, {}))
	local all = {} --: is(all, List(Thing))
	local function ask(at, name)
		--: is(at, String)
		--: is(name, String)
		reach.call(at, name, nil, function(listed)
			if listed.is ~= "done" then return told(nil, results.why(listed)) end
			local f = values.fields(listed.value.value)
			for _, one in ipairs(values.items(f.items)) do
				local own = M.read(types, "folders.folder.Entry", one)
				if own then all[#all + 1] = own end
			end
			local more = f.more
			if type(more) == "string" then return ask(more, "list_more") end
			told(all, "")
		end)
	end
	--: is_function(ask, { String, String }, {})
	ask(folder_at, "list")
end
--: is_function(M.list, { reaching.Reach, described.Types, String, Function({ Optional(List(Thing)), String }, {}) }, {})

function M.is_hidden_name(name)
	--: is(name, String)
	return texts.starts(name, ".")
end

-- Whether file managers hide it by default: its name begins with a dot, or the system marks it as hidden.
function M.is_hidden(one)
	--: is(one, Thing)
	return M.is_hidden_name(one.name) or one.value.is_hidden == true
end
--: is_function(M.is_hidden, { Thing }, { Boolean })

return M
