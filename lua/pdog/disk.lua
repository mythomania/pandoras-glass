-- Converts between addresses and paths on disk, for things that were reached through pdog.resource_opener.
--
--   disk.at_of(reach, path) -> the address for an absolute path, as an entry of its parent folder, so that it can be renamed and moved
--   disk.folder_at(reach, path) -> the address of the folder itself, as a target for adding things
--   disk.path_of(at) -> the path, or nil if it isn't on the disk
--   disk.inside_at(reach, path, within) -> the address of what a file on the disk contains, as a folder (pdog.resource_opener, open_inside)
--   disk.inside_at_of(reach, at) -> the address of what the file at this address contains, whether the file is on the disk or in an archive itself; nil: it's neither
--   disk.inside_of(at) -> where a thing in such a folder is: path, within, and names: those that lead to it from the top of the innermost archive; none for the folder itself. nil: it isn't in one
--   disk.place_at(reach, address) -> the address of a folder on another machine (pdog.resource_opener, open_place). address: as folders.remote_address writes it
--   disk.place_of(at) -> where a thing on another machine is: address: of the folder that was opened, and names: those that lead to the thing from there. nil: it isn't on one
local percent = require("web.percent_encoding")
local json = require("web.json")
local reaching = require("pdog.resource_client")
local thing = require("pdog.resource")
local values = require("web.json_validation")

local M = {}

--: Inside = { path = String, within = List(String), names = List(String) }
--: Place = { address = String, names = List(String) }

function M.folder_address_from_path(reach, path)
	--: is(reach, reaching.ResourceClient)
	--: is(path, String)
	--: returns(String)
	return reach.create_read_result_address("open", "open_folder", { discriminator = "object", fields = { path = path } })
end

function M.entry_address_from_path(reach, path)
	--: is(reach, reaching.ResourceClient)
	--: is(path, String)
	--: returns(String)
	local place, name = path:match("^(.*)/([^/]+)/*$")
	if not place or not name then return M.folder_address_from_path(reach, path) end
	return thing.in_folder(reach, M.folder_address_from_path(reach, place == "" and "/" or place), name)
end

local function path_of(at)
	--: is(at, String)
	--: returns(Optional(String))
	local opened, rest = at:match("^open/open_folder=([^/#]*)([^#]*)")
	if not opened or not rest then return nil end
	local given = json.parse_surrogateescape(percent.decode(opened))
	local worked, path = pcall(function() return values.expect_text(values.expect_fields(given).path) end)
	if not worked then path = nil end
	if not path then return nil end
	if path == "/" then path = "" end
	while rest ~= "" do
		local name, more = rest:match("^/list/([^/]+)(.*)$")
		if not name or not more then return nil end
		path, rest = path .. "/" .. percent.decode(name), more
	end
	return path == "" and "/" or path
end
function M.inside_at(reach, path, within)
	--: is(reach, reaching.ResourceClient); is(path, String); is(within, List(String))
	--: returns(String)
	local items = {} --: is(items, List(json.Json))
	for i, one in ipairs(within) do items[i] = one end
	return reach.create_read_result_address("open", "open_inside", { discriminator = "object", fields = { path = path, within = { discriminator = "list", items = items } } })
end

function M.inside_of(at)
	--: is(at, String)
	--: returns(Optional(Inside))
	local opened, rest = at:match("^open/open_inside=([^/#]*)([^#]*)")
	if not opened or not rest then return nil end
	local given = json.parse_surrogateescape(percent.decode(opened))
	local within, names = {}, {} --: is(within, List(String)); is(names, List(String))
	local worked, path = pcall(function()
		local f = values.expect_fields(given)
		for i, one in ipairs(values.expect_items(f.within)) do within[i] = values.expect_text(one) end
		return values.expect_text(f.path)
	end)
	if not worked then path = nil end
	if not path then return nil end
	while rest ~= "" do
		local name, more = rest:match("^/list/([^/]+)(.*)$")
		if not name or not more then return nil end
		names[#names + 1], rest = percent.decode(name), more
	end
	return { path = path, within = within, names = names }
end

function M.place_at(reach, address)
	--: is(reach, reaching.ResourceClient); is(address, String)
	--: returns(String)
	return reach.create_read_result_address("open", "open_place", { discriminator = "object", fields = { address = address } })
end

function M.remote_location_from_address(at)
	--: is(at, String)
	--: returns(Optional(Place))
	local opened, rest = at:match("^open/open_place=([^/#]*)([^#]*)")
	if not opened or not rest then return nil end
	local given = json.parse_surrogateescape(percent.decode(opened))
	local names = {} --: is(names, List(String))
	local worked, address = pcall(function() return values.expect_text(values.expect_fields(given).address) end)
	if not worked then address = nil end
	if not address then return nil end
	while rest ~= "" do
		local name, more = rest:match("^/list/([^/]+)(.*)$")
		if not name or not more then return nil end
		names[#names + 1], rest = percent.decode(name), more
	end
	return { address = address, names = names }
end

function M.inside_at_of(reach, at)
	--: is(reach, reaching.ResourceClient); is(at, String)
	--: returns(Optional(String))
	local path, inside = M.path_from_address(at), M.inside_of(at)
	if path then return M.inside_at(reach, path, {}) end
	if not inside or #inside.names == 0 then return nil end
	local within = {} --: is(within, List(String))
	for i, one in ipairs(inside.within) do within[i] = one end
	within[#within + 1] = table.concat(inside.names, "/")
	return M.inside_at(reach, inside.path, within)
end

-- A window asks this of each of its things whenever it shows itself, and reading the address costs: the last answers are kept. elsewhere: those that aren't on the disk.
local known, elsewhere, count, MOST_KNOWN = {}, {}, 0, 2000 --: is(known, Map(String, String)); is(elsewhere, Set(String))
function M.path_from_address(at)
	--: is(at, String)
	--: returns(Optional(String))
	if elsewhere[at] then return nil end
	local path = known[at]
	if path then return path end
	if count >= MOST_KNOWN then known, elsewhere, count = {}, {}, 0 end
	path, count = path_of(at), count + 1
	if path then known[at] = path else elsewhere[at] = true end
	return path
end

return M
