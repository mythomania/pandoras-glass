-- Searching files by name and content, for who only knows them from far away, such as a web page: the computer that has the files does the work.
--
--   Search:
--     find(wanted, told): what matches, in parts, as soon as it's found. reads: as in pdog.open_folder_search. If contents were left out, the last part has a loss for that
--   Match: at: its address. places: the names of its parent folders, outermost first. line: the matching line, if the name doesn't match. rank: as in pdog.open_folder_search
--     sources: the ids of the other sources that the computer asks (pdog.palette_sources), in their order. ask(asked, told): what one of them has for the words
--   Row: an Entry of pdog.palette_sources. opens, copies: what picking it does; one of them is there
-- pdog.file_search_provider has them.
local results = require("results")

--: Match = { address = String, name = String, is_folder = Boolean, parent_folder_names = List(String), line = Optional(String), rank = Number }
--: Wanted = { query = String, content_search_mode = String }
--: Asked = { source = String, query = String }
--: Row = { key = String, label = String, secondary_text = String, is_first = Boolean, fit = Optional(Number), address_to_open = Optional(String), copies = Optional(String) }
--: Search = { sources = List(String), ask = results.ReadOnly(Function({ Asked, results.ResultCallback(results.ListPage(Row)) }, { results.Operation })), search_files = results.ReadOnly(Function({ Wanted, results.ResultCallback(results.ListPage(Match)) }, { results.Operation })) }

return {}
