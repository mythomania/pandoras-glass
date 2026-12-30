-- Searches a source with an index: the properties of its things are indexed once, and updated when they change. docs/finding.md explains the design.
--
--   indexed.new({ tools, filed, source, place, is_wanted, log, changed, apart }) -> an Indexed, or nil and why
--     apart: an Apart: the index is kept up to date somewhere else, by another Indexed of the same source and file (search.index_maintenance), so this one only searches, and passes on what it's told
--       and asked. state: what that one's `kept` gives. nil: this one indexes
--     place: a Place, for where the things are stored: is_encrypted, is_removable, needs_password: nil if unknown. If any of these is true or unknown, an index is only created if the user has allowed it for
--       this source (is_wanted), because the content could then be read from this computer's own disk
--       disk: its id in files.permanent_drives. If the user revokes that the disk is permanent, the owner of this index has to call give_up. nil: unknown, or not on a disk
--     filed: the index file for this source (search.indexes). source: a search.index_source Source(T). log(line): never contains content of things. changed() (optional): state() may be another now
--   Indexed:
--     findable: returns the same as checking each thing (finding.by_asking). Each result was just fetched from the source again, and still matches. Until everything is indexed, the losses say what is missing
--     find_below(below, conditions, told, is_as_filed): as findable.find, only for things whose keys begin with `below`. is_as_filed: those that fitted when they were indexed, without another look: for what source.said tells
--     state(): is_whole: there has been a complete pass, so that the index knows everything but changes. is_known: all changes since are known. is_heard: and later ones will be. is_working. why: why it can't go on for now, or nil
--     find_several(keys, told): the things themselves, as in search.index_source
--     list_keys(below, conditions, most, told): Keys: the keys of things that fitted when they were indexed, at most that many, and whether those are all. The source isn't asked, so this costs what is found,
--       and suits what a key says itself, such as a name
--     list_left(most, told): keys of things whose texts aren't in the index in their current state, at most that many. To find in them, they have to be read
--     count(names, told): search.index_process's
--     look_up(keys, names, told): search.index_file's Known of each key, from the file alone: what was indexed with these names, and the stamp that the source gave then.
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
local changes = require("search.change_detection")
local filed_things = require("search.index_file")
local filing = require("search.index_process")
local finding = require("search.searchable")
local property = require("search.property")
local results = require("results")
local sources = require("search.index_source")
local staying = require("files.permanent_drives")

local M = {}

--: local Running = results.Operation
--: EventLoopWithUnixTime = { now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}) }
--: extends(EventLoopWithUnixTime, results.EventLoop)
-- Compares the disk of the path with the disk of the directory where the index would be stored. If both are on the same encrypted or removable disk, neither counts as encrypted or removable.
-- With a Staying, disks that are marked as permanent don't count as removable.
--: GetStorageProperties = Function({ String, String, Optional(staying.PermanentDrives) }, { StorageProperties })
--: StorageProperties = { is_encrypted = Optional(Boolean), is_removable = Optional(Boolean), needs_password = Optional(Boolean), disk = Optional(String) }
--: State = { has_completed_pass = Boolean, is_known = Boolean, is_notified_immediately = Boolean, is_working = Boolean, error_message = Optional(String) }
--: Kept = { is_whole = Boolean, is_known = Boolean, is_heard = Boolean, is_working = Boolean, why = Optional(String), losses = List(results.DataLoss) }
--: Apart = { state = Function({}, { Kept }), list_waiting = Function({ Number, results.ResultCallback(List(String)) }, { Running }), queue = Function({ List(String) }, {}), look_again = Function({ results.ResultCallback(results.NoValue) }, { Running }), hold = Function({ Boolean }, {}), close = Function({}, {}) }
--: function Options(T) return { remote_indexer = Optional(Apart), on_state_changed = Optional(Function({}, {})), event_loop = EventLoopWithUnixTime, storage_properties = StorageProperties, is_allowed_by_user = Boolean, index_file = filing.IndexFileClient, source = sources.Source(T), log = Function({ String }, {}) } end
--: Keys = { keys = List(String), is_complete = Boolean }
--: function Indexed(T) return { get_state_with_data_losses = Function({}, { Kept }), list_pending_keys = Function({}, { List(String) }), queue = Function({ List(String) }, {}), list_keys = Function({ String, List(property.Condition), Number, results.ResultCallback(Keys) }, { Running }), find_below = Function({ String, List(property.Condition), results.ResultCallback(results.ListPage(T)), Optional(Boolean) }, { Running }), state = Function({}, { State }), list_left = Function({ Number, results.ResultCallback(List(String)) }, { Running }),
--:     count = Function({ List(String), results.ResultCallback(filing.Counts) }, { Running }), set_indexing_paused = Function({ Boolean }, {}), find_by_keys = sources.FindSeveral(T), findable = finding.SearchableSource(T), refresh = Function({ results.ResultCallback(results.NoValue) }, { Running }), erase_deleted_items = Function({ List(String), results.ResultCallback(results.NoValue) }, { Running }),
--:     delete_index = Function({ results.ResultCallback(results.NoValue) }, { Running }), close = Function({}, {}),
--:     look_up = Function({ List(String), List(String), results.ResultCallback(List(filed_things.IndexedItem)) }, { Running }) } end

local function why_not(place)
	--: is(place, StorageProperties)
	--: returns(Optional(String))
	if place.is_encrypted then return "it's on an encrypted disk" end
	if place.is_removable then return "it's on a removable disk" end
	if place.needs_password then return "it needs a password" end
	if place.is_encrypted == nil or place.is_removable == nil or place.needs_password == nil then return "unknown whether it's encrypted, removable or needs a password" end
	return nil
end

-- The maximum number of things per batch, and of bytes of text.
local PIECE, BYTES = 32, 2 ^ 20
-- How many things have their texts read for one put.
local TEXTS = 256
-- The delay before retrying after an error, if the source doesn't specify one.
local AGAIN_MS = 60 * 1000

function M.new(options)
	--: is(options, Options(T))
	--: returns(Optional(Indexed(T)), Optional(String))
	local reason = why_not(options.storage_properties)
	if reason and not options.is_allowed_by_user then return nil, reason .. ": its content isn't indexed without your permission" end
	local tools, filed, source, apart = options.event_loop, options.index_file, options.source, options.remote_indexer
	-- Whether changes are known: false until the first complete pass since the start, and after a gap in change notifications.
	-- has_begun: whether is_whole is known. current: what was taken from the queue and isn't in the index yet.
	local is_known, is_whole, is_held, has_begun, current = false, false, false, false, {}
	--: is(is_whole, Boolean); is(is_held, Boolean); is(has_begun, Boolean); is(current, List(String))
	local is_closed, is_busy, is_pass_wanted, are_texts_wanted, steps, last_why, following = false, false, true, true, results.create_operation_sequence(), nil, nil
	--: is(is_closed, Boolean); is(is_busy, Boolean); is(is_pass_wanted, Boolean); is(are_texts_wanted, Boolean); is(last_why, Optional(String)); is(following, Optional(Running))
	local function say_changed()
		local changed = options.on_state_changed
		if changed and not is_closed then changed() end
	end
	-- The things that may have changed, in order and without duplicates.
	local queue, is_queued, listing_losses = {}, {}, {}
	--: is(queue, List(String)); is(is_queued, Set(String)); is(listing_losses, List(results.DataLoss))
	-- waiting: callbacks for the end of the next pass. served: callbacks for the end of the current pass, which were there before it started.
	local waiting, served = {}, {}
	--: is(waiting, List(results.ResultCallback(results.NoValue))); is(served, List(results.ResultCallback(results.NoValue)))
	local work

	local function wake(ms)
		--: is(ms, Number)
		--: returns()
		tools.schedule(work, tools.now_ms() + ms)
	end
	local function put_in_queue(keys)
		--: is(keys, List(String))
		--: returns()
		if apart then return apart.queue(keys) end
		for _, key in ipairs(keys) do
			if not is_queued[key] then
				is_queued[key] = true
				queue[#queue + 1] = key
			end
		end
		if not is_busy then wake(0) end
	end

	-- The prefix of stamps in the file. A new version of the source therefore changes all stamps.
	local begin = source.version .. "\0"
	local function without(text)
		--: is(text, String)
		--: returns(String)
		return text:sub(1, #begin) == begin and text:sub(#begin + 1) or ""
	end
	local function with(stamp)
		--: is(stamp, String)
		--: returns(String)
		return stamp ~= "" and begin .. stamp or ""
	end

	local function ended()
		is_busy, last_why, current = false, nil, {}
		wake(0)
		say_changed()
	end
	local function fail(trouble)
		--: is(trouble, results.ErrorResult)
		--: returns()
		is_busy = false
		if is_closed or trouble.discriminator == "stopped" then return end
		local why = results.error_message_from_result(trouble)
		if why ~= last_why then options.log("the index isn't complete for now: " .. why) end
		last_why = why
		-- The index can have been made anew, or another copy of the program can have written to it.
		is_pass_wanted = true
		say_changed()
		wake(trouble.discriminator == "not now" and trouble.again_in_ms or AGAIN_MS)
	end

	local function filed_or_fail(next_)
		--: is(next_, Function({}, {}))
		--: returns(results.ResultCallback(results.NoValue))
		return function(result)
			--: is(result, results.Result(results.NoValue))
			if result.discriminator == "done" then next_() else fail(result) end
		end
	end

	-- Indexes the properties of each, without the texts that have to be read.
	local function file(changed, next_)
		--: is(changed, List(changes.ChangedItem(T))); is(next_, Function({}, {}))
		--: returns()
		local at = 0
		local function go_on()
			--: returns()
			local some, size = {}, 0
			--: is(some, List(filed_things.Thing))
			local function put(one)
				--: is(one, filed_things.Thing)
				--: returns()
				some[#some + 1] = one
				for _, own in ipairs(one.properties or {}) do size = size + (own.discriminator == "text" and #own.text or 0) end
			end
			local function next_thing()
				--: returns()
				at = at + 1
				local one = changed[at]
				-- It will be processed from the queue anyway, and may have been removed since it was listed.
				if one and is_queued[one.key] then return next_thing() end
				if not one or #some >= PIECE or size > BYTES then
					at = at - 1
					if #some == 0 then return next_() end
					return steps.set_current_operation(filed.put(some, filed_or_fail(go_on)))
				end
				local thing = one.item
				if thing == nil then
					put({ key = one.key, stamp = with(one.stamp), properties = nil, unread = {} })
					return next_thing()
				end
				return source.ask_for(steps, thing, function(trouble)
					if trouble.discriminator ~= "failed" then return fail(trouble) end
					local loss = { lost_item_description = "an item's properties", reason = trouble.error_message } --: is(loss, results.DataLoss)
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
			next_thing()
		end
		go_on()
	end

	local function ask_again()
		is_pass_wanted = true
		if not is_busy then work() end
	end
	local function tell_served(result)
		--: is(result, results.Result(results.NoValue))
		--: returns()
		local all = served
		served = {}
		for _, told in ipairs(all) do told(result) end
	end

	local function list_changes()
		--: returns()
		is_pass_wanted = false
		served, waiting = waiting, {}
		local looked_at = tools.unix_time()
		local function again(trouble)
			--: is(trouble, results.ErrorResult)
			--: returns()
			is_pass_wanted, is_known = true, false
			tell_served(trouble)
			fail(trouble)
		end
		local losses, is_all = {}, true
		--: is(losses, List(results.DataLoss)); is(is_all, Boolean)
		steps.set_current_operation(filed.begin_pass(function(begun)
			if begun.discriminator ~= "done" then return again(begun) end
			is_whole = begun.value.is_whole
			if is_held and not is_whole then
				is_pass_wanted, is_busy = true, false
				tell_served({ discriminator = "not now", error_message = "indexing is paused", again_in_ms = AGAIN_MS })
				return say_changed()
			end
			say_changed()
			local known = { token = without(begun.value.token), list_stamps = function(keys, told)
				return filed.stamps(keys, function(stamps)
					if stamps.discriminator ~= "done" then return told(stamps) end
					local all = {}
					--: is(all, List(String))
					for i, one in ipairs(stamps.value) do all[i] = without(one) end
					told(results.success(all))
				end)
			end } --: is(known, changes.PreviousState)
			local function hear(part)
				--: is(part, results.Result(changes.ChangeSet(T)))
				if part.discriminator ~= "done" then return again(part) end
				local new = part.value
				for _, one in ipairs(new.losses) do losses[#losses + 1] = one end
				is_all = is_all and new.is_complete
				file(new.changed_items, function()
					local same = new.unchanged_keys
					for _, one in ipairs(new.changed_items) do if is_queued[one.key] then same[#same + 1] = one.key end end
					steps.set_current_operation(filed.keep(same, filed_or_fail(function()
						steps.set_current_operation(filed.keep_below(new.unknown_below, filed_or_fail(function()
							steps.set_current_operation(filed.take_out(new.deleted_keys, source.is_tree, filed_or_fail(function()
								local more = new.list_more
								if more then return steps.set_current_operation(more(hear)) end
								steps.set_current_operation(filed.end_pass(with(new.token), is_all, looked_at, filed_or_fail(function()
									listing_losses, is_known, is_whole = losses, not is_pass_wanted, true
									if not following then tools.schedule(ask_again, tools.now_ms() + source.again_ms) end
									ended()
									tell_served(results.success_without_value)
								end)))
							end)))
						end)))
					end)))
				end)
			end
			--: is(hear, results.ResultCallback(changes.ChangeSet(T)))
			steps.set_current_operation(source.list_changes(known, hear))
		end))
	end

	local function look_again(keys)
		--: is(keys, List(String))
		--: returns()
		steps.set_current_operation(source.find_by_keys(keys, function(found)
			if found.discriminator ~= "done" then
				put_in_queue(keys)
				return fail(found)
			end
			local gone, there = {}, {}
			--: is(gone, List(String)); is(there, List(changes.ChangedItem(T)))
			for _, key in ipairs(keys) do
				local one = found.value.items_by_key[key]
				if one then there[#there + 1] = { key = key, stamp = one.stamp, item = one.item } elseif not found.value.losses[key] then gone[#gone + 1] = key end
			end
			file(there, function()
				if #gone == 0 then return ended() end
				steps.set_current_operation(filed.take_out(gone, source.is_tree, filed_or_fail(ended)))
			end)
		end))
	end

	-- Some at a time: each put is a transaction, and each question a turn of the process that answers it.
	local function read_texts()
		--: returns()
		steps.set_current_operation(filed.list_unread(TEXTS, function(listed)
			if listed.discriminator ~= "done" then return fail(listed) end
			local keys = listed.value
			if #keys == 0 then
				are_texts_wanted = false
				return ended()
			end
			steps.set_current_operation(source.find_by_keys(keys, function(found)
				if found.discriminator ~= "done" then return fail(found) end
				local some, gone, failed, size, at = {}, {}, {}, 0, 0
				--: is(some, List(filed_things.Thing)); is(gone, List(String)); is(failed, List(String))
				local function give_up(k)
					--: is(k, Number)
					--: returns()
					local key = failed[k]
					if not key then return ended() end
					steps.set_current_operation(filed.give_up(key, filed_or_fail(function() give_up(k + 1) end)))
				end
				local function take_out()
					if #gone == 0 then return give_up(1) end
					steps.set_current_operation(filed.take_out(gone, source.is_tree, filed_or_fail(function() give_up(1) end)))
				end
				local function finish()
					if #some == 0 then return take_out() end
					steps.set_current_operation(filed.put(some, filed_or_fail(take_out)))
				end
				local function next_key()
					--: returns()
					at = at + 1
					local key = keys[at]
					-- What is left stays unread, and comes with the next ones.
					if not key or size > BYTES then return finish() end
					local one = found.value.items_by_key[key]
					if found.value.losses[key] then
						failed[#failed + 1] = key
						return next_key()
					end
					local thing = one and one.item
					if not one or thing == nil then
						gone[#gone + 1] = key
						return next_key()
					end
					local stamp = one.stamp
					local function trouble(result)
						--: is(result, results.ErrorResult)
						--: returns()
						if result.discriminator ~= "failed" then return fail(result) end
						failed[#failed + 1] = key
						next_key()
					end
					source.ask_for(steps, thing, trouble, function(properties, unread)
						local all, n = {}, 0
						--: is(all, List(property.Property))
						for i, own in ipairs(properties) do all[i] = own end
						local function next_text()
							--: returns()
							n = n + 1
							local text = (unread or {})[n]
							local said = source.list_properties_found_while_reading
							if not text and said then for _, own in ipairs(said(thing)) do all[#all + 1] = own end end
							if not text then
								some[#some + 1] = { key = key, stamp = with(stamp), properties = all, unread = {} }
								return next_key()
							end
							return steps.set_current_operation(text.read(function(read)
								if read.discriminator ~= "done" then return trouble(read) end
								local own = read.value
								if own then all[#all + 1], size = { discriminator = "text", name = text.name, text = own }, size + #own end
								next_text()
							end))
						end
						next_text()
					end)
				end
				next_key()
			end))
		end))
	end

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
		--: returns(Kept)
		if apart then return apart.state() end
		local own = { is_whole = is_whole, is_known = is_known, is_heard = source.is_notified_immediately(), is_working = is_busy, why = last_why, losses = listing_losses } --: is(own, Kept)
		return own
	end
	local function find_below(below, conditions, told, is_as_filed)
		--: is(is_as_filed, Optional(Boolean)); is(below, String); is(conditions, List(property.Condition)); is(told, results.ResultCallback(results.ListPage(T)))
		--: returns(Running)
		local function hear(asking, tell, is_first)
			--: is(asking, results.OperationSequence); is(tell, results.ResultCallback(results.ListPage(T))); is(is_first, Boolean)
			--: returns(results.ResultCallback(filing.Answer))
			return function(answer)
				--: is(answer, results.Result(filing.Answer))
				if answer.discriminator ~= "done" then return tell(answer) end
				local own, go_on = answer.value, answer.value.go_on
				local losses, all, keys = {}, {}, {}
				--: is(losses, List(results.DataLoss)); is(all, List(T)); is(keys, List(String))
				local now = kept()
				if is_first then for i, one in ipairs(now.losses) do losses[i] = one end end
				for i, one in ipairs(own.found) do keys[i] = one.key end
				-- Skips empty parts.
				if #keys + #losses == 0 and go_on then return asking.set_current_operation(go_on(hear(asking, tell, false))) end
				if not go_on then
					local since = own.looked_at_unix_seconds
					if not since then losses[#losses + 1] = { lost_item_description = "items not indexed yet", reason = "the index is being created" } end
					if since and not now.is_known then losses[#losses + 1] = { lost_item_description = "anything added or changed since the last check", reason = now.why or "it's being checked again", since_unix_seconds = since }
					elseif since and not now.is_heard then losses[#losses + 1] = { lost_item_description = "anything added or changed since the last check", reason = "no change notifications; it's checked periodically", since_unix_seconds = since } end
					for _, one in ipairs(own.unread) do
						local depends = false
						for _, wanted in ipairs(conditions) do depends = depends or property.depends_on(wanted, one.name) end
						if depends and one.count > 0 then losses[#losses + 1] = { lost_item_description = ('items whose "%s" hasn\'t been read yet: %d'):format(one.name, one.count), reason = "the index is still being created" } end
						if depends and one.count_failed > 0 then losses[#losses + 1] = { lost_item_description = ('items whose "%s" can\'t be read: %d'):format(one.name, one.count_failed), reason = "it's damaged, locked, too large, or you don't have permission to read it" } end
					end
				end
				local at = 0
				local function finish()
					tell(results.list_page_result(all, go_on and function(told_more)
						local later = results.create_operation_sequence()
						later.set_current_operation(go_on(hear(later, told_more, false)))
						return later.operation
					end or nil, losses))
				end
				if #keys == 0 then return finish() end
				asking.set_current_operation(source.find_by_keys(keys, function(found)
					if found.discriminator ~= "done" then return tell(found) end
					local others = {}
					--: is(others, List(String))
					local function next_one()
						--: returns()
						at = at + 1
						local key = keys[at]
						if not key then
							if #others > 0 then put_in_queue(others) end
							return finish()
						end
						local one, why, known = found.value.items_by_key[key], found.value.losses[key], own.found[at]
						if why then losses[#losses + 1] = { lost_item_description = "a previous result", reason = why } end
						local thing = one and one.item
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
							if trouble.discriminator ~= "failed" then return tell(trouble) end
							losses[#losses + 1] = { lost_item_description = "an item's properties", reason = trouble.error_message }
							return next_one()
						end, function(properties, unread)
							return finding.check_conditions(asking, properties, unread, conditions, tell, function(fits, loss)
								if fits then all[#all + 1] = thing end
								losses[#losses + 1] = loss
								return next_one()
							end)
						end)
					end
					next_one()
				end))
			end
		end
		local asking = results.create_operation_sequence()
		asking.set_current_operation(filed.search(conditions, below, hear(asking, told, true)))
		return asking.operation
	end
	local function find(conditions, told)
		--: is(conditions, List(property.Condition)); is(told, results.ResultCallback(results.ListPage(T)))
		--: returns(Running)
		return find_below("", conditions, told)
	end
	local function list_keys(below, conditions, most, told)
		--: is(below, String); is(conditions, List(property.Condition)); is(most, Number); is(told, results.ResultCallback(Keys))
		--: returns(Running)
		local asking, keys = results.create_operation_sequence(), {} --: is(keys, List(String))
		local function hear(answer)
			--: is(answer, results.Result(filing.Answer))
			if answer.discriminator ~= "done" then return told(answer) end
			for _, one in ipairs(answer.value.found) do if #keys < most then keys[#keys + 1] = one.key end end
			local go_on = answer.value.go_on
			if go_on and #keys < most then return asking.set_current_operation(go_on(hear)) end
			local all = { keys = keys, is_complete = go_on == nil } --: is(all, Keys)
			told(results.success(all))
		end
		--: is(hear, results.ResultCallback(filing.Answer))
		asking.set_current_operation(filed.search(conditions, below, hear))
		return asking.operation
	end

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
		--: returns(List(String))
		local all, waiting_keys = {}, source.list_waiting --: is(all, List(String))
		for _, list in ipairs({ queue, current, waiting_keys and waiting_keys() or {} }) do
			for _, key in ipairs(list) do all[#all + 1] = key end
		end
		return all
	end
	local function close()
		is_closed = true
		if apart then apart.close() end
		tools.schedule(work, nil)
		tools.schedule(ask_again, nil)
		steps.operation.cancel()
		if following then following.cancel() end
		local all = waiting
		waiting = {}
		for _, told in ipairs(all) do told({ discriminator = "stopped" }) end
		tell_served({ discriminator = "stopped" })
	end
	return { get_state_with_data_losses = kept, list_pending_keys = waiting_now, queue = put_in_queue, list_keys = list_keys, find_by_keys = source.find_by_keys, find_below = find_below, state = function()
		local now = kept()
		return { has_completed_pass = now.is_whole, is_known = now.is_known, is_notified_immediately = now.is_heard, is_working = now.is_working, error_message = now.why }
	end, count = filed.count, look_up = function(keys, names, told)
		return filed.look_up(keys, names, function(known)
			if known.discriminator ~= "done" then return told(known) end
			local all = {} --: is(all, List(filed_things.IndexedItem))
			for i, one in ipairs(known.value) do all[i] = { stamp = without(one.stamp), properties = one.properties } end
			told(results.success(all))
		end)
	end, set_indexing_paused = function(so)
		if apart then return apart.hold(so) end
		is_held = so
		if not is_busy then wake(0) end
	end, list_left = function(most, told)
		local asking = results.create_operation_sequence()
		local function tell_with(first)
			--: is(first, List(String))
			--: returns()
			asking.set_current_operation(filed.list_left(most, function(listed)
				if listed.discriminator ~= "done" then return told(listed) end
				local all, taken = {}, {}
				--: is(all, List(String)); is(taken, Set(String))
				for _, list in ipairs({ first, listed.value }) do
					for _, key in ipairs(list) do
						if not taken[key] and #all < most then all[#all + 1], taken[key] = key, true end
					end
				end
				told(results.success(all))
			end))
		end
		if apart then
			asking.set_current_operation(apart.list_waiting(most, function(listed)
				if listed.discriminator ~= "done" then return told(listed) end
				tell_with(listed.value)
			end))
		else tell_with(waiting_now()) end
		return asking.operation
	end, findable = { find_items = find }, refresh = function(told)
		if apart then return apart.look_again(told) end
		waiting[#waiting + 1] = told
		is_pass_wanted = true
		if not is_busy then wake(0) end
		return { cancel = function()
			for _, all in ipairs({ waiting, served }) do
				for i, one in ipairs(all) do
					if one == told then
						local stopped = { discriminator = "stopped" } --: is(stopped, results.Result(results.NoValue))
						table.remove(all, i)
						return told(stopped)
					end
				end
			end
		end }
	end, erase_deleted_items = function(keys, told)
		-- They may be in the batch that is being indexed right now, so they are checked again afterwards.
		put_in_queue(keys)
		return filed.take_out(keys, source.is_tree, told)
	end, delete_index = function(told)
		close()
		return filed.delete(told)
	end, close = function()
		close()
		filed.close()
	end }, nil
end

return M
