-- The file of a thing as a files.file.File, for code that reads parts of files, such as lua/tables. It only uses pdog.resource_client.
--
--   file_at.new({ reach, types, shows, at }) -> At. shows: the file's type, as in way.Way. at(): the current address of the thing
--     At: look(told): tells the current File. A File only reads and replaces the version it was made for, and fails if the content has changed
--       sign(told): tells an identifier for the current content, without reading it
--   file_at.of(reach, types, part) -> the File of a thing that is one, as it was read
--   file_at.beside(reach, types, at, names, told): tells the File that these names lead to from the folder of the thing at this address, one folder
--     or file after the other: the same in a folder on a disk and in an archive. Whoever gives names keeps them from leading elsewhere
local reaching = require("pdog.resource_client")
local described = require("web.type_descriptions")
local files = require("files.file")
local json = require("web.json")
local results = require("results")
local thing = require("pdog.resource")
local values = require("web.json_validation")
local json_codec_types = require("web.json_codec_types")

local M = {}

--: Options = { reach = reaching.ResourceClient, types = described.TypeDescriptions, shows = String, at = Function({}, { String }) }
--: is_data_type(Options)
--: Look = Function({ results.ResultCallback(files.File) }, { results.Operation })
--: At = { look = Look, sign = Function({ results.ResultCallback(String) }, { results.Operation }) }

local OTHER = "It isn't a file anymore."

local function number_of(value)
	--: is(value, Optional(json.Json))
	--: returns(Optional(Number))
	return type(value) == "number" and value or nil
end

local function losses_of(data_loss_json_codec, value)
	--: is(data_loss_json_codec, json_codec_types.DataLossJsonCodec); is(value, Optional(json.Json))
	--: returns(List(results.DataLoss))
	local out = {}
	--: is(out, List(results.DataLoss))
	pcall(function()
		for _, one in ipairs(values.expect_items(value)) do
			local is_read, loss = pcall(function() return data_loss_json_codec.read(one) end)
			if is_read then out[#out + 1] = loss end
		end
	end)
	return out
end

local function file_of(data_loss_json_codec, file_byte_range_codec, reach, types, part)
	--: is(data_loss_json_codec, json_codec_types.DataLossJsonCodec)
	--: is(file_byte_range_codec, json_codec_types.FileByteRangeCodec)
	--: is(reach, reaching.ResourceClient); is(types, described.TypeDescriptions); is(part, thing.Resource)
	--: returns(files.File)
	local at, value = part.versioned_address, part.value
	local function bytes(name, given, told)
		--: is(name, String); is(given, Optional(json.Json)); is(told, results.ResultCallback(String))
		--: returns(results.Operation)
		return reach.call(at, name, given, function(got)
			if got.discriminator ~= "done" then return told(got) end
			local content = got.value.value
			if type(content) ~= "string" then return told(results.failed("It has no content.")) end
			told(results.success(content))
		end)
	end
	local version = value.version
	local own = { is_same_as = function() return false end, size_bytes = number_of(value.size_bytes), changed_at_unix_seconds = number_of(value.changed_at_unix_seconds), version = type(version) == "string" and version or nil, is_program = nil,
		unpacked_bytes_before_start = number_of(value.unpacked_bytes_before_start), data_losses_on_change = losses_of(data_loss_json_codec, value.data_losses_on_change), read = function(told) return bytes("read", nil, told) end,
		read_part = function(range, told) return bytes("read_part", json.parse_surrogateescape(file_byte_range_codec.write({ from_byte = range.from_byte, byte_count = range.byte_count }, "")), told) end,
		replace = part.can.replace and function(content, told)
			return reach.call(at, "replace", content, function(got)
				if got.discriminator ~= "done" then return told(got) end
				local new = thing.read(types, part.type_name, got.value.value)
				if not new then return told(results.failed(OTHER)) end
				told(results.success(file_of(data_loss_json_codec, file_byte_range_codec, reach, types, new)))
			end)
		end or nil } --: is(own, files.File)
	return own
end

M.file_from_resource = file_of

function M.find_file_by_relative_path(data_loss_json_codec, file_byte_range_codec, reach, types, at, names, told)
	--: is(data_loss_json_codec, json_codec_types.DataLossJsonCodec)
	--: is(file_byte_range_codec, json_codec_types.FileByteRangeCodec)
	--: is(reach, reaching.ResourceClient); is(types, described.TypeDescriptions); is(at, String); is(names, List(String)); is(told, results.ResultCallback(files.File))
	--: returns()
	local to = thing.split_entry_address(thing.strip_version(at))
	if not to or #names == 0 then return told(results.failed(OTHER)) end
	for _, name in ipairs(names) do to = thing.in_folder(reach, to, name) end
	reach.find_resource(to, function(found)
		if found.discriminator ~= "done" then return told(found) end
		local one = thing.read(types, found.value.type_name, found.value.value)
		local part = one and thing.find_part_of_type(types, one, "files.file.File")
		if not part then return told(results.failed(OTHER)) end
		told(results.success(file_of(data_loss_json_codec, file_byte_range_codec, reach, types, part)))
	end)
end

function M.new(data_loss_json_codec, file_byte_range_codec, o)
	--: is(data_loss_json_codec, json_codec_types.DataLossJsonCodec)
	--: is(file_byte_range_codec, json_codec_types.FileByteRangeCodec); is(o, Options)
	--: returns(At)
	local function find(told)
		--: is(told, results.ResultCallback(thing.Resource))
		--: returns(results.Operation)
		return o.reach.find_resource(o.at(), function(found)
			if found.discriminator ~= "done" then return told(found) end
			local one = thing.read(o.types, found.value.type_name, found.value.value)
			local part = one and thing.find_part_of_type(o.types, one, o.shows)
			if not part then return told(results.failed(OTHER)) end
			told(results.success(part))
		end)
	end
	local function look(told)
		return find(function(found)
			if found.discriminator ~= "done" then return told(found) end
			told(results.success(file_of(data_loss_json_codec, file_byte_range_codec, o.reach, o.types, found.value)))
		end)
	end
	--: is(look, Look)
	return { look = look, sign = function(told)
		return find(function(found)
			if found.discriminator ~= "done" then return told(found) end
			local part = found.value
			told(results.success(("%s %s %s"):format(part.versioned_address, tostring(number_of(part.value.size_bytes)), tostring(number_of(part.value.changed_at_unix_seconds)))))
		end)
	end }
end

return M
