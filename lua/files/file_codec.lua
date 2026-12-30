-- From lua/files/file.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local carried = require("web.codec")
local file = require("files.file")
local json = require("web.json")
local values = require("web.argument_validation")
local weak = require("web.weak_map")
local property_codec = require("search.property_codec")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "1a559137"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local Writing_of = weak.create() --: is(Writing_of, weak.WeakTable(carried.RegisteredObject, file.Writing))
local Writing_at = weak.create() --: is(Writing_at, weak.WeakTable(file.Writing, String))
local File_of = weak.create() --: is(File_of, weak.WeakTable(carried.RegisteredObject, file.File))
local File_at = weak.create() --: is(File_at, weak.WeakTable(file.File, String))

function M.ExpectedContentSize(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(file.ExpectedContentSize))
	local function write(value, way)
		--: is(value, file.ExpectedContentSize)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("size_bytes", carried.optional(carried.number).write(value.size_bytes, way .. "/size_bytes")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(file.ExpectedContentSize)
		local f = values.expect_fields(value)
		return { size_bytes = carried.optional(carried.number).read(f.size_bytes) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Range(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(file.Range))
	local function write(value, way)
		--: is(value, file.Range)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("from_byte", carried.number.write(value.from_byte, way .. "/from_byte")), carried.serialize_field("count_bytes", carried.number.write(value.count_bytes, way .. "/count_bytes")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(file.Range)
		local f = values.expect_fields(value)
		return { from_byte = carried.number.read(f.from_byte), count_bytes = carried.number.read(f.count_bytes) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Writing(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(file.Writing))
	local function write(value, way)
		--: is(value, file.Writing)
		--: is(way, String)
		--: returns(String)
		local at = Writing_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_write = value.write
		calls["write"] = { side_effects = "changes", call = function(given, own_way, hear)
			local own_given = carried.content.read(given)
			return carried.serve_call(function(told) return own_write(own_given, told) end, carried.no_value, own_way, hear)
		end }
		local own_finish = value.finish
		calls["finish"] = { side_effects = "changes", call = function(_, own_way, hear)
			return carried.serve_call(own_finish, M.File(side), own_way, hear)
		end }
		local own_cancel = value.cancel
		calls["cancel"] = { side_effects = "changes", call = function(_, own_way, hear)
			return carried.serve_call(own_cancel, carried.no_value, own_way, hear)
		end }
		local entry = side.register_object(way, "files.file.Writing", carried.join_fields({  }), calls)
		Writing_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(file.Writing)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Writing_of.get(entry) or values.reject("Writing")
		end
		local own = {
			write = function(given, told) return carried.call_remote_method(side, at, "write", "changes", carried.content.write(given, ""), carried.no_value, told) end,
			finish = function(told) return carried.call_remote_method(side, at, "finish", "changes", nil, M.File(side), told) end,
			cancel = function(told) return carried.call_remote_method(side, at, "cancel", "changes", nil, carried.no_value, told) end,
		} --: is(own, file.Writing)
		Writing_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.File(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(file.File))
	local function write(value, way)
		--: is(value, file.File)
		--: is(way, String)
		--: returns(String)
		local at = File_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_read = value.read
		calls["read"] = { side_effects = "reads", is_immutable = true, call = function(_, own_way, hear)
			return carried.serve_call(own_read, carried.content, own_way, hear)
		end }
		local own_read_part = value.read_part
		calls["read_part"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = M.Range(side).read(given)
			return carried.serve_call(function(told) return own_read_part(own_given, told) end, carried.content, own_way, hear)
		end }
		local own_replace = value.replace
		if own_replace then
			calls["replace"] = { side_effects = "can repeat", can_destroy_data = true, call = function(given, own_way, hear)
				local own_given = carried.content.read(given)
				return carried.serve_call(function(told) return own_replace(own_given, told) end, M.File(side), own_way, hear)
			end }
		end
		local own_replace_in_pieces = value.replace_in_pieces
		if own_replace_in_pieces then
			calls["replace_in_pieces"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = M.ExpectedContentSize(side).read(given)
				return carried.serve_call(function(told) return own_replace_in_pieces(own_given, told) end, M.Writing(side), own_way, hear)
			end }
		end
		local own_set_is_program = value.set_is_program
		if own_set_is_program then
			calls["set_is_program"] = { side_effects = "can repeat", call = function(given, own_way, hear)
				local own_given = carried.boolean.read(given)
				return carried.serve_call(function(told) return own_set_is_program(own_given, told) end, M.File(side), own_way, hear)
			end }
		end
		local own_set_changed_at = value.set_changed_at
		if own_set_changed_at then
			calls["set_changed_at"] = { side_effects = "can repeat", call = function(given, own_way, hear)
				local own_given = carried.number.read(given)
				return carried.serve_call(function(told) return own_set_changed_at(own_given, told) end, M.File(side), own_way, hear)
			end }
		end
		local own_delete_everywhere = value.delete_everywhere
		if own_delete_everywhere then
			calls["delete_everywhere"] = { side_effects = "can repeat", can_destroy_data = true, call = function(_, own_way, hear)
				return carried.serve_call(own_delete_everywhere, carried.no_value, own_way, hear)
			end }
		end
		local own_list_properties = value.list_properties
		if own_list_properties then
			calls["list_properties"] = { side_effects = "reads", call = function(_, own_way, hear)
				return carried.serve_call(own_list_properties, carried.list(property_codec.Property(side), side), own_way, hear)
			end }
		end
		local own_set_property = value.set_property
		if own_set_property then
			calls["set_property"] = { side_effects = "can repeat", call = function(given, own_way, hear)
				local own_given = property_codec.Property(side).read(given)
				return carried.serve_call(function(told) return own_set_property(own_given, told) end, carried.no_value, own_way, hear)
			end }
		end
		local own_add_another_property = value.add_another_property
		if own_add_another_property then
			calls["add_another_property"] = { side_effects = "can repeat", call = function(given, own_way, hear)
				local own_given = property_codec.Property(side).read(given)
				return carried.serve_call(function(told) return own_add_another_property(own_given, told) end, carried.no_value, own_way, hear)
			end }
		end
		local own_remove_property = value.remove_property
		if own_remove_property then
			calls["remove_property"] = { side_effects = "can repeat", can_destroy_data = true, call = function(given, own_way, hear)
				local own_given = property_codec.Property(side).read(given)
				return carried.serve_call(function(told) return own_remove_property(own_given, told) end, carried.no_value, own_way, hear)
			end }
		end
		local entry = side.register_object(way, "files.file.File", carried.join_fields({ carried.serialize_field("size_bytes", carried.optional(carried.number).write(value.size_bytes, way .. "/size_bytes")), carried.serialize_field("changed_at_unix_seconds", carried.optional(carried.number).write(value.changed_at_unix_seconds, way .. "/changed_at_unix_seconds")), carried.serialize_field("version", carried.optional(carried.text).write(value.version, way .. "/version")), carried.serialize_field("is_program", carried.optional(carried.boolean).write(value.is_program, way .. "/is_program")), carried.serialize_field("unpacks_before_bytes", carried.optional(carried.number).write(value.unpacks_before_bytes, way .. "/unpacks_before_bytes")), carried.serialize_field("data_losses_on_change", carried.list(carried.data_loss, side).write(value.data_losses_on_change, way .. "/data_losses_on_change")), carried.serialize_field("is_size_needed_first", carried.optional(carried.boolean).write(value.is_size_needed_first, way .. "/is_size_needed_first")) }), calls)
		File_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(file.File)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and File_of.get(entry) or values.reject("File")
		end
		local can = carried.read_method_names(f.can)
		local own = {
			is_same_as = function(other) return carried.is_same_address(at, File_at.get(other)) end,
			size_bytes = carried.optional(carried.number).read(f.size_bytes),
			changed_at_unix_seconds = carried.optional(carried.number).read(f.changed_at_unix_seconds),
			version = carried.optional(carried.text).read(f.version),
			is_program = carried.optional(carried.boolean).read(f.is_program),
			unpacks_before_bytes = carried.optional(carried.number).read(f.unpacks_before_bytes),
			data_losses_on_change = carried.list(carried.data_loss, side).read(f.data_losses_on_change),
			read = function(told) return carried.call_remote_method(side, at, "read", "reads", nil, carried.content, told) end,
			read_part = function(given, told) return carried.call_remote_method(side, at, "read_part", "reads", M.Range(side).write(given, ""), carried.content, told) end,
			replace = can["replace"] and function(given, told) return carried.call_remote_method(side, at, "replace", "can repeat", carried.content.write(given, ""), M.File(side), told) end or nil,
			replace_in_pieces = can["replace_in_pieces"] and function(given, told) return carried.call_remote_method(side, at, "replace_in_pieces", "changes", M.ExpectedContentSize(side).write(given, ""), M.Writing(side), told) end or nil,
			is_size_needed_first = carried.optional(carried.boolean).read(f.is_size_needed_first),
			set_is_program = can["set_is_program"] and function(given, told) return carried.call_remote_method(side, at, "set_is_program", "can repeat", carried.boolean.write(given, ""), M.File(side), told) end or nil,
			set_changed_at = can["set_changed_at"] and function(given, told) return carried.call_remote_method(side, at, "set_changed_at", "can repeat", carried.number.write(given, ""), M.File(side), told) end or nil,
			delete_everywhere = can["delete_everywhere"] and function(told) return carried.call_remote_method(side, at, "delete_everywhere", "can repeat", nil, carried.no_value, told) end or nil,
			list_properties = can["list_properties"] and function(told) return carried.call_remote_method(side, at, "list_properties", "reads", nil, carried.list(property_codec.Property(side), side), told) end or nil,
			set_property = can["set_property"] and function(given, told) return carried.call_remote_method(side, at, "set_property", "can repeat", property_codec.Property(side).write(given, ""), carried.no_value, told) end or nil,
			add_another_property = can["add_another_property"] and function(given, told) return carried.call_remote_method(side, at, "add_another_property", "can repeat", property_codec.Property(side).write(given, ""), carried.no_value, told) end or nil,
			remove_property = can["remove_property"] and function(given, told) return carried.call_remote_method(side, at, "remove_property", "can repeat", property_codec.Property(side).write(given, ""), carried.no_value, told) end or nil,
		} --: is(own, file.File)
		File_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

return M
