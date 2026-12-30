-- Games: starting them, and what is known about them. How one starts depends on where it is from, so that is on the game, and nobody else has to know it.
--
--   Game: launch(told): tells the Play once it runs. "unclear" if it was asked for, but nobody can see whether it runs
--     list_plays(told): what runs of it now, whoever started it. nil where nobody can know
--   Play: one time that somebody plays it
--     wait_for_end(told): "failed" if it broke off, as far as that can be known. Stopping this doesn't end the game
--     quit(told): asks it to end, as closing its window does. Whether what isn't saved is lost is up to the game. nil where nothing can end it from here
--   About: what is known about it, which can be so without having it. "", nil and no tags: nobody said
--     played_seconds: altogether. read_cover(told): a picture of it
--   Entry: a game in a library. What isn't there can't be done here, or not now:
--     game: nil: it isn't installed. install(told): "done" once it can be launched, or "unclear" if that goes on elsewhere. uninstall(told): without its saves,
--       as far as whoever removes it leaves them
--     saves: the folder in which it keeps them. list_mods(told). language. ways: how it can be run, if there are several
--   Mod: turn_on(told), turn_off(told): for the next time that it's launched. Mod is told again as it is then
--   Language: tag: as BCP 47 has it, "en"; nil: as it is by itself. choose(tag, told): nil where it can only be seen
--   Way: choose(told): launch does it this way from now on
--     key: which one of its library it is, also after a new start and with another title
--   Library: list_games(told): in no particular order. Lost is what is there, but can't be understood. find_one(key, told): the Entry with this key, as it is now, or nil if there is none
--
--   game.properties_of(about) -> as search.property has them, with the names "title", "tag", "note", "played_seconds" and "last_played_at"
--   game.source(tools, library) -> a search.index_source Source of the same, for search.indexed_source
--   game.findable(library) -> a finding.Findable of its Entries
local searchable = require("search.searchable")
local folders = require("folders.folder")
local people = require("people.people")
local property = require("search.property")
local results = require("results")
local index_source = require("search.index_source")

local M = {}

--: local Operation = results.Operation
--: local NoValue = results.NoValue
--: local Picture = people.Picture
--: GameSession = { wait_for_end = Optional(results.ReadOnly(Function({ results.ResultCallback(NoValue) }, { Operation }))), quit = Optional(Function({ results.ResultCallback(NoValue) }, { Operation })) }
--: Game = { launch = Function({ results.ResultCallback(GameSession) }, { Operation }), list_running_sessions = Optional(results.ReadOnly(Function({ results.ResultCallback(List(GameSession)) }, { Operation }))) }
--: GameMetadata = { title = String, description = String, tags = List(String), played_seconds = Optional(Number), last_played_unix_seconds = Optional(Number), size_bytes = Optional(Number), read_cover = Optional(results.ReadOnly(Function({ results.ResultCallback(Picture) }, { Operation }))) }
--: Mod = { name = String, description = String, is_on = Boolean, turn_on = results.Idempotent(Function({ results.ResultCallback(Mod) }, { Operation })), turn_off = results.Idempotent(Function({ results.ResultCallback(Mod) }, { Operation })) }
--: Language = { language_tag = Optional(String), choose = Optional(results.Idempotent(Function({ Optional(String), results.ResultCallback(NoValue) }, { Operation }))) }
--: LaunchOption = { name = String, is_chosen = Boolean, choose = results.Idempotent(Function({ results.ResultCallback(NoValue) }, { Operation })) }
--: LibraryEntry = { key = results.Key(String), metadata = GameMetadata, installed_game = Optional(Game), install = Optional(results.Idempotent(Function({ results.ResultCallback(NoValue) }, { Operation }))), uninstall = Optional(results.Idempotent(Function({ results.ResultCallback(NoValue) }, { Operation }))), saves_folder = Optional(folders.Folder), list_mods = Optional(results.ReadOnly(Function({ results.ResultCallback(List(Mod)) }, { Operation }))), language = Optional(Language), launch_options = List(LaunchOption) }
--: Library = { name = String, list_games = results.ReadOnly(Function({ results.ResultCallback(results.WithDataLosses(List(LibraryEntry))) }, { Operation })), find_game = results.ReadOnly(Function({ String, results.ResultCallback(Optional(LibraryEntry)) }, { Operation })) }

-- What only has a title.
function M.create_metadata(title)
	--: is(title, String)
	--: returns(GameMetadata)
	return { title = title, description = "", tags = {}, played_seconds = nil, last_played_unix_seconds = nil, size_bytes = nil, read_cover = nil }
end

function M.properties_from_metadata(metadata)
	--: is(metadata, GameMetadata)
	--: returns(List(property.Property))
	local properties, played_seconds, last_played_unix_seconds = { property.title(metadata.title) }, metadata.played_seconds, metadata.last_played_unix_seconds
	--: is(properties, List(property.Property))
	for _, tag in ipairs(metadata.tags) do properties[#properties + 1] = property.tag(tag) end
	if metadata.description ~= "" then properties[#properties + 1] = property.create_note_property(metadata.description) end
	if played_seconds then properties[#properties + 1] = { discriminator = "number", name = "played_seconds", number = played_seconds } end
	if last_played_unix_seconds then properties[#properties + 1] = { discriminator = "time", name = "last_played_at", unix_seconds = last_played_unix_seconds } end
	return properties
end

local function create_page_lister(library)
	--: is(library, Library)
	--: returns(Function({ results.ResultCallback(results.ListPage(LibraryEntry)) }, { results.Operation }))
	return function(callback)
		--: is(callback, results.ResultCallback(results.ListPage(LibraryEntry)))
		return library.list_games(function(result) if result.discriminator == "done" then callback(results.list_page_result(result.value.value, nil, result.value.losses)) else callback(result) end end)
	end
end
local function properties_from_entry(entry)
	--: is(entry, LibraryEntry)
	--: returns(List(property.Property))
	return M.properties_from_metadata(entry.metadata)
end

function M.create_searchable_source(library)
	--: is(library, Library)
	--: returns(searchable.SearchableSource(LibraryEntry))
	return searchable.by_looking(create_page_lister(library), properties_from_entry)
end

function M.create_index_source(event_loop, library)
	--: is(event_loop, results.EventLoop); is(library, Library)
	--: returns(index_source.Source(LibraryEntry))
	return index_source.create_source_from_list({ event_loop = event_loop, list = create_page_lister(library), get_key = function(entry) return entry.key end, find_one = library.find_game, properties_of = properties_from_entry, follow = nil, again_ms = index_source.AGAIN_MS })
end

return M
