-- The bookmarks in a file that a browser exported (NETSCAPE-Bookmark-file-1, which resource_annotations.netscape reads). It has no identity for a bookmark, so the address is one:
-- a bookmark whose address was changed in the browser is another one at the next import.
--
--   exported.read(text) -> the bookmarks (bookmarks.bookmark_source), or nil and why it isn't such a file
local netscape = require("resource_annotations.netscape")
local sources = require("bookmarks.bookmark_source")

local M = {}

-- The first line of such a file, within so many bytes.
local MARK, HEAD = "netscape%-bookmark%-file", 1024

function M.read(text)
	--: is(text, String)
	--: returns(Optional(List(sources.Bookmark)), Optional(String))
	if not text:sub(1, HEAD):lower():find(MARK) then return nil, "not an exported bookmarks file" end
	local all = {} --: is(all, List(sources.Bookmark))
	for _, entry in ipairs((netscape.read(text))) do all[#all + 1] = { id = entry.reference, address = entry.reference, properties = entry.properties } end
	return all, nil
end

return M
