-- The settings of everything and of this device, each in a file of its own (pdog.settings), as one (docs/settings.md, "Layers"). Whoever reads settings gets those that count, and a change goes to the layer that the value comes from.
local cascades = require("pdog.settings_cascade")
local declared = require("data.declared")
local declared_settings = require("pdog.settings_schema")
local settings_editors = require("pdog.settings_editor")
local values = require("web.json_validation")

local M = {}

--: local own_settings = require("pdog.settings")
--: LayeredSettingsDependencies = { settings_for_everything = own_settings.Settings, settings_of_device = own_settings.Settings }
--: is_data_type(LayeredSettingsDependencies); extends(LayeredSettingsDependencies, own_settings.SettingsForEverythingDependency); extends(LayeredSettingsDependencies, own_settings.SettingsOfDeviceDependency)

-- Returns the settings that count, and the documents that they are from. fields, applied and is_readable are those of the settings for everything, which the settings window shows.
function M.create_layered_settings(dependencies)
	--: is(dependencies, LayeredSettingsDependencies)
	--: returns(own_settings.Settings, settings_editors.SettingsDocumentStore)
	local for_everything, of_device = dependencies.settings_for_everything, dependencies.settings_of_device
	local effective_settings, root_layers = declared_settings.NONE, {} --: is(root_layers, List(cascades.SettingsLayer))
	local value_origins = {} --: is(value_origins, Map(String, declared.ValueOrigin))
	local function list_settings_documents()
		--: returns(List(cascades.SettingsDocument))
		return { { settings_document_id = cascades.SETTINGS_FOR_EVERYTHING_ID, document_fields = for_everything.fields() }, { settings_document_id = cascades.SETTINGS_OF_DEVICE_ID, document_fields = of_device.fields() } }
	end
	local function compose()
		--: returns(List(String))
		-- What is wrong in a file, its own settings have said.
		effective_settings, root_layers, value_origins = settings_editors.read_effective_settings(list_settings_documents())
		return {}
	end
	for_everything.follow(function() return compose() end)
	of_device.follow(function() return compose() end)

	local function change_settings_document(settings_document_id, changes)
		--: is(settings_document_id, String); is(changes, List(declared.Change))
		--: returns(Optional(String))
		local stored_document_id, first_names = cascades.stored_document_from_id(settings_document_id)
		local all = {} --: is(all, List(declared.Change))
		for i, change in ipairs(changes) do all[i] = { names = settings_editors.join_names(first_names, change.names), value = change.value } end
		return (stored_document_id == cascades.SETTINGS_OF_DEVICE_ID and of_device or for_everything).change(all)
	end
	-- The one that the value comes from, or has a part of it.
	local function find_changed_document_id(names)
		--: is(names, List(String))
		--: returns(String)
		local value_origin = value_origins[declared.path(names)]
		local settings_layer = value_origin and root_layers[value_origin.layer_index]
		if settings_layer then return settings_layer.settings_document_id end
		for i = #root_layers, 1, -1 do
			local other_layer = root_layers[i]
			if other_layer and declared.find_value(other_layer.document_fields, names) ~= nil then return other_layer.settings_document_id end
		end
		return cascades.SETTINGS_FOR_EVERYTHING_ID
	end
	local function refresh()
		--: returns()
		for_everything.again()
		of_device.again()
	end

	local settings_document_store = { list_settings_documents = list_settings_documents, can_change_settings_document = function(settings_document_id)
		return settings_document_id == cascades.SETTINGS_FOR_EVERYTHING_ID or settings_document_id == cascades.SETTINGS_OF_DEVICE_ID
	end, change_settings_document = change_settings_document, refresh_settings_documents = refresh } --: is(settings_document_store, settings_editors.SettingsDocumentStore)
	local settings = { now = function() return effective_settings end, follow = function(take)
		local is_following = false
		local stop_following_everything = for_everything.follow(function() return take(effective_settings) end)
		-- It's only called once at the start, for both.
		local stop_following_device = of_device.follow(function() return is_following and take(effective_settings) or {} end)
		is_following = true
		return function()
			stop_following_everything()
			stop_following_device()
		end
	end, fields = for_everything.fields, is_readable = for_everything.is_readable, change = function(changes)
		local document_ids, is_listed = {}, {} --: is(document_ids, List(String)); is(is_listed, Set(String))
		local document_id_by_change = {} --: is(document_id_by_change, Map(declared.Change, String))
		for _, change in ipairs(changes) do
			local settings_document_id = find_changed_document_id(change.names)
			document_id_by_change[change] = settings_document_id
			if not is_listed[settings_document_id] then document_ids[#document_ids + 1] = settings_document_id end
			is_listed[settings_document_id] = true
		end
		for _, settings_document_id in ipairs(document_ids) do
			local own_changes = {} --: is(own_changes, List(declared.Change))
			for _, change in ipairs(changes) do if document_id_by_change[change] == settings_document_id then own_changes[#own_changes + 1] = change end end
			local error_message = change_settings_document(settings_document_id, own_changes)
			if error_message then return error_message end
		end
		return nil
	end, again = refresh, applied = for_everything.applied, flush = function()
		for_everything.flush()
		of_device.flush()
	end, out = function()
		local unsaved, unsaved_of_device = for_everything.out(), of_device.out()
		if unsaved_of_device == nil then return unsaved end
		local fields = {} --: is(fields, declared.Fields)
		if unsaved ~= nil then for name, value in pairs(values.expect_fields(unsaved)) do fields[name] = value end end
		fields.device = unsaved_of_device
		return { discriminator = "object", fields = fields }
	end, restore = function(unsaved)
		local is_valid, fields = pcall(function() return values.expect_fields(unsaved) end)
		local unsaved_of_device = is_valid and fields.device or nil
		if not is_valid or fields.held ~= nil then for_everything.restore(unsaved) end
		if unsaved_of_device ~= nil then of_device.restore(unsaved_of_device) end
	end, changed = function(f)
		for_everything.changed(f)
		of_device.changed(f)
	end } --: is(settings, own_settings.Settings)
	return settings, settings_document_store
end

return M
