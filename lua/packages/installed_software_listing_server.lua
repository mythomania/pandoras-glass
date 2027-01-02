-- Serves an InstalledSoftwareListing to the process at the other end of a stream, whose packages.remote_installed_software_listing it answers.
--
-- Messages of library_process.protocol. From the other end: "list" (id), "find" (id, values: the row's key), "follow". To it: "rows" (id, values: some rows of
-- the answer to "list"), then "listed" (id, values: data losses) or "failed" (id, name: why); "found" (id, values: the row, or none); "changed" (values: the
-- changed rows and the removed keys).
local message_values = require("library_process.protocol")
local results = require("results")
local row_messages = require("packages.installed_software_row_messages")
local rows = require("packages.installed_software_rows")
local streams = require("net.streams")

local M = {}

-- Rows in one message, so that the other end never has much to decode at once.
local ROWS_PER_MESSAGE = 64

--: InstalledSoftwareListingServerDependencies = { installed_software_listing = rows.InstalledSoftwareListing, client_stream = streams.Stream, on_client_gone = Function({}, {}) }
--: extends(InstalledSoftwareListingServerDependencies, rows.InstalledSoftwareListingDependency)
--: is_data_type(InstalledSoftwareListingServerDependencies)

function M.start_installed_software_listing_server(dependencies)
	--: is(dependencies, InstalledSoftwareListingServerDependencies)
	--: returns()
	local listing = dependencies.installed_software_listing
	local decode_messages = message_values.reader()
	local link = nil --: is(link, Optional(streams.Link))
	local is_following = false

	local function send(word, id, name, values)
		--: is(word, String); is(id, Number); is(name, String); is(values, List(message_values.Value))
		--: returns()
		local current_link = link
		if current_link then current_link:send(message_values.write({ word = word, id = id, name = name, values = values })) end
	end
	local function create_row_values(all)
		--: is(all, List(rows.InstalledSoftwareRow))
		--: returns(List(message_values.Value))
		local values = {} --: is(values, List(message_values.Value))
		for i, row in ipairs(all) do values[i] = row_messages.create_row_value(row) end
		return values
	end
	local function send_listed(id, all, losses)
		--: is(id, Number); is(all, List(rows.InstalledSoftwareRow)); is(losses, List(results.DataLoss))
		--: returns()
		for first = 1, #all, ROWS_PER_MESSAGE do
			local part = {} --: is(part, List(rows.InstalledSoftwareRow))
			for i = first, math.min(#all, first + ROWS_PER_MESSAGE - 1) do part[#part + 1] = all[i] end
			send("rows", id, "", create_row_values(part))
		end
		local loss_values = {} --: is(loss_values, List(message_values.Value))
		for i, loss in ipairs(losses) do
			local value = { discriminator = "fields", fields = { lost_item_description = loss.lost_item_description, reason = loss.reason } } --: is(value, message_values.Fields)
			loss_values[i] = value
		end
		send("listed", id, "", loss_values)
	end

	local function handle(message)
		--: is(message, message_values.Message)
		--: returns()
		local id = message.id
		if message.word == "list" then
			listing.list(function(result)
				--: is(result, results.Result(results.ListPage(rows.InstalledSoftwareRow)))
				if result.discriminator == "done" then send_listed(id, result.value.items, result.value.data_losses)
				else send("failed", id, results.error_message_from_result(result), {}) end
			end)
		elseif message.word == "find" then
			local key = message.values[1]
			if type(key) ~= "string" then return end
			listing.find_row_by_key(key, function(result)
				--: is(result, results.Result(Optional(rows.InstalledSoftwareRow)))
				if result.discriminator ~= "done" then return send("failed", id, results.error_message_from_result(result), {}) end
				local row = result.value
				send("found", id, "", row and { row_messages.create_row_value(row) } or {})
			end)
		elseif message.word == "follow" and not is_following then
			local subscribe = listing.subscribe_to_changes
			if not subscribe then return end
			is_following = true
			subscribe({ on_started = function() end, on_interrupted = function() end, on_event = function(changes)
				--: is(changes, rows.InstalledSoftwareChanges)
				local removed_keys = {} --: is(removed_keys, List(message_values.Value))
				for i, key in ipairs(changes.removed_keys) do removed_keys[i] = key end
				local changed = { discriminator = "items", items = create_row_values(changes.changed_rows) } --: is(changed, message_values.Items)
				local removed = { discriminator = "items", items = removed_keys } --: is(removed, message_values.Items)
				send("changed", 0, "", { changed, removed })
			end })
		end
	end

	link = streams.create_link(dependencies.client_stream, { on_data = function(data)
		--: is(data, String)
		local messages = decode_messages(data)
		if not messages then return dependencies.on_client_gone() end
		for _, message in ipairs(messages) do handle(message) end
	end, on_ended = function() dependencies.on_client_gone() end })
end

return M
