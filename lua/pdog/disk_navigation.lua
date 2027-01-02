-- What pdog.navigation asks about places whose addresses are paths on a disk, in archives there, or on other machines (pdog.disk).
--
--   travel_disk.is_place(at) -> whether what is at this address can be a place
--   travel_disk.parent_of(disk_addresses, reach, at, above) -> the address and the name of the folder that contains what is at this address, and the name that this has there; nil: there is none
--     above(at) -> the address and the name of another place, as the trash, if it has what is at this address directly in it; nil: the folder above it on the disk does
local addresses = require("folders.remote_address")
local reaching = require("pdog.resource_client")
local thing = require("pdog.resource")
--: local disk = require("pdog.disk")

local M = {}

local function name_of(path)
	--: is(path, String)
	--: returns(String)
	return path:match("([^/]+)/*$") or path
end

function M.can_be_navigation_container(disk_addresses, at)
	--: is(disk_addresses, disk.DiskAddresses); is(at, String)
	--: returns(Boolean)
	return disk_addresses.path_from_address(at) ~= nil or disk_addresses.inside_of(at) ~= nil or disk_addresses.remote_location_from_address(at) ~= nil
end

-- The folder that contains what is shown, and the name that this has there.
function M.parent_of(disk_addresses, reach, at, above)
	--: is(disk_addresses, disk.DiskAddresses)
	--: is(reach, reaching.ResourceClient); is(at, String); is(above, Optional(Function({ String }, { Optional(String), String })))
	--: returns(Optional(String), String, String)
	local path, inside = disk_addresses.path_from_address(at), disk_addresses.inside_of(at)
	local place, called = nil, "" --: is(place, Optional(String))
	if above then place, called = above(at) end
	if place and path then return place, called, name_of(path) end
	if path then
		if path == "/" then return nil, "", "" end
		local up = path:match("^(.+)/[^/]+$") or "/"
		return disk_addresses.entry_address_from_path(reach, up), name_of(up), name_of(path)
	end
	local place = disk_addresses.remote_location_from_address(at)
	if place then
		local names = place.names
		local opened = addresses.parse_address(place.address, true)
		if #names > 1 then return (thing.split_entry_address(at)), names[#names - 1] or "", names[#names] or "" end
		if not opened then return nil, "", "" end
		if #names == 1 then return disk_addresses.place_at(reach, place.address), addresses.folder_name_from_address(opened), names[1] or "" end
		-- From the folder that was opened to the one around it on the server. The folder that the login leads to has none that the address tells.
		local up = addresses.find_parent_address(opened)
		if not up then return nil, "", "" end
		return disk_addresses.place_at(reach, addresses.text_from_address(up)), addresses.folder_name_from_address(up), addresses.folder_name_from_address(opened)
	end
	if not inside then return nil, "", "" end
	local names, within = inside.names, inside.within
	if #names > 1 then return (thing.split_entry_address(at)), names[#names - 1] or "", names[#names] or "" end
	-- From the top of an archive to the archive.
	local last = within[#within]
	if not last then return disk_addresses.entry_address_from_path(reach, inside.path), name_of(inside.path), names[1] or "" end
	local outer = {} --: is(outer, List(String))
	for i = 1, #within - 1 do outer[i] = within[i] or "" end
	local up = disk_addresses.archive_folder_address_from_path(reach, inside.path, outer)
	for name in last:gmatch("[^/]+") do up = thing.in_folder(reach, up, name) end
	return up, name_of(last), names[1] or ""
end

return M
