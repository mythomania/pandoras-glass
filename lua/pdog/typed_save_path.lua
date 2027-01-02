-- Says where a path that was typed into a save prompt leads (docs/capture.md). It only reads.
--
-- A typed path is absolute, starts with "~/" for the home folder, or else is relative to the folder that the prompt is shown in, which can be on another machine or in an archive.
-- Absolute paths and "~/" are on this computer. "." and ".." are resolved in the text, so that the path that is shown is the one that is saved to.
local disk = require("pdog.disk")
local described = require("web.type_descriptions")
local reaching = require("pdog.resource_client")
local results = require("results")
local thing = require("pdog.resource")
local values = require("web.json_validation")

local M = {}

-- replaceable_file: what already has that name there; nil: nothing.
--: ResolvedSaveDestination = { destination_folder_address = String, destination_file_name = String, displayed_destination_path = String, replaceable_file = Optional(thing.Resource) }
--: is_data_type(ResolvedSaveDestination)
-- Either the destination, or why nothing can be saved there.
--: SaveDestinationCallback = Function({ Optional(ResolvedSaveDestination), String }, {})
-- typed_path_home_folder: nil: only paths below the shown folder can be typed, as in a web page. find_displayed_folder_path(folder_address): nil if people are shown none.
--: TypedSavePathDependencies = { typed_path_resource_client = reaching.ResourceClient, typed_path_type_descriptions = described.TypeDescriptions, typed_path_home_folder = Optional(String), find_displayed_folder_path = Function({ String }, { Optional(String) }) }
--: is_data_type(TypedSavePathDependencies)
--: TypedSavePathResolver = { resolve_typed_save_path = Function({ String, String, Optional(Function({ String }, { String })), SaveDestinationCallback }, {}) }
--: is_data_type(TypedSavePathResolver)

-- The names in a path, with "." and ".." resolved. Leading ".." stay.
local function split_path_into_resolved_names(path)
	--: is(path, String)
	--: returns(List(String))
	local path_names = {} --: is(path_names, List(String))
	for name in path:gmatch("[^/]+") do
		if name == ".." and #path_names > 0 and path_names[#path_names] ~= ".." then path_names[#path_names] = nil
		elseif name ~= "." then path_names[#path_names + 1] = name end
	end
	return path_names
end

function M.create_typed_save_path_resolver(dependencies)
	--: is(dependencies, TypedSavePathDependencies)
	--: returns(TypedSavePathResolver)
	local resource_client, type_descriptions, home_folder_path = dependencies.typed_path_resource_client, dependencies.typed_path_type_descriptions, dependencies.typed_path_home_folder

	local function shorten_home_folder(path)
		--: is(path, String)
		--: returns(String)
		if not home_folder_path or home_folder_path == "/" then return path end
		if path == home_folder_path then return "~" end
		return path:sub(1, #home_folder_path + 1) == home_folder_path .. "/" and "~" .. path:sub(#home_folder_path + 1) or path
	end

	local function find_displayed_path_of_folder(folder_address)
		--: is(folder_address, String)
		--: returns(Optional(String))
		local path = dependencies.find_displayed_folder_path(folder_address) or disk.path_from_address(folder_address)
		return path and shorten_home_folder(path) or nil
	end

	local function join_displayed_path(folder, name)
		--: is(folder, String); is(name, String)
		--: returns(String)
		if folder == "" then return name end
		return folder:sub(-1) == "/" and folder .. name or folder .. "/" .. name
	end

	-- The folder that a typed folder part leads to: its address and what people are shown; or nil and why.
	local function find_folder_of_typed_path(folder_part, shown_folder_address)
		--: is(folder_part, String); is(shown_folder_address, String)
		--: returns(String, String, Nil)
		--: returns(Nil, Nil, String)
		local is_from_home = folder_part:sub(1, 2) == "~/"
		if is_from_home or folder_part:sub(1, 1) == "/" then
			if not home_folder_path then return nil, nil, "Only a path below the folder that is shown can be typed here." end
			local path_names = split_path_into_resolved_names(is_from_home and home_folder_path .. folder_part:sub(2) or folder_part)
			while path_names[1] == ".." do table.remove(path_names, 1) end
			local path = "/" .. table.concat(path_names, "/")
			return disk.folder_address_from_path(resource_client, path), shorten_home_folder(path), nil
		end
		if folder_part == "" then return shown_folder_address, find_displayed_path_of_folder(shown_folder_address) or "", nil end
		local shown_path = disk.path_from_address(shown_folder_address)
		if shown_path then
			local path_names = split_path_into_resolved_names(shown_path .. "/" .. folder_part)
			while path_names[1] == ".." do table.remove(path_names, 1) end
			local path = "/" .. table.concat(path_names, "/")
			return disk.folder_address_from_path(resource_client, path), shorten_home_folder(path), nil
		end
		local address = shown_folder_address
		local displayed = find_displayed_path_of_folder(shown_folder_address) or ""
		for _, name in ipairs(split_path_into_resolved_names(folder_part)) do
			if name == ".." then
				local parent = thing.split_entry_address(thing.strip_version(address))
				if not parent then return nil, nil, "“..” can't go above the folder that is shown." end
				address = parent
				displayed = displayed:match("^(.*)/[^/]+/?$") or ""
			else
				address = thing.in_folder(resource_client, thing.strip_version(address), name)
				displayed = join_displayed_path(displayed, name)
			end
		end
		return address, displayed, nil
	end

	local function find_resource_at_address(address, on_found)
		--: is(address, String); is(on_found, Function({ Optional(thing.Resource), String }, {}))
		--: returns()
		resource_client.find_resource(address, function(found)
			if found.discriminator ~= "done" then return on_found(nil, results.error_message_from_result(found)) end
			local resource = thing.read(type_descriptions, found.value.type_name, found.value.value)
			if not resource then return on_found(nil, "This type of item isn't supported.") end
			resource.address, resource.versioned_address = thing.strip_version(address), found.value.address
			on_found(resource, "")
		end)
	end

	local function find_name_in_folder(folder_address, name, on_found)
		--: is(folder_address, String); is(name, String); is(on_found, Function({ Optional(thing.Resource), String }, {}))
		--: returns()
		resource_client.call(folder_address, "find_entry_by_name", name, function(result)
			if result.discriminator ~= "done" then return on_found(nil, results.error_message_from_result(result)) end
			if values.is_null_or_missing(result.value.value) then return on_found(nil, "") end
			find_resource_at_address(thing.in_folder(resource_client, thing.strip_version(folder_address), name), on_found)
		end)
	end

	local function resolve_typed_save_path(typed_path, shown_folder_address, add_missing_file_extension, on_resolved)
		--: is(typed_path, String); is(shown_folder_address, String)
		--: is(add_missing_file_extension, Optional(Function({ String }, { String }))); is(on_resolved, SaveDestinationCallback)
		--: returns()
		local path = typed_path:match("^%s*(.-)%s*$") or ""
		if path == "" then return on_resolved(nil, "Type a file name.") end
		local folder_part, name = path:match("^(.*/)([^/]*)$")
		if not folder_part or not name then folder_part, name = "", path end
		local typed_file_name = name --: is(typed_file_name, String)
		if name == "" or name == "." or name == ".." or path == "~" then return on_resolved(nil, "“" .. path .. "” is a folder. Add a file name after it.") end
		local folder_address, displayed_folder, why = find_folder_of_typed_path(folder_part, shown_folder_address)
		if not folder_address or not displayed_folder then return on_resolved(nil, why or "") end
		local shown_name = displayed_folder ~= "" and displayed_folder or "that is shown"
		find_resource_at_address(folder_address, function(folder_resource, folder_lookup_error)
			local folder = folder_resource and thing.find_part_of_type(type_descriptions, folder_resource, "folders.folder.Folder")
			if not folder then return on_resolved(nil, "Can't open the folder " .. shown_name .. (folder_lookup_error ~= "" and ": " .. folder_lookup_error or ": it isn't a folder.")) end
			if not folder.can.add_file then return on_resolved(nil, "Files can't be added to the folder " .. shown_name .. ".") end
			local function resolve_to_file_name(file_name, existing_resource)
				--: is(file_name, String); is(existing_resource, Optional(thing.Resource))
				--: returns()
				local displayed_path = join_displayed_path(displayed_folder, file_name)
				if existing_resource and thing.find_part_of_type(type_descriptions, existing_resource, "folders.folder.Folder") then return on_resolved(nil, displayed_path .. " is a folder. Add a file name after it.") end
				on_resolved({ destination_folder_address = folder_address, destination_file_name = file_name, displayed_destination_path = displayed_path, replaceable_file = existing_resource }, "")
			end
			find_name_in_folder(folder_address, typed_file_name, function(existing_resource, name_lookup_error)
				if name_lookup_error ~= "" then return on_resolved(nil, name_lookup_error) end
				local completed_file_name = add_missing_file_extension and add_missing_file_extension(typed_file_name) or typed_file_name
				-- A folder's name doesn't get an extension.
				if completed_file_name == typed_file_name or existing_resource and thing.find_part_of_type(type_descriptions, existing_resource, "folders.folder.Folder") then return resolve_to_file_name(typed_file_name, existing_resource) end
				find_name_in_folder(folder_address, completed_file_name, function(resource_with_completed_name, completed_name_lookup_error)
					if completed_name_lookup_error ~= "" then return on_resolved(nil, completed_name_lookup_error) end
					resolve_to_file_name(completed_file_name, resource_with_completed_name)
				end)
			end)
		end)
	end

	return { resolve_typed_save_path = resolve_typed_save_path }
end

return M
