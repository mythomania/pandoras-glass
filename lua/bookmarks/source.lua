-- The bookmarks that another program keeps, as the app reads them when a person asks for an import (docs/bookmarks.md). One interface, with a browser's own file
-- (bookmarks.firefox, bookmarks.chromium) and the file that browsers export (bookmarks.exported) as implementations. Nothing here writes to the other program.
--
--   Source:
--     id: which bookmarks these are, the same at every import, such as "firefox:" and the profile's path. said: for the person, such as "Firefox (default-release)"
--     read_all(told): all of them as they are now, in one read
--   Bookmark:
--     id: stays the same when the bookmark is renamed, moved or given another address (the browser's `guid`); a file that has none gives the address
--     address: where it leads
--     properties: "title"; "folder": the folders it is in, from the outermost, with "/" between them; "tag" for each of its tags; "added_at": a time; "note"
--
-- For a sync, of which a source would be one end, the same record would also write one bookmark and tell of changes. Neither is here: questions.md says what each
-- browser offers for it.
local property = require("finding.property")
local results = require("results")

local M = {}

--: Bookmark = {
--:   id = String,
--:   address = String,
--:   properties = List(property.Property),
--: }
--: Source = {
--:   id = String,
--:   said = String,
--:   read_all = Function({ results.Told(List(Bookmark)) }, { results.Running }),
--: }

M.names = { folder = "folder", added_at = "added_at" }

-- The properties that both browsers have for a bookmark. title, added_unix_seconds: nil if the browser has none. folders: from the outermost
function M.properties(title, folders, tags, added_unix_seconds)
	--: is(title, Optional(String)); is(folders, List(String)); is(tags, List(String)); is(added_unix_seconds, Optional(Number))
	local all = {} --: is(all, List(property.Property))
	if title and title ~= "" then all[#all + 1] = property.title(title) end
	if #folders > 0 then all[#all + 1] = { is = "text", name = M.names.folder, text = table.concat(folders, "/") } end
	for _, one in ipairs(tags) do all[#all + 1] = property.tag(one) end
	if added_unix_seconds then all[#all + 1] = { is = "time", name = M.names.added_at, unix_seconds = added_unix_seconds } end
	return all
end
--: is_function(M.properties, { Optional(String), List(String), List(String), Optional(Number) }, { List(property.Property) })

return M
