-- Searches a source with an index: the properties of its things are indexed once, and updated when they change. docs/finding.md explains the design.
--
--   indexed.new({ tools, filed, source, place, is_wanted, log, changed, apart }) -> an Indexed, or nil and why
--     apart: an Apart: the index is kept up to date somewhere else, by another Indexed of the same source and file (finding.keeping), so this one only searches, and passes on what it's told
--       and asked. state: what that one's `kept` gives. nil: this one indexes
--     place: a Place, for where the things are stored: is_encrypted, is_removable, needs_password: nil if unknown. If any of these is true or unknown, an index is only created if the user has allowed it for
--       this source (is_wanted), because the content could then be read from this computer's own disk
--       disk: its id in files.staying. If the user revokes that the disk is permanent, the owner of this index has to call give_up. nil: unknown, or not on a disk
--     filed: the index file for this source (finding.indexes). source: a finding.sources Source(T). log(line): never contains content of things. changed() (optional): state() may be another now
--   Indexed:
--     findable: returns the same as checking each thing (finding.by_asking). Each result was just fetched from the source again, and still matches. Until everything is indexed, the losses say what is missing
--     find_below(below, conditions, told, is_as_filed): as findable.find, only for things whose keys begin with `below`. is_as_filed: those that fitted when they were indexed, without another look: for what source.said tells
--     state(): is_whole: there has been a complete pass, so that the index knows everything but changes. is_known: all changes since are known. is_heard: and later ones will be. is_working. why: why it can't go on for now, or nil
--     find_several(keys, told): the things themselves, as in finding.sources
--     list_keys(below, conditions, most, told): Keys: the keys of things that fitted when they were indexed, at most that many, and whether those are all. The source isn't asked, so this costs what is found,
--       and suits what a key says itself, such as a name
--     list_left(most, told): keys of things whose texts aren't in the index in their current state, at most that many. To find in them, they have to be read
--     count(names, told): finding.filing's
--     look_up(keys, names, told): finding.filed's Known of each key, from the file alone: what was indexed with these names, and the stamp that the source gave then.
--       stamp "": it isn't indexed, or was by another version of the source
--     hold(so): from now on, texts aren't read for the index, and a first pass doesn't go on. Changes are still noticed, so what list_left tells stays complete
--     close(): stops indexing. The index is kept for the next time
--     kept(): a Kept: its state with what couldn't be listed. waiting(): the keys of things that may have changed and aren't in the index as they are now. queue(keys): these may have changed
--
--       If there may be changes since the source was last checked, there is a loss with that time (since_unix_seconds)
--     look_again(told): for "Reload": done once the source has been checked for all changes
--     take_out(keys, told): for things that were just permanently deleted. Done once their data can't be read from the file any more. give_up(told): closes the index and deletes its file
--
-- Indexing starts immediately and is done in small steps: first the list of things, then the texts that have to be read, TEXTS things or BYTES at a time. Searches take precedence.
local changes = require("finding.changes")
local filed_things = require("finding.filed")
local filing = require("finding.filing")
local finding = require("finding.finding")
local property = require("finding.property")
local results = require("results")
local sources = require("finding.sources")
local staying = require("files.staying")

local M = {}

--: local Running = results.Running
--: Tools = { now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}) }
--: extends(Tools, results.Tools)
-- Compares the disk of the path with the disk of the directory where the index would be stored. If both are on the same encrypted or removable disk, neither counts as encrypted or removable.
-- With a Staying, disks that are marked as permanent don't count as removable.
--: PlaceOf = Function({ String, String, Optional(staying.Staying) }, { Place })
--: Place = { is_encrypted = Optional(Boolean), is_removable = Optional(Boolean), needs_password = Optional(Boolean), disk = Optional(String) }
--: State = { is_whole = Boolean, is_known = Boolean, is_heard = Boolean, is_working = Boolean, why = Optional(String) }
--: Kept = { is_whole = Boolean, is_known = Boolean, is_heard = Boolean, is_working = Boolean, why = Optional(String), losses = List(results.Loss) }
--: Apart = { state = Function({}, { Kept }), list_waiting = Function({ Number, results.Told(List(String)) }, { Running }), queue = Function({ List(String) }, {}), look_again = Function({ results.Told(results.Nothing) }, { Running }), hold = Function({ Boolean }, {}), close = Function({}, {}) }
--: function Options(T) return { apart = Optional(Apart), changed = Optional(Function({}, {})), tools = Tools, place = Place, is_wanted = Boolean, filed = filing.Filed, source = sources.Source(T), log = Function({ String }, {}) } end
--: Keys = { keys = List(String), is_all = Boolean }
--: function Indexed(T) return { kept = Function({}, { Kept }), waiting = Function({}, { List(String) }), queue = Function({ List(String) }, {}), list_keys = Function({ String, List(property.Condition), Number, results.Told(Keys) }, { Running }), find_below = Function({ String, List(property.Condition), results.Told(results.Part(T)), Optional(Boolean) }, { Running }), state = Function({}, { State }), list_left = Function({ Number, results.Told(List(String)) }, { Running }),
--:     count = Function({ List(String), results.Told(filing.Counts) }, { Running }), hold = Function({ Boolean }, {}), find_several = sources.FindSeveral(T), findable = finding.Findable(T), look_again = Function({ results.Told(results.Nothing) }, { Running }), take_out = Function({ List(String), results.Told(results.Nothing) }, { Running }),
--:     give_up = Function({ results.Told(results.Nothing) }, { Running }), close = Function({}, {}),
--:     look_up = Function({ List(String), List(String), results.Told(List(filed_things.Known)) }, { Running }) } end

local function why_not(place)
	--: is(place, Place)
	if place.is_encrypted then return "it's on an encrypted disk" end
	if place.is_removable then return "it's on a removable disk" end
	if place.needs_password then return "it needs a password" end
	if place.is_encrypted == nil or place.is_removable == nil or place.needs_password == nil then return "unknown whether it's encrypted, removable or needs a password" end
	return nil
end
--: is_function(why_not, { Place }, { Optional(String) })

-- The maximum number of things per batch, and of bytes of text.
local PIECE, BYTES = 32, 2 ^ 20
-- How many things have their texts read for one put.
local TEXTS = 256
-- The delay before retrying after an error, if the source doesn't specify one.
local AGAIN_MS = 60 * 1000

function M.new(options)
	--: is(options, Options(T))
	local reason = why_not(options.place)
	if reason and not options.is_wanted then return nil, reason .. ": its content isn't indexed without your permission" end
	local tools, filed, source, apart = options.tools, options.filed, options.source, options.apart
	-- Whether changes are known: false until the first complete pass since the start, and after a gap in change notifications.
	-- has_begun: whether is_whole is known. current: what was taken from the queue and isn't in the index yet.
	local is_known, is_whole, is_held, has_begun, current = false, false, false, false, {}
	--: is(is_whole, Boolean); is(is_held, Boolean); is(has_begun, Boolean); is(current, List(String))
	local is_closed, is_busy, is_pass_wanted, are_texts_wanted, steps, last_why, following = false, false, true, true, results.steps(), nil, nil
	--: is(is_closed, Boolean); is(is_busy, Boolean); is(is_pass_wanted, Boolean); is(are_texts_wanted, Boolean); is(last_why, Optional(String)); is(following, Optional(Running))
	local function say_changed()
		local changed = options.changed
		if changed and not is_closed then changed() end
	end
	-- The things that may have changed, in order and without duplicates.
	local queue, is_queued, listing_losses = {}, {}, {}
	--: is(queue, List(String)); is(is_queued, Set(String)); is(listing_losses, List(results.Loss))
	-- waiting: callbacks for the end of the next pass. served: callbacks for the end of the current pass, which were there before it started.
	local waiting, served = {}, {}
	--: is(waiting, List(results.Told(results.Nothing))); is(served, List(results.Told(results.Nothing)))
	local work

	local function wake(ms)
		--: is(ms, Number)
		tools.wake(work, tools.now_ms() + ms)
	end
	local function put_in_queue(keys)
		--: is(keys, List(String))
		if apart then return apart.queue(keys) end
		for _, key in ipairs(keys) do
			if not is_queued[key] then
				is_queued[key] = true
				queue[#queue + 1] = key
			end
		end
		if not is_busy then wake(0) end
	end
	--: is_function(put_in_queue, { List(String) }, {})

	-- The prefix of stamps in the file. A new version of the source therefore changes all stamps.
	local begin = source.version .. "\0"
	local function without(text)
		--: is(text, String)
		return text:sub(1, #begin) == begin and text:sub(#begin + 1) or ""
	end
	local function with(stamp)
		--: is(stamp, String)
		return stamp ~= "" and begin .. stamp or ""
	end

	local function ended()
		is_busy, last_why, current = false, nil, {}
		wake(0)
		say_changed()
	end
	local function fail(trouble)
		--: is(trouble, results.Trouble)
		is_busy = false
		if is_closed or trouble.is == "stopped" then return end
		local why = results.why(trouble)
		if why ~= last_why then options.log("the index isn't complete for now: " .. why) end
		last_why = why
		-- The index can have been made anew, or another copy of the program can have written to it.
		is_pass_wanted = true
		say_changed()
		wake(trouble.is == "not now" and trouble.again_in_ms or AGAIN_MS)
	end
	--: is_function(fail, { results.Trouble }, {})

	local function filed_or_fail(next_)
		--: is(next_, Function({}, {}))
		return function(result)
			--: is(result, results.Result(results.Nothing))
			if result.is == "done" then next_() else fail(result) end
		end
	end
	--: is_function(filed_or_fail, { Function({}, {}) }, { results.Told(results.Nothing) })

	-- Indexes the properties of each, without the texts that have to be read.
	local function file(changed, next_)
		--: is(changed, List(changes.Changed(T))); is(next_, Function({}, {}))
		local at = 0
		local function go_on()
			local some, size = {}, 0
			--: is(some, List(filed_things.Thing))
			local function put(one)
				--: is(one, filed_things.Thing)
				some[#some + 1] = one
				for _, own in ipairs(one.properties or {}) do size = size + (own.is == "text" and #own.text or 0) end
			end
			local function next_thing()
				at = at + 1
				local one = changed[at]
				-- It will be processed from the queue anyway, and may have been removed since it was listed.
				if one and is_queued[one.key] then return next_thing() end
				if not one or #some >= PIECE or size > BYTES then
					at = at - 1
					if #some == 0 then return next_() end
					return steps.now(filed.put(some, filed_or_fail(go_on)))
				end
				local thing = one.thing
				if thing == nil then
					put({ key = one.key, stamp = with(one.stamp), properties = nil, unread = {} })
					return next_thing()
				end
				return source.ask_for(steps, thing, function(trouble)
					if trouble.is ~= "failed" then return fail(trouble) end
					local loss = { what = "an item's properties", why = trouble.why } --: is(loss, results.Loss)
					listing_losses[#listing_losses + 1] = loss
					put({ key = one.key, stamp = "", properties = {}, unread = {} })
					return next_thing()
				end, function(properties, unread)
					local names = {}
					--: is(names, List(String))
					for i, text in ipairs(unread or {}) do names[i] = text.name end
					are_texts_wanted = are_texts_wanted or #names > 0
					put({ key = one.key, stamp = with(one.stamp), properties = properties, unread = names })
					return next_thing()
				end)
			end
			--: is_function(next_thing, {}, {})
			next_thing()
		end
		--: is_function(go_on, {}, {})
		go_on()
	end
	--: is_function(file, { List(changes.Changed(T)), Function({}, {}) }, {})

	local function ask_again()
		is_pass_wanted = true
		if not is_busy then work() end
	end
	local function tell_served(result)
		--: is(result, results.Result(results.Nothing))
		local all = served
		served = {}
		for _, told in ipairs(all) do told(result) end
	end
	--: is_function(tell_served, { results.Result(results.Nothing) }, {})

	local function list_changes()
		is_pass_wanted = false
		served, waiting = waiting, {}
		local looked_at = tools.unix_time()
		local function again(trouble)
			--: is(trouble, results.Trouble)
			is_pass_wanted, is_known = true, false
			tell_served(trouble)
			fail(trouble)
		end
		local losses, is_all = {}, true
		--: is(losses, List(results.Loss)); is(is_all, Boolean)
		steps.now(filed.begin_pass(function(begun)
			if begun.is ~= "done" then return again(begun) end
			is_whole = begun.value.is_whole
			if is_held and not is_whole then
				is_pass_wanted, is_busy = true, false
				tell_served({ is = "not now", why = "indexing is paused", again_in_ms = AGAIN_MS })
				return say_changed()
			end
			say_changed()
			local known = { token = without(begun.value.token), list_stamps = function(keys, told)
				return filed.stamps(keys, function(stamps)
					if stamps.is ~= "done" then return told(stamps) end
					local all = {}
					--: is(all, List(String))
					for i, one in ipairs(stamps.value) do all[i] = without(one) end
					told(results.done(all))
				end)
			end } --: is(known, changes.Known)
			local function hear(part)
				--: is(part, results.Result(changes.Changes(T)))
				if part.is ~= "done" then return again(part) end
				local new = part.value
				for _, one in ipairs(new.losses) do losses[#losses + 1] = one end
				is_all = is_all and new.is_all
				file(new.changed, function()
					local same = new.same
					for _, one in ipairs(new.changed) do if is_queued[one.key] then same[#same + 1] = one.key end end
					steps.now(filed.keep(same, filed_or_fail(function()
						steps.now(filed.keep_below(new.unknown_below, filed_or_fail(function()
							steps.now(filed.take_out(new.gone, source.is_tree, filed_or_fail(function()
								local more = new.list_more
								if more then return steps.now(more(hear)) end
								steps.now(filed.end_pass(with(new.token), is_all, looked_at, filed_or_fail(function()
									listing_losses, is_known, is_whole = losses, not is_pass_wanted, true
									if not following then tools.wake(ask_again, tools.now_ms() + source.again_ms) end
									ended()
									tell_served(results.nothing)
								end)))
							end)))
						end)))
					end)))
				end)
			end
			--: is(hear, results.Told(changes.Changes(T)))
			steps.now(source.list_changes(known, hear))
		end))
	end
	--: is_function(list_changes, {}, {})

	local function look_again(keys)
		--: is(keys, List(String))
		steps.now(source.find_several(keys, function(found)
			if found.is ~= "done" then
				put_in_queue(keys)
				return fail(found)
			end
			local gone, there = {}, {}
			--: is(gone, List(String)); is(there, List(changes.Changed(T)))
			for _, key in ipairs(keys) do
				local one = found.value.there[key]
				if one then there[#there + 1] = { key = key, stamp = one.stamp, thing = one.thing } elseif not found.value.losses[key] then gone[#gone + 1] = key end
			end
			file(there, function()
				if #gone == 0 then return ended() end
				steps.now(filed.take_out(gone, source.is_tree, filed_or_fail(ended)))
			end)
		end))
	end
	--: is_function(look_again, { List(String) }, {})

	-- Some at a time: each put is a transaction, and each question a turn of the process that answers it.
	local function read_texts()
		steps.now(filed.list_unread(TEXTS, function(listed)
			if listed.is ~= "done" then return fail(listed) end
			local keys = listed.value
			if #keys == 0 then
				are_texts_wanted = false
				return ended()
			end
			steps.now(source.find_several(keys, function(found)
				if found.is ~= "done" then return fail(found) end
				local some, gone, failed, size, at = {}, {}, {}, 0, 0
				--: is(some, List(filed_things.Thing)); is(gone, List(String)); is(failed, List(String))
				local function give_up(k)
					--: is(k, Number)
					local key = failed[k]
					if not key then return ended() end
					steps.now(filed.give_up(key, filed_or_fail(function() give_up(k + 1) end)))
				end
				--: is_function(give_up, { Number }, {})
				local function take_out()
					if #gone == 0 then return give_up(1) end
					steps.now(filed.take_out(gone, source.is_tree, filed_or_fail(function() give_up(1) end)))
				end
				local function finish()
					if #some == 0 then return take_out() end
					steps.now(filed.put(some, filed_or_fail(take_out)))
				end
				local function next_key()
					at = at + 1
					local key = keys[at]
					-- What is left stays unread, and comes with the next ones.
					if not key or size > BYTES then return finish() end
					local one = found.value.there[key]
					if found.value.losses[key] then
						failed[#failed + 1] = key
						return next_key()
					end
					local thing = one and one.thing
					if not one or thing == nil then
						gone[#gone + 1] = key
						return next_key()
					end
					local stamp = one.stamp
					local function trouble(result)
						--: is(result, results.Trouble)
						if result.is ~= "failed" then return fail(result) end
						failed[#failed + 1] = key
						next_key()
					end
					--: is_function(trouble, { results.Trouble }, {})
					source.ask_for(steps, thing, trouble, function(properties, unread)
						local all, n = {}, 0
						--: is(all, List(property.Property))
						for i, own in ipairs(properties) do all[i] = own end
						local function next_text()
							n = n + 1
							local text = (unread or {})[n]
							local said = source.said
							if not text and said then for _, own in ipairs(said(thing)) do all[#all + 1] = own end end
							if not text then
								some[#some + 1] = { key = key, stamp = with(stamp), properties = all, unread = {} }
								return next_key()
							end
							return steps.now(text.read(function(read)
								if read.is ~= "done" then return trouble(read) end
								local own = read.value
								if own then all[#all + 1], size = { is = "text", name = text.name, text = own }, size + #own end
								next_text()
							end))
						end
						--: is_function(next_text, {}, {})
						next_text()
					end)
				end
				--: is_function(next_key, {}, {})
				next_key()
			end))
		end))
	end
	--: is_function(read_texts, {}, {})

	work = function()
		if is_closed or is_busy then return end
		if is_held and is_pass_wanted and not is_whole and has_begun then return end
		if not is_pass_wanted and #queue == 0 and (is_held or not are_texts_wanted) then return end
		is_busy = true
		if is_pass_wanted then
			has_begun = true
			return list_changes()
		end
		if #queue == 0 then return read_texts() end
		local some = {}
		--: is(some, List(String))
		while #queue > 0 and #some < PIECE do
			local key = table.remove(queue) or ""
			is_queued[key] = nil
			some[#some + 1] = key
		end
		current = some
		look_again(some)
	end

	local function kept()
		if apart then return apart.state() end
		local own = { is_whole = is_whole, is_known = is_known, is_heard = source.is_heard(), is_working = is_busy, why = last_why, losses = listing_losses } --: is(own, Kept)
		return own
	end
	--: is_function(kept, {}, { Kept })
	local function find_below(below, conditions, told, is_as_filed)
		--: is(is_as_filed, Optional(Boolean)); is(below, String); is(conditions, List(property.Condition)); is(told, results.Told(results.Part(T)))
		local function hear(asking, tell, is_first)
			--: is(asking, results.Steps); is(tell, results.Told(results.Part(T))); is(is_first, Boolean)
			return function(answer)
				--: is(answer, results.Result(filing.Answer))
				if answer.is ~= "done" then return tell(answer) end
				local own, go_on = answer.value, answer.value.go_on
				local losses, all, keys = {}, {}, {}
				--: is(losses, List(results.Loss)); is(all, List(T)); is(keys, List(String))
				local now = kept()
				if is_first then for i, one in ipairs(now.losses) do losses[i] = one end end
				for i, one in ipairs(own.found) do keys[i] = one.key end
				-- Skips empty parts.
				if #keys + #losses == 0 and go_on then return asking.now(go_on(hear(asking, tell, false))) end
				if not go_on then
					local since = own.looked_at_unix_seconds
					if not since then losses[#losses + 1] = { what = "items not indexed yet", why = "the index is being created" } end
					if since and not now.is_known then losses[#losses + 1] = { what = "anything added or changed since the last check", why = now.why or "it's being checked again", since_unix_seconds = since }
					elseif since and not now.is_heard then losses[#losses + 1] = { what = "anything added or changed since the last check", why = "no change notifications; it's checked periodically", since_unix_seconds = since } end
					for _, one in ipairs(own.unread) do
						local depends = false
						for _, wanted in ipairs(conditions) do depends = depends or property.depends_on(wanted, one.name) end
						if depends and one.count > 0 then losses[#losses + 1] = { what = ('items whose "%s" hasn\'t been read yet: %d'):format(one.name, one.count), why = "the index is still being created" } end
						if depends and one.count_failed > 0 then losses[#losses + 1] = { what = ('items whose "%s" can\'t be read: %d'):format(one.name, one.count_failed), why = "it's damaged, locked, too large, or you don't have permission to read it" } end
					end
				end
				local at = 0
				local function finish()
					tell(results.part(all, go_on and function(told_more)
						local later = results.steps()
						later.now(go_on(hear(later, told_more, false)))
						return later.running
					end or nil, losses))
				end
				if #keys == 0 then return finish() end
				asking.now(source.find_several(keys, function(found)
					if found.is ~= "done" then return tell(found) end
					local others = {}
					--: is(others, List(String))
					local function next_one()
						at = at + 1
						local key = keys[at]
						if not key then
							if #others > 0 then put_in_queue(others) end
							return finish()
						end
						local one, why, known = found.value.there[key], found.value.losses[key], own.found[at]
						if why then losses[#losses + 1] = { what = "a previous result", why = why } end
						local thing = one and one.thing
						if not one or thing == nil then
							if not why then others[#others + 1] = key end
							return next_one()
						end
						if is_as_filed or one.stamp ~= "" and known and with(one.stamp) == known.stamp then
							all[#all + 1] = thing
							return next_one()
						end
						if one.stamp ~= "" then others[#others + 1] = key end
						return source.ask_for(asking, thing, function(trouble)
							if trouble.is ~= "failed" then return tell(trouble) end
							losses[#losses + 1] = { what = "an item's properties", why = trouble.why }
							return next_one()
						end, function(properties, unread)
							return finding.look(asking, properties, unread, conditions, tell, function(fits, loss)
								if fits then all[#all + 1] = thing end
								losses[#losses + 1] = loss
								return next_one()
							end)
						end)
					end
					--: is_function(next_one, {}, {})
					next_one()
				end))
			end
		end
		--: is_function(hear, { results.Steps, results.Told(results.Part(T)), Boolean }, { results.Told(filing.Answer) })
		local asking = results.steps()
		asking.now(filed.search(conditions, below, hear(asking, told, true)))
		return asking.running
	end
	--: is_function(find_below, { String, List(property.Condition), results.Told(results.Part(T)), Optional(Boolean) }, { Running })
	local function find(conditions, told) return find_below("", conditions, told) end
	--: is_function(find, { List(property.Condition), results.Told(results.Part(T)) }, { Running })
	local function list_keys(below, conditions, most, told)
		--: is(below, String); is(conditions, List(property.Condition)); is(most, Number); is(told, results.Told(Keys))
		local asking, keys = results.steps(), {} --: is(keys, List(String))
		local function hear(answer)
			--: is(answer, results.Result(filing.Answer))
			if answer.is ~= "done" then return told(answer) end
			for _, one in ipairs(answer.value.found) do if #keys < most then keys[#keys + 1] = one.key end end
			local go_on = answer.value.go_on
			if go_on and #keys < most then return asking.now(go_on(hear)) end
			local all = { keys = keys, is_all = go_on == nil } --: is(all, Keys)
			told(results.done(all))
		end
		--: is(hear, results.Told(filing.Answer))
		asking.now(filed.search(conditions, below, hear))
		return asking.running
	end
	--: is_function(list_keys, { String, List(property.Condition), Number, results.Told(Keys) }, { Running })

	local follow = source.follow
	if follow and not apart then
		following = follow(function(keys, was_gap)
			if is_closed then return end
			if keys then return put_in_queue(keys) end
			is_pass_wanted, is_known = true, is_known and not was_gap
			if not is_busy then wake(0) end
		end, function()
			following, is_pass_wanted, is_known = nil, true, false
			if not is_busy then wake(0) end
		end)
	end
	if not apart then wake(0) end
	local function waiting_now()
		local all, waiting_keys = {}, source.list_waiting --: is(all, List(String))
		for _, list in ipairs({ queue, current, waiting_keys and waiting_keys() or {} }) do
			for _, key in ipairs(list) do all[#all + 1] = key end
		end
		return all
	end
	--: is_function(waiting_now, {}, { List(String) })
	local function close()
		is_closed = true
		if apart then apart.close() end
		tools.wake(work, nil)
		tools.wake(ask_again, nil)
		steps.running.stop()
		if following then following.stop() end
		local all = waiting
		waiting = {}
		for _, told in ipairs(all) do told({ is = "stopped" }) end
		tell_served({ is = "stopped" })
	end
	return { kept = kept, waiting = waiting_now, queue = put_in_queue, list_keys = list_keys, find_several = source.find_several, find_below = find_below, state = function()
		local now = kept()
		return { is_whole = now.is_whole, is_known = now.is_known, is_heard = now.is_heard, is_working = now.is_working, why = now.why }
	end, count = filed.count, look_up = function(keys, names, told)
		return filed.look_up(keys, names, function(known)
			if known.is ~= "done" then return told(known) end
			local all = {} --: is(all, List(filed_things.Known))
			for i, one in ipairs(known.value) do all[i] = { stamp = without(one.stamp), properties = one.properties } end
			told(results.done(all))
		end)
	end, hold = function(so)
		if apart then return apart.hold(so) end
		is_held = so
		if not is_busy then wake(0) end
	end, list_left = function(most, told)
		local asking = results.steps()
		local function tell_with(first)
			--: is(first, List(String))
			asking.now(filed.list_left(most, function(listed)
				if listed.is ~= "done" then return told(listed) end
				local all, taken = {}, {}
				--: is(all, List(String)); is(taken, Set(String))
				for _, list in ipairs({ first, listed.value }) do
					for _, key in ipairs(list) do
						if not taken[key] and #all < most then all[#all + 1], taken[key] = key, true end
					end
				end
				told(results.done(all))
			end))
		end
		--: is_function(tell_with, { List(String) }, {})
		if apart then
			asking.now(apart.list_waiting(most, function(listed)
				if listed.is ~= "done" then return told(listed) end
				tell_with(listed.value)
			end))
		else tell_with(waiting_now()) end
		return asking.running
	end, findable = { find = find }, look_again = function(told)
		if apart then return apart.look_again(told) end
		waiting[#waiting + 1] = told
		is_pass_wanted = true
		if not is_busy then wake(0) end
		return { stop = function()
			for _, all in ipairs({ waiting, served }) do
				for i, one in ipairs(all) do
					if one == told then
						local stopped = { is = "stopped" } --: is(stopped, results.Result(results.Nothing))
						table.remove(all, i)
						return told(stopped)
					end
				end
			end
		end }
	end, take_out = function(keys, told)
		-- They may be in the batch that is being indexed right now, so they are checked again afterwards.
		put_in_queue(keys)
		return filed.take_out(keys, source.is_tree, told)
	end, give_up = function(told)
		close()
		return filed.delete(told)
	end, close = function()
		close()
		filed.close()
	end }, nil
end
--: is_function(M.new, { Options(T) }, { Optional(Indexed(T)), Optional(String) })

return M
