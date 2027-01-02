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
local GameSession = {} --: is_interface(GameSession)
GameSession.wait_for_end = {} --: is_interface_field(GameSession.wait_for_end, Optional(Function({ results.ResultCallback(NoValue) }, { Operation })))
GameSession.quit = {} --: is_interface_field(GameSession.quit, Optional(Function({ results.ResultCallback(NoValue) }, { Operation })))
-- launch(callback): Calls back with the session once the game runs, or with "unclear" if the launch was requested but it's unknown whether
--   the game runs.
-- list_running_sessions(callback): Lists the running sessions that the library can detect. Which ones these are depends on the library.
local Game = {} --: is_interface(Game)
function Game.launch(on_game_launch_result)
	--: is(on_game_launch_result, results.ResultCallback(GameSession))
	--: returns(Operation)
end
Game.list_running_sessions = {} --: is_interface_field(Game.list_running_sessions, Optional(Function({ results.ResultCallback(List(GameSession)) }, { Operation })))
-- Also exists for games that aren't installed. Text that is unknown is "", other unknown values are nil.
-- played_seconds: Total over all sessions. read_cover(callback): Reads the cover image.
local GameMetadata = {} --: is_interface(GameMetadata)
GameMetadata.title = {} --: is_interface_field(GameMetadata.title, String)
GameMetadata.description = {} --: is_interface_field(GameMetadata.description, String)
GameMetadata.tags = {} --: is_interface_field(GameMetadata.tags, List(String))
GameMetadata.played_seconds = {} --: is_interface_field(GameMetadata.played_seconds, Optional(Number))
GameMetadata.last_played_unix_seconds = {} --: is_interface_field(GameMetadata.last_played_unix_seconds, Optional(Number))
GameMetadata.size_bytes = {} --: is_interface_field(GameMetadata.size_bytes, Optional(Number))
GameMetadata.read_cover = {} --: is_interface_field(GameMetadata.read_cover, Optional(Function({ results.ResultCallback(Picture) }, { Operation })))
-- turn_on(callback), turn_off(callback): Take effect at the next launch. Call back with the mod in its new state.
local Mod = {} --: is_interface(Mod)
Mod.name = {} --: is_interface_field(Mod.name, String)
Mod.description = {} --: is_interface_field(Mod.description, String)
Mod.is_on = {} --: is_interface_field(Mod.is_on, Boolean)
function Mod.turn_on(on_mod_turn_on_result)
	--: is(on_mod_turn_on_result, results.ResultCallback(Mod))
	--: returns(Operation)
end
function Mod.turn_off(on_mod_turn_off_result)
	--: is(on_mod_turn_off_result, results.ResultCallback(Mod))
	--: returns(Operation)
end
-- language_tag: A BCP 47 tag, such as "en"; nil: the game's default. In games.steam it's Steam's name of the language, such as "german".
-- choose(language_tag, callback): nil if the language can only be read.
local Language = {} --: is_interface(Language)
Language.language_tag = {} --: is_interface_field(Language.language_tag, Optional(String))
Language.choose = {} --: is_interface_field(Language.choose, Optional(Function({ Optional(String), results.ResultCallback(NoValue) }, { Operation })))
-- One of several ways to run a game. choose(callback): Makes launch use this one from now on.
local LaunchOption = {} --: is_interface(LaunchOption)
LaunchOption.name = {} --: is_interface_field(LaunchOption.name, String)
LaunchOption.is_chosen = {} --: is_interface_field(LaunchOption.is_chosen, Boolean)
function LaunchOption.choose(on_launch_option_choose_result)
	--: is(on_launch_option_choose_result, results.ResultCallback(NoValue))
	--: returns(Operation)
end
-- key: Identifies the game in its library, also after a restart or if its title changes.
-- installed_game: nil if the game isn't installed.
-- install(callback): Calls back with "done" when the game can be launched, or with "unclear" if another program continues the installation.
-- uninstall(callback): Doesn't delete the saves, unless the program that uninstalls the game does.
-- saves_folder: The folder where the game stores its saves.
-- launch_options: Empty if there is only one way to run the game.
local LibraryEntry = {} --: is_interface(LibraryEntry)
LibraryEntry.key = {} --: is_interface_field(LibraryEntry.key, results.Key(String))
LibraryEntry.metadata = {} --: is_interface_field(LibraryEntry.metadata, GameMetadata)
LibraryEntry.installed_game = {} --: is_interface_field(LibraryEntry.installed_game, Optional(Game))
LibraryEntry.install = {} --: is_interface_field(LibraryEntry.install, Optional(Function({ results.ResultCallback(NoValue) }, { Operation })))
LibraryEntry.uninstall = {} --: is_interface_field(LibraryEntry.uninstall, Optional(Function({ results.ResultCallback(NoValue) }, { Operation })))
LibraryEntry.saves_folder = {} --: is_interface_field(LibraryEntry.saves_folder, Optional(folders.Folder))
LibraryEntry.list_mods = {} --: is_interface_field(LibraryEntry.list_mods, Optional(Function({ results.ResultCallback(List(Mod)) }, { Operation })))
LibraryEntry.language = {} --: is_interface_field(LibraryEntry.language, Optional(Language))
LibraryEntry.launch_options = {} --: is_interface_field(LibraryEntry.launch_options, List(LaunchOption))
-- list_games(callback): Lists the games in no particular order. The data losses are games and folders that couldn't be read.
-- find_game(key, callback): Calls back with the current entry, or nil if the library has no game with this key.
local Library = {} --: is_interface(Library)
Library.name = {} --: is_interface_field(Library.name, String)
function Library.list_games(on_library_list_games_result)
	--: is(on_library_list_games_result, results.ResultCallback(results.WithDataLosses(List(LibraryEntry))))
	--: returns(Operation)
end
function Library.find_game(library_game_key, on_library_find_game_result)
	--: is(library_game_key, results.Key(String))
	--: is(on_library_find_game_result, results.ResultCallback(Optional(LibraryEntry)))
	--: returns(Operation)
end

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

M.GameSession, M.Game, M.GameMetadata, M.Mod, M.Language, M.LaunchOption, M.LibraryEntry, M.Library = GameSession, Game, GameMetadata, Mod, Language, LaunchOption, LibraryEntry, Library
M.game_interface_function_effects = {
	[GameSession.wait_for_end] = { changes_nothing_observable = true },
	[Game.list_running_sessions] = { changes_nothing_observable = true },
	[GameMetadata.read_cover] = { changes_nothing_observable = true },
	[Mod.turn_on] = { is_safe_to_repeat = true },
	[Mod.turn_off] = { is_safe_to_repeat = true },
	[Language.choose] = { is_safe_to_repeat = true },
	[LaunchOption.choose] = { is_safe_to_repeat = true },
	[LibraryEntry.install] = { is_safe_to_repeat = true },
	[LibraryEntry.uninstall] = { is_safe_to_repeat = true },
	[LibraryEntry.list_mods] = { changes_nothing_observable = true },
	[Library.list_games] = { changes_nothing_observable = true },
	[Library.find_game] = { changes_nothing_observable = true },
}
--: is(M.game_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
