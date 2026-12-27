-- The bookmarks in a file that a browser exported (NETSCAPE-Bookmark-file-1, which marks.netscape reads). It has no identity for a bookmark, so the address is one:
-- a bookmark whose address was changed in the browser is another one at the next import.
--
--   exported.read(text) -> the bookmarks (bookmarks.source), or nil and why it isn't such a file
local netscape = require("marks.netscape")
local sources = require("bookmarks.source")

local M = {}

-- The first line of such a file, within so many bytes.
local MARK, HEAD = "netscape%-bookmark%-file", 1024

function M.read(text)
	--: is(text, String)
	if not text:sub(1, HEAD):lower():find(MARK) then return nil, "not an exported bookmarks file" end
	local all = {} --: is(all, List(sources.Bookmark))
	for _, entry in ipairs((netscape.read(text))) do all[#all + 1] = { id = entry.note, address = entry.note, properties = entry.properties } end
	return all, nil
end
--: is_function(M.read, { String }, { Optional(List(sources.Bookmark)), Optional(String) })

return M
