-- Searching files by name and content, for who only knows them from far away, such as a web page: the computer that has the files does the work.
--
--   Search:
--     find(wanted, told): what matches, in parts, as soon as it's found. reads: as in everything.looking. If contents were left out, the last part has a loss for that
--   Match: at: its address. places: the names of its parent folders, outermost first. line: the matching line, if the name doesn't match. rank: as in everything.looking
-- everything.searched has them.
local results = require("results")

--: Match = { at = String, name = String, is_folder = Boolean, places = List(String), line = Optional(String), rank = Number }
--: Wanted = { words = String, reads = String }
--: Search = { find = results.ReadOnly(Function({ Wanted, results.Told(results.Part(Match)) }, { results.Running })) }

return {}
