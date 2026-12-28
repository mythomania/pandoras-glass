-- Searches that a person saved, each as a place: a list (everything.search_rows) of what the search finds now, shown by everything.ways.trash as the things that they are:
-- a file or folder where it is, anything else as what is at its address. docs/properties.md, "A search saved as a place"
--
--   saved_searches.new(options) -> SavedSearches. options:
--     store: a things.store Store, where the saved words are kept, with what they were before. tools: results.Tools
--     look: everything.looking's, as the search window searches files. in_store(words, told, among): the things that the app's store keeps properties of and that fit
--       the words (everything.set_properties' find_kept); nil: there are none
--     path_of(at): the path of the file or folder at an address, or nil. folder(path): the folder there, for hearing of changes. roots(): the paths of the folders that `look` searches
--     begin(at, listing): makes the listing what is at this address (a line in web.reaching's `begins`)
--   SavedSearches:
--     all() -> the saved words, in the order in which they were saved. at_of(words) -> the address of the place for these words. words_at(at) -> the words of a place; nil: it isn't one
--     has(words). save(words, told), remove(words, told): told as everything.doing's Done, with a step that Undo takes back
--     changed(keys): the things with these keys (everything.set_properties' key_of) may be found or no longer found, such as after a property of theirs was set:
--       the lists that are followed search these again. nil: anything may be, and they search everything again
--     named(places) -> places, with each saved search by its address, and from then on with those that are saved later
--     source(id, label, scope, open) -> a Source of the search window (everything.sources): the saved searches, by their words
--   saved_searches.is_at(at) -> whether this is the address of such a place
--
-- A list searches when it's listed. While it's followed, a change is searched for by itself: after `changed` the things that it names, and after a change in one of
-- the searched folders or in a folder that has something found (the first MOST_FOLLOWED of them) the entry that the folder names, with what is in it. The work is for
-- what changed, not for what there is: the folders on the way to it are listed and it is read, and nothing else. Everything is searched again only when it isn't known
-- what changed (a kind was declared, a folder may have missed changes), and when the list is listed after nobody followed it.
-- What is new deeper in a searched folder, in a folder that has nothing found yet, is found at the next search of everything.
-- A search of everything has the search window's limits; what changes afterwards is added beyond them.
local looking = require("everything.looking")
local folders = require("folders.folder")
local doing = require("everything.doing")
local palettes = require("ui.palette")
local results = require("results")
local search_rows = require("everything.search_rows")
local set_properties = require("everything.set_properties")
local sources = require("everything.sources")
local stores = require("things.store")
local texts = require("unicode.texts")
local thing = require("everything.thing")

--: local Row = search_rows.Row
--: local Changes = search_rows.Changes
--: local Running = results.Running
--: Place = {
--:   name = String,
--:   empty = Optional(String),
--: }
--: Options = {
--:   store = stores.Store,
--:   tools = results.Tools,
--:   look = looking.Look,
--:   in_store = Optional(Function({ String, Function({ List(set_properties.Kept) }, {}), Optional(List(String)) }, {})),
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
--:   changed = Function({ Optional(List(String)) }, {}),
--:   named = Function({ Map(String, Place) }, { Map(String, Place) }),
--:   source = Function({ String, String, List(String), Function({ String, String }, {}) }, { sources.Source }),
--: }
-- What a change can be about. these: paths of things, each by itself. with_inside: paths of things with all that is in them. keys: of things whose
-- properties the store keeps
--: About = {
--:   these = List(String),
--:   with_inside = List(String),
--:   keys = List(String),
--: }
-- The same until it's searched for.
--: Stale = {
--:   these = Set(String),
--:   with_inside = Set(String),
--:   keys = Set(String),
--: }
-- One list. changed(keys): as SavedSearches', for this one
--: Made = {
--:   listing = search_rows.Listing,
--:   changed = Function({ Optional(List(String)) }, {}),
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

-- Where a row's thing is: its path, or its address if it isn't on a disk.
local function path_in(row)
	--: is(row, Row)
	local one = row.properties[1]
	return one and one.is == "text" and one.text or ""
end
--: is_function(path_in, { Row }, { String })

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
		-- What may be found or no longer found since the last search, if it's known what changed. is_stale: anything may be.
		local stale = { these = {}, with_inside = {}, keys = {} } --: is(stale, Stale)
		local ask, ask_about, current, look_at

		-- Follows the searched folders and those that have something found, while somebody follows the list. A folder tells the name of what changed in it.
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
				-- What has this name now can be a folder that was moved here, with all that is in it.
				followed[path] = follow and follow({ started = function(gap) if gap.can_have_missed_some then ask() end end, interrupted = function() end, heard = function(name)
					ask_about({ these = {}, with_inside = { (path == "/" and "" or path) .. "/" .. name }, keys = {} })
				end }) or { stop = function() end }
			end
		end
		--: is_function(follow_folders, {}, {})

		-- The row of the thing at an address, and whether the list doesn't have it yet: by its path, or by its address if it has none. called: what the search calls it.
		local function row_of(at, called)
			--: is(at, String); is(called, String)
			local path = o.path_of(at)
			local _, name = split(path or "")
			local where = path and name and path or thing.place(at)
			if where == "" then return nil, false end
			local key = key_of(where)
			local row = known[key]
			if row then return row, false end
			local new = { key = key, name = path and name or called, properties = { { is = "text", name = path and name and search_rows.PATH or search_rows.AT, text = where } } } --: is(new, Row)
			return new, true
		end
		--: is_function(row_of, { String, String }, { Optional(Row), Boolean })
		local function tell(changes)
			--: is(changes, Changes)
			for from = 1, math.max(#changes.rows, 1), PART do
				local part = { rows = {}, gone = from == 1 and changes.gone or {} } --: is(part, Changes)
				for i = from, math.min(from + PART - 1, #changes.rows) do part.rows[#part.rows + 1] = changes.rows[i] end
				for _, follower in ipairs({ unpack(followers) }) do follower.heard(part) end
			end
		end
		--: is_function(tell, { Changes }, {})
		local function ask_later()
			if is_asked or is_looking then return end
			is_asked = true
			tools.wake(function()
				is_asked = false
				if #followers == 0 or is_looking then return end
				if is_stale or not is_listed then return current(function() end) end
				local about = { these = {}, with_inside = {}, keys = {} } --: is(about, About)
				for path in pairs(stale.these) do about.these[#about.these + 1] = path end
				for path in pairs(stale.with_inside) do about.with_inside[#about.with_inside + 1] = path end
				for key in pairs(stale.keys) do about.keys[#about.keys + 1] = key end
				stale = { these = {}, with_inside = {}, keys = {} }
				if #about.these + #about.with_inside + #about.keys > 0 then look_at(about) end
			end, tools.now_ms() + math.max(PAUSE_MS, took_ms))
		end
		--: is_function(ask_later, {}, {})
		local function go_on()
			local heard = waiting
			waiting = {}
			for _, hear in ipairs(heard) do current(hear) end
			if is_stale or next(stale.these) or next(stale.with_inside) or next(stale.keys) then ask_later() end
		end
		--: is_function(go_on, {}, {})

		-- done(rows): what the search finds now, having searched everything. Followers hear what is different from before; if nothing is, they still hear, as a
		-- found item can be another size now.
		local function look(done)
			--: is(done, Function({ List(Row) }, {}))
			waiting[#waiting + 1] = done
			if is_looking then return end
			is_looking, is_stale, stale = true, false, { these = {}, with_inside = {}, keys = {} }
			local began = tools.now_ms()
			local now, found, changes = {}, {}, { rows = {}, gone = {} } --: is(now, Map(String, Row)); is(found, List(Row)); is(changes, Changes)
			local function take(at, called)
				--: is(at, String); is(called, String)
				local row, is_new = row_of(at, called)
				if not row or now[row.key] then return end
				if is_new then changes.rows[#changes.rows + 1] = row end
				now[row.key], found[#found + 1] = row, row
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
				if was_listed then tell(changes) end
				local heard = waiting
				waiting = {}
				for _, hear in ipairs(heard) do hear(found) end
				go_on()
			end
			--: is_function(ended, {}, {})
			local is_over = false
			o.look(words, function(some) for _, one in ipairs(some) do take(one.thing.at, one.thing.name) end end, function()
				if is_over then return end
				is_over = true
				ended()
			end, "indexed", nil)
			local in_store = o.in_store
			if not in_store then return ended() end
			in_store(words, function(some)
				for _, one in ipairs(some) do take(one.at, one.name) end
				ended()
			end, nil)
		end
		--: is_function(look, { Function({ List(Row) }, {}) }, {})

		-- The same for what a change can be about, and nothing else. Of these things, the list has afterwards what a search of everything would find; its other
		-- rows stay as they are, unread.
		function look_at(about)
			--: is(about, About)
			is_looking = true
			local began = tools.now_ms()
			local now, changes, has_known = {}, { rows = {}, gone = {} }, false --: is(now, Map(String, Row)); is(changes, Changes)
			local function is_meant(path)
				--: is(path, String)
				for _, one in ipairs(about.these) do if path == one then return true end end
				-- What isn't on a disk is a row by its address.
				for _, key in ipairs(about.keys) do if path == thing.place(key) then return true end end
				for _, one in ipairs(about.with_inside) do if path == one or path:sub(1, #one + 1) == one .. "/" then return true end end
				return false
			end
			--: is_function(is_meant, { String }, { Boolean })
			local function take(at, called)
				--: is(at, String); is(called, String)
				local row, is_new = row_of(at, called)
				-- A folder on the way to a path is found by its name as well, but wasn't asked about.
				if not row or now[row.key] or not is_meant(path_in(row)) then return end
				now[row.key] = row
				if is_new then changes.rows[#changes.rows + 1] = row else has_known = true end
			end
			--: is_function(take, { String, String }, {})
			local left = 2
			local function ended()
				left = left - 1
				if left > 0 then return end
				local still = {} --: is(still, List(Row))
				for _, row in ipairs(rows) do
					if now[row.key] or not is_meant(path_in(row)) then still[#still + 1] = row
					else changes.gone[#changes.gone + 1], known[row.key] = row.key, nil end
				end
				for _, row in ipairs(changes.rows) do still[#still + 1], known[row.key] = row, row end
				rows, is_looking, looked_ms = still, false, tools.now_ms()
				took_ms = looked_ms - began
				local is_other = #changes.rows + #changes.gone > 0
				if is_other then follow_folders() end
				-- A row that is still found can be another size now; a change to what isn't a row and doesn't become one is nothing to the list.
				if is_other or has_known then tell(changes) end
				go_on()
			end
			--: is_function(ended, {}, {})
			local is_over = false
			local function over()
				if is_over then return end
				is_over = true
				ended()
			end
			--: is_function(over, {}, {})
			if #about.these + #about.with_inside > 0 then
				o.look(words, function(some) for _, one in ipairs(some) do take(one.thing.at, one.thing.name) end end, over, "indexed", { these = about.these, with_inside = about.with_inside })
			else over() end
			local in_store = o.in_store
			if not in_store or #about.keys == 0 then return ended() end
			in_store(words, function(some)
				for _, one in ipairs(some) do take(one.at, one.name) end
				ended()
			end, about.keys)
		end

		function ask()
			is_stale = true
			ask_later()
		end
		function ask_about(about)
			--: is(about, About)
			for _, path in ipairs(about.these) do stale.these[path] = true end
			for _, path in ipairs(about.with_inside) do stale.with_inside[path] = true end
			for _, key in ipairs(about.keys) do stale.keys[key] = true end
			ask_later()
		end
		function current(done)
			--: is(done, Function({ List(Row) }, {}))
			if is_listed and not is_stale and not is_looking and #followers > 0 and tools.now_ms() - looked_ms < FRESH_MS then return done(rows) end
			look(done)
		end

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
				-- Nobody hears of changes from now on, so the next one who lists it searches everything.
				if #followers == 0 then
					is_stale, stale = true, { these = {}, with_inside = {}, keys = {} }
					follow_folders()
				end
			end }
		end } --: is(own, search_rows.Listing)
		local out = { listing = own, changed = function(keys)
			if #followers == 0 then return end
			if not keys then return ask() end
			-- A property is of the thing itself, not of what is in it.
			local about = { these = {}, with_inside = {}, keys = keys } --: is(about, About)
			for _, key in ipairs(keys) do
				local path = o.path_of(key)
				if path then about.these[#about.these + 1] = path end
			end
			ask_about(about)
		end } --: is(out, Made)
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
	end, changed = function(keys)
		for _, one in pairs(made) do one.changed(keys) end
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
