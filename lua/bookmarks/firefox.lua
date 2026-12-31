-- The bookmarks of Firefox, from `places.sqlite` of a profile, by whoever asks that database (a tables.sqlite Asking). Who hands it in decides which file is opened
-- and how: pdog.startup.bookmarks asks a private copy, so that the browser's file is never opened by SQLite.
-- The shape: `moz_bookmarks` has a row for each bookmark (type 1), folder (2) and separator (3), with `parent`, `title`, `dateAdded`, `guid`, and `fk`, the row of
-- `moz_places` that has the `url` (the columns: Firefox's toolkit/components/places/nsPlacesTables.h; the types and the fixed guids of the folders at the top:
-- Bookmarks.sys.mjs there). From memory, not from those: `dateAdded` is microseconds since 1970, and a tag is a folder below the one for tags, whose rows of type 1
-- stand for the places that have the tag and aren't bookmarks.
--
--   firefox.read(ask, told) -> Running. told: the bookmarks (bookmarks.bookmark_source)
local property = require("search.property")
local results = require("results")
local sources = require("bookmarks.bookmark_source")
local sqlite = require("tables.sqlite")
local tables = require("tables.table")

local M = {}

--: Folder = {
--:   parent = Optional(Number),
--:   title = String,
--:   guid = String,
--: }

local ROOT, TAGS = "root________", "tags________"
-- What Firefox calls its folders at the top, where the file has "menu", "toolbar", "unfiled" and "mobile".
local TOP = { menu________ = "Bookmarks Menu", toolbar_____ = "Bookmarks Toolbar", unfiled_____ = "Other Bookmarks", mobile______ = "Mobile Bookmarks" } --: is(TOP, Map(String, String))
-- Folders in folders: a file that says more has a folder inside itself.
local DEEPEST = 200
local FOLDERS = "SELECT id, parent, title, guid FROM moz_bookmarks WHERE type = 2"
-- `place:` is a search that Firefox keeps as a bookmark, not somewhere to go.
local BOOKMARKS = "SELECT b.guid, p.url, b.title, b.dateAdded, b.parent, b.fk FROM moz_bookmarks b JOIN moz_places p ON p.id = b.fk WHERE b.type = 1 AND p.url NOT LIKE 'place:%' ORDER BY b.id"

local function text_of(value)
	--: is(value, Optional(tables.Value))
	--: returns(Optional(String))
	return type(value) == "string" and value or nil
end
local function number_of(value)
	--: is(value, Optional(tables.Value))
	--: returns(Optional(Number))
	return type(value) == "number" and value or nil
end

function M.read(ask, told)
	--: is(ask, sqlite.DatabaseClient); is(told, results.ResultCallback(List(sources.Bookmark)))
	--: returns(results.Operation)
	local steps = results.create_operation_sequence()
	ask.ask("long", { FOLDERS, BOOKMARKS }, steps, function(trouble) told(trouble) end, function(answers)
		local folders = {} --: is(folders, Map(Number, Folder))
		local listed, rows = answers[1], answers[2]
		while listed do
			local row = listed.next()
			if not row then break end
			local id, guid = number_of(row[1]), text_of(row[4])
			if id and guid then folders[id] = { parent = number_of(row[2]), title = text_of(row[3]) or "", guid = guid } end
		end
		-- The names of the folders that this one is in, with its own, from the outermost; nil for what is below the folder of tags, or below none of those at the top.
		local function path_of(id)
			--: is(id, Optional(Number))
			--: returns(Optional(List(String)))
			local names, at = {}, id --: is(names, List(String)); is(at, Optional(Number))
			for _ = 1, DEEPEST do
				local folder = at and folders[at]
				if not folder or folder.guid == TAGS then return nil end
				if folder.guid == ROOT then return names end
				table.insert(names, 1, TOP[folder.guid] or folder.title)
				at = folder.parent
			end
			return nil
		end
		local all, tags, places = {}, {}, {} --: is(all, List(sources.Bookmark)); is(tags, Map(Number, List(String))); is(places, List(Number))
		while rows do
			local row = rows.next()
			if not row then break end
			local guid, address, parent, place = text_of(row[1]), text_of(row[2]), number_of(row[5]), number_of(row[6])
			local folder = parent and folders[parent]
			local above = folder and folder.parent and folders[folder.parent]
			if folder and above and above.guid == TAGS and place then
				local of_place = tags[place] or {}
				of_place[#of_place + 1], tags[place] = folder.title, of_place
			elseif guid and address and place then
				local path = path_of(parent)
				local added = number_of(row[4])
				if path then
					all[#all + 1], places[#places + 1] = { id = guid, address = address, properties = sources.properties(text_of(row[3]), path, {}, added and added > 0 and math.floor(added / 1000000) or nil) }, place
				end
			end
		end
		for i, one in ipairs(all) do
			local place = places[i]
			for _, tag in ipairs(place and tags[place] or {}) do one.properties[#one.properties + 1] = property.create_tag_property(tag) end
		end
		told(results.success(all))
	end)
	return steps.operation
end

return M
