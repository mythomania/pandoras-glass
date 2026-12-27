-- Searches that a person saved, each as a place: a list (everything.search_rows) of what the search finds now, shown by everything.ways.trash as the things that they are:
-- a file or folder where it is, anything else as what is at its address. docs/properties.md, "A search saved as a place"
--
--   saved_searches.new(options) -> SavedSearches. options:
--     store: a things.store Store, where the saved words are kept, with what they were before. tools: results.Tools
--     look: everything.looking's, as the search window searches files. in_store(words, told): the things that the app's store keeps properties of and that fit the words
--       (everything.set_properties' find_kept); nil: there are none
--     path_of(at): the path of the file or folder at an address, or nil. folder(path): the folder there, for hearing of changes. roots(): the paths of the folders that `look` searches
--     begin(at, listing): makes the listing what is at this address (a line in web.reaching's `begins`)
--   SavedSearches:
--     all() -> the saved words, in the order in which they were saved. at_of(words) -> the address of the place for these words. words_at(at) -> the words of a place; nil: it isn't one
--     has(words). save(words, told), remove(words, told): told as everything.doing's Done, with a step that Undo takes back
--     changed(): something may be found or no longer found, such as after a property was set: the lists that are followed search again
--     named(places) -> places, with each saved search by its address, and from then on with those that are saved later
--     source(id, label, scope, open) -> a Source of the search window (everything.sources): the saved searches, by their words
--   saved_searches.is_at(at) -> whether this is the address of such a place
--
-- A list searches when it's listed. While it's followed, it searches again after `changed`, and after a change in one of the searched folders or in a folder that has
-- something found (the first MOST_FOLLOWED of them). What is new deeper in a searched folder, in a folder that has nothing found yet, is found at the next search.
local looking = require("everything.looking")
local folders = require("folders.folder")
local doing = require("everything.doing")
local palettes = require("ui.palette")
local results = require("results")
local search_rows = require("everything.search_rows")
local sources = require("everything.sources")
local stores = require("things.store")
local texts = require("unicode.texts")
local thing = require("everything.thing")

--: local Row = search_rows.Row
--: local Changes = search_rows.Changes
--: local Running = results.Running
--: Kept = {
--:   at = String,
--:   name = String,
--: }
--: Place = {
--:   name = String,
--:   empty = Optional(String),
--: }
--: Options = {
--:   store = stores.Store,
--:   tools = results.Tools,
--:   look = looking.Look,
--:   in_store = Optional(Function({ String, Function({ List(Kept) }, {}) }, {})),
--:   path_of = Function({ String }, { Optional(String) }),
--:   folder = Function({ String }, { folders.Folder }),
--:   roots = Function({}, { List(String) }),
--:   begin = Function({ String, search_rows.Listing }, {}),
--: }
--: SavedSearches = {
--:   all = Function({}, { List(String) }),
--:   at_of = Function({ String }, { String }),
--:   words_at = Function({ String }, { Optional(String) }),
--:   has = Function({ String }, { Boolean }),
--:   save = Function({ String, doing.Done }, {}),
--:   remove = Function({ String, doing.Done }, {}),
--:   changed = Function({}, {}),
--:   named = Function({ Map(String, Place) }, { Map(String, Place) }),
--:   source = Function({ String, String, List(String), Function({ String, String }, {}) }, { sources.Source }),
--: }
-- One list. ask(): it searches again if somebody follows it
--: Made = {
--:   listing = search_rows.Listing,
--:   ask = Function({}, {}),
--: }

local M = {}

local KIND, NAME, FIELD = "saved searches", "saved searches", "words"
-- What every address of such a place begins with; the words follow as hexadecimal digits, as an address is looked up by its first part.
local PLACE = "saved_search_"
M.EMPTY = "No items found"
-- Rows that are carried cost a third of a millisecond each, so a list is told in parts of this many.
local PART = 32
-- After a change it waits so long (ms) for more changes, and at least as long as the last search took.
local PAUSE_MS = 300
-- A list that is asked for so soon (ms) after a search, with nothing changed since, is the one that the search found.
local FRESH_MS = 2000
-- So many folders with something found are followed for one list: each is a watch of the system's.
local MOST_FOLLOWED = 64

function M.is_at(at)
	--: is(at, String)
	return at:sub(1, #PLACE) == PLACE
end
--: is_function(M.is_at, { String }, { Boolean })

local function trimmed(words)
	--: is(words, String)
	return (words:gsub("%s+", " "):match("^ ?(.-) ?$")) or ""
end
--: is_function(trimmed, { String }, { String })

local function key_of(path)
	--: is(path, String)
	return (path:gsub("[^%w_%-]", function(one)
		--: is(one, String)
		return (".%02x"):format(one:byte() or 0)
	end))
end
--: is_function(key_of, { String }, { String })

local function split(path)
	--: is(path, String)
	local place, name = path:match("^(.*)/([^/]+)/*$")
	return place == "" and "/" or place, name
end
--: is_function(split, { String }, { Optional(String), Optional(String) })

function M.new(o)
	--: is(o, Options)
	local store, tools = o.store, o.tools
	local kept = store.named(NAME)
	local made = {} --: is(made, Map(String, Made))
	local places = nil --: is(places, Optional(Map(String, Place)))

	local function all()
		local out = {} --: is(out, List(String))
		for line in (kept.text(FIELD) or ""):gmatch("[^\n]+") do out[#out + 1] = line end
		return out
	end
	--: is_function(all, {}, { List(String) })
	local function has(words)
		--: is(words, String)
		local own = trimmed(words)
		for _, one in ipairs(all()) do if one == own then return true end end
		return false
	end
	--: is_function(has, { String }, { Boolean })
	local function at_of(words)
		--: is(words, String)
		return PLACE .. (trimmed(words):gsub(".", function(one)
			--: is(one, String)
			return ("%02x"):format(one:byte() or 0)
		end))
	end
	--: is_function(at_of, { String }, { String })
	local function words_at(at)
		--: is(at, String)
		local digits = M.is_at(at) and at:sub(#PLACE + 1):match("^(%x+)") or nil
		if not digits or #digits % 2 == 1 then return nil end
		return (digits:gsub("%x%x", function(one)
			--: is(one, String)
			return string.char(tonumber(one, 16) or 0)
		end))
	end
	--: is_function(words_at, { String }, { Optional(String) })

	local function listing_of(words)
		--: is(words, String)
		local known, rows, is_listed = {}, {}, false --: is(known, Map(String, Row)); is(rows, List(Row))
		local followers = {} --: is(followers, List(results.Follower(Changes)))
		local followed = {} --: is(followed, Map(String, Running))
		local waiting = {} --: is(waiting, List(Function({ List(Row) }, {})))
		local is_looking, is_stale, is_asked, looked_ms, took_ms = false, true, false, 0, 0 --: is(looked_ms, Number); is(took_ms, Number)
		local ask

		-- Follows the searched folders and those that have something found, while somebody follows the list.
		local function follow_folders()
			local wanted, count = {}, 0 --: is(wanted, Set(String))
			if #followers > 0 then
				for _, path in ipairs(o.roots()) do wanted[path] = true end
				for _, row in ipairs(rows) do
					local one = row.properties[1]
					local folder = one and one.is == "text" and one.name == search_rows.PATH and split(one.text) or nil
					if folder and not wanted[folder] and count < MOST_FOLLOWED then wanted[folder], count = true, count + 1 end
				end
			end
			for path, one in pairs(followed) do
				if not wanted[path] then
					followed[path] = nil
					one.stop()
				end
			end
			for path in pairs(wanted) do
				if followed[path] then continue end
				local follow = o.folder(path).follow_changes
				followed[path] = follow and follow({ started = function() end, interrupted = function() end, heard = function() ask() end }) or { stop = function() end }
			end
		end
		--: is_function(follow_folders, {}, {})

		-- done(rows): what the search finds now. Followers hear what is different from before; if nothing is, they still hear, as a found item can be another size now.
		local function look(done)
			--: is(done, Function({ List(Row) }, {}))
			waiting[#waiting + 1] = done
			if is_looking then return end
			is_looking, is_stale = true, false
			local began = tools.now_ms()
			local now, found, changes = {}, {}, { rows = {}, gone = {} } --: is(now, Map(String, Row)); is(found, List(Row)); is(changes, Changes)
			-- A found thing is a row by its path, or by its address if it has none. called: what the search calls it.
			local function take(at, called)
				--: is(at, String); is(called, String)
				local path = o.path_of(at)
				local _, name = split(path or "")
				local where = path and name and path or thing.place(at)
				local key = key_of(where)
				if where == "" or now[key] then return end
				local row = known[key]
				if not row then
					local new = { key = key, name = path and name or called, properties = { { is = "text", name = path and name and search_rows.PATH or search_rows.AT, text = where } } } --: is(new, Row)
					row, changes.rows[#changes.rows + 1] = new, new
				end
				now[key], found[#found + 1] = row, row
			end
			--: is_function(take, { String, String }, {})
			local left = 2
			local function ended()
				left = left - 1
				if left > 0 then return end
				for key in pairs(known) do if not now[key] then changes.gone[#changes.gone + 1] = key end end
				local was_listed = is_listed
				known, rows, is_listed, is_looking, looked_ms = now, found, true, false, tools.now_ms()
				took_ms = looked_ms - began
				follow_folders()
				if was_listed then
					for from = 1, math.max(#changes.rows, 1), PART do
						local part = { rows = {}, gone = from == 1 and changes.gone or {} } --: is(part, Changes)
						for i = from, math.min(from + PART - 1, #changes.rows) do part.rows[#part.rows + 1] = changes.rows[i] end
						for _, follower in ipairs({ unpack(followers) }) do follower.heard(part) end
					end
				end
				local heard = waiting
				waiting = {}
				for _, hear in ipairs(heard) do hear(found) end
				if is_stale then ask() end
			end
			--: is_function(ended, {}, {})
			local is_over = false
			o.look(words, function(some) for _, one in ipairs(some) do take(one.thing.at, one.thing.name) end end, function()
				if is_over then return end
				is_over = true
				ended()
			end, "indexed")
			local in_store = o.in_store
			if not in_store then return ended() end
			in_store(words, function(some)
				for _, one in ipairs(some) do take(one.at, one.name) end
				ended()
			end)
		end
		--: is_function(look, { Function({ List(Row) }, {}) }, {})

		function ask()
			is_stale = true
			if is_asked or is_looking then return end
			is_asked = true
			tools.wake(function()
				is_asked = false
				if #followers > 0 then look(function() end) end
			end, tools.now_ms() + math.max(PAUSE_MS, took_ms))
		end
		local function current(done)
			--: is(done, Function({ List(Row) }, {}))
			if is_listed and not is_stale and not is_looking and #followers > 0 and tools.now_ms() - looked_ms < FRESH_MS then return done(rows) end
			look(done)
		end
		--: is_function(current, { Function({ List(Row) }, {}) }, {})

		local own = { list = function(told)
			local is_over = false
			current(function(found)
				if is_over then return end
				is_over = true
				local function part(from)
					--: is(from, Number)
					local items = {} --: is(items, List(Row))
					for i = from, math.min(from + PART - 1, #found) do items[#items + 1] = found[i] end
					local more = nil --: is(more, Optional(Function({ results.Told(results.Part(Row)) }, { Running })))
					if from + PART <= #found then more = function(hear) return results.later(tools, hear, part(from + PART)) end end
					return results.part(items, more, {})
				end
				--: is_function(part, { Number }, { results.Done(results.Part(Row)) })
				results.later(tools, told, part(1))
			end)
			return { stop = function()
				if is_over then return end
				is_over = true
				told({ is = "stopped" })
			end }
		end, find_one = function(key, told)
			local is_over = false
			current(function()
				if is_over then return end
				is_over = true
				results.later(tools, told, results.done(known[key]))
			end)
			return { stop = function()
				if is_over then return end
				is_over = true
				told({ is = "stopped" })
			end }
		end, follow_changes = function(follower)
			followers[#followers + 1] = follower
			follower.started({ can_have_missed_some = false })
			follow_folders()
			return { stop = function()
				for i, one in ipairs(followers) do
					if one == follower then
						table.remove(followers, i)
						break
					end
				end
				if #followers == 0 then follow_folders() end
			end }
		end } --: is(own, search_rows.Listing)
		local out = { listing = own, ask = function() if #followers > 0 then ask() end end } --: is(out, Made)
		return out
	end
	--: is_function(listing_of, { String }, { Made })

	-- The place of these words is there from now on, for as long as the app runs: a window can still show a search that was removed, and Undo saves it again.
	local function begin(words)
		--: is(words, String)
		local at = at_of(words)
		if made[at] then return end
		local own = listing_of(words)
		made[at] = own
		o.begin(at, own.listing)
		local place = { name = words, empty = M.EMPTY } --: is(place, Place)
		if places then places[at] = place end
	end
	--: is_function(begin, { String }, {})
	for _, words in ipairs(all()) do begin(words) end

	local function write(now, says, hear)
		--: is(now, List(String)); is(says, String); is(hear, Function({ Optional(String) }, {}))
		local is_told = false
		local function ended(why)
			--: is(why, Optional(String))
			if is_told then return end
			is_told = true
			hear(why)
		end
		--: is(ended, stores.Ended)
		if store.change({ says }, function()
			kept.set("kind", KIND)
			kept.set(FIELD, #now > 0 and table.concat(now, "\n") or nil)
		end, ended) then ended(nil) end
	end
	--: is_function(write, { List(String), String, Function({ Optional(String) }, {}) }, {})
	local function put(words, hear)
		--: is(words, String); is(hear, Function({ Optional(String) }, {}))
		local now = all()
		for _, one in ipairs(now) do if one == words then return hear(nil) end end
		now[#now + 1] = words
		begin(words)
		write(now, "Save a search", hear)
	end
	--: is_function(put, { String, Function({ Optional(String) }, {}) }, {})
	local function take(words, hear)
		--: is(words, String); is(hear, Function({ Optional(String) }, {}))
		local now = {} --: is(now, List(String))
		for _, one in ipairs(all()) do if one ~= words then now[#now + 1] = one end end
		write(now, "Remove a saved search", hear)
	end
	--: is_function(take, { String, Function({ Optional(String) }, {}) }, {})

	local own = { all = all, at_of = at_of, words_at = words_at, has = has, save = function(words, told)
		local wanted = trimmed(words)
		if wanted == "" or wanted:find("\n", 1, true) then return told(nil, "Can't save an empty search.") end
		if has(wanted) then return told(nil, "") end
		put(wanted, function(why)
			if why then return told(nil, "Can't save search “" .. wanted .. "”: " .. why) end
			told({ text = "save search “" .. wanted .. "”", back = function(hear) take(wanted, hear) end, forth = function(hear) put(wanted, hear) end }, "")
		end)
	end, remove = function(words, told)
		local wanted = trimmed(words)
		if not has(wanted) then return told(nil, "") end
		take(wanted, function(why)
			if why then return told(nil, "Can't remove saved search “" .. wanted .. "”: " .. why) end
			told({ text = "remove saved search “" .. wanted .. "”", back = function(hear) put(wanted, hear) end, forth = function(hear) take(wanted, hear) end }, "")
		end)
	end, changed = function()
		for _, one in pairs(made) do one.ask() end
	end, named = function(into)
		places = into
		for _, words in ipairs(all()) do
			local place = { name = words, empty = M.EMPTY } --: is(place, Place)
			into[at_of(words)] = place
		end
		return into
	end, source = function(id, label, scope, open)
		local found = { id = id, label = label, scope = scope, asked = "always", is_at_once = true, open = function(_)
			return { ask = function(typed, add, ended)
				--: is(typed, String); is(add, Function({ List(sources.Entry) }, {})); is(ended, Function({ Optional(String) }, {}))
				local folded, out = {}, {} --: is(folded, List(String)); is(out, List(sources.Entry))
				for word in texts.fold(typed):gmatch("%S+") do folded[#folded + 1] = word end
				for _, words in ipairs(#folded > 0 and all() or {}) do
					local fit, at = sources.fit(words, folded), at_of(words)
					-- Also by what it is, so that "saved" lists them.
					if not fit and sources.fit(words .. " saved search", folded) then fit = 4 end
					if fit then
						local item = { key = at, label = words, note = "Saved search", run = function() open(at, words) end } --: is(item, palettes.Item)
						out[#out + 1] = { item = item, fit = fit > 3 and fit or nil, opens = at }
					end
				end
				add(out)
				ended()
				return nil
			end }, nil
		end } --: is(found, sources.Source)
		return found
	end } --: is(own, SavedSearches)
	return own
end
--: is_function(M.new, { Options }, { SavedSearches })

return M
