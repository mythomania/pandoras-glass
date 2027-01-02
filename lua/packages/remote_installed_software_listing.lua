-- An InstalledSoftwareListing that another process keeps (packages.installed_software_listing_server), so that reading the installed packages doesn't block this
-- one. The process is started when something is asked for, and ends when nobody follows the list and nothing was asked for a while. The rows that came last are
-- kept, for who asks often.
local delay_timers = require("timers.delay_timer")
local coroutine_tasks = require("coroutine_tasks")
local message_values = require("library_process.protocol")
local results = require("results")
local row_messages = require("packages.installed_software_row_messages")
local rows = require("packages.installed_software_rows")
local streams = require("net.streams")

local M = {}

-- How many rows are listed at once, as each is written for who asks from afar (docs/lists.md, "Cost").
local ROWS_PER_PAGE = 32
local IDLE_PROCESS_MS = 5000
-- Between a process that ended by itself and the next one for those who follow.
local RESTART_DELAY_MS = 5000

--: local Operation = results.Operation
-- start_listing_process(): a stream to a new process that serves the list, or nil and why.
--: RemoteInstalledSoftwareListingDependencies = {
--:   delay_timer = delay_timers.DelayTimer,
--:   app_event_loop = results.EventLoop,
--:   start_listing_process = Function({}, { Optional(streams.Stream), Optional(String) }),
--: }
--: extends(RemoteInstalledSoftwareListingDependencies, delay_timers.DelayTimerDependency)
--: is_data_type(RemoteInstalledSoftwareListingDependencies)
-- list_last_received_rows(on_result): as list, from the rows that came last if any did.
--: InstalledSoftwareListingWithKnownRows = {
--:   installed_software_listing = rows.InstalledSoftwareListing,
--:   list_last_received_rows = Function({ results.ResultCallback(results.ListPage(rows.InstalledSoftwareRow)) }, { Operation }),
--: }
--: extends(InstalledSoftwareListingWithKnownRows, rows.InstalledSoftwareListingDependency)
--: PendingListingRequest = { received_rows = List(rows.InstalledSoftwareRow), on_answer = Function({ message_values.Message, List(rows.InstalledSoftwareRow) }, {}), on_process_failure = Function({ String }, {}) }

function M.create_remote_installed_software_listing(dependencies)
	--: is(dependencies, RemoteInstalledSoftwareListingDependencies)
	--: returns(InstalledSoftwareListingWithKnownRows)
	local event_loop = dependencies.app_event_loop
	local link = nil --: is(link, Optional(streams.Link))
	local pending_requests, last_request_id, pending_count = {}, 0, 0 --: is(pending_requests, Map(Number, PendingListingRequest)); is(last_request_id, Number); is(pending_count, Number)
	local followers, last_follower_number, follower_count = {}, 0, 0 --: is(followers, Map(Number, results.EventListener(rows.InstalledSoftwareChanges))); is(last_follower_number, Number); is(follower_count, Number)
	local idle_wait_number = 0 --: is(idle_wait_number, Number)
	local known_keys, known_rows = nil, {} --: is(known_keys, Optional(List(String))); is(known_rows, Map(String, rows.InstalledSoftwareRow))

	local function end_process_when_idle()
		--: returns()
		idle_wait_number = idle_wait_number + 1
		if pending_count > 0 or follower_count > 0 or not link then return end
		local wait_number = idle_wait_number
		coroutine_tasks.start_task(function()
			local has_waited = dependencies.delay_timer.wait_for_duration(IDLE_PROCESS_MS)
			local current_link = link
			if has_waited and wait_number == idle_wait_number and current_link then
				current_link:close()
				link = nil
			end
		end)
	end

	local function apply_changes(changed_rows, removed_keys)
		--: is(changed_rows, List(rows.InstalledSoftwareRow)); is(removed_keys, List(String))
		--: returns()
		local keys = known_keys
		if not keys then return end
		local is_removed = {} --: is(is_removed, Set(String))
		for _, key in ipairs(removed_keys) do
			is_removed[key] = true
			known_rows[key] = nil
		end
		local new_keys = {} --: is(new_keys, List(String))
		for _, key in ipairs(keys) do if not is_removed[key] then new_keys[#new_keys + 1] = key end end
		for _, row in ipairs(changed_rows) do
			if not known_rows[row.key] then new_keys[#new_keys + 1] = row.key end
			known_rows[row.key] = row
		end
		known_keys = new_keys
	end

	local handle_process_end = function(_) end --: is(handle_process_end, Function({ String }, {}))

	local function handle(message)
		--: is(message, message_values.Message)
		--: returns()
		if message.word == "changed" then
			local changed, removed = message.values[1], message.values[2]
			if type(changed) ~= "table" or changed.discriminator ~= "items" or type(removed) ~= "table" or removed.discriminator ~= "items" then return end
			local changed_rows, removed_keys = {}, {} --: is(changed_rows, List(rows.InstalledSoftwareRow)); is(removed_keys, List(String))
			for i, value in ipairs(changed.items) do changed_rows[i] = row_messages.read_row_value(value) end
			for _, key in ipairs(removed.items) do if type(key) == "string" then removed_keys[#removed_keys + 1] = key end end
			apply_changes(changed_rows, removed_keys)
			for _, follower in pairs(followers) do follower.on_event({ changed_rows = changed_rows, removed_keys = removed_keys }) end
			return
		end
		local request = pending_requests[message.id]
		if not request then return end
		if message.word == "rows" then
			for _, value in ipairs(message.values) do request.received_rows[#request.received_rows + 1] = row_messages.read_row_value(value) end
			return
		end
		pending_requests[message.id], pending_count = nil, pending_count - 1
		request.on_answer(message, request.received_rows)
		end_process_when_idle()
	end

	local function send(word, id, values)
		--: is(word, String); is(id, Number); is(values, List(message_values.Value))
		--: returns()
		local current_link = link
		if current_link then current_link:send(message_values.write({ word = word, id = id, name = "", values = values })) end
	end

	-- Returns nil, or why there is no process.
	local function ensure_process()
		--: returns(Optional(String))
		if link then return nil end
		local stream, start_error = dependencies.start_listing_process()
		if not stream then return start_error or "the process that reads installed software couldn't be started" end
		local decode_messages = message_values.reader()
		local new_link = nil --: is(new_link, Optional(streams.Link))
		local function fail(why)
			--: is(why, String)
			--: returns()
			if not new_link or link ~= new_link then return end
			new_link:close()
			link = nil
			handle_process_end(why)
		end
		new_link = streams.create_link(stream, { on_data = function(data)
			--: is(data, String)
			local messages = decode_messages(data)
			if not messages then return fail("the process that reads installed software sent nonsense") end
			for _, message in ipairs(messages) do handle(message) end
		end, on_ended = function() fail("the process that reads installed software ended") end })
		link = new_link
		if follower_count > 0 then send("follow", 0, {}) end
		return nil
	end

	local function restart_for_followers()
		--: returns()
		coroutine_tasks.start_task(function()
			if not dependencies.delay_timer.wait_for_duration(RESTART_DELAY_MS) or follower_count == 0 then return end
			if ensure_process() then return restart_for_followers() end
			for _, follower in pairs(followers) do follower.on_started({ can_have_missed_events = true }) end
		end)
	end

	handle_process_end = function(why)
		local failed_requests = pending_requests
		pending_requests, pending_count = {}, 0
		for _, request in pairs(failed_requests) do request.on_process_failure(why) end
		if follower_count == 0 then return end
		for _, follower in pairs(followers) do follower.on_interrupted(why) end
		restart_for_followers()
	end

	-- on_result is called once: with what read_answer makes of the answer, with why there is none, or with "stopped" if it was canceled first.
	local function ask(word, values, on_result, read_answer)
		--: is(word, String); is(values, List(message_values.Value)); is(on_result, results.ResultCallback(T))
		--: is(read_answer, Function({ message_values.Message, List(rows.InstalledSoftwareRow) }, { results.Result(T) }))
		--: returns(Operation)
		local why = ensure_process()
		if why then return results.deliver_later(event_loop, on_result, results.failed(why)) end
		last_request_id, pending_count = last_request_id + 1, pending_count + 1
		local id = last_request_id
		local request = { received_rows = {}, on_answer = function(message, received_rows)
			if message.word == "failed" then return on_result(results.failed(message.name)) end
			on_result(read_answer(message, received_rows))
		end, on_process_failure = function(failure) on_result(results.failed(failure)) end }
		--: is(request, PendingListingRequest)
		pending_requests[id] = request
		send(word, id, values)
		return { cancel = function()
			if not pending_requests[id] then return end
			pending_requests[id], pending_count = nil, pending_count - 1
			on_result({ discriminator = "stopped" })
			end_process_when_idle()
		end }
	end

	local function create_page(all, first, data_losses)
		--: is(all, List(rows.InstalledSoftwareRow)); is(first, Number); is(data_losses, List(results.DataLoss))
		--: returns(results.Success(results.ListPage(rows.InstalledSoftwareRow)))
		local items = {} --: is(items, List(rows.InstalledSoftwareRow))
		for i = first, math.min(#all, first + ROWS_PER_PAGE - 1) do items[#items + 1] = all[i] end
		local list_more = nil --: is(list_more, Optional(Function({ results.ResultCallback(results.ListPage(rows.InstalledSoftwareRow)) }, { Operation })))
		if first + ROWS_PER_PAGE <= #all then list_more = function(on_more) return results.deliver_later(event_loop, on_more, create_page(all, first + ROWS_PER_PAGE, {})) end end
		return results.success_with_list_page(items, list_more, data_losses)
	end

	local function list(on_software_listing_list_result)
		--: is(on_software_listing_list_result, results.ResultCallback(results.ListPage(rows.InstalledSoftwareRow)))
		--: returns(Operation)
		return ask("list", {}, on_software_listing_list_result, function(message, received_rows)
			local keys, by_key = {}, {} --: is(keys, List(String)); is(by_key, Map(String, rows.InstalledSoftwareRow))
			for i, row in ipairs(received_rows) do keys[i], by_key[row.key] = row.key, row end
			known_keys, known_rows = keys, by_key
			local losses = {} --: is(losses, List(results.DataLoss))
			for i, value in ipairs(message.values) do
				local description, reason = "", ""
				if type(value) == "table" and value.discriminator == "fields" then
					local lost, why = value.fields.lost_item_description, value.fields.reason
					if type(lost) == "string" then description = lost end
					if type(why) == "string" then reason = why end
				else error("not a data loss", 0) end
				losses[i] = { lost_item_description = description, identifying_content = nil, reason = reason, changes_missing_since_unix_seconds = nil }
			end
			return create_page(received_rows, 1, losses)
		end)
	end

	local installed_software_listing = {
		list = list,
		find_row_by_key = function(software_row_key, on_software_listing_find_row_by_key_result)
			--: is(software_row_key, String); is(on_software_listing_find_row_by_key_result, results.ResultCallback(Optional(rows.InstalledSoftwareRow)))
			return ask("find", { software_row_key }, on_software_listing_find_row_by_key_result, function(message)
				local value = message.values[1]
				return results.success(value ~= nil and row_messages.read_row_value(value) or nil)
			end)
		end,
		subscribe_to_changes = function(follower)
			--: is(follower, results.EventListener(rows.InstalledSoftwareChanges))
			last_follower_number, follower_count = last_follower_number + 1, follower_count + 1
			local follower_number = last_follower_number
			followers[follower_number] = follower
			idle_wait_number = idle_wait_number + 1
			local had_process = link ~= nil
			local why = ensure_process()
			if why then
				follower.on_interrupted(why)
				restart_for_followers()
			else
				if had_process then send("follow", 0, {}) end
				follower.on_started({ can_have_missed_events = false })
			end
			return { cancel = function()
				if not followers[follower_number] then return end
				followers[follower_number], follower_count = nil, follower_count - 1
				end_process_when_idle()
			end }
		end,
	} --: is(installed_software_listing, rows.InstalledSoftwareListing)

	local remote = { installed_software_listing = installed_software_listing, list_last_received_rows = function(on_result)
		--: is(on_result, results.ResultCallback(results.ListPage(rows.InstalledSoftwareRow)))
		local keys = known_keys
		if not keys then return list(on_result) end
		local all = {} --: is(all, List(rows.InstalledSoftwareRow))
		for _, key in ipairs(keys) do all[#all + 1] = known_rows[key] end
		return results.deliver_later(event_loop, on_result, create_page(all, 1, {}))
	end } --: is(remote, InstalledSoftwareListingWithKnownRows)
	return remote
end

return M
