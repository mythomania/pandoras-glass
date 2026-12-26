-- Searching files by name and content, for who only knows them from far away, such as a web page: the computer that has the files does the work.
--
--   Search:
--     find(words, told): what matches, in parts, as soon as it's found
--   Match: at: its address. places: the names of its parent folders, outermost first. line: the matching line, if the name doesn't match
-- everything.searched has them.
local results = require("results")

--: Match = { at = String, name = String, is_folder = Boolean, places = List(String), line = Optional(String) }
--: Search = { find = results.ReadOnly(Function({ String, results.Told(results.Part(Match)) }, { results.Running })) }

return {}
