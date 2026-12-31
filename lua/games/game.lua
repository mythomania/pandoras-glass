-- The interface of a game library, such as Steam: which games it has, their metadata, and how to launch, install and configure them.
-- The library modules in this folder implement it.
-- An optional function or object is nil if the library doesn't support it, or if it isn't possible at the moment.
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
-- One run of a game, from its launch to its end.
-- wait_for_end(callback): Calls back when the game has ended, with "failed" if it ended with an error and the library can detect that.
--   Canceling this doesn't end the game.
-- quit(callback): Asks the game to quit, as closing its window does, and calls back when it has ended. Whether unsaved progress is lost
--   depends on the game.
--: GameSession = { wait_for_end = Optional(results.ReadOnly(Function({ results.ResultCallback(NoValue) }, { Operation }))), quit = Optional(Function({ results.ResultCallback(NoValue) }, { Operation })) }
-- launch(callback): Calls back with the session once the game runs, or with "unclear" if the launch was requested but it's unknown whether
--   the game runs.
-- list_running_sessions(callback): Lists the running sessions that the library can detect. Which ones these are depends on the library.
--: Game = { launch = Function({ results.ResultCallback(GameSession) }, { Operation }), list_running_sessions = Optional(results.ReadOnly(Function({ results.ResultCallback(List(GameSession)) }, { Operation }))) }
-- Also exists for games that aren't installed. Text that is unknown is "", other unknown values are nil.
-- played_seconds: Total over all sessions. read_cover(callback): Reads the cover image.
--: GameMetadata = { title = String, description = String, tags = List(String), played_seconds = Optional(Number), last_played_unix_seconds = Optional(Number), size_bytes = Optional(Number), read_cover = Optional(results.ReadOnly(Function({ results.ResultCallback(Picture) }, { Operation }))) }
-- turn_on(callback), turn_off(callback): Take effect at the next launch. Call back with the mod in its new state.
--: Mod = { name = String, description = String, is_on = Boolean, turn_on = results.Idempotent(Function({ results.ResultCallback(Mod) }, { Operation })), turn_off = results.Idempotent(Function({ results.ResultCallback(Mod) }, { Operation })) }
-- language_tag: A BCP 47 tag, such as "en"; nil: the game's default. In games.steam it's Steam's name of the language, such as "german".
-- choose(language_tag, callback): nil if the language can only be read.
--: Language = { language_tag = Optional(String), choose = Optional(results.Idempotent(Function({ Optional(String), results.ResultCallback(NoValue) }, { Operation }))) }
-- One of several ways to run a game. choose(callback): Makes launch use this one from now on.
--: LaunchOption = { name = String, is_chosen = Boolean, choose = results.Idempotent(Function({ results.ResultCallback(NoValue) }, { Operation })) }
-- key: Identifies the game in its library, also after a restart or if its title changes.
-- installed_game: nil if the game isn't installed.
-- install(callback): Calls back with "done" when the game can be launched, or with "unclear" if another program continues the installation.
-- uninstall(callback): Doesn't delete the saves, unless the program that uninstalls the game does.
-- saves_folder: The folder where the game stores its saves.
-- launch_options: Empty if there is only one way to run the game.
--: LibraryEntry = { key = results.Key(String), metadata = GameMetadata, installed_game = Optional(Game), install = Optional(results.Idempotent(Function({ results.ResultCallback(NoValue) }, { Operation }))), uninstall = Optional(results.Idempotent(Function({ results.ResultCallback(NoValue) }, { Operation }))), saves_folder = Optional(folders.Folder), list_mods = Optional(results.ReadOnly(Function({ results.ResultCallback(List(Mod)) }, { Operation }))), language = Optional(Language), launch_options = List(LaunchOption) }
-- list_games(callback): Lists the games in no particular order. The data losses are games and folders that couldn't be read.
-- find_game(key, callback): Calls back with the current entry, or nil if the library has no game with this key.
--: Library = { name = String, list_games = results.ReadOnly(Function({ results.ResultCallback(results.WithDataLosses(List(LibraryEntry))) }, { Operation })), find_game = results.ReadOnly(Function({ results.Key(String), results.ResultCallback(Optional(LibraryEntry)) }, { Operation })) }

-- Returns metadata in which only the title is known.
function M.create_metadata(title)
	--: is(title, String)
	--: returns(GameMetadata)
	return { title = title, description = "", tags = {}, played_seconds = nil, last_played_unix_seconds = nil, size_bytes = nil, read_cover = nil }
end

-- Returns the properties "title", "tag" for each tag, "note" with the description, "played_seconds" and "last_played_at". Omits unknown
-- ones.
function M.properties_from_metadata(metadata)
	--: is(metadata, GameMetadata)
	--: returns(List(property.Property))
	local properties, played_seconds, last_played_unix_seconds = { property.create_title_property(metadata.title) }, metadata.played_seconds, metadata.last_played_unix_seconds
	--: is(properties, List(property.Property))
	for _, tag in ipairs(metadata.tags) do properties[#properties + 1] = property.create_tag_property(tag) end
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
		return library.list_games(function(result) if result.discriminator == "done" then callback(results.success_with_list_page(result.value.value, nil, result.value.data_losses)) else callback(result) end end)
	end
end
local function properties_from_entry(entry)
	--: is(entry, LibraryEntry)
	--: returns(List(property.Property))
	return M.properties_from_metadata(entry.metadata)
end

-- Returns a source that lists the library again for each search.
function M.create_searchable_source(library)
	--: is(library, Library)
	--: returns(searchable.SearchableSource(LibraryEntry))
	return searchable.create_searchable_from_list(create_page_lister(library), properties_from_entry)
end

-- Returns a source for search.indexed_source. It's checked for changes regularly, because libraries don't report changes.
function M.create_index_source(event_loop, library)
	--: is(event_loop, results.EventLoop); is(library, Library)
	--: returns(index_source.IndexSource(LibraryEntry))
	return index_source.create_index_source_from_list({ event_loop = event_loop, list_all_items = create_page_lister(library), get_key = function(entry) return entry.key end, find_item_by_key = library.find_game, properties_from_item = properties_from_entry, subscribe_to_item_changes = nil, check_interval_ms = index_source.DEFAULT_CHECK_INTERVAL_MS })
end

return M
