-- Looks up what is where a parsed save path leads (pdog.typed_save_path_parsing). It is only given functions that read.
--: local described = require("web.type_descriptions")
--: local parsing = require("pdog.typed_save_path_parsing")
--: local item_access = require("pdog.read_only_item_access")
local thing = require("pdog.resource")
local text_operations = require("unicode.text_operations")

local M = {}

-- replaceable_file: what already has that name there; nil: nothing.
--: ResolvedSaveDestination = { destination_folder_address = String, destination_file_name = String, displayed_destination_path = String, replaceable_file = Optional(thing.Resource) }
--: is_data_type(ResolvedSaveDestination)
-- Either the destination, or why nothing can be saved there.
--: SaveDestinationCallback = Function({ Optional(ResolvedSaveDestination), String }, {})
-- find_resource_at_address(address, on_found). find_entry_in_folder(folder_address, name, on_found): nil and "" if nothing has that name.
-- find_local_folder_address, find_local_folder_path, local_home_folder_path: nil where there are no paths of a computer, as in a web page; then only paths below the
-- shown folder can be typed. find_displayed_folder_path(folder_address): nil if people are shown none.
--: SaveDestinationLookupDependencies = {
--:   find_resource_at_address = Function({ String, Function({ Optional(thing.Resource), String }, {}) }, {}),
--:   find_entry_in_folder = Function({ String, String, Function({ Optional(thing.Resource), String }, {}) }, {}),
--:   find_child_item_address = Function({ String, String }, { String }),
--:   find_containing_folder_address = Function({ String }, { Optional(String) }),
--:   find_local_folder_address = Optional(Function({ String }, { String })),
--:   find_local_folder_path = Optional(Function({ String }, { Optional(String) })),
--:   find_displayed_folder_path = Function({ String }, { Optional(String) }),
--:   local_home_folder_path = Optional(String),
--:   destination_type_descriptions = described.TypeDescriptions,
--: }
--: is_data_type(SaveDestinationLookupDependencies)
--: extends(SaveDestinationLookupDependencies, item_access.ReadOnlyItemAccess)
--: SaveDestinationLookup = Function({ parsing.ParsedSavePath, String, Optional(Function({ String }, { String })), SaveDestinationCallback }, {})

-- Leading ".." lead nowhere above the root.
local function join_local_path(base_path, folder_names)
	--: is(base_path, String); is(folder_names, List(String))
	--: returns(String)
	local path_names = {} --: is(path_names, List(String))
	for name in base_path:gmatch("[^/]+") do path_names[#path_names + 1] = name end
	for _, name in ipairs(folder_names) do
		if name == ".." then path_names[#path_names] = nil else path_names[#path_names + 1] = name end
	end
	return "/" .. table.concat(path_names, "/")
end

local function join_displayed_path(folder, name)
	--: is(folder, String); is(name, String)
	--: returns(String)
	if folder == "" then return name end
	return folder:match("/$") and folder .. name or folder .. "/" .. name
end

-- Returns look_up(parsed_path, shown_folder_address, complete_typed_text, on_resolved). complete_typed_text(name): the name that is saved for a typed name; nil: the typed name.
function M.create_save_destination_lookup(dependencies)
	--: is(dependencies, SaveDestinationLookupDependencies)
	--: returns(SaveDestinationLookup)
	local home_folder_path, type_descriptions = dependencies.local_home_folder_path, dependencies.destination_type_descriptions

	local find_local_folder_address = dependencies.find_local_folder_address
	local find_local_folder_path = dependencies.find_local_folder_path or function() return nil end --: is(find_local_folder_path, Function({ String }, { Optional(String) }))

	local function shorten_home_folder(path)
		--: is(path, String)
		--: returns(String)
		if not home_folder_path or home_folder_path == "/" then return path end
		if path == home_folder_path then return "~" end
		local below_home_folder = text_operations.strip_prefix(path, home_folder_path .. "/")
		return below_home_folder and "~/" .. below_home_folder or path
	end

	local function find_shown_path_of_folder(folder_address)
		--: is(folder_address, String)
		--: returns(String)
		local path = dependencies.find_displayed_folder_path(folder_address) or find_local_folder_path(folder_address)
		return path and shorten_home_folder(path) or ""
	end

	-- The folder that the path leads to: its address and what people are shown; or nil and why.
	local function find_destination_folder(parsed_path, shown_folder_address)
		--: is(parsed_path, parsing.ParsedSavePath); is(shown_folder_address, String)
		--: returns(String, String, Nil)
		--: returns(Nil, Nil, String)
		local path_start_folder, folder_names = parsed_path.path_start_folder, parsed_path.typed_folder_names
		local base_path = nil --: is(base_path, Optional(String))
		if path_start_folder ~= "shown folder" then
			if not home_folder_path then return nil, nil, "Only a path below the folder that is shown can be typed here." end
			base_path = path_start_folder == "home folder" and home_folder_path or "/"
		elseif #folder_names == 0 then
			return shown_folder_address, find_shown_path_of_folder(shown_folder_address), nil
		else
			base_path = find_local_folder_path(shown_folder_address)
		end
		if base_path and find_local_folder_address then
			local path = join_local_path(base_path, folder_names)
			return find_local_folder_address(path), shorten_home_folder(path), nil
		end
		local address, displayed = shown_folder_address, find_shown_path_of_folder(shown_folder_address)
		for _, name in ipairs(folder_names) do
			if name == ".." then
				local parent = dependencies.find_containing_folder_address(address)
				if not parent then return nil, nil, "“..” can't go above the folder that is shown." end
				address = parent
				displayed = displayed:match("^(.*)/[^/]+/?$") or ""
			else
				address = dependencies.find_child_item_address(address, name)
				displayed = join_displayed_path(displayed, name)
			end
		end
		return address, displayed, nil
	end

	return function(parsed_path, shown_folder_address, complete_typed_text, on_resolved)
		--: is(parsed_path, parsing.ParsedSavePath); is(shown_folder_address, String)
		--: is(complete_typed_text, Optional(Function({ String }, { String }))); is(on_resolved, SaveDestinationCallback)
		--: returns()
		local typed_file_name = parsed_path.typed_file_name
		local folder_address, displayed_folder, why = find_destination_folder(parsed_path, shown_folder_address)
		if not folder_address or not displayed_folder then return on_resolved(nil, why or "") end
		local shown_name = displayed_folder ~= "" and displayed_folder or "that is shown"
		dependencies.find_resource_at_address(folder_address, function(folder_resource, folder_lookup_error)
			local folder = folder_resource and thing.find_part_of_type(type_descriptions, folder_resource, "folders.folder.Folder")
			if not folder then return on_resolved(nil, "Can't open the folder " .. shown_name .. (folder_lookup_error ~= "" and ": " .. folder_lookup_error or ": it isn't a folder.")) end
			if not folder.can.add_file then return on_resolved(nil, "Files can't be added to the folder " .. shown_name .. ".") end
			local function is_folder(resource)
				--: is(resource, Optional(thing.Resource))
				--: returns(Boolean)
				return resource ~= nil and thing.find_part_of_type(type_descriptions, resource, "folders.folder.Folder") ~= nil
			end
			local function resolve_to_file_name(file_name, existing_resource)
				--: is(file_name, String); is(existing_resource, Optional(thing.Resource))
				--: returns()
				local displayed_path = join_displayed_path(displayed_folder, file_name)
				if is_folder(existing_resource) then return on_resolved(nil, displayed_path .. " is a folder. Add a file name after it.") end
				on_resolved({ destination_folder_address = folder_address, destination_file_name = file_name, displayed_destination_path = displayed_path, replaceable_file = existing_resource }, "")
			end
			dependencies.find_entry_in_folder(folder_address, typed_file_name, function(existing_resource, name_lookup_error)
				if name_lookup_error ~= "" then return on_resolved(nil, name_lookup_error) end
				local completed_file_name = complete_typed_text and complete_typed_text(typed_file_name) or typed_file_name
				-- The name of a folder isn't completed.
				if completed_file_name == typed_file_name or is_folder(existing_resource) then return resolve_to_file_name(typed_file_name, existing_resource) end
				dependencies.find_entry_in_folder(folder_address, completed_file_name, function(resource_with_completed_name, completed_name_lookup_error)
					if completed_name_lookup_error ~= "" then return on_resolved(nil, completed_name_lookup_error) end
					resolve_to_file_name(completed_file_name, resource_with_completed_name)
				end)
			end)
		end)
	end
end

return M
