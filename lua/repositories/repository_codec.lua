-- From lua/repositories/repository.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local carried = require("web.codec")
local repository = require("repositories.repository")
local json = require("web.json")
local values = require("web.argument_validation")
local weak = require("web.weak_map")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "a93d82aa"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local FileThen_of = weak.create() --: is(FileThen_of, weak.WeakTable(carried.RegisteredObject, repository.FileThen))
local FileThen_at = weak.create() --: is(FileThen_at, weak.WeakTable(repository.FileThen, String))
local Version_of = weak.create() --: is(Version_of, weak.WeakTable(carried.RegisteredObject, repository.Version))
local Version_at = weak.create() --: is(Version_at, weak.WeakTable(repository.Version, String))
local NamedVersion_of = weak.create() --: is(NamedVersion_of, weak.WeakTable(carried.RegisteredObject, repository.NamedVersion))
local NamedVersion_at = weak.create() --: is(NamedVersion_at, weak.WeakTable(repository.NamedVersion, String))
local Conflict_of = weak.create() --: is(Conflict_of, weak.WeakTable(carried.RegisteredObject, repository.Conflict))
local Conflict_at = weak.create() --: is(Conflict_at, weak.WeakTable(repository.Conflict, String))
local Conflicted_of = weak.create() --: is(Conflicted_of, weak.WeakTable(carried.RegisteredObject, repository.Conflicted))
local Conflicted_at = weak.create() --: is(Conflicted_at, weak.WeakTable(repository.Conflicted, String))
local Branch_of = weak.create() --: is(Branch_of, weak.WeakTable(carried.RegisteredObject, repository.Branch))
local Branch_at = weak.create() --: is(Branch_at, weak.WeakTable(repository.Branch, String))
local Branches_of = weak.create() --: is(Branches_of, weak.WeakTable(carried.RegisteredObject, repository.Branches))
local Branches_at = weak.create() --: is(Branches_at, weak.WeakTable(repository.Branches, String))
local NeedsLogin_of = weak.create() --: is(NeedsLogin_of, weak.WeakTable(carried.RegisteredObject, repository.NeedsLogin))
local NeedsLogin_at = weak.create() --: is(NeedsLogin_at, weak.WeakTable(repository.NeedsLogin, String))
local Source_of = weak.create() --: is(Source_of, weak.WeakTable(carried.RegisteredObject, repository.Source))
local Source_at = weak.create() --: is(Source_at, weak.WeakTable(repository.Source, String))
local Sources_of = weak.create() --: is(Sources_of, weak.WeakTable(carried.RegisteredObject, repository.Sources))
local Sources_at = weak.create() --: is(Sources_at, weak.WeakTable(repository.Sources, String))
local Repository_of = weak.create() --: is(Repository_of, weak.WeakTable(carried.RegisteredObject, repository.Repository))
local Repository_at = weak.create() --: is(Repository_at, weak.WeakTable(repository.Repository, String))

function M.Line(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(repository.Line))
	local function write(value, way)
		--: is(value, repository.Line)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("text", carried.content.write(value.text, way .. "/text")), carried.serialize_field("author_name", carried.text.write(value.author_name, way .. "/author_name")), carried.serialize_field("saved_at_unix_seconds", carried.number.write(value.saved_at_unix_seconds, way .. "/saved_at_unix_seconds")), carried.serialize_field("description", carried.content.write(value.description, way .. "/description")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.Line)
		local f = values.expect_fields(value)
		return { text = carried.content.read(f.text), author_name = carried.text.read(f.author_name), saved_at_unix_seconds = carried.number.read(f.saved_at_unix_seconds), description = carried.content.read(f.description) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.FileThen(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(repository.FileThen))
	local function write(value, way)
		--: is(value, repository.FileThen)
		--: is(way, String)
		--: returns(String)
		local at = FileThen_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_read = value.read
		calls["read"] = { side_effects = "reads", call = function(_, own_way, hear)
			return carried.serve_call(own_read, carried.content, own_way, hear)
		end }
		local own_list_lines = value.list_lines
		if own_list_lines then
			calls["list_lines"] = { side_effects = "reads", call = function(_, own_way, hear)
				return carried.serve_call(own_list_lines, carried.list(M.Line(side), side), own_way, hear)
			end }
		end
		local entry = side.register_object(way, "repositories.repository.FileThen", carried.join_fields({ carried.serialize_field("path", carried.text.write(value.path, way .. "/path")) }), calls)
		FileThen_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.FileThen)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and FileThen_of.get(entry) or values.reject("FileThen")
		end
		local can = carried.read_method_names(f.can)
		local own = {
			path = carried.text.read(f.path),
			read = function(told) return carried.call_remote_method(side, at, "read", "reads", nil, carried.content, told) end,
			list_lines = can["list_lines"] and function(told) return carried.call_remote_method(side, at, "list_lines", "reads", nil, carried.list(M.Line(side), side), told) end or nil,
		} --: is(own, repository.FileThen)
		FileThen_at.set(own, at)
		return own
	end
	local function key(value)
		--: is(value, repository.FileThen)
		--: returns(Optional(String))
		return value.path
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Change(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(repository.Change))
	local function write(value, way)
		--: is(value, repository.Change)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("path", carried.text.write(value.path, way .. "/path")), carried.serialize_field("before", carried.optional(M.FileThen(side)).write(value.before, way .. "/before")), carried.serialize_field("after", carried.optional(M.FileThen(side)).write(value.after, way .. "/after")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.Change)
		local f = values.expect_fields(value)
		return { path = carried.text.read(f.path), before = carried.optional(M.FileThen(side)).read(f.before), after = carried.optional(M.FileThen(side)).read(f.after) }
	end
	local function key(value)
		--: is(value, repository.Change)
		--: returns(Optional(String))
		return value.path
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Version(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(repository.Version))
	local function write(value, way)
		--: is(value, repository.Version)
		--: is(way, String)
		--: returns(String)
		local at = Version_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_bring_back = value.bring_back
		calls["bring_back"] = { side_effects = "changes", call = function(given, own_way, hear)
			local own_given = carried.content.read(given)
			return carried.serve_call(function(told) return own_bring_back(own_given, told) end, M.Version(side), own_way, hear)
		end }
		local own_list_files = value.list_files
		calls["list_files"] = { side_effects = "reads", call = function(_, own_way, hear)
			return carried.serve_call(own_list_files, carried.list_page(M.FileThen(side), side), own_way, hear)
		end }
		local own_list_changes_since = value.list_changes_since
		calls["list_changes_since"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = M.Version(side).read(given)
			return carried.serve_call(function(told) return own_list_changes_since(own_given, told) end, carried.list(M.Change(side), side), own_way, hear)
		end }
		local own_add_name = value.add_name
		if own_add_name then
			calls["add_name"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = carried.text.read(given)
				return carried.serve_call(function(told) return own_add_name(own_given, told) end, carried.no_value, own_way, hear)
			end }
		end
		local entry = side.register_object(way, "repositories.repository.Version", carried.join_fields({ carried.serialize_field("key", carried.text.write(value.key, way .. "/key")), carried.serialize_field("description", carried.content.write(value.description, way .. "/description")), carried.serialize_field("author_name", carried.text.write(value.author_name, way .. "/author_name")), carried.serialize_field("saved_at_unix_seconds", carried.number.write(value.saved_at_unix_seconds, way .. "/saved_at_unix_seconds")) }), calls)
		Version_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.Version)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Version_of.get(entry) or values.reject("Version")
		end
		local can = carried.read_method_names(f.can)
		local own = {
			key = carried.text.read(f.key),
			description = carried.content.read(f.description),
			author_name = carried.text.read(f.author_name),
			saved_at_unix_seconds = carried.number.read(f.saved_at_unix_seconds),
			bring_back = function(given, told) return carried.call_remote_method(side, at, "bring_back", "changes", carried.content.write(given, ""), M.Version(side), told) end,
			list_files = function(told) return carried.call_remote_method(side, at, "list_files", "reads", nil, carried.list_page(M.FileThen(side), side), told) end,
			list_changes_since = function(given, told) return carried.call_remote_method(side, at, "list_changes_since", "reads", M.Version(side).write(given, ""), carried.list(M.Change(side), side), told) end,
			add_name = can["add_name"] and function(given, told) return carried.call_remote_method(side, at, "add_name", "changes", carried.text.write(given, ""), carried.no_value, told) end or nil,
		} --: is(own, repository.Version)
		Version_at.set(own, at)
		return own
	end
	local function key(value)
		--: is(value, repository.Version)
		--: returns(Optional(String))
		return value.key
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.NamedVersion(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(repository.NamedVersion))
	local function write(value, way)
		--: is(value, repository.NamedVersion)
		--: is(way, String)
		--: returns(String)
		local at = NamedVersion_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_remove = value.remove
		calls["remove"] = { side_effects = "can repeat", call = function(_, own_way, hear)
			return carried.serve_call(own_remove, carried.no_value, own_way, hear)
		end }
		local entry = side.register_object(way, "repositories.repository.NamedVersion", carried.join_fields({ carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("version", M.Version(side).write(value.version, way .. "/version")) }), calls)
		NamedVersion_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.NamedVersion)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and NamedVersion_of.get(entry) or values.reject("NamedVersion")
		end
		local own = {
			name = carried.text.read(f.name),
			version = M.Version(side).read(f.version),
			remove = function(told) return carried.call_remote_method(side, at, "remove", "can repeat", nil, carried.no_value, told) end,
		} --: is(own, repository.NamedVersion)
		NamedVersion_at.set(own, at)
		return own
	end
	local function key(value)
		--: is(value, repository.NamedVersion)
		--: returns(Optional(String))
		return value.name
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.SomeToSave(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(repository.SomeToSave))
	local function write(value, way)
		--: is(value, repository.SomeToSave)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("description", carried.content.write(value.description, way .. "/description")), carried.serialize_field("changes", carried.list(M.Change(side), side).write(value.changes, way .. "/changes")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.SomeToSave)
		local f = values.expect_fields(value)
		return { description = carried.content.read(f.description), changes = carried.list(M.Change(side), side).read(f.changes) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.PartToSave(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(repository.PartToSave))
	local function write(value, way)
		--: is(value, repository.PartToSave)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("change", M.Change(side).write(value.change, way .. "/change")), carried.serialize_field("content", carried.optional(carried.content).write(value.content, way .. "/content")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.PartToSave)
		local f = values.expect_fields(value)
		return { change = M.Change(side).read(f.change), content = carried.optional(carried.content).read(f.content) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.PartsToSave(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(repository.PartsToSave))
	local function write(value, way)
		--: is(value, repository.PartsToSave)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("description", carried.content.write(value.description, way .. "/description")), carried.serialize_field("parts", carried.list(M.PartToSave(side), side).write(value.parts, way .. "/parts")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.PartsToSave)
		local f = values.expect_fields(value)
		return { description = carried.content.read(f.description), parts = carried.list(M.PartToSave(side), side).read(f.parts) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Conflict(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(repository.Conflict))
	local function write(value, way)
		--: is(value, repository.Conflict)
		--: is(way, String)
		--: returns(String)
		local at = Conflict_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_settle = value.settle
		calls["settle"] = { side_effects = "can repeat", call = function(given, own_way, hear)
			local own_given = carried.content.read(given)
			return carried.serve_call(function(told) return own_settle(own_given, told) end, carried.no_value, own_way, hear)
		end }
		local own_settle_by_removing = value.settle_by_removing
		calls["settle_by_removing"] = { side_effects = "can repeat", call = function(_, own_way, hear)
			return carried.serve_call(own_settle_by_removing, carried.no_value, own_way, hear)
		end }
		local entry = side.register_object(way, "repositories.repository.Conflict", carried.join_fields({ carried.serialize_field("path", carried.text.write(value.path, way .. "/path")), carried.serialize_field("before", carried.optional(M.FileThen(side)).write(value.before, way .. "/before")), carried.serialize_field("ours", carried.optional(M.FileThen(side)).write(value.ours, way .. "/ours")), carried.serialize_field("theirs", carried.optional(M.FileThen(side)).write(value.theirs, way .. "/theirs")) }), calls)
		Conflict_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.Conflict)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Conflict_of.get(entry) or values.reject("Conflict")
		end
		local own = {
			path = carried.text.read(f.path),
			before = carried.optional(M.FileThen(side)).read(f.before),
			ours = carried.optional(M.FileThen(side)).read(f.ours),
			theirs = carried.optional(M.FileThen(side)).read(f.theirs),
			settle = function(given, told) return carried.call_remote_method(side, at, "settle", "can repeat", carried.content.write(given, ""), carried.no_value, told) end,
			settle_by_removing = function(told) return carried.call_remote_method(side, at, "settle_by_removing", "can repeat", nil, carried.no_value, told) end,
		} --: is(own, repository.Conflict)
		Conflict_at.set(own, at)
		return own
	end
	local function key(value)
		--: is(value, repository.Conflict)
		--: returns(Optional(String))
		return value.path
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Conflicted(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(repository.Conflicted))
	local function write(value, way)
		--: is(value, repository.Conflicted)
		--: is(way, String)
		--: returns(String)
		local at = Conflicted_at.get(value)
		if at then return carried.serialize_reference(at, { carried.serialize_field("discriminator", "\"conflicted\"") }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_finish = value.finish
		calls["finish"] = { side_effects = "changes", call = function(given, own_way, hear)
			local own_given = carried.content.read(given)
			return carried.serve_call(function(told) return own_finish(own_given, told) end, M.Version(side), own_way, hear)
		end }
		local own_give_up = value.give_up
		if own_give_up then
			calls["give_up"] = { side_effects = "changes", can_destroy_data = true, call = function(_, own_way, hear)
				return carried.serve_call(own_give_up, carried.no_value, own_way, hear)
			end }
		end
		local entry = side.register_object(way, "repositories.repository.Conflicted", carried.join_fields({ carried.serialize_field("discriminator", "\"conflicted\""), carried.serialize_field("conflicts", carried.list(M.Conflict(side), side).write(value.conflicts, way .. "/conflicts")) }), calls)
		Conflicted_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.Conflicted)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Conflicted_of.get(entry) or values.reject("Conflicted")
		end
		local can = carried.read_method_names(f.can)
		local own = {
			discriminator = "conflicted",
			conflicts = carried.list(M.Conflict(side), side).read(f.conflicts),
			finish = function(given, told) return carried.call_remote_method(side, at, "finish", "changes", carried.content.write(given, ""), M.Version(side), told) end,
			give_up = can["give_up"] and function(told) return carried.call_remote_method(side, at, "give_up", "changes", nil, carried.no_value, told) end or nil,
		} --: is(own, repository.Conflicted)
		Conflicted_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.MergedVersion(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(repository.MergedVersion))
	local function write(value, way)
		--: is(value, repository.MergedVersion)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("discriminator", "\"merged\""), carried.serialize_field("version", M.Version(side).write(value.version, way .. "/version")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.MergedVersion)
		local f = values.expect_fields(value)
		return { discriminator = "merged", version = M.Version(side).read(f.version) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.NothingNew(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(repository.NothingNew))
	local function write(_, _)
		--: is(_, repository.NothingNew); is(_, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("discriminator", "\"nothing new\"") }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.NothingNew)
		values.expect_fields(value)
		return { discriminator = "nothing new" }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Merged(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(repository.Merged))
	local function write(value, way)
		--: is(value, repository.Merged)
		--: is(way, String)
		--: returns(String)
		if value.discriminator == "merged" then return M.MergedVersion(side).write(value, way) end
		if value.discriminator == "nothing new" then return M.NothingNew(side).write(value, way) end
		return M.Conflicted(side).write(value, way)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.Merged)
		local which = values.expect_text(values.expect_fields(value).discriminator)
		if which == "merged" then return M.MergedVersion(side).read(value) end
		if which == "nothing new" then return M.NothingNew(side).read(value) end
		if which == "conflicted" then return M.Conflicted(side).read(value) end
		return values.reject("Merged")
	end
	local function key(value)
		--: is(value, repository.Merged)
		--: returns(Optional(String))
		if value.discriminator == "merged" then return M.MergedVersion(side).key_from_value(value) end
		if value.discriminator == "nothing new" then return M.NothingNew(side).key_from_value(value) end
		return M.Conflicted(side).key_from_value(value)
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Branch(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(repository.Branch))
	local function write(value, way)
		--: is(value, repository.Branch)
		--: is(way, String)
		--: returns(String)
		local at = Branch_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_list_versions = value.list_versions
		calls["list_versions"] = { side_effects = "reads", call = function(_, own_way, hear)
			return carried.serve_call(own_list_versions, carried.list_page(M.Version(side), side), own_way, hear)
		end }
		local own_merge = value.merge
		calls["merge"] = { side_effects = "changes", call = function(given, own_way, hear)
			local own_given = carried.content.read(given)
			return carried.serve_call(function(told) return own_merge(own_given, told) end, M.Merged(side), own_way, hear)
		end }
		local own_switch_to = value.switch_to
		if own_switch_to then
			calls["switch_to"] = { side_effects = "can repeat", call = function(_, own_way, hear)
				return carried.serve_call(own_switch_to, carried.no_value, own_way, hear)
			end }
		end
		local own_remove = value.remove
		if own_remove then
			calls["remove"] = { side_effects = "can repeat", can_destroy_data = true, call = function(_, own_way, hear)
				return carried.serve_call(own_remove, carried.no_value, own_way, hear)
			end }
		end
		local entry = side.register_object(way, "repositories.repository.Branch", carried.join_fields({ carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("is_current", carried.boolean.write(value.is_current, way .. "/is_current")) }), calls)
		Branch_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.Branch)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Branch_of.get(entry) or values.reject("Branch")
		end
		local can = carried.read_method_names(f.can)
		local own = {
			name = carried.text.read(f.name),
			is_current = carried.boolean.read(f.is_current),
			list_versions = function(told) return carried.call_remote_method(side, at, "list_versions", "reads", nil, carried.list_page(M.Version(side), side), told) end,
			merge = function(given, told) return carried.call_remote_method(side, at, "merge", "changes", carried.content.write(given, ""), M.Merged(side), told) end,
			switch_to = can["switch_to"] and function(told) return carried.call_remote_method(side, at, "switch_to", "can repeat", nil, carried.no_value, told) end or nil,
			remove = can["remove"] and function(told) return carried.call_remote_method(side, at, "remove", "can repeat", nil, carried.no_value, told) end or nil,
		} --: is(own, repository.Branch)
		Branch_at.set(own, at)
		return own
	end
	local function key(value)
		--: is(value, repository.Branch)
		--: returns(Optional(String))
		return value.name
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Branches(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(repository.Branches))
	local function write(value, way)
		--: is(value, repository.Branches)
		--: is(way, String)
		--: returns(String)
		local at = Branches_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_list = value.list
		calls["list"] = { side_effects = "reads", call = function(_, own_way, hear)
			return carried.serve_call(own_list, carried.list(M.Branch(side), side), own_way, hear)
		end }
		local own_add = value.add
		calls["add"] = { side_effects = "changes", call = function(given, own_way, hear)
			local own_given = carried.text.read(given)
			return carried.serve_call(function(told) return own_add(own_given, told) end, M.Branch(side), own_way, hear)
		end }
		local entry = side.register_object(way, "repositories.repository.Branches", carried.join_fields({  }), calls)
		Branches_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.Branches)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Branches_of.get(entry) or values.reject("Branches")
		end
		local own = {
			list = function(told) return carried.call_remote_method(side, at, "list", "reads", nil, carried.list(M.Branch(side), side), told) end,
			add = function(given, told) return carried.call_remote_method(side, at, "add", "changes", carried.text.write(given, ""), M.Branch(side), told) end,
		} --: is(own, repository.Branches)
		Branches_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.GotAll(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(repository.GotAll))
	local function write(_, _)
		--: is(_, repository.GotAll); is(_, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("discriminator", "\"done\"") }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.GotAll)
		values.expect_fields(value)
		return { discriminator = "done" }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.NeedsLogin(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(repository.NeedsLogin))
	local function write(value, way)
		--: is(value, repository.NeedsLogin)
		--: is(way, String)
		--: returns(String)
		local at = NeedsLogin_at.get(value)
		if at then return carried.serialize_reference(at, { carried.serialize_field("discriminator", "\"needs login\"") }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_go_on = value.go_on
		calls["go_on"] = { side_effects = "changes", call = function(given, own_way, hear)
			local own_given = carried.login.read(given)
			return carried.serve_call(function(told) return own_go_on(own_given, told) end, M.Got(side), own_way, hear)
		end }
		local entry = side.register_object(way, "repositories.repository.NeedsLogin", carried.join_fields({ carried.serialize_field("discriminator", "\"needs login\""), carried.serialize_field("for_what", carried.text.write(value.for_what, way .. "/for_what")) }), calls)
		NeedsLogin_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.NeedsLogin)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and NeedsLogin_of.get(entry) or values.reject("NeedsLogin")
		end
		local own = {
			discriminator = "needs login",
			for_what = carried.text.read(f.for_what),
			go_on = function(given, told) return carried.call_remote_method(side, at, "go_on", "changes", carried.login.write(given, ""), M.Got(side), told) end,
		} --: is(own, repository.NeedsLogin)
		NeedsLogin_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Got(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(repository.Got))
	local function write(value, way)
		--: is(value, repository.Got)
		--: is(way, String)
		--: returns(String)
		if value.discriminator == "done" then return M.GotAll(side).write(value, way) end
		return M.NeedsLogin(side).write(value, way)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.Got)
		local which = values.expect_text(values.expect_fields(value).discriminator)
		if which == "done" then return M.GotAll(side).read(value) end
		if which == "needs login" then return M.NeedsLogin(side).read(value) end
		return values.reject("Got")
	end
	local function key(value)
		--: is(value, repository.Got)
		--: returns(Optional(String))
		if value.discriminator == "done" then return M.GotAll(side).key_from_value(value) end
		return M.NeedsLogin(side).key_from_value(value)
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Source(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(repository.Source))
	local function write(value, way)
		--: is(value, repository.Source)
		--: is(way, String)
		--: returns(String)
		local at = Source_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_get_versions = value.get_versions
		calls["get_versions"] = { side_effects = "changes", call = function(_, own_way, hear)
			return carried.serve_call(own_get_versions, M.Got(side), own_way, hear)
		end }
		local own_send_versions = value.send_versions
		calls["send_versions"] = { side_effects = "changes", call = function(_, own_way, hear)
			return carried.serve_call(own_send_versions, M.Got(side), own_way, hear)
		end }
		local own_remove = value.remove
		if own_remove then
			calls["remove"] = { side_effects = "can repeat", call = function(_, own_way, hear)
				return carried.serve_call(own_remove, carried.no_value, own_way, hear)
			end }
		end
		local entry = side.register_object(way, "repositories.repository.Source", carried.join_fields({ carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("address", carried.text.write(value.address, way .. "/address")) }), calls)
		Source_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.Source)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Source_of.get(entry) or values.reject("Source")
		end
		local can = carried.read_method_names(f.can)
		local own = {
			name = carried.text.read(f.name),
			address = carried.text.read(f.address),
			get_versions = function(told) return carried.call_remote_method(side, at, "get_versions", "changes", nil, M.Got(side), told) end,
			send_versions = function(told) return carried.call_remote_method(side, at, "send_versions", "changes", nil, M.Got(side), told) end,
			remove = can["remove"] and function(told) return carried.call_remote_method(side, at, "remove", "can repeat", nil, carried.no_value, told) end or nil,
		} --: is(own, repository.Source)
		Source_at.set(own, at)
		return own
	end
	local function key(value)
		--: is(value, repository.Source)
		--: returns(Optional(String))
		return value.name
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.NewSource(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(repository.NewSource))
	local function write(value, way)
		--: is(value, repository.NewSource)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("address", carried.text.write(value.address, way .. "/address")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.NewSource)
		local f = values.expect_fields(value)
		return { name = carried.text.read(f.name), address = carried.text.read(f.address) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Sources(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(repository.Sources))
	local function write(value, way)
		--: is(value, repository.Sources)
		--: is(way, String)
		--: returns(String)
		local at = Sources_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_list = value.list
		calls["list"] = { side_effects = "reads", call = function(_, own_way, hear)
			return carried.serve_call(own_list, carried.list(M.Source(side), side), own_way, hear)
		end }
		local own_add = value.add
		if own_add then
			calls["add"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = M.NewSource(side).read(given)
				return carried.serve_call(function(told) return own_add(own_given, told) end, M.Source(side), own_way, hear)
			end }
		end
		local entry = side.register_object(way, "repositories.repository.Sources", carried.join_fields({  }), calls)
		Sources_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.Sources)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Sources_of.get(entry) or values.reject("Sources")
		end
		local can = carried.read_method_names(f.can)
		local own = {
			list = function(told) return carried.call_remote_method(side, at, "list", "reads", nil, carried.list(M.Source(side), side), told) end,
			add = can["add"] and function(given, told) return carried.call_remote_method(side, at, "add", "changes", M.NewSource(side).write(given, ""), M.Source(side), told) end or nil,
		} --: is(own, repository.Sources)
		Sources_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Repository(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(repository.Repository))
	local function write(value, way)
		--: is(value, repository.Repository)
		--: is(way, String)
		--: returns(String)
		local at = Repository_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_list_versions = value.list_versions
		calls["list_versions"] = { side_effects = "reads", call = function(_, own_way, hear)
			return carried.serve_call(own_list_versions, carried.list_page(M.Version(side), side), own_way, hear)
		end }
		local own_list_unsaved = value.list_unsaved
		calls["list_unsaved"] = { side_effects = "reads", call = function(_, own_way, hear)
			return carried.serve_call(own_list_unsaved, carried.list(M.Change(side), side), own_way, hear)
		end }
		local own_list_open_merges = value.list_open_merges
		calls["list_open_merges"] = { side_effects = "reads", call = function(_, own_way, hear)
			return carried.serve_call(own_list_open_merges, carried.list(M.Conflicted(side), side), own_way, hear)
		end }
		local own_save_version = value.save_version
		calls["save_version"] = { side_effects = "changes", call = function(given, own_way, hear)
			local own_given = carried.content.read(given)
			return carried.serve_call(function(told) return own_save_version(own_given, told) end, M.Version(side), own_way, hear)
		end }
		local own_save_some = value.save_some
		calls["save_some"] = { side_effects = "changes", call = function(given, own_way, hear)
			local own_given = M.SomeToSave(side).read(given)
			return carried.serve_call(function(told) return own_save_some(own_given, told) end, M.Version(side), own_way, hear)
		end }
		local own_save_parts = value.save_parts
		if own_save_parts then
			calls["save_parts"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = M.PartsToSave(side).read(given)
				return carried.serve_call(function(told) return own_save_parts(own_given, told) end, M.Version(side), own_way, hear)
			end }
		end
		local own_take_in_what_others_saved = value.take_in_what_others_saved
		if own_take_in_what_others_saved then
			calls["take_in_what_others_saved"] = { side_effects = "changes", call = function(_, own_way, hear)
				return carried.serve_call(own_take_in_what_others_saved, M.Merged(side), own_way, hear)
			end }
		end
		local own_undo_last = value.undo_last
		if own_undo_last then
			calls["undo_last"] = { side_effects = "changes", can_destroy_data = true, call = function(_, own_way, hear)
				return carried.serve_call(own_undo_last, carried.no_value, own_way, hear)
			end }
		end
		local own_list_names = value.list_names
		if own_list_names then
			calls["list_names"] = { side_effects = "reads", call = function(_, own_way, hear)
				return carried.serve_call(own_list_names, carried.list(M.NamedVersion(side), side), own_way, hear)
			end }
		end
		local entry = side.register_object(way, "repositories.repository.Repository", carried.join_fields({ carried.serialize_field("is_seen_by_others", carried.boolean.write(value.is_seen_by_others, way .. "/is_seen_by_others")), carried.serialize_field("branches", carried.optional(M.Branches(side)).write(value.branches, way .. "/branches")), carried.serialize_field("sources", carried.optional(M.Sources(side)).write(value.sources, way .. "/sources")) }), calls)
		Repository_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.Repository)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Repository_of.get(entry) or values.reject("Repository")
		end
		local can = carried.read_method_names(f.can)
		local own = {
			is_seen_by_others = carried.boolean.read(f.is_seen_by_others),
			list_versions = function(told) return carried.call_remote_method(side, at, "list_versions", "reads", nil, carried.list_page(M.Version(side), side), told) end,
			list_unsaved = function(told) return carried.call_remote_method(side, at, "list_unsaved", "reads", nil, carried.list(M.Change(side), side), told) end,
			list_open_merges = function(told) return carried.call_remote_method(side, at, "list_open_merges", "reads", nil, carried.list(M.Conflicted(side), side), told) end,
			save_version = function(given, told) return carried.call_remote_method(side, at, "save_version", "changes", carried.content.write(given, ""), M.Version(side), told) end,
			save_some = function(given, told) return carried.call_remote_method(side, at, "save_some", "changes", M.SomeToSave(side).write(given, ""), M.Version(side), told) end,
			save_parts = can["save_parts"] and function(given, told) return carried.call_remote_method(side, at, "save_parts", "changes", M.PartsToSave(side).write(given, ""), M.Version(side), told) end or nil,
			take_in_what_others_saved = can["take_in_what_others_saved"] and function(told) return carried.call_remote_method(side, at, "take_in_what_others_saved", "changes", nil, M.Merged(side), told) end or nil,
			undo_last = can["undo_last"] and function(told) return carried.call_remote_method(side, at, "undo_last", "changes", nil, carried.no_value, told) end or nil,
			list_names = can["list_names"] and function(told) return carried.call_remote_method(side, at, "list_names", "reads", nil, carried.list(M.NamedVersion(side), side), told) end or nil,
			branches = carried.optional(M.Branches(side)).read(f.branches),
			sources = carried.optional(M.Sources(side)).read(f.sources),
		} --: is(own, repository.Repository)
		Repository_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

return M
