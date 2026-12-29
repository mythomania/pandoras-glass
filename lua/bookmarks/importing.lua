-- Bringing the bookmarks of a source (bookmarks.source) into the app's store as things with properties: each is the thing whose key is its address, as
-- finding.settable_in_store keeps the properties of what can't keep them itself. Nothing is asked of the source here, and nothing is written to it.
--
-- A bookmark here is the property "bookmark" with the source's name as its text; title, folder, tags and the time it was added are properties beside it.
-- What an import brought is remembered for each source, by the bookmark's id, so that the next one can tell what is new there from what was changed here:
--   one that the source didn't have before: its properties are added to the thing at its address. A title or a time that the thing has already stays
--   one that is as it was in the source: nothing, so what a person changed or removed here since stays changed or removed
--   one that the source changed (title, folder, tags, address): what it lost is taken from the thing, if it still has it as it was brought, and what it got is added.
--     Only if the thing still has "bookmark" for this source: removing that here means that the person doesn't want it from there any more
--   one that the source no longer has: nothing is removed here. It is forgotten, so it would be new if the source had it again
--
--   importing.new({ kept, store }) -> Importing. kept: a finding.settable_in_store InStore. store: the things.store Store that it keeps them in
--   Importing:
--     run(id, said, bookmarks, told): id, said: the source's. told: how many were added and changed, and the step to take it back and to do it again; `step` is nil
--       if nothing changed here. Taking it back takes what was added from the things that still have it, puts back what was taken, and forgets the import
local lines = require("marks.lines")
local property = require("finding.property")
local results = require("results")
local settable = require("finding.settable")
local settable_in_store = require("finding.settable_in_store")
local sources = require("bookmarks.source")
local stores = require("things.store")

local M = {}

--: local Property = property.Property
--: Options = {
--:   kept = settable_in_store.InStore,
--:   store = stores.Store,
--: }
--: Step = {
--:   back = Function({ Function({ Optional(String) }, {}) }, {}),
--:   forth = Function({ Function({ Optional(String) }, {}) }, {}),
--: }
--: Imported = {
--:   added = Number,
--:   changed = Number,
--:   step = Optional(Step),
--: }
--: Importing = { run = Function({ String, String, List(sources.Bookmark), results.Told(Imported) }, { results.Running }) }
-- What an import brought for one bookmark.
--: Seen = {
--:   address = String,
--:   properties = List(Property),
--: }
-- What an import did to one thing.
--: Did = {
--:   key = String,
--:   taken = List(Property),
--:   put = List(Property),
--: }

M.FLAG = "bookmark"
local KIND = "bookmark import"
-- In what is remembered of a bookmark, its address is the first property, under this name.
local ADDRESS = "address"
-- A thing has one of each of these.
local ONE = { title = true, added_at = true } --: is(ONE, Map(String, Boolean))

local function has(list, one)
	--: is(list, List(Property)); is(one, Property)
	for _, other in ipairs(list) do if settable.is_same(one, other) then return true end end
	return false
end
--: is_function(has, { List(Property), Property }, { Boolean })

local function is_same_set(list, other)
	--: is(list, List(Property)); is(other, List(Property))
	if #list ~= #other then return false end
	for _, one in ipairs(list) do if not has(other, one) then return false end end
	return true
end
--: is_function(is_same_set, { List(Property), List(Property) }, { Boolean })

local function read_seen(text)
	--: is(text, Optional(String))
	local seen = {} --: is(seen, Map(String, Seen))
	for _, entry in ipairs((lines.read(text or ""))) do
		local first, rest = entry.properties[1], {} --: is(rest, List(Property))
		for i = 2, #entry.properties do rest[#rest + 1] = entry.properties[i] end
		if first and first.is == "text" then if first.name == ADDRESS then seen[entry.note] = { address = first.text, properties = rest } end else continue end
	end
	return seen
end
--: is_function(read_seen, { Optional(String) }, { Map(String, Seen) })

function M.new(o)
	--: is(o, Options)
	local kept, store = o.kept, o.store

	local function run(id, said, bookmarks, told)
		--: is(id, String); is(said, String); is(bookmarks, List(sources.Bookmark)); is(told, results.Told(Imported))
		local record = store.named(KIND .. "\0" .. id)
		local text_before = record.text("seen")
		local seen = read_seen(text_before)
		local flag = { is = "text", name = M.FLAG, text = said } --: is(flag, Property)

		-- A file can have the same address twice, in two folders: one bookmark with both.
		local all, by_id = {}, {} --: is(all, List(sources.Bookmark)); is(by_id, Map(String, sources.Bookmark))
		-- What the source has for an address now: an import doesn't take that from the thing there, whichever bookmark lost it.
		local wanted = {} --: is(wanted, Map(String, List(Property)))
		for _, one in ipairs(bookmarks) do
			local known = by_id[one.id]
			local same = known
			if not same then
				local new = { id = one.id, address = one.address, properties = { flag } } --: is(new, sources.Bookmark)
				same = new
			end
			local at = wanted[same.address] or { flag }
			for _, each in ipairs(one.properties) do
				if not has(same.properties, each) then same.properties[#same.properties + 1] = each end
				if not has(at, each) then at[#at + 1] = each end
			end
			wanted[same.address] = at
			if not known then all[#all + 1], by_id[one.id] = same, same end
		end

		local now, did, order = {}, {}, {} --: is(now, Map(String, List(Property))); is(did, Map(String, Did)); is(order, List(String))
		local function of(key)
			--: is(key, String)
			local list = now[key]
			if list then return list end
			local new = {} --: is(new, List(Property))
			for i, one in ipairs(kept.held(key)) do new[i] = one end
			now[key], did[key], order[#order + 1] = new, { key = key, taken = {}, put = {} }, key
			return new
		end
		--: is_function(of, { String }, { List(Property) })
		local function take(key, one)
			--: is(key, String); is(one, Property)
			local list, noted = of(key), did[key]
			if has(wanted[key] or {}, one) then return false end
			for i, other in ipairs(list) do
				if settable.is_same(one, other) then
					table.remove(list, i)
					if noted then noted.taken[#noted.taken + 1] = one end
					return true
				end
			end
			return false
		end
		--: is_function(take, { String, Property }, { Boolean })
		local function put(key, one)
			--: is(key, String); is(one, Property)
			local list, noted = of(key), did[key]
			for _, other in ipairs(list) do if settable.is_same(one, other) or ONE[one.name] and other.name == one.name then return false end end
			list[#list + 1] = one
			if noted then noted.put[#noted.put + 1] = one end
			return true
		end
		--: is_function(put, { String, Property }, { Boolean })

		local added, changed, written = 0, 0, {} --: is(written, List(String))
		for _, one in ipairs(all) do
			local before, is_changed = seen[one.id], false
			if not before then
				for _, each in ipairs(one.properties) do is_changed = put(one.address, each) or is_changed end
				if is_changed then added = added + 1 end
			elseif before.address ~= one.address or not is_same_set(before.properties, one.properties) then
				local is_moved = before.address ~= one.address
				local was_flag = flag
				for _, each in ipairs(before.properties) do if each.name == M.FLAG then was_flag = each end end
				if has(of(before.address), was_flag) then
					for _, each in ipairs(before.properties) do if is_moved or not has(one.properties, each) then is_changed = take(before.address, each) or is_changed end end
					for _, each in ipairs(one.properties) do if is_moved or not has(before.properties, each) then is_changed = put(one.address, each) or is_changed end end
					if is_changed then changed = changed + 1 end
				end
			end
			local line = { { is = "text", name = ADDRESS, text = one.address } } --: is(line, List(Property))
			for _, each in ipairs(one.properties) do line[#line + 1] = each end
			written[#written + 1] = lines.write(one.id, line) or ""
		end
		local text_after = #written > 0 and table.concat(written) or nil

		local steps, after = {}, {} --: is(steps, List(Did)); is(after, List(settable_in_store.Held))
		for _, key in ipairs(order) do
			local noted, list = did[key], now[key]
			if noted and list and #noted.taken + #noted.put > 0 then steps[#steps + 1], after[#after + 1] = noted, { key = key, properties = list } end
		end
		local function remember(text)
			--: is(text, Optional(String))
			return function()
				record.set("kind", KIND)
				record.set("about", id)
				record.set("seen", text)
			end
		end
		--: is_function(remember, { Optional(String) }, { Function({}, {}) })
		-- Each thing as it is by then, without what the step put there and with what it took, or the other way round.
		local function walk(is_back, hear)
			--: is(is_back, Boolean); is(hear, Function({ Optional(String) }, {}))
			local to = {} --: is(to, List(settable_in_store.Held))
			for _, step in ipairs(steps) do
				local gone, come = is_back and step.put or step.taken, is_back and step.taken or step.put
				local list = {} --: is(list, List(Property))
				for _, one in ipairs(kept.held(step.key)) do if not has(gone, one) then list[#list + 1] = one end end
				for _, one in ipairs(come) do
					local is_there = false
					for _, other in ipairs(list) do is_there = is_there or settable.is_same(one, other) or ONE[one.name] and other.name == one.name or false end
					if not is_there then list[#list + 1] = one end
				end
				to[#to + 1] = { key = step.key, properties = list }
			end
			kept.put_all(to, is_back and "Take back a bookmark import" or "Import bookmarks", remember(is_back and text_before or text_after), function(done) hear(done.is ~= "done" and results.why(done) or nil) end)
		end
		--: is_function(walk, { Boolean, Function({ Optional(String) }, {}) }, {})

		if #after == 0 and text_after == text_before then
			local none = { added = 0, changed = 0, step = nil } --: is(none, Imported)
			told(results.done(none))
			return { stop = function() end }
		end
		return kept.put_all(after, "Import bookmarks", remember(text_after), function(done)
			if done.is ~= "done" then return told(done) end
			local step = #after > 0 and { back = function(hear) walk(true, hear) end, forth = function(hear) walk(false, hear) end } or nil --: is(step, Optional(Step))
			local imported = { added = added, changed = changed, step = step } --: is(imported, Imported)
			told(results.done(imported))
		end)
	end
	--: is_function(run, { String, String, List(sources.Bookmark), results.Told(Imported) }, { results.Running })

	local own = { run = run } --: is(own, Importing)
	return own
end
--: is_function(M.new, { Options }, { Importing })

return M
