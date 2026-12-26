-- Converts between addresses and paths on disk, for things that were reached through everything.opener.
--
--   disk.at_of(reach, path) -> the address for an absolute path, as an entry of its parent folder, so that it can be renamed and moved
--   disk.folder_at(reach, path) -> the address of the folder itself, as a target for adding things
--   disk.path_of(at) -> the path, or nil if it isn't on the disk
local percent = require("web.percent")
local json = require("web.json")
local reaching = require("everything.reach")
local thing = require("everything.thing")
local values = require("web.values")

local M = {}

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
