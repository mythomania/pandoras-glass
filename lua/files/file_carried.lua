-- From lua/files/file.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local carried = require("web.carried")
local file = require("files.file")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")
local property_carried = require("finding.property_carried")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "09a960d0"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local Writing_of = weak.create() --: is(Writing_of, weak.Weak(carried.Entry, file.Writing))
local Writing_at = weak.create() --: is(Writing_at, weak.Weak(file.Writing, String))
local File_of = weak.create() --: is(File_of, weak.Weak(carried.Entry, file.File))
local File_at = weak.create() --: is(File_at, weak.Weak(file.File, String))

function M.Coming(_)
	local function write(value, way)
		--: is(value, file.Coming)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("size_bytes", carried.optional(carried.number).write(value.size_bytes, way .. "/size_bytes")) }) .. "}"
	end
	--: is_function(write, { file.Coming, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { size_bytes = carried.optional(carried.number).read(f.size_bytes) }
	end
	--: is_function(read, { Optional(json.Json) }, { file.Coming })
	local function key() return nil end
	--: is_function(key, { file.Coming }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Coming, { carried.Side }, { carried.Carried(file.Coming) })

function M.Range(_)
	local function write(value, way)
		--: is(value, file.Range)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("from_byte", carried.number.write(value.from_byte, way .. "/from_byte")), carried.field("count_bytes", carried.number.write(value.count_bytes, way .. "/count_bytes")) }) .. "}"
	end
	--: is_function(write, { file.Range, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { from_byte = carried.number.read(f.from_byte), count_bytes = carried.number.read(f.count_bytes) }
	end
	--: is_function(read, { Optional(json.Json) }, { file.Range })
	local function key() return nil end
	--: is_function(key, { file.Range }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Range, { carried.Side }, { carried.Carried(file.Range) })

function M.Writing(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, file.Writing)
		--: is(way, String)
		local at = Writing_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_write = value.write
		calls["write"] = { does = "changes", call = function(given, own_way, hear)
			local own_given = carried.content.read(given)
			return carried.give(function(told) return own_write(own_given, told) end, carried.nothing, own_way, hear)
		end }
		local own_finish = value.finish
		calls["finish"] = { does = "changes", call = function(_, own_way, hear)
			return carried.give(own_finish, M.File(side), own_way, hear)
		end }
		local own_give_up = value.give_up
		calls["give_up"] = { does = "changes", call = function(_, own_way, hear)
			return carried.give(own_give_up, carried.nothing, own_way, hear)
		end }
		local entry = side.add(way, "files.file.Writing", carried.join({  }), calls)
		Writing_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { file.Writing, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Writing_of.get(entry) or values.wrong("Writing")
		end
		local own = {
			write = function(given, told) return carried.ask(side, at, "write", "changes", carried.content.write(given, ""), carried.nothing, told) end,
			finish = function(told) return carried.ask(side, at, "finish", "changes", nil, M.File(side), told) end,
			give_up = function(told) return carried.ask(side, at, "give_up", "changes", nil, carried.nothing, told) end,
		} --: is(own, file.Writing)
		Writing_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { file.Writing })
	local function key() return nil end
	--: is_function(key, { file.Writing }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Writing, { carried.Side }, { carried.Carried(file.Writing) })

function M.File(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, file.File)
		--: is(way, String)
		local at = File_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_read = value.read
		calls["read"] = { does = "reads", lasts = true, call = function(_, own_way, hear)
			return carried.give(own_read, carried.content, own_way, hear)
		end }
		local own_read_part = value.read_part
		calls["read_part"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = M.Range(side).read(given)
			return carried.give(function(told) return own_read_part(own_given, told) end, carried.content, own_way, hear)
		end }
		local own_replace = value.replace
		if own_replace then
			calls["replace"] = { does = "can repeat", destroys = true, call = function(given, own_way, hear)
				local own_given = carried.content.read(given)
				return carried.give(function(told) return own_replace(own_given, told) end, M.File(side), own_way, hear)
			end }
		end
		local own_replace_in_pieces = value.replace_in_pieces
		if own_replace_in_pieces then
			calls["replace_in_pieces"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = M.Coming(side).read(given)
				return carried.give(function(told) return own_replace_in_pieces(own_given, told) end, M.Writing(side), own_way, hear)
			end }
		end
		local own_set_is_program = value.set_is_program
		if own_set_is_program then
			calls["set_is_program"] = { does = "can repeat", call = function(given, own_way, hear)
				local own_given = carried.boolean.read(given)
				return carried.give(function(told) return own_set_is_program(own_given, told) end, M.File(side), own_way, hear)
			end }
		end
		local own_set_changed_at = value.set_changed_at
		if own_set_changed_at then
			calls["set_changed_at"] = { does = "can repeat", call = function(given, own_way, hear)
				local own_given = carried.number.read(given)
				return carried.give(function(told) return own_set_changed_at(own_given, told) end, M.File(side), own_way, hear)
			end }
		end
		local own_delete_everywhere = value.delete_everywhere
		if own_delete_everywhere then
			calls["delete_everywhere"] = { does = "can repeat", destroys = true, call = function(_, own_way, hear)
				return carried.give(own_delete_everywhere, carried.nothing, own_way, hear)
			end }
		end
		local own_list_properties = value.list_properties
		if own_list_properties then
			calls["list_properties"] = { does = "reads", call = function(_, own_way, hear)
				return carried.give(own_list_properties, carried.list(property_carried.Property(side), side), own_way, hear)
			end }
		end
		local own_set_property = value.set_property
		if own_set_property then
			calls["set_property"] = { does = "can repeat", call = function(given, own_way, hear)
				local own_given = property_carried.Property(side).read(given)
				return carried.give(function(told) return own_set_property(own_given, told) end, carried.nothing, own_way, hear)
			end }
		end
		local own_add_another_property = value.add_another_property
		if own_add_another_property then
			calls["add_another_property"] = { does = "can repeat", call = function(given, own_way, hear)
				local own_given = property_carried.Property(side).read(given)
				return carried.give(function(told) return own_add_another_property(own_given, told) end, carried.nothing, own_way, hear)
			end }
		end
		local own_remove_property = value.remove_property
		if own_remove_property then
			calls["remove_property"] = { does = "can repeat", destroys = true, call = function(given, own_way, hear)
				local own_given = property_carried.Property(side).read(given)
				return carried.give(function(told) return own_remove_property(own_given, told) end, carried.nothing, own_way, hear)
			end }
		end
		local entry = side.add(way, "files.file.File", carried.join({ carried.field("size_bytes", carried.optional(carried.number).write(value.size_bytes, way .. "/size_bytes")), carried.field("changed_at_unix_seconds", carried.optional(carried.number).write(value.changed_at_unix_seconds, way .. "/changed_at_unix_seconds")), carried.field("version", carried.optional(carried.text).write(value.version, way .. "/version")), carried.field("is_program", carried.optional(carried.boolean).write(value.is_program, way .. "/is_program")), carried.field("unpacks_before_bytes", carried.optional(carried.number).write(value.unpacks_before_bytes, way .. "/unpacks_before_bytes")), carried.field("loses_if_changed", carried.list(carried.loss, side).write(value.loses_if_changed, way .. "/loses_if_changed")), carried.field("is_size_needed_first", carried.optional(carried.boolean).write(value.is_size_needed_first, way .. "/is_size_needed_first")) }), calls)
		File_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { file.File, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and File_of.get(entry) or values.wrong("File")
		end
		local can = carried.names(f.can)
		local own = {
			is_same_as = function(other) return carried.is_same(at, File_at.get(other)) end,
			size_bytes = carried.optional(carried.number).read(f.size_bytes),
			changed_at_unix_seconds = carried.optional(carried.number).read(f.changed_at_unix_seconds),
			version = carried.optional(carried.text).read(f.version),
			is_program = carried.optional(carried.boolean).read(f.is_program),
			unpacks_before_bytes = carried.optional(carried.number).read(f.unpacks_before_bytes),
			loses_if_changed = carried.list(carried.loss, side).read(f.loses_if_changed),
			read = function(told) return carried.ask(side, at, "read", "reads", nil, carried.content, told) end,
			read_part = function(given, told) return carried.ask(side, at, "read_part", "reads", M.Range(side).write(given, ""), carried.content, told) end,
			replace = can["replace"] and function(given, told) return carried.ask(side, at, "replace", "can repeat", carried.content.write(given, ""), M.File(side), told) end or nil,
			replace_in_pieces = can["replace_in_pieces"] and function(given, told) return carried.ask(side, at, "replace_in_pieces", "changes", M.Coming(side).write(given, ""), M.Writing(side), told) end or nil,
			is_size_needed_first = carried.optional(carried.boolean).read(f.is_size_needed_first),
			set_is_program = can["set_is_program"] and function(given, told) return carried.ask(side, at, "set_is_program", "can repeat", carried.boolean.write(given, ""), M.File(side), told) end or nil,
			set_changed_at = can["set_changed_at"] and function(given, told) return carried.ask(side, at, "set_changed_at", "can repeat", carried.number.write(given, ""), M.File(side), told) end or nil,
			delete_everywhere = can["delete_everywhere"] and function(told) return carried.ask(side, at, "delete_everywhere", "can repeat", nil, carried.nothing, told) end or nil,
			list_properties = can["list_properties"] and function(told) return carried.ask(side, at, "list_properties", "reads", nil, carried.list(property_carried.Property(side), side), told) end or nil,
			set_property = can["set_property"] and function(given, told) return carried.ask(side, at, "set_property", "can repeat", property_carried.Property(side).write(given, ""), carried.nothing, told) end or nil,
			add_another_property = can["add_another_property"] and function(given, told) return carried.ask(side, at, "add_another_property", "can repeat", property_carried.Property(side).write(given, ""), carried.nothing, told) end or nil,
			remove_property = can["remove_property"] and function(given, told) return carried.ask(side, at, "remove_property", "can repeat", property_carried.Property(side).write(given, ""), carried.nothing, told) end or nil,
		} --: is(own, file.File)
		File_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { file.File })
	local function key() return nil end
	--: is_function(key, { file.File }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.File, { carried.Side }, { carried.Carried(file.File) })

return M
