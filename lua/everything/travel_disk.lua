-- What everything.travel asks about places whose addresses are paths on a disk, in archives there, or on other machines (everything.disk).
--
--   travel_disk.is_place(at) -> whether what is at this address can be a place
--   travel_disk.parent_of(reach, at, above) -> the address and the name of the folder that contains what is at this address, and the name that this has there; nil: there is none
--     above(at) -> the address and the name of another place, as the trash, if it has what is at this address directly in it; nil: the folder above it on the disk does
local addresses = require("folders.remote_address")
local disk = require("everything.disk")
local reaching = require("everything.reach")
local thing = require("everything.thing")

local M = {}

local function name_of(path)
	--: is(path, String)
	return path:match("([^/]+)/*$") or path
end
--: is_function(name_of, { String }, { String })

function M.is_place(at)
	--: is(at, String)
	return disk.path_of(at) ~= nil or disk.inside_of(at) ~= nil or disk.place_of(at) ~= nil
end
--: is_function(M.is_place, { String }, { Boolean })

-- The folder that contains what is shown, and the name that this has there.
function M.parent_of(reach, at, above)
	--: is(reach, reaching.Reach); is(at, String); is(above, Optional(Function({ String }, { Optional(String), String })))
	local path, inside = disk.path_of(at), disk.inside_of(at)
	local place, called = nil, "" --: is(place, Optional(String))
	if above then place, called = above(at) end
	if place and path then return place, called, name_of(path) end
	if path then
		if path == "/" then return nil, "", "" end
		local up = path:match("^(.+)/[^/]+$") or "/"
		return disk.at_of(reach, up), name_of(up), name_of(path)
	end
	local place = disk.place_of(at)
	if place then
		local names = place.names
		local opened = addresses.read(place.address, true)
		if #names > 1 then return (thing.place_of(at)), names[#names - 1] or "", names[#names] or "" end
		if not opened then return nil, "", "" end
		if #names == 1 then return disk.place_at(reach, place.address), addresses.name_of(opened), names[1] or "" end
		-- From the folder that was opened to the one around it on the server. The folder that the login leads to has none that the address tells.
		local up = addresses.above(opened)
		if not up then return nil, "", "" end
		return disk.place_at(reach, addresses.write(up)), addresses.name_of(up), addresses.name_of(opened)
	end
	if not inside then return nil, "", "" end
	local names, within = inside.names, inside.within
	if #names > 1 then return (thing.place_of(at)), names[#names - 1] or "", names[#names] or "" end
	-- From the top of an archive to the archive.
	local last = within[#within]
	if not last then return disk.at_of(reach, inside.path), name_of(inside.path), names[1] or "" end
	local outer = {} --: is(outer, List(String))
	for i = 1, #within - 1 do outer[i] = within[i] or "" end
	local up = disk.inside_at(reach, inside.path, outer)
	for name in last:gmatch("[^/]+") do up = thing.in_folder(reach, up, name) end
	return up, name_of(last), names[1] or ""
end
--: is_function(M.parent_of, { reaching.Reach, String, Optional(Function({ String }, { Optional(String), String })) }, { Optional(String), String, String })

return M
