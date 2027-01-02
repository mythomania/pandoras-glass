-- Implements pdog.settings_documents_for_device on the computer, for one device. The device gets only settings that the page uses, and by_path only for what is shared with it. What it doesn't get isn't changed by it either.
local cascades = require("pdog.settings_cascade")
local declared = require("data.declared")
local declared_settings = require("pdog.settings_schema")
local json = require("web.json")
local results = require("results")
--: local own_settings = require("pdog.settings")
--: local settings_documents_for_device = require("pdog.settings_documents_for_device")

local M = {}

--: local Fields = declared.Fields
--: local Json = json.Json
-- settings_of_device: of this device only. can_change_settings_for_everything: otherwise the device can only change its own.
-- address_key_from_path, path_from_address_key: for what is shared with the device. nil: it isn't shared.
-- background_picture_name_from_path(path): what the device gets instead of the path of a background picture.
--: DeviceSettingsAccessDependencies = {
--:   settings_for_everything = own_settings.Settings,
--:   settings_of_device = own_settings.Settings,
--:   can_change_settings_for_everything = Boolean,
--:   address_key_from_path = Function({ String }, { Optional(String) }),
--:   path_from_address_key = Function({ String }, { Optional(String) }),
--:   background_picture_name_from_path = Function({ String }, { String }),
--:   response_event_loop = results.EventLoop,
--: }
--: is_data_type(DeviceSettingsAccessDependencies); extends(DeviceSettingsAccessDependencies, own_settings.SettingsForEverythingDependency); extends(DeviceSettingsAccessDependencies, own_settings.SettingsOfDeviceDependency)

-- Nothing here makes the computer run a program, connect to another one or give out more files.
local IS_USED_BY_PAGE = { appearance = true, by_path = true, by_type = true, color_notation = true, default_view = true, disabled_presets = true, enabled_presets = true, layer_order = true, presets = true, sound = true, tabs = true,
	window_main_row_controls = true } --: is(IS_USED_BY_PAGE, Set(String))
-- The settings are in the person's own settings file, or in one that is read at each start.
local MAX_DOCUMENT_BYTES = 512 * 1024

-- setting_path_names: where a table is. Returns whether its keys are paths.
local function has_paths_as_keys(setting_path_names)
	--: is(setting_path_names, List(String))
	--: returns(Boolean)
	local first = setting_path_names[1] == "presets" and 3 or 1
	return setting_path_names[first] == "by_path" and #setting_path_names == first or setting_path_names[first] == "appearance" and setting_path_names[first + 1] == "by_path" and #setting_path_names == first + 1
end
local function is_background_picture_path(setting_path_names)
	--: is(setting_path_names, List(String))
	--: returns(Boolean)
	return setting_path_names[#setting_path_names] == "path" and setting_path_names[#setting_path_names - 1] == "background_picture"
end
local function is_used_by_page(setting_path_names)
	--: is(setting_path_names, List(String))
	--: returns(Boolean)
	local name = setting_path_names[1]
	if name == "presets" and #setting_path_names > 2 then name = setting_path_names[3] ~= "presets" and setting_path_names[3] or nil end
	return name ~= nil and IS_USED_BY_PAGE[name] == true
end

local function with_name(names, name)
	--: is(names, List(String)); is(name, String)
	--: returns(List(String))
	local all = { unpack(names) } --: is(all, List(String))
	all[#all + 1] = name
	return all
end

-- Each value that isn't a table, and each empty table. use(names, value)
local function for_each_value(fields, names, use)
	--: is(fields, Fields); is(names, List(String)); is(use, Function({ List(String), Json }, {}))
	--: returns()
	for name in pairs(fields) do
		local inner_names, inner_fields, value = with_name(names, name), declared.fields_at(fields, { name }), fields[name]
		if next(inner_fields) ~= nil then for_each_value(inner_fields, inner_names, use) elseif value ~= nil then use(inner_names, value) end
	end
end

-- Returns what the page uses, and the functions for the root of the page. describe_settings_documents(): the same as read_settings_documents gives, immediately. list_background_picture_paths(): by the names that the device gets instead.
function M.create_device_settings_access(dependencies)
	--: is(dependencies, DeviceSettingsAccessDependencies)
	--: returns(settings_documents_for_device.DeviceSettingsAccess, Function({}, { settings_documents_for_device.SettingsDocumentsForDevice }), Function({}, { Map(String, String) }))
	local for_everything, of_device, event_loop = dependencies.settings_for_everything, dependencies.settings_of_device, dependencies.response_event_loop

	local function fields_for_device(fields, is_own)
		--: is(fields, Fields); is(is_own, Boolean)
		--: returns(Fields)
		local changes = {} --: is(changes, List(declared.Change))
		for_each_value(fields, {}, function(names, value)
			if not is_used_by_page(names) then return end
			local translated, table_names = {}, {} --: is(translated, List(String)); is(table_names, List(String))
			for _, name in ipairs(names) do
				local new_name = name --: is(new_name, Optional(String))
				-- In the device's own document, what isn't a path is the address of something that was opened in the page, such as a file in an archive.
				if has_paths_as_keys(table_names) then new_name = dependencies.address_key_from_path(name) or is_own and name:sub(1, 1) ~= "/" and name or nil end
				if not new_name then return end
				translated[#translated + 1], table_names[#table_names + 1] = new_name, name
			end
			if is_background_picture_path(names) and type(value) == "string" then value = dependencies.background_picture_name_from_path(value) end
			changes[#changes + 1] = { names = translated, value = value }
		end)
		return declared.apply_changes({}, changes)
	end
	local function document_for_device(settings_document_id)
		--: is(settings_document_id, String)
		--: returns(Fields)
		if settings_document_id == cascades.SETTINGS_OF_DEVICE_ID then return fields_for_device(of_device.fields(), true) end
		return fields_for_device(for_everything.fields(), false)
	end
	local function describe_settings_documents()
		--: returns(settings_documents_for_device.SettingsDocumentsForDevice)
		local function describe(settings_document_id, can_device_change)
			--: is(settings_document_id, String); is(can_device_change, Boolean)
			--: returns(settings_documents_for_device.SettingsDocumentForDevice)
			return { settings_document_id = settings_document_id, fields_json = json.serialize_surrogateescape({ discriminator = "object", fields = document_for_device(settings_document_id) }), can_device_change = can_device_change }
		end
		return { settings_documents = { describe(cascades.SETTINGS_FOR_EVERYTHING_ID, dependencies.can_change_settings_for_everything), describe(cascades.SETTINGS_OF_DEVICE_ID, true) } }
	end
	local function list_background_picture_paths()
		--: returns(Map(String, String))
		local paths_by_name = {} --: is(paths_by_name, Map(String, String))
		for _, fields in ipairs({ for_everything.fields(), of_device.fields() }) do
			for_each_value(fields, {}, function(names, value) if is_background_picture_path(names) and type(value) == "string" then paths_by_name[dependencies.background_picture_name_from_path(value)] = value end end)
		end
		return paths_by_name
	end

	local function list_mistakes(fields)
		--: is(fields, Fields)
		--: returns(List(String), Set(String))
		local messages, is_message = {}, {} --: is(messages, List(String)); is(is_message, Set(String))
		declared.read(declared_settings.read, { fields }, {}, function(message)
			messages[#messages + 1] = message
			is_message[message] = true
		end, nil)
		return messages, is_message
	end
	-- Returns why it isn't possible, or nil.
	local function change_settings_document(settings_document_id, requested_changes)
		--: is(settings_document_id, String); is(requested_changes, List(declared.Change))
		--: returns(Optional(String))
		local is_own = settings_document_id == cascades.SETTINGS_OF_DEVICE_ID
		if not is_own and (settings_document_id ~= cascades.SETTINGS_FOR_EVERYTHING_ID or not dependencies.can_change_settings_for_everything) then return "This device can only change its own settings." end
		local stored = is_own and of_device or for_everything
		local before, stored_fields = document_for_device(settings_document_id), stored.fields()
		local after = declared.apply_changes(before, requested_changes)
		for name in pairs(after) do if not is_used_by_page({ name }) then return "“" .. name .. "” can't be changed from a web page." end end
		local _, was_mistake = list_mistakes(before)
		for _, message in ipairs((list_mistakes(after))) do if not was_mistake[message] then return message end end

		local stored_changes, paths_by_name, error_message = {}, list_background_picture_paths(), nil --: is(stored_changes, List(declared.Change)); is(error_message, Optional(String))
		local function add_stored_change(names, value)
			--: is(names, List(String)); is(value, Optional(Json))
			--: returns()
			local translated = {} --: is(translated, List(String))
			for _, name in ipairs(names) do
				local new_name = name --: is(new_name, Optional(String))
				if has_paths_as_keys(translated) then new_name = dependencies.path_from_address_key(name) or is_own and name:sub(1, 1) ~= "/" and name or nil end
				if not new_name or not is_used_by_page(with_name(translated, new_name)) then
					error_message = "This device can't change the settings of “" .. name .. "”."
					return
				end
				translated[#translated + 1] = new_name
			end
			if is_background_picture_path(names) and type(value) == "string" then
				value = paths_by_name[value]
				-- Otherwise a device could have any picture of this computer sent to it.
				if not value then error_message = "A background image can only be chosen on the computer." end
			end
			stored_changes[#stored_changes + 1] = { names = translated, value = value }
		end
		for_each_value(before, {}, function(names) if declared.find_value(after, names) == nil then add_stored_change(names, nil) end end)
		for_each_value(after, {}, function(names, value)
			local value_before = declared.find_value(before, names)
			if value_before == nil or json.serialize_surrogateescape(value_before) ~= json.serialize_surrogateescape(value) then add_stored_change(names, value) end
		end)
		if error_message then return error_message end
		local new_fields = declared.apply_changes(stored_fields, stored_changes)
		-- Tables that nothing is left of.
		for _, change in ipairs(stored_changes) do
			if change.value == nil then
				for count = #change.names - 1, 1, -1 do
					local table_names = { unpack(change.names, 1, count) } --: is(table_names, List(String))
					if declared.find_value(new_fields, table_names) == nil or next(declared.fields_at(new_fields, table_names)) ~= nil then break end
					new_fields = declared.apply_changes(new_fields, { { names = table_names, value = nil } })
				end
			end
		end
		if is_own and #json.serialize_surrogateescape({ discriminator = "object", fields = new_fields }) > MAX_DOCUMENT_BYTES then return "These are too many settings for one device." end
		return stored.change(declared.differences(stored_fields, new_fields))
	end

	local access = { read_settings_documents = function(callback) return results.deliver_later(event_loop, callback, results.success(describe_settings_documents())) end, subscribe_to_settings_changes = function(listener)
		local is_subscribed = false
		local function create_take()
			--: returns(own_settings.Take)
			return function()
				if is_subscribed then listener.on_event({}) end
				return {}
			end
		end
		local stop_following_everything, stop_following_device = for_everything.follow(create_take()), of_device.follow(create_take())
		is_subscribed = true
		listener.on_started({ can_have_missed_events = true })
		return { cancel = function()
			is_subscribed = false
			stop_following_everything()
			stop_following_device()
		end }
	end, change_settings_from_device = function(change, callback)
		local is_valid, error_message = pcall(function()
			local requested_changes = {} --: is(requested_changes, List(declared.Change))
			for i, one in ipairs(change.setting_changes) do
				if #one.setting_path_names == 0 then return "This change names no setting." end
				local value_json, value = one.value_json, nil --: is(value, Optional(Json))
				if value_json then value = json.parse_surrogateescape(value_json) end
				requested_changes[i] = { names = one.setting_path_names, value = value }
			end
			return change_settings_document(change.settings_document_id, requested_changes)
		end)
		if not is_valid or error_message then return results.deliver_later(event_loop, callback, results.failed(tostring(error_message))) end
		local no_value = {} --: is(no_value, results.NoValue)
		return results.deliver_later(event_loop, callback, results.success(no_value))
	end } --: is(access, settings_documents_for_device.DeviceSettingsAccess)
	return access, describe_settings_documents, list_background_picture_paths
end

return M
