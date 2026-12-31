-- A thing at an address, read from web.codec's JSON.
--
--   Thing:
--     at: its address without the version hash, which refers to whatever is there now
--     seen: the address with the hash of the version that was read, or `at` if there is none. Use it for changes, so that they fail if something else is there by then
--     type: its full type name. name: its display name, or "". value: its fields. can: the available functions
--
--   thing.read(types, name, json) -> a Thing of that type, or of the case that it specifies; nil if it isn't one
--   thing.part(types, thing, wanted) -> the thing itself, or the part of it, that has this type; nil if there is none. For example, an entry of a folder contains a file
--   thing.place(address) -> the address without the hash. thing.entity_tag(thing) -> what identifies its version, or nil
--   thing.record(types, thing) -> its type's definition, or nil
--   thing.place_of(at) -> the address of its folder and its name there, or nil
--   thing.list(reach, types, folder_at, told): told(all current entries), or told(nil, why)
--   thing.in_folder(reach, folder_at, name) -> the address of the entry with this name
local texts = require("unicode.text_operations")
local described = require("web.type_descriptions")
local percent = require("web.percent_encoding")
local json = require("web.json")
local reaching = require("pdog.resource_client")
local results = require("results")
local values = require("web.json_validation")

local M = {}

--: local Json = json.Json
--: Resource = { address = String, versioned_address = String, type_name = String, name = String, value = Map(String, Json), can = Set(String) }

local function record_of(types, name, value)
	--: is(types, described.TypeDescriptions)
	--: is(name, String)
	--: is(value, Map(String, Json))
	--: returns(Optional(described.RecordType), Optional(String))
	local own = types[name]
	if not own then return nil end
	if own.discriminator == "record" then return own, name end
	if own.discriminator == "cases" then
		local says = value[own.discriminator_field]
		for _, one in ipairs(own.case_names) do
			local record = types[one]
			if record and record.discriminator == "record" then
				for _, field in ipairs(record.fields) do
					local kind = field.data_type
					if field.name == own.discriminator_field and kind.discriminator == "just" and kind.text == says then return record, one end
				end
			else return nil end
		end
	else return nil end
	return nil
end

-- The address without the version hash.
function M.strip_version(at)
	--: is(at, String)
	--: returns(String)
	return at:match("^[^#]*") or ""
end

-- folders.folder's entity_tag; nil: unknown. For a folder, it only identifies the folder; for a file, also its content.
function M.find_entity_tag(thing)
	--: is(thing, Resource)
	--: returns(Optional(String))
	local own = thing.value.entity_tag
	return type(own) == "string" and own ~= "" and own or nil
end

function M.read(types, name, value)
	--: is(types, described.TypeDescriptions)
	--: is(name, String)
	--: is(value, Json)
	--: returns(Optional(Resource))
	if type(value) ~= "table" or value.discriminator ~= "object" then return nil end
	local fields = value.fields
	local record, type_ = record_of(types, name, fields)
	local at, called, can = fields.at, fields.name, {}
	--: is(can, Set(String))
	if not record or not type_ or type(at) ~= "string" then return nil end
	for _, one in ipairs(values.is_list(fields.can) and values.expect_items(fields.can) or {}) do if type(one) == "string" then can[one] = true end end
	local name_now = "" --: is(name_now, String)
	if type(called) == "string" then name_now = called end
	return { address = M.strip_version(at), versioned_address = at, type_name = type_, name = name_now, value = fields, can = can }
end

function M.record(types, thing)
	--: is(types, described.TypeDescriptions)
	--: is(thing, Resource)
	--: returns(Optional(described.RecordType))
	local own = types[thing.type_name]
	return own and own.discriminator == "record" and own or nil
end

M.LINK = "folders.folder.Link"

function M.find_part_of_type(types, thing, wanted)
	--: is(types, described.TypeDescriptions)
	--: is(thing, Resource)
	--: is(wanted, String)
	--: returns(Optional(Resource))
	if described.is_assignable(types, thing.type_name, wanted) then return thing end
	local record = M.record(types, thing)
	for _, field in ipairs(record and record.fields or {}) do
		local kind, value = field.data_type, thing.value[field.name]
		if kind.discriminator == "type" and value ~= nil and described.is_assignable(types, kind.name, wanted) then
			local inner = M.read(types, kind.name, value)
			if inner then
				inner.name = thing.name
				return inner
			end
		else continue end
	end
	return nil
end

function M.split_entry_address(at)
	--: is(at, String)
	--: returns(Optional(String), Optional(String))
	local folder, name = at:match("^(.*)/list/([^/]*)$")
	if not folder or not name then return nil end
	return folder, percent.decode(name)
end

function M.in_folder(reach, folder_at, name)
	--: is(reach, reaching.ResourceClient)
	--: is(folder_at, String)
	--: is(name, String)
	--: returns(String)
	return reach.create_sibling_address(reach.create_read_result_address(folder_at, "list", nil) .. "/", name)
end

-- All pages of the list, combined.
function M.list(reach, types, folder_at, told)
	--: is(reach, reaching.ResourceClient)
	--: is(types, described.TypeDescriptions)
	--: is(folder_at, String)
	--: is(told, Function({ Optional(List(Resource)), String }, {}))
	--: returns()
	local all = {} --: is(all, List(Resource))
	local function ask(at, name)
		--: is(at, String)
		--: is(name, String)
		--: returns()
		reach.call(at, name, nil, function(listed)
			if listed.discriminator ~= "done" then return told(nil, results.error_message_from_result(listed)) end
			local f = values.expect_fields(listed.value.value)
			for _, one in ipairs(values.expect_items(f.items)) do
				local own = M.read(types, "folders.folder.Entry", one)
				if own then all[#all + 1] = own end
			end
			local more = f.more
			if type(more) == "string" then return ask(more, "list_more") end
			told(all, "")
		end)
	end
	ask(folder_at, "list")
end

function M.is_hidden_name(name)
	--: is(name, String)
	--: returns(Boolean)
	return texts.starts_with(name, ".")
end

-- Whether file managers hide it by default: its name begins with a dot, or the system marks it as hidden.
function M.is_hidden(one)
	--: is(one, Resource)
	--: returns(Boolean)
	return M.is_hidden_name(one.name) or one.value.is_hidden == true
end

return M
