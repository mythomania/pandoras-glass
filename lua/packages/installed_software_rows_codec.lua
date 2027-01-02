-- From lua/packages/installed_software_rows.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local installed_software_rows = require("packages.installed_software_rows")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")
local property_codec = require("search.property_codec")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "082aeedd"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local InstalledSoftwareRow_by_registered_object = weak_maps.create() --: is(InstalledSoftwareRow_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, installed_software_rows.InstalledSoftwareRow))
local InstalledSoftwareRow_addresses = weak_maps.create() --: is(InstalledSoftwareRow_addresses, weak_maps.WeakTable(installed_software_rows.InstalledSoftwareRow, String))
local InstalledSoftwareListing_by_registered_object = weak_maps.create() --: is(InstalledSoftwareListing_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, installed_software_rows.InstalledSoftwareListing))
local InstalledSoftwareListing_addresses = weak_maps.create() --: is(InstalledSoftwareListing_addresses, weak_maps.WeakTable(installed_software_rows.InstalledSoftwareListing, String))

function M.SoftwareReference(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(installed_software_rows.SoftwareReference))
	local function write(value, path)
		--: is(value, installed_software_rows.SoftwareReference)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "software_row_key", json_field_value = codec.text.write(value.software_row_key, path .. "/software_row_key") }, { json_field_name = "software_name", json_field_value = codec.text.write(value.software_name, path .. "/software_name") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(installed_software_rows.SoftwareReference)
		local fields = json_validation.expect_fields(value)
		return { software_row_key = codec.text.read(fields.software_row_key), software_name = codec.text.read(fields.software_name) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.RunningProcessReference(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(installed_software_rows.RunningProcessReference))
	local function write(value, path)
		--: is(value, installed_software_rows.RunningProcessReference)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "process_row_key", json_field_value = codec.text.write(value.process_row_key, path .. "/process_row_key") }, { json_field_name = "running_process_name", json_field_value = codec.text.write(value.running_process_name, path .. "/running_process_name") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(installed_software_rows.RunningProcessReference)
		local fields = json_validation.expect_fields(value)
		return { process_row_key = codec.text.read(fields.process_row_key), running_process_name = codec.text.read(fields.running_process_name) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.ChangeRequirement(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(installed_software_rows.ChangeRequirement))
	local function write(value, path)
		--: is(value, installed_software_rows.ChangeRequirement)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "needs_administrator_rights", json_field_value = codec.boolean.write(value.needs_administrator_rights, path .. "/needs_administrator_rights") }, { json_field_name = "edited_declaration_name", json_field_value = codec.optional(codec.text).write(value.edited_declaration_name, path .. "/edited_declaration_name") }, { json_field_name = "needed_restart", json_field_value = codec.optional(codec.text).write(value.needed_restart, path .. "/needed_restart") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(installed_software_rows.ChangeRequirement)
		local fields = json_validation.expect_fields(value)
		return { needs_administrator_rights = codec.boolean.read(fields.needs_administrator_rights), edited_declaration_name = codec.optional(codec.text).read(fields.edited_declaration_name), needed_restart = codec.optional(codec.text).read(fields.needed_restart) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.SoftwareChangeRequirements(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(installed_software_rows.SoftwareChangeRequirements))
	local function write(value, path)
		--: is(value, installed_software_rows.SoftwareChangeRequirements)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "installation_requirement", json_field_value = codec.optional(M.ChangeRequirement(endpoint)).write(value.installation_requirement, path .. "/installation_requirement") }, { json_field_name = "removal_requirement", json_field_value = codec.optional(M.ChangeRequirement(endpoint)).write(value.removal_requirement, path .. "/removal_requirement") }, { json_field_name = "update_requirement", json_field_value = codec.optional(M.ChangeRequirement(endpoint)).write(value.update_requirement, path .. "/update_requirement") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(installed_software_rows.SoftwareChangeRequirements)
		local fields = json_validation.expect_fields(value)
		return { installation_requirement = codec.optional(M.ChangeRequirement(endpoint)).read(fields.installation_requirement), removal_requirement = codec.optional(M.ChangeRequirement(endpoint)).read(fields.removal_requirement), update_requirement = codec.optional(M.ChangeRequirement(endpoint)).read(fields.update_requirement) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.InstalledSoftwareRow(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(installed_software_rows.InstalledSoftwareRow))
	local function write(value, path)
		--: is(value, installed_software_rows.InstalledSoftwareRow)
		--: is(path, String)
		--: returns(json.Json)
		local address = InstalledSoftwareRow_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local registered_object = endpoint.register_object(path, "packages.installed_software_rows.InstalledSoftwareRow", codec.create_json_object_without_null_fields({ { json_field_name = "key", json_field_value = codec.text.write(value.key, path .. "/key") }, { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "properties", json_field_value = codec.list(property_codec.Property(endpoint), endpoint).write(value.properties, path .. "/properties") }, { json_field_name = "installed_file_paths", json_field_value = codec.list(codec.text, endpoint).write(value.installed_file_paths, path .. "/installed_file_paths") }, { json_field_name = "required_software", json_field_value = codec.list(M.SoftwareReference(endpoint), endpoint).write(value.required_software, path .. "/required_software") }, { json_field_name = "dependent_software", json_field_value = codec.list(M.SoftwareReference(endpoint), endpoint).write(value.dependent_software, path .. "/dependent_software") }, { json_field_name = "running_processes", json_field_value = codec.list(M.RunningProcessReference(endpoint), endpoint).write(value.running_processes, path .. "/running_processes") }, { json_field_name = "software_change_requirements", json_field_value = codec.optional(M.SoftwareChangeRequirements(endpoint)).write(value.software_change_requirements, path .. "/software_change_requirements") } }), remote_methods)
		InstalledSoftwareRow_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(installed_software_rows.InstalledSoftwareRow)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and InstalledSoftwareRow_by_registered_object.get(registered_object) or json_validation.reject("InstalledSoftwareRow")
		end
		local remote_object = {
			key = codec.text.read(fields.key),
			name = codec.text.read(fields.name),
			properties = codec.list(property_codec.Property(endpoint), endpoint).read(fields.properties),
			installed_file_paths = codec.list(codec.text, endpoint).read(fields.installed_file_paths),
			required_software = codec.list(M.SoftwareReference(endpoint), endpoint).read(fields.required_software),
			dependent_software = codec.list(M.SoftwareReference(endpoint), endpoint).read(fields.dependent_software),
			running_processes = codec.list(M.RunningProcessReference(endpoint), endpoint).read(fields.running_processes),
			software_change_requirements = codec.optional(M.SoftwareChangeRequirements(endpoint)).read(fields.software_change_requirements),
		} --: is(remote_object, installed_software_rows.InstalledSoftwareRow)
		InstalledSoftwareRow_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value(value)
		--: is(value, installed_software_rows.InstalledSoftwareRow)
		--: returns(Optional(String))
		return value.key
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.InstalledSoftwareChanges(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(installed_software_rows.InstalledSoftwareChanges))
	local function write(value, path)
		--: is(value, installed_software_rows.InstalledSoftwareChanges)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "changed_rows", json_field_value = codec.list(M.InstalledSoftwareRow(endpoint), endpoint).write(value.changed_rows, path .. "/changed_rows") }, { json_field_name = "removed_keys", json_field_value = codec.list(codec.text, endpoint).write(value.removed_keys, path .. "/removed_keys") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(installed_software_rows.InstalledSoftwareChanges)
		local fields = json_validation.expect_fields(value)
		return { changed_rows = codec.list(M.InstalledSoftwareRow(endpoint), endpoint).read(fields.changed_rows), removed_keys = codec.list(codec.text, endpoint).read(fields.removed_keys) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.InstalledSoftwareListing(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(installed_software_rows.InstalledSoftwareListing))
	local function write(value, path)
		--: is(value, installed_software_rows.InstalledSoftwareListing)
		--: is(path, String)
		--: returns(json.Json)
		local address = InstalledSoftwareListing_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local list_function = value.list
		remote_methods["list"] = { side_effects = "reads", item_method_name = "find_row_by_key", call = function(_, result_path, callback)
			return codec.serve_call(list_function, codec.list_page(M.InstalledSoftwareRow(endpoint), endpoint), result_path, callback)
		end }
		local find_row_by_key_function = value.find_row_by_key
		remote_methods["find_row_by_key"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = codec.text.read(json_value)
			return codec.serve_call(function(on_result) return find_row_by_key_function(argument, on_result) end, codec.optional(M.InstalledSoftwareRow(endpoint)), result_path, callback)
		end }
		local subscribe_to_changes_function = value.subscribe_to_changes
		if subscribe_to_changes_function then
			remote_methods["subscribe_to_changes"] = { side_effects = "reads", call = codec.reject_subscription_only_call, subscribe_to_events = function(result_path, callback) return codec.serve_subscription(subscribe_to_changes_function, M.InstalledSoftwareChanges(endpoint), result_path, callback) end }
		end
		local registered_object = endpoint.register_object(path, "packages.installed_software_rows.InstalledSoftwareListing", codec.create_json_object_without_null_fields({  }), remote_methods)
		InstalledSoftwareListing_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(installed_software_rows.InstalledSoftwareListing)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and InstalledSoftwareListing_by_registered_object.get(registered_object) or json_validation.reject("InstalledSoftwareListing")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			list = function(callback) return codec.call_remote_method(endpoint, address, "list", "reads", nil, codec.list_page(M.InstalledSoftwareRow(endpoint), endpoint), callback) end,
			find_row_by_key = function(argument, callback) return codec.call_remote_method(endpoint, address, "find_row_by_key", "reads", codec.text.write(argument, ""), codec.optional(M.InstalledSoftwareRow(endpoint)), callback) end,
			subscribe_to_changes = method_names["subscribe_to_changes"] and endpoint.subscribe_to_events and function(listener) return codec.subscribe_to_remote_events(endpoint, address, "subscribe_to_changes", M.InstalledSoftwareChanges(endpoint), listener) end or nil,
		} --: is(remote_object, installed_software_rows.InstalledSoftwareListing)
		InstalledSoftwareListing_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.InstalledSoftwareListingDependency(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(installed_software_rows.InstalledSoftwareListingDependency))
	local function write(value, path)
		--: is(value, installed_software_rows.InstalledSoftwareListingDependency)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "installed_software_listing", json_field_value = M.InstalledSoftwareListing(endpoint).write(value.installed_software_listing, path .. "/installed_software_listing") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(installed_software_rows.InstalledSoftwareListingDependency)
		local fields = json_validation.expect_fields(value)
		return { installed_software_listing = M.InstalledSoftwareListing(endpoint).read(fields.installed_software_listing) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
