-- The locations of files and folders on this computer and on servers, for pdog.find_item_containing_folder.
-- create_item_locations(disk_addresses, find_path_without_links, find_address_without_links). find_path_without_links(path): Resolves all links in the path; nil
--   if that fails. find_address_without_links(address_text): The same for the address of a folder on a server (folders.remote_folders).
--: local disk = require("pdog.disk")
local find_item_containing_folder = require("pdog.find_item_containing_folder")
local remote_address = require("folders.remote_address")
local resource = require("pdog.resource")

return function(disk_addresses, find_path_without_links, find_address_without_links)
	--: is(disk_addresses, disk.DiskAddresses); is(find_path_without_links, Function({ String }, { Optional(String) })); is(find_address_without_links, Function({ String }, { Optional(String) }))
	--: returns(find_item_containing_folder.ItemLocations)
	-- Returns nil for what isn't on a server. There, a link in a folder isn't shown as a folder, so only the opened folder can contain links.
	local function find_server_location(address)
		--: is(address, String)
		--: returns(Optional(String))
		local place = disk_addresses.remote_location_from_address(address)
		local opened_folder = place and remote_address.parse_address(find_address_without_links(place.address) or place.address, true)
		return place and opened_folder and remote_address.text_from_address(remote_address.append_names(opened_folder, place.names)) or nil
	end
	local function get_folder_path(path)
		--: is(path, String)
		--: returns(String)
		local path_without_links = find_path_without_links(path) or path
		return (path_without_links:gsub("/+$", ""))
	end
	return { get_folder_location = function(address)
		local path = disk_addresses.path_from_address(address)
		return path and get_folder_path(path) or find_server_location(address) or resource.strip_version(address)
	end, get_item_location = function(address)
		local path = disk_addresses.path_from_address(address)
		if not path then return find_server_location(address) or resource.strip_version(address) end
		local parent_path, name = path:match("^(.*)/([^/]+)/*$")
		if not parent_path or not name then return get_folder_path(path) end
		return get_folder_path(parent_path == "" and "/" or parent_path) .. "/" .. name
	end }
end
