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
local finding = require("search.searchable")
local folders = require("folders.folder")
local people = require("people.people")
local property = require("search.property")
local results = require("results")
local sources = require("search.index_source")

local M = {}

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: local Picture = people.Picture
--: Play = { wait_for_end = Optional(results.ReadOnly(Function({ results.ResultCallback(Nothing) }, { Running }))), quit = Optional(Function({ results.ResultCallback(Nothing) }, { Running })) }
--: Game = { launch = Function({ results.ResultCallback(Play) }, { Running }), list_plays = Optional(results.ReadOnly(Function({ results.ResultCallback(List(Play)) }, { Running }))) }
--: GameMetadata = { title = String, description = String, tags = List(String), played_seconds = Optional(Number), last_played_unix_seconds = Optional(Number), size_bytes = Optional(Number), read_cover = Optional(results.ReadOnly(Function({ results.ResultCallback(Picture) }, { Running }))) }
--: Mod = { name = String, description = String, is_on = Boolean, turn_on = results.Idempotent(Function({ results.ResultCallback(Mod) }, { Running })), turn_off = results.Idempotent(Function({ results.ResultCallback(Mod) }, { Running })) }
--: Language = { tag = Optional(String), choose = Optional(results.Idempotent(Function({ Optional(String), results.ResultCallback(Nothing) }, { Running }))) }
--: LaunchOption = { name = String, is_chosen = Boolean, choose = results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running })) }
--: Entry = { key = results.Key(String), about = GameMetadata, game = Optional(Game), install = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))), uninstall = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))), saves = Optional(folders.Folder), list_mods = Optional(results.ReadOnly(Function({ results.ResultCallback(List(Mod)) }, { Running }))), language = Optional(Language), ways = List(LaunchOption) }
--: Library = { name = String, list_games = results.ReadOnly(Function({ results.ResultCallback(results.WithDataLosses(List(Entry))) }, { Running })), find_one = results.ReadOnly(Function({ String, results.ResultCallback(Optional(Entry)) }, { Running })) }

-- What only has a title.
function M.create_metadata(title)
	--: is(title, String)
	--: returns(GameMetadata)
	return { title = title, description = "", tags = {}, played_seconds = nil, last_played_unix_seconds = nil, size_bytes = nil, read_cover = nil }
end

function M.properties_of(about)
	--: is(about, GameMetadata)
	--: returns(List(property.Property))
	local all, played, last = { property.title(about.title) }, about.played_seconds, about.last_played_unix_seconds
	--: is(all, List(property.Property))
	for _, one in ipairs(about.tags) do all[#all + 1] = property.tag(one) end
	if about.description ~= "" then all[#all + 1] = property.create_note_property(about.description) end
	if played then all[#all + 1] = { discriminator = "number", name = "played_seconds", number = played } end
	if last then all[#all + 1] = { discriminator = "time", name = "last_played_at", unix_seconds = last } end
	return all
end

local function listing(library)
	--: is(library, Library)
	--: returns(Function({ results.ResultCallback(results.ListPage(Entry)) }, { results.Operation }))
	return function(told)
		--: is(told, results.ResultCallback(results.ListPage(Entry)))
		return library.list_games(function(listed) if listed.discriminator == "done" then told(results.list_page_result(listed.value.value, nil, listed.value.losses)) else told(listed) end end)
	end
end
local function known_of(entry)
	--: is(entry, Entry)
	--: returns(List(property.Property))
	return M.properties_of(entry.about)
end

function M.findable(library)
	--: is(library, Library)
	--: returns(finding.SearchableSource(Entry))
	return finding.by_looking(listing(library), known_of)
end

function M.source(tools, library)
	--: is(tools, results.EventLoop); is(library, Library)
	--: returns(sources.Source(Entry))
	return sources.create_source_from_list({ event_loop = tools, list = listing(library), get_key = function(entry) return entry.key end, find_one = library.find_one, properties_of = known_of, follow = nil, again_ms = sources.AGAIN_MS })
end

return M
