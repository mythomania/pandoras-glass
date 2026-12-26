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
--   game.properties_of(about) -> as finding.property has them, with the names "title", "tag", "note", "played_seconds" and "last_played_at"
--   game.source(tools, library) -> a finding.sources Source of the same, for finding.indexed
--   game.findable(library) -> a finding.Findable of its Entries
local finding = require("finding.finding")
local folders = require("folders.folder")
local people = require("people.people")
local property = require("finding.property")
local results = require("results")
local sources = require("finding.sources")

local M = {}

--: local Running = results.Running
--: local Nothing = results.Nothing
--: local Picture = people.Picture
--: Play = { wait_for_end = Optional(results.ReadOnly(Function({ results.Told(Nothing) }, { Running }))), quit = Optional(Function({ results.Told(Nothing) }, { Running })) }
--: Game = { launch = Function({ results.Told(Play) }, { Running }), list_plays = Optional(results.ReadOnly(Function({ results.Told(List(Play)) }, { Running }))) }
--: About = { title = String, description = String, tags = List(String), played_seconds = Optional(Number), last_played_unix_seconds = Optional(Number), size_bytes = Optional(Number), read_cover = Optional(results.ReadOnly(Function({ results.Told(Picture) }, { Running }))) }
--: Mod = { name = String, description = String, is_on = Boolean, turn_on = results.Idempotent(Function({ results.Told(Mod) }, { Running })), turn_off = results.Idempotent(Function({ results.Told(Mod) }, { Running })) }
--: Language = { tag = Optional(String), choose = Optional(results.Idempotent(Function({ Optional(String), results.Told(Nothing) }, { Running }))) }
--: Way = { name = String, is_chosen = Boolean, choose = results.Idempotent(Function({ results.Told(Nothing) }, { Running })) }
--: Entry = { key = results.Key(String), about = About, game = Optional(Game), install = Optional(results.Idempotent(Function({ results.Told(Nothing) }, { Running }))), uninstall = Optional(results.Idempotent(Function({ results.Told(Nothing) }, { Running }))), saves = Optional(folders.Folder), list_mods = Optional(results.ReadOnly(Function({ results.Told(List(Mod)) }, { Running }))), language = Optional(Language), ways = List(Way) }
--: Library = { name = String, list_games = results.ReadOnly(Function({ results.Told(results.WithLosses(List(Entry))) }, { Running })), find_one = results.ReadOnly(Function({ String, results.Told(Optional(Entry)) }, { Running })) }

-- What only has a title.
function M.about(title)
	--: is(title, String)
	return { title = title, description = "", tags = {}, played_seconds = nil, last_played_unix_seconds = nil, size_bytes = nil, read_cover = nil }
end
--: is_function(M.about, { String }, { About })

function M.properties_of(about)
	--: is(about, About)
	local all, played, last = { property.title(about.title) }, about.played_seconds, about.last_played_unix_seconds
	--: is(all, List(property.Property))
	for _, one in ipairs(about.tags) do all[#all + 1] = property.tag(one) end
	if about.description ~= "" then all[#all + 1] = property.note(about.description) end
	if played then all[#all + 1] = { is = "number", name = "played_seconds", number = played } end
	if last then all[#all + 1] = { is = "time", name = "last_played_at", unix_seconds = last } end
	return all
end
--: is_function(M.properties_of, { About }, { List(property.Property) })

local function listing(library)
	--: is(library, Library)
	return function(told)
		--: is(told, results.Told(results.Part(Entry)))
		return library.list_games(function(listed) if listed.is == "done" then told(results.part(listed.value.value, nil, listed.value.losses)) else told(listed) end end)
	end
end
--: is_function(listing, { Library }, { Function({ results.Told(results.Part(Entry)) }, { results.Running }) })
local function known_of(entry)
	--: is(entry, Entry)
	return M.properties_of(entry.about)
end
--: is_function(known_of, { Entry }, { List(property.Property) })

function M.findable(library)
	--: is(library, Library)
	return finding.by_looking(listing(library), known_of)
end
--: is_function(M.findable, { Library }, { finding.Findable(Entry) })

function M.source(tools, library)
	--: is(tools, results.Tools); is(library, Library)
	return sources.listed({ tools = tools, list = listing(library), key_of = function(entry) return entry.key end, find_one = library.find_one, properties_of = known_of, follow = nil, again_ms = sources.AGAIN_MS })
end
--: is_function(M.source, { results.Tools, Library }, { sources.Source(Entry) })

return M
