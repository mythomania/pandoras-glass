-- Actions on files that can be undone (lua/pdog/undoable_actions.lua), on folders on a disk.
local carried = require("web.codec")
local described = require("web.type_descriptions")
local files_codec = require("files.file_codec")
local folder_codec = require("folders.folder_codec")
local neighbors = require("pdog_tests.neighbors")
local resource_client = require("pdog.resource_client")
local resource_server = require("web.resource_server")
local thing = require("pdog.resource")
local undoable_actions = require("pdog.undoable_actions")
local support = ...

local M = {}

function M.moving_many_items_into_a_subfolder_looks_it_up_once()
	local world, eq, data = neighbors.new(support), support.eq, carried.DATA_ONLY_ENDPOINT
	local own = world.directory()
	local disk_folder = world.folder(own.path)
	world.value(function(told) return disk_folder.add_folder("sub", told) end)
	local names = { "a", "b", "c" }
	for _, name in ipairs(names) do own.write(name, name) end
	local change_count = 0
	local reached = resource_server.new({ file_byte_range_codec = files_codec.Range(data), file_json_codec = files_codec.File(data), log = error, create_change_key = function()
		change_count = change_count + 1
		return "change-" .. change_count
	end, root_writers = { here = function(side) return folder_codec.Folder(side).write(disk_folder, "here") end } })
	local types = described.merge({}, { require("folders.folder_types"), require("files.file_types") })
	local reach = resource_client.create_local_client(reached, types)
	local function wait_for(start)
		local is_told, result = false, nil
		start(function(...) is_told, result = true, { ... } end)
		world.run(function() return is_told end)
		return unpack(result)
	end
	local items = {}
	for i, name in ipairs(names) do
		local found = wait_for(function(told) return reach.find_resource(thing.in_folder(reach, "here", name), told) end)
		items[i] = thing.read(types, found.value.type_name, found.value.value)
		items[i].address, items[i].versioned_address = thing.strip_version(found.value.address), found.value.address
	end
	local destination, lookup_count = thing.in_folder(reach, "here", "sub"), 0
	local counting_reach = {}
	for name, value in pairs(reach) do counting_reach[name] = value end
	counting_reach.find_resource = function(at, told)
		if at == destination then lookup_count = lookup_count + 1 end
		return reach.find_resource(at, told)
	end
	local nothing = function() end
	local actions = undoable_actions.new({ resource_client = counting_reach, types = types,
		folder_change_json_codecs = { folder_json_codec = folder_codec.Folder(data), folder_entry_destination_json_codec = folder_codec.EntryDestination(data), new_file_json_codec = folder_codec.NewFile(data),
			new_file_metadata_json_codec = folder_codec.NewFileMetadata(data), new_link_json_codec = folder_codec.NewLink(data), text_property_json_codec = require("search.property_codec").TextProperty(data) },
		files = { trashed = nothing, key = function(at) return at end, is_in_trash = function() return false end, carry = nothing, find_item_containing_folder = nothing },
		is_user_facing_function = function() return true end, on_resource_moved = nothing, another = nothing,
		-- As a window that shows a folder does: it reads it again, which gives the destination folder another version.
		on_folder_content_changed = function() reach.find_resource(destination, nothing) end })
	local change, why = wait_for(function(told) return actions.move(items, destination, "move", told) end)
	eq(why, "")
	eq(lookup_count, 1)
	for _, name in ipairs(names) do eq(support.files.read_file(own.path .. "/sub/" .. name), name) end
	lookup_count = 0
	eq(wait_for(function(told) return change.back(told) end), nil)
	for _, name in ipairs(names) do eq(support.files.read_file(own.path .. "/" .. name), name) end
	world.close()
end

return M
