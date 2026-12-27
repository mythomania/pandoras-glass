-- Converts between addresses and paths on disk, for things that were reached through everything.opener.
--
--   disk.at_of(reach, path) -> the address for an absolute path, as an entry of its parent folder, so that it can be renamed and moved
--   disk.folder_at(reach, path) -> the address of the folder itself, as a target for adding things
--   disk.path_of(at) -> the path, or nil if it isn't on the disk
--   disk.inside_at(reach, path, within) -> the address of what a file on the disk contains, as a folder (everything.opener, open_inside)
--   disk.inside_at_of(reach, at) -> the address of what the file at this address contains, whether the file is on the disk or in an archive itself; nil: it's neither
--   disk.inside_of(at) -> where a thing in such a folder is: path, within, and names: those that lead to it from the top of the innermost archive; none for the folder itself. nil: it isn't in one
--   disk.place_at(reach, address) -> the address of a folder on another machine (everything.opener, open_place). address: as folders.remote_address writes it
--   disk.place_of(at) -> where a thing on another machine is: address: of the folder that was opened, and names: those that lead to the thing from there. nil: it isn't on one
local percent = require("web.percent")
local json = require("web.json")
local reaching = require("everything.reach")
local thing = require("everything.thing")
local values = require("web.values")

local M = {}

--: Inside = { path = String, within = List(String), names = List(String) }
--: Place = { address = String, names = List(String) }

function M.folder_at(reach, path)
	--: is(reach, reaching.Reach)
	--: is(path, String)
	return reach.way_of("open", "open_folder", { is = "object", fields = { path = path } })
end
--: is_function(M.folder_at, { reaching.Reach, String }, { String })

function M.at_of(reach, path)
	--: is(reach, reaching.Reach)
	--: is(path, String)
	local place, name = path:match("^(.*)/([^/]+)/*$")
	if not place or not name then return M.folder_at(reach, path) end
	return thing.in_folder(reach, M.folder_at(reach, place == "" and "/" or place), name)
end
--: is_function(M.at_of, { reaching.Reach, String }, { String })

local function path_of(at)
	--: is(at, String)
	local opened, rest = at:match("^open/open_folder=([^/#]*)([^#]*)")
	if not opened or not rest then return nil end
	local given = json.read_any(percent.decoded(opened))
	local path = attempt(function() return values.text(values.fields(given).path) end)
	if not path then return nil end
	if path == "/" then path = "" end
	while rest ~= "" do
		local name, more = rest:match("^/list/([^/]+)(.*)$")
		if not name or not more then return nil end
		path, rest = path .. "/" .. percent.decoded(name), more
	end
	return path == "" and "/" or path
end
--: is_function(path_of, { String }, { Optional(String) })
function M.inside_at(reach, path, within)
	--: is(reach, reaching.Reach); is(path, String); is(within, List(String))
	local items = {} --: is(items, List(json.Json))
	for i, one in ipairs(within) do items[i] = one end
	return reach.way_of("open", "open_inside", { is = "object", fields = { path = path, within = { is = "list", items = items } } })
end
--: is_function(M.inside_at, { reaching.Reach, String, List(String) }, { String })

function M.inside_of(at)
	--: is(at, String)
	local opened, rest = at:match("^open/open_inside=([^/#]*)([^#]*)")
	if not opened or not rest then return nil end
	local given = json.read_any(percent.decoded(opened))
	local within, names = {}, {} --: is(within, List(String)); is(names, List(String))
	local path = attempt(function()
		local f = values.fields(given)
		for i, one in ipairs(values.items(f.within)) do within[i] = values.text(one) end
		return values.text(f.path)
	end)
	if not path then return nil end
	while rest ~= "" do
		local name, more = rest:match("^/list/([^/]+)(.*)$")
		if not name or not more then return nil end
		names[#names + 1], rest = percent.decoded(name), more
	end
	return { path = path, within = within, names = names }
end
--: is_function(M.inside_of, { String }, { Optional(Inside) })

function M.place_at(reach, address)
	--: is(reach, reaching.Reach); is(address, String)
	return reach.way_of("open", "open_place", { is = "object", fields = { address = address } })
end
--: is_function(M.place_at, { reaching.Reach, String }, { String })

function M.place_of(at)
	--: is(at, String)
	local opened, rest = at:match("^open/open_place=([^/#]*)([^#]*)")
	if not opened or not rest then return nil end
	local given = json.read_any(percent.decoded(opened))
	local names = {} --: is(names, List(String))
	local address = attempt(function() return values.text(values.fields(given).address) end)
	if not address then return nil end
	while rest ~= "" do
		local name, more = rest:match("^/list/([^/]+)(.*)$")
		if not name or not more then return nil end
		names[#names + 1], rest = percent.decoded(name), more
	end
	return { address = address, names = names }
end
--: is_function(M.place_of, { String }, { Optional(Place) })

function M.inside_at_of(reach, at)
	--: is(reach, reaching.Reach); is(at, String)
	local path, inside = M.path_of(at), M.inside_of(at)
	if path then return M.inside_at(reach, path, {}) end
	if not inside or #inside.names == 0 then return nil end
	local within = {} --: is(within, List(String))
	for i, one in ipairs(inside.within) do within[i] = one end
	within[#within + 1] = table.concat(inside.names, "/")
	return M.inside_at(reach, inside.path, within)
end
--: is_function(M.inside_at_of, { reaching.Reach, String }, { Optional(String) })

-- A window asks this of each of its things whenever it shows itself, and reading the address costs: the last answers are kept. elsewhere: those that aren't on the disk.
local known, elsewhere, count, MOST_KNOWN = {}, {}, 0, 2000 --: is(known, Map(String, String)); is(elsewhere, Set(String))
function M.path_of(at)
	--: is(at, String)
	if elsewhere[at] then return nil end
	local path = known[at]
	if path then return path end
	if count >= MOST_KNOWN then known, elsewhere, count = {}, {}, 0 end
	path, count = path_of(at), count + 1
	if path then known[at] = path else elsewhere[at] = true end
	return path
end
--: is_function(M.path_of, { String }, { Optional(String) })

return M
