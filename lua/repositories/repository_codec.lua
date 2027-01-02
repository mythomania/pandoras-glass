-- From lua/repositories/repository.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local repository = require("repositories.repository")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "a03c8336"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local FileThen_by_registered_object = weak_maps.create() --: is(FileThen_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, repository.FileThen))
local FileThen_addresses = weak_maps.create() --: is(FileThen_addresses, weak_maps.WeakTable(repository.FileThen, String))
local Version_by_registered_object = weak_maps.create() --: is(Version_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, repository.Version))
local Version_addresses = weak_maps.create() --: is(Version_addresses, weak_maps.WeakTable(repository.Version, String))
local NamedVersion_by_registered_object = weak_maps.create() --: is(NamedVersion_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, repository.NamedVersion))
local NamedVersion_addresses = weak_maps.create() --: is(NamedVersion_addresses, weak_maps.WeakTable(repository.NamedVersion, String))
local Conflict_by_registered_object = weak_maps.create() --: is(Conflict_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, repository.Conflict))
local Conflict_addresses = weak_maps.create() --: is(Conflict_addresses, weak_maps.WeakTable(repository.Conflict, String))
local Conflicted_by_registered_object = weak_maps.create() --: is(Conflicted_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, repository.Conflicted))
local Conflicted_addresses = weak_maps.create() --: is(Conflicted_addresses, weak_maps.WeakTable(repository.Conflicted, String))
local Branch_by_registered_object = weak_maps.create() --: is(Branch_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, repository.Branch))
local Branch_addresses = weak_maps.create() --: is(Branch_addresses, weak_maps.WeakTable(repository.Branch, String))
local Branches_by_registered_object = weak_maps.create() --: is(Branches_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, repository.Branches))
local Branches_addresses = weak_maps.create() --: is(Branches_addresses, weak_maps.WeakTable(repository.Branches, String))
local NeedsLogin_by_registered_object = weak_maps.create() --: is(NeedsLogin_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, repository.NeedsLogin))
local NeedsLogin_addresses = weak_maps.create() --: is(NeedsLogin_addresses, weak_maps.WeakTable(repository.NeedsLogin, String))
local Source_by_registered_object = weak_maps.create() --: is(Source_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, repository.Source))
local Source_addresses = weak_maps.create() --: is(Source_addresses, weak_maps.WeakTable(repository.Source, String))
local Sources_by_registered_object = weak_maps.create() --: is(Sources_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, repository.Sources))
local Sources_addresses = weak_maps.create() --: is(Sources_addresses, weak_maps.WeakTable(repository.Sources, String))
local Repository_by_registered_object = weak_maps.create() --: is(Repository_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, repository.Repository))
local Repository_addresses = weak_maps.create() --: is(Repository_addresses, weak_maps.WeakTable(repository.Repository, String))

function M.Line(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(repository.Line))
	local function write(value, path)
		--: is(value, repository.Line)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "text", json_field_value = codec.content.write(value.text, path .. "/text") }, { json_field_name = "author_name", json_field_value = codec.text.write(value.author_name, path .. "/author_name") }, { json_field_name = "saved_at_unix_seconds", json_field_value = codec.number.write(value.saved_at_unix_seconds, path .. "/saved_at_unix_seconds") }, { json_field_name = "description", json_field_value = codec.content.write(value.description, path .. "/description") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.Line)
		local fields = json_validation.expect_fields(value)
		return { text = codec.content.read(fields.text), author_name = codec.text.read(fields.author_name), saved_at_unix_seconds = codec.number.read(fields.saved_at_unix_seconds), description = codec.content.read(fields.description) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.FileThen(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(repository.FileThen))
	local function write(value, path)
		--: is(value, repository.FileThen)
		--: is(path, String)
		--: returns(json.Json)
		local address = FileThen_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local read_function = value.read
		remote_methods["read"] = { side_effects = "reads", call = function(_, result_path, callback)
			return codec.serve_call(read_function, codec.content, result_path, callback)
		end }
		local list_lines_function = value.list_lines
		if list_lines_function then
			remote_methods["list_lines"] = { side_effects = "reads", call = function(_, result_path, callback)
				return codec.serve_call(list_lines_function, codec.list(M.Line(endpoint), endpoint), result_path, callback)
			end }
		end
		local registered_object = endpoint.register_object(path, "repositories.repository.FileThen", codec.create_json_object_without_null_fields({ { json_field_name = "path", json_field_value = codec.text.write(value.path, path .. "/path") } }), remote_methods)
		FileThen_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.FileThen)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and FileThen_by_registered_object.get(registered_object) or json_validation.reject("FileThen")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			path = codec.text.read(fields.path),
			read = function(callback) return codec.call_remote_method(endpoint, address, "read", "reads", nil, codec.content, callback) end,
			list_lines = method_names["list_lines"] and function(callback) return codec.call_remote_method(endpoint, address, "list_lines", "reads", nil, codec.list(M.Line(endpoint), endpoint), callback) end or nil,
		} --: is(remote_object, repository.FileThen)
		FileThen_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value(value)
		--: is(value, repository.FileThen)
		--: returns(Optional(String))
		return value.path
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Change(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(repository.Change))
	local function write(value, path)
		--: is(value, repository.Change)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "path", json_field_value = codec.text.write(value.path, path .. "/path") }, { json_field_name = "before", json_field_value = codec.optional(M.FileThen(endpoint)).write(value.before, path .. "/before") }, { json_field_name = "after", json_field_value = codec.optional(M.FileThen(endpoint)).write(value.after, path .. "/after") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.Change)
		local fields = json_validation.expect_fields(value)
		return { path = codec.text.read(fields.path), before = codec.optional(M.FileThen(endpoint)).read(fields.before), after = codec.optional(M.FileThen(endpoint)).read(fields.after) }
	end
	local function key_from_value(value)
		--: is(value, repository.Change)
		--: returns(Optional(String))
		return value.path
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Version(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(repository.Version))
	local function write(value, path)
		--: is(value, repository.Version)
		--: is(path, String)
		--: returns(json.Json)
		local address = Version_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local bring_back_function = value.bring_back
		remote_methods["bring_back"] = { side_effects = "changes", call = function(json_value, result_path, callback)
			local argument = codec.content.read(json_value)
			return codec.serve_call(function(on_result) return bring_back_function(argument, on_result) end, M.Version(endpoint), result_path, callback)
		end }
		local list_files_function = value.list_files
		remote_methods["list_files"] = { side_effects = "reads", call = function(_, result_path, callback)
			return codec.serve_call(list_files_function, codec.list_page(M.FileThen(endpoint), endpoint), result_path, callback)
		end }
		local list_changes_since_function = value.list_changes_since
		remote_methods["list_changes_since"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = M.Version(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return list_changes_since_function(argument, on_result) end, codec.list(M.Change(endpoint), endpoint), result_path, callback)
		end }
		local add_name_function = value.add_name
		if add_name_function then
			remote_methods["add_name"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = codec.text.read(json_value)
				return codec.serve_call(function(on_result) return add_name_function(argument, on_result) end, codec.no_value, result_path, callback)
			end }
		end
		local registered_object = endpoint.register_object(path, "repositories.repository.Version", codec.create_json_object_without_null_fields({ { json_field_name = "key", json_field_value = codec.text.write(value.key, path .. "/key") }, { json_field_name = "description", json_field_value = codec.content.write(value.description, path .. "/description") }, { json_field_name = "author_name", json_field_value = codec.text.write(value.author_name, path .. "/author_name") }, { json_field_name = "saved_at_unix_seconds", json_field_value = codec.number.write(value.saved_at_unix_seconds, path .. "/saved_at_unix_seconds") } }), remote_methods)
		Version_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.Version)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Version_by_registered_object.get(registered_object) or json_validation.reject("Version")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			key = codec.text.read(fields.key),
			description = codec.content.read(fields.description),
			author_name = codec.text.read(fields.author_name),
			saved_at_unix_seconds = codec.number.read(fields.saved_at_unix_seconds),
			bring_back = function(argument, callback) return codec.call_remote_method(endpoint, address, "bring_back", "changes", codec.content.write(argument, ""), M.Version(endpoint), callback) end,
			list_files = function(callback) return codec.call_remote_method(endpoint, address, "list_files", "reads", nil, codec.list_page(M.FileThen(endpoint), endpoint), callback) end,
			list_changes_since = function(argument, callback) return codec.call_remote_method(endpoint, address, "list_changes_since", "reads", M.Version(endpoint).write(argument, ""), codec.list(M.Change(endpoint), endpoint), callback) end,
			add_name = method_names["add_name"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "add_name", "changes", codec.text.write(argument, ""), codec.no_value, callback) end or nil,
		} --: is(remote_object, repository.Version)
		Version_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value(value)
		--: is(value, repository.Version)
		--: returns(Optional(String))
		return value.key
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.NamedVersion(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(repository.NamedVersion))
	local function write(value, path)
		--: is(value, repository.NamedVersion)
		--: is(path, String)
		--: returns(json.Json)
		local address = NamedVersion_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local remove_function = value.remove
		remote_methods["remove"] = { side_effects = "can repeat", call = function(_, result_path, callback)
			return codec.serve_call(remove_function, codec.no_value, result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "repositories.repository.NamedVersion", codec.create_json_object_without_null_fields({ { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "version", json_field_value = M.Version(endpoint).write(value.version, path .. "/version") } }), remote_methods)
		NamedVersion_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.NamedVersion)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and NamedVersion_by_registered_object.get(registered_object) or json_validation.reject("NamedVersion")
		end
		local remote_object = {
			name = codec.text.read(fields.name),
			version = M.Version(endpoint).read(fields.version),
			remove = function(callback) return codec.call_remote_method(endpoint, address, "remove", "can repeat", nil, codec.no_value, callback) end,
		} --: is(remote_object, repository.NamedVersion)
		NamedVersion_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value(value)
		--: is(value, repository.NamedVersion)
		--: returns(Optional(String))
		return value.name
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.SomeToSave(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(repository.SomeToSave))
	local function write(value, path)
		--: is(value, repository.SomeToSave)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "description", json_field_value = codec.content.write(value.description, path .. "/description") }, { json_field_name = "changes", json_field_value = codec.list(M.Change(endpoint), endpoint).write(value.changes, path .. "/changes") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.SomeToSave)
		local fields = json_validation.expect_fields(value)
		return { description = codec.content.read(fields.description), changes = codec.list(M.Change(endpoint), endpoint).read(fields.changes) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.PartToSave(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(repository.PartToSave))
	local function write(value, path)
		--: is(value, repository.PartToSave)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "change", json_field_value = M.Change(endpoint).write(value.change, path .. "/change") }, { json_field_name = "content", json_field_value = codec.optional(codec.content).write(value.content, path .. "/content") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.PartToSave)
		local fields = json_validation.expect_fields(value)
		return { change = M.Change(endpoint).read(fields.change), content = codec.optional(codec.content).read(fields.content) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.PartsToSave(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(repository.PartsToSave))
	local function write(value, path)
		--: is(value, repository.PartsToSave)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "description", json_field_value = codec.content.write(value.description, path .. "/description") }, { json_field_name = "parts", json_field_value = codec.list(M.PartToSave(endpoint), endpoint).write(value.parts, path .. "/parts") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.PartsToSave)
		local fields = json_validation.expect_fields(value)
		return { description = codec.content.read(fields.description), parts = codec.list(M.PartToSave(endpoint), endpoint).read(fields.parts) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Conflict(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(repository.Conflict))
	local function write(value, path)
		--: is(value, repository.Conflict)
		--: is(path, String)
		--: returns(json.Json)
		local address = Conflict_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local settle_function = value.settle
		remote_methods["settle"] = { side_effects = "can repeat", call = function(json_value, result_path, callback)
			local argument = codec.content.read(json_value)
			return codec.serve_call(function(on_result) return settle_function(argument, on_result) end, codec.no_value, result_path, callback)
		end }
		local settle_by_removing_function = value.settle_by_removing
		remote_methods["settle_by_removing"] = { side_effects = "can repeat", call = function(_, result_path, callback)
			return codec.serve_call(settle_by_removing_function, codec.no_value, result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "repositories.repository.Conflict", codec.create_json_object_without_null_fields({ { json_field_name = "path", json_field_value = codec.text.write(value.path, path .. "/path") }, { json_field_name = "before", json_field_value = codec.optional(M.FileThen(endpoint)).write(value.before, path .. "/before") }, { json_field_name = "ours", json_field_value = codec.optional(M.FileThen(endpoint)).write(value.ours, path .. "/ours") }, { json_field_name = "theirs", json_field_value = codec.optional(M.FileThen(endpoint)).write(value.theirs, path .. "/theirs") } }), remote_methods)
		Conflict_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.Conflict)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Conflict_by_registered_object.get(registered_object) or json_validation.reject("Conflict")
		end
		local remote_object = {
			path = codec.text.read(fields.path),
			before = codec.optional(M.FileThen(endpoint)).read(fields.before),
			ours = codec.optional(M.FileThen(endpoint)).read(fields.ours),
			theirs = codec.optional(M.FileThen(endpoint)).read(fields.theirs),
			settle = function(argument, callback) return codec.call_remote_method(endpoint, address, "settle", "can repeat", codec.content.write(argument, ""), codec.no_value, callback) end,
			settle_by_removing = function(callback) return codec.call_remote_method(endpoint, address, "settle_by_removing", "can repeat", nil, codec.no_value, callback) end,
		} --: is(remote_object, repository.Conflict)
		Conflict_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value(value)
		--: is(value, repository.Conflict)
		--: returns(Optional(String))
		return value.path
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Conflicted(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(repository.Conflicted))
	local function write(value, path)
		--: is(value, repository.Conflicted)
		--: is(path, String)
		--: returns(json.Json)
		local address = Conflicted_addresses.get(value)
		if address then return codec.create_json_reference(address, { { json_field_name = "discriminator", json_field_value = "conflicted" } }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local finish_function = value.finish
		remote_methods["finish"] = { side_effects = "changes", call = function(json_value, result_path, callback)
			local argument = codec.content.read(json_value)
			return codec.serve_call(function(on_result) return finish_function(argument, on_result) end, M.Version(endpoint), result_path, callback)
		end }
		local give_up_function = value.give_up
		if give_up_function then
			remote_methods["give_up"] = { side_effects = "changes", can_destroy_data = true, call = function(_, result_path, callback)
				return codec.serve_call(give_up_function, codec.no_value, result_path, callback)
			end }
		end
		local registered_object = endpoint.register_object(path, "repositories.repository.Conflicted", codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "conflicted" }, { json_field_name = "conflicts", json_field_value = codec.list(M.Conflict(endpoint), endpoint).write(value.conflicts, path .. "/conflicts") } }), remote_methods)
		Conflicted_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.Conflicted)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Conflicted_by_registered_object.get(registered_object) or json_validation.reject("Conflicted")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			discriminator = "conflicted",
			conflicts = codec.list(M.Conflict(endpoint), endpoint).read(fields.conflicts),
			finish = function(argument, callback) return codec.call_remote_method(endpoint, address, "finish", "changes", codec.content.write(argument, ""), M.Version(endpoint), callback) end,
			give_up = method_names["give_up"] and function(callback) return codec.call_remote_method(endpoint, address, "give_up", "changes", nil, codec.no_value, callback) end or nil,
		} --: is(remote_object, repository.Conflicted)
		Conflicted_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.MergedVersion(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(repository.MergedVersion))
	local function write(value, path)
		--: is(value, repository.MergedVersion)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "merged" }, { json_field_name = "version", json_field_value = M.Version(endpoint).write(value.version, path .. "/version") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.MergedVersion)
		local fields = json_validation.expect_fields(value)
		return { discriminator = "merged", version = M.Version(endpoint).read(fields.version) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.NothingNew(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(repository.NothingNew))
	local function write(_, _)
		--: is(_, repository.NothingNew); is(_, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "nothing new" } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.NothingNew)
		json_validation.expect_fields(value)
		return { discriminator = "nothing new" }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Merged(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(repository.Merged))
	local function write(value, path)
		--: is(value, repository.Merged)
		--: is(path, String)
		--: returns(json.Json)
		if value.discriminator == "merged" then return M.MergedVersion(endpoint).write(value, path) end
		if value.discriminator == "nothing new" then return M.NothingNew(endpoint).write(value, path) end
		return M.Conflicted(endpoint).write(value, path)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.Merged)
		local discriminator = json_validation.expect_text(json_validation.expect_fields(value).discriminator)
		if discriminator == "merged" then return M.MergedVersion(endpoint).read(value) end
		if discriminator == "nothing new" then return M.NothingNew(endpoint).read(value) end
		if discriminator == "conflicted" then return M.Conflicted(endpoint).read(value) end
		return json_validation.reject("Merged")
	end
	local function key_from_value(value)
		--: is(value, repository.Merged)
		--: returns(Optional(String))
		if value.discriminator == "merged" then return M.MergedVersion(endpoint).key_from_value(value) end
		if value.discriminator == "nothing new" then return M.NothingNew(endpoint).key_from_value(value) end
		return M.Conflicted(endpoint).key_from_value(value)
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Branch(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(repository.Branch))
	local function write(value, path)
		--: is(value, repository.Branch)
		--: is(path, String)
		--: returns(json.Json)
		local address = Branch_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local list_versions_function = value.list_versions
		remote_methods["list_versions"] = { side_effects = "reads", call = function(_, result_path, callback)
			return codec.serve_call(list_versions_function, codec.list_page(M.Version(endpoint), endpoint), result_path, callback)
		end }
		local merge_function = value.merge
		remote_methods["merge"] = { side_effects = "changes", call = function(json_value, result_path, callback)
			local argument = codec.content.read(json_value)
			return codec.serve_call(function(on_result) return merge_function(argument, on_result) end, M.Merged(endpoint), result_path, callback)
		end }
		local switch_to_function = value.switch_to
		if switch_to_function then
			remote_methods["switch_to"] = { side_effects = "can repeat", call = function(_, result_path, callback)
				return codec.serve_call(switch_to_function, codec.no_value, result_path, callback)
			end }
		end
		local remove_function = value.remove
		if remove_function then
			remote_methods["remove"] = { side_effects = "can repeat", can_destroy_data = true, call = function(_, result_path, callback)
				return codec.serve_call(remove_function, codec.no_value, result_path, callback)
			end }
		end
		local registered_object = endpoint.register_object(path, "repositories.repository.Branch", codec.create_json_object_without_null_fields({ { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "is_current", json_field_value = codec.boolean.write(value.is_current, path .. "/is_current") } }), remote_methods)
		Branch_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.Branch)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Branch_by_registered_object.get(registered_object) or json_validation.reject("Branch")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			name = codec.text.read(fields.name),
			is_current = codec.boolean.read(fields.is_current),
			list_versions = function(callback) return codec.call_remote_method(endpoint, address, "list_versions", "reads", nil, codec.list_page(M.Version(endpoint), endpoint), callback) end,
			merge = function(argument, callback) return codec.call_remote_method(endpoint, address, "merge", "changes", codec.content.write(argument, ""), M.Merged(endpoint), callback) end,
			switch_to = method_names["switch_to"] and function(callback) return codec.call_remote_method(endpoint, address, "switch_to", "can repeat", nil, codec.no_value, callback) end or nil,
			remove = method_names["remove"] and function(callback) return codec.call_remote_method(endpoint, address, "remove", "can repeat", nil, codec.no_value, callback) end or nil,
		} --: is(remote_object, repository.Branch)
		Branch_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value(value)
		--: is(value, repository.Branch)
		--: returns(Optional(String))
		return value.name
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Branches(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(repository.Branches))
	local function write(value, path)
		--: is(value, repository.Branches)
		--: is(path, String)
		--: returns(json.Json)
		local address = Branches_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local list_function = value.list
		remote_methods["list"] = { side_effects = "reads", call = function(_, result_path, callback)
			return codec.serve_call(list_function, codec.list(M.Branch(endpoint), endpoint), result_path, callback)
		end }
		local add_function = value.add
		remote_methods["add"] = { side_effects = "changes", call = function(json_value, result_path, callback)
			local argument = codec.text.read(json_value)
			return codec.serve_call(function(on_result) return add_function(argument, on_result) end, M.Branch(endpoint), result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "repositories.repository.Branches", codec.create_json_object_without_null_fields({  }), remote_methods)
		Branches_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.Branches)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Branches_by_registered_object.get(registered_object) or json_validation.reject("Branches")
		end
		local remote_object = {
			list = function(callback) return codec.call_remote_method(endpoint, address, "list", "reads", nil, codec.list(M.Branch(endpoint), endpoint), callback) end,
			add = function(argument, callback) return codec.call_remote_method(endpoint, address, "add", "changes", codec.text.write(argument, ""), M.Branch(endpoint), callback) end,
		} --: is(remote_object, repository.Branches)
		Branches_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.GotAll(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(repository.GotAll))
	local function write(_, _)
		--: is(_, repository.GotAll); is(_, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "done" } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.GotAll)
		json_validation.expect_fields(value)
		return { discriminator = "done" }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.NeedsLogin(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(repository.NeedsLogin))
	local function write(value, path)
		--: is(value, repository.NeedsLogin)
		--: is(path, String)
		--: returns(json.Json)
		local address = NeedsLogin_addresses.get(value)
		if address then return codec.create_json_reference(address, { { json_field_name = "discriminator", json_field_value = "needs login" } }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local go_on_function = value.go_on
		remote_methods["go_on"] = { side_effects = "changes", call = function(json_value, result_path, callback)
			local argument = codec.credentials.read(json_value)
			return codec.serve_call(function(on_result) return go_on_function(argument, on_result) end, M.Got(endpoint), result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "repositories.repository.NeedsLogin", codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "needs login" }, { json_field_name = "for_what", json_field_value = codec.text.write(value.for_what, path .. "/for_what") } }), remote_methods)
		NeedsLogin_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.NeedsLogin)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and NeedsLogin_by_registered_object.get(registered_object) or json_validation.reject("NeedsLogin")
		end
		local remote_object = {
			discriminator = "needs login",
			for_what = codec.text.read(fields.for_what),
			go_on = function(argument, callback) return codec.call_remote_method(endpoint, address, "go_on", "changes", codec.credentials.write(argument, ""), M.Got(endpoint), callback) end,
		} --: is(remote_object, repository.NeedsLogin)
		NeedsLogin_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Got(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(repository.Got))
	local function write(value, path)
		--: is(value, repository.Got)
		--: is(path, String)
		--: returns(json.Json)
		if value.discriminator == "done" then return M.GotAll(endpoint).write(value, path) end
		return M.NeedsLogin(endpoint).write(value, path)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.Got)
		local discriminator = json_validation.expect_text(json_validation.expect_fields(value).discriminator)
		if discriminator == "done" then return M.GotAll(endpoint).read(value) end
		if discriminator == "needs login" then return M.NeedsLogin(endpoint).read(value) end
		return json_validation.reject("Got")
	end
	local function key_from_value(value)
		--: is(value, repository.Got)
		--: returns(Optional(String))
		if value.discriminator == "done" then return M.GotAll(endpoint).key_from_value(value) end
		return M.NeedsLogin(endpoint).key_from_value(value)
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Source(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(repository.Source))
	local function write(value, path)
		--: is(value, repository.Source)
		--: is(path, String)
		--: returns(json.Json)
		local address = Source_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local get_versions_function = value.get_versions
		remote_methods["get_versions"] = { side_effects = "changes", call = function(_, result_path, callback)
			return codec.serve_call(get_versions_function, M.Got(endpoint), result_path, callback)
		end }
		local send_versions_function = value.send_versions
		remote_methods["send_versions"] = { side_effects = "changes", call = function(_, result_path, callback)
			return codec.serve_call(send_versions_function, M.Got(endpoint), result_path, callback)
		end }
		local remove_function = value.remove
		if remove_function then
			remote_methods["remove"] = { side_effects = "can repeat", call = function(_, result_path, callback)
				return codec.serve_call(remove_function, codec.no_value, result_path, callback)
			end }
		end
		local registered_object = endpoint.register_object(path, "repositories.repository.Source", codec.create_json_object_without_null_fields({ { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "address", json_field_value = codec.text.write(value.address, path .. "/address") } }), remote_methods)
		Source_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.Source)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Source_by_registered_object.get(registered_object) or json_validation.reject("Source")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			name = codec.text.read(fields.name),
			address = codec.text.read(fields.address),
			get_versions = function(callback) return codec.call_remote_method(endpoint, address, "get_versions", "changes", nil, M.Got(endpoint), callback) end,
			send_versions = function(callback) return codec.call_remote_method(endpoint, address, "send_versions", "changes", nil, M.Got(endpoint), callback) end,
			remove = method_names["remove"] and function(callback) return codec.call_remote_method(endpoint, address, "remove", "can repeat", nil, codec.no_value, callback) end or nil,
		} --: is(remote_object, repository.Source)
		Source_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value(value)
		--: is(value, repository.Source)
		--: returns(Optional(String))
		return value.name
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.NewSource(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(repository.NewSource))
	local function write(value, path)
		--: is(value, repository.NewSource)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "address", json_field_value = codec.text.write(value.address, path .. "/address") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.NewSource)
		local fields = json_validation.expect_fields(value)
		return { name = codec.text.read(fields.name), address = codec.text.read(fields.address) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Sources(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(repository.Sources))
	local function write(value, path)
		--: is(value, repository.Sources)
		--: is(path, String)
		--: returns(json.Json)
		local address = Sources_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local list_function = value.list
		remote_methods["list"] = { side_effects = "reads", call = function(_, result_path, callback)
			return codec.serve_call(list_function, codec.list(M.Source(endpoint), endpoint), result_path, callback)
		end }
		local add_function = value.add
		if add_function then
			remote_methods["add"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = M.NewSource(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return add_function(argument, on_result) end, M.Source(endpoint), result_path, callback)
			end }
		end
		local registered_object = endpoint.register_object(path, "repositories.repository.Sources", codec.create_json_object_without_null_fields({  }), remote_methods)
		Sources_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.Sources)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Sources_by_registered_object.get(registered_object) or json_validation.reject("Sources")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			list = function(callback) return codec.call_remote_method(endpoint, address, "list", "reads", nil, codec.list(M.Source(endpoint), endpoint), callback) end,
			add = method_names["add"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "add", "changes", M.NewSource(endpoint).write(argument, ""), M.Source(endpoint), callback) end or nil,
		} --: is(remote_object, repository.Sources)
		Sources_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Repository(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(repository.Repository))
	local function write(value, path)
		--: is(value, repository.Repository)
		--: is(path, String)
		--: returns(json.Json)
		local address = Repository_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local list_versions_function = value.list_versions
		remote_methods["list_versions"] = { side_effects = "reads", call = function(_, result_path, callback)
			return codec.serve_call(list_versions_function, codec.list_page(M.Version(endpoint), endpoint), result_path, callback)
		end }
		local list_unsaved_function = value.list_unsaved
		remote_methods["list_unsaved"] = { side_effects = "reads", call = function(_, result_path, callback)
			return codec.serve_call(list_unsaved_function, codec.list(M.Change(endpoint), endpoint), result_path, callback)
		end }
		local list_open_merges_function = value.list_open_merges
		remote_methods["list_open_merges"] = { side_effects = "reads", call = function(_, result_path, callback)
			return codec.serve_call(list_open_merges_function, codec.list(M.Conflicted(endpoint), endpoint), result_path, callback)
		end }
		local save_version_function = value.save_version
		remote_methods["save_version"] = { side_effects = "changes", call = function(json_value, result_path, callback)
			local argument = codec.content.read(json_value)
			return codec.serve_call(function(on_result) return save_version_function(argument, on_result) end, M.Version(endpoint), result_path, callback)
		end }
		local save_some_function = value.save_some
		remote_methods["save_some"] = { side_effects = "changes", call = function(json_value, result_path, callback)
			local argument = M.SomeToSave(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return save_some_function(argument, on_result) end, M.Version(endpoint), result_path, callback)
		end }
		local save_parts_function = value.save_parts
		if save_parts_function then
			remote_methods["save_parts"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = M.PartsToSave(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return save_parts_function(argument, on_result) end, M.Version(endpoint), result_path, callback)
			end }
		end
		local take_in_what_others_saved_function = value.take_in_what_others_saved
		if take_in_what_others_saved_function then
			remote_methods["take_in_what_others_saved"] = { side_effects = "changes", call = function(_, result_path, callback)
				return codec.serve_call(take_in_what_others_saved_function, M.Merged(endpoint), result_path, callback)
			end }
		end
		local undo_last_function = value.undo_last
		if undo_last_function then
			remote_methods["undo_last"] = { side_effects = "changes", can_destroy_data = true, call = function(_, result_path, callback)
				return codec.serve_call(undo_last_function, codec.no_value, result_path, callback)
			end }
		end
		local list_names_function = value.list_names
		if list_names_function then
			remote_methods["list_names"] = { side_effects = "reads", call = function(_, result_path, callback)
				return codec.serve_call(list_names_function, codec.list(M.NamedVersion(endpoint), endpoint), result_path, callback)
			end }
		end
		local registered_object = endpoint.register_object(path, "repositories.repository.Repository", codec.create_json_object_without_null_fields({ { json_field_name = "is_seen_by_others", json_field_value = codec.boolean.write(value.is_seen_by_others, path .. "/is_seen_by_others") }, { json_field_name = "branches", json_field_value = codec.optional(M.Branches(endpoint)).write(value.branches, path .. "/branches") }, { json_field_name = "sources", json_field_value = codec.optional(M.Sources(endpoint)).write(value.sources, path .. "/sources") } }), remote_methods)
		Repository_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(repository.Repository)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Repository_by_registered_object.get(registered_object) or json_validation.reject("Repository")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			is_seen_by_others = codec.boolean.read(fields.is_seen_by_others),
			list_versions = function(callback) return codec.call_remote_method(endpoint, address, "list_versions", "reads", nil, codec.list_page(M.Version(endpoint), endpoint), callback) end,
			list_unsaved = function(callback) return codec.call_remote_method(endpoint, address, "list_unsaved", "reads", nil, codec.list(M.Change(endpoint), endpoint), callback) end,
			list_open_merges = function(callback) return codec.call_remote_method(endpoint, address, "list_open_merges", "reads", nil, codec.list(M.Conflicted(endpoint), endpoint), callback) end,
			save_version = function(argument, callback) return codec.call_remote_method(endpoint, address, "save_version", "changes", codec.content.write(argument, ""), M.Version(endpoint), callback) end,
			save_some = function(argument, callback) return codec.call_remote_method(endpoint, address, "save_some", "changes", M.SomeToSave(endpoint).write(argument, ""), M.Version(endpoint), callback) end,
			save_parts = method_names["save_parts"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "save_parts", "changes", M.PartsToSave(endpoint).write(argument, ""), M.Version(endpoint), callback) end or nil,
			take_in_what_others_saved = method_names["take_in_what_others_saved"] and function(callback) return codec.call_remote_method(endpoint, address, "take_in_what_others_saved", "changes", nil, M.Merged(endpoint), callback) end or nil,
			undo_last = method_names["undo_last"] and function(callback) return codec.call_remote_method(endpoint, address, "undo_last", "changes", nil, codec.no_value, callback) end or nil,
			list_names = method_names["list_names"] and function(callback) return codec.call_remote_method(endpoint, address, "list_names", "reads", nil, codec.list(M.NamedVersion(endpoint), endpoint), callback) end or nil,
			branches = codec.optional(M.Branches(endpoint)).read(fields.branches),
			sources = codec.optional(M.Sources(endpoint)).read(fields.sources),
		} --: is(remote_object, repository.Repository)
		Repository_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
