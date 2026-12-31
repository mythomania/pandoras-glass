-- The bookmarks of Chromium and the browsers built on it, from the text of the file `Bookmarks` in a profile: JSON, which the browser replaces as a whole.
-- The shape, as chromium's components/bookmarks/browser/bookmark_codec.cc writes it: `roots` has `bookmark_bar`, `other` and `synced`, each a node. A node has
-- `type` ("url" or "folder"), `name`, `guid`, `date_added` (a text: microseconds since January 1, 1601 UTC), and `url` or `children`. There are no tags.
--
--   chromium.read(text) -> the bookmarks (bookmarks.bookmark_source), or nil and why it isn't such a file
local json = require("web.json")
local schema = require("net.json_schema")
local sources = require("bookmarks.bookmark_source")

local M = {}

-- Seconds from January 1, 1601 to January 1, 1970.
local TO_UNIX_SECONDS = 11644473600
-- Folders in folders: more than anybody makes, and few enough for a function that calls itself.
local DEEPEST = 100
local ROOTS = { "bookmark_bar", "other", "synced" }

function M.read(text)
	--: is(text, String)
	--: returns(Optional(List(sources.Bookmark)), Optional(String))
	local document, why = json.parse_surrogateescape(text)
	local top = schema.fields_from_json(document)
	local roots = top and schema.fields_from_json(top.roots)
	if not roots then return nil, why or "it has no “roots”" end
	local all, folders = {}, {} --: is(all, List(sources.Bookmark)); is(folders, List(String))
	local function walk(node, depth)
		--: is(node, Optional(json.Json)); is(depth, Number)
		--: returns()
		local fields = schema.fields_from_json(node)
		if not fields or depth > DEEPEST then return end
		local kind, name = schema.text_from_json(fields.type), schema.text_from_json(fields.name)
		if kind == "url" then
			local address, guid = schema.text_from_json(fields.url), schema.text_from_json(fields.guid)
			local added = tonumber(schema.text_from_json(fields.date_added) or "")
			if address and address ~= "" then
				all[#all + 1] = { id = guid or address, address = address,
					properties = sources.properties(name, folders, {}, added and added > 0 and math.floor(added / 1000000) - TO_UNIX_SECONDS or nil) }
			end
		elseif kind == "folder" then
			folders[#folders + 1] = name or ""
			for _, one in ipairs(schema.items_from_json(fields.children) or {}) do walk(one, depth + 1) end
			folders[#folders] = nil
		end
	end
	for _, root in ipairs(ROOTS) do walk(roots[root], 1) end
	return all, nil
end

return M
