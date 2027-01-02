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
local Search = {} --: is_interface(Search)
Search.sources = {} --: is_interface_field(Search.sources, List(String))
function Search.ask(search_question, on_search_ask_result)
	--: is(search_question, Asked)
	--: is(on_search_ask_result, results.ResultCallback(results.ListPage(Row)))
	--: returns(results.Operation)
end
function Search.search_files(file_search_request, on_search_search_files_result)
	--: is(file_search_request, Wanted)
	--: is(on_search_search_files_result, results.ResultCallback(results.ListPage(Match)))
	--: returns(results.Operation)
end

local search_interface_function_effects = {
	[Search.ask] = { changes_nothing_observable = true },
	[Search.search_files] = { changes_nothing_observable = true },
}
--: is(search_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { Search = Search, search_interface_function_effects = search_interface_function_effects }
