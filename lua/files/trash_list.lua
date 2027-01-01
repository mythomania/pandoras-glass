-- Makes the list of what is in the trash (files.trashed) from a Trash that can be listed (files.trash), on any system.
--
--   listed_trash({ trash, at, tools }) -> a trashed.Listing, or nil if this trash can't be listed
--     at(path) -> a folder.Folder, for hearing of changes. tools: results.Tools
--   listed_trash.key(path) -> the key of the row for the item at this path of the trash
--
-- While it's followed, it lists again 100 ms after one of the trash's folders has changed, and looks every 5 s whether the folders are still the same ones: a disk
-- can be mounted or taken away, and the first item on a disk makes its trash. Nothing is watched or read while nobody follows.
local folder = require("folders.folder")
local results = require("results")
local trashed = require("files.trashed")
local trashes = require("files.trash")

--: local Row = trashed.Row
--: local Changes = trashed.Changes
--: local Running = results.Operation
--: Options = {
--:   trash = trashes.Trash,
--:   get_folder = Function({ String }, { folder.Folder }),
--:   event_loop = results.EventLoop,
--: }
-- row: as it's told. mark: another one when the row is.
--: ListedRow = {
--:   row = Row,
--:   version_tag = String,
--: }

local M = {}

-- Rows that are carried cost a third of a millisecond each, so a list is told in parts of this many.
local PAGE_SIZE = 32
local RELIST_DELAY_MS, FOLDER_CHECK_INTERVAL_MS = 100, 5000

function M.row_key_from_path(path)
	--: is(path, String)
	--: returns(String)
	return (path:gsub("[^%w_%-]", function(character)
		--: is(character, String)
		return (".%02x"):format(character:byte() or 0)
	end))
end

local function create_row(trash_info)
	--: is(trash_info, trashes.TrashInfo)
	--: returns(ListedRow)
	local trashed_at_unix_seconds = trash_info.trashed_at_unix_seconds
	local row = { key = M.row_key_from_path(trash_info.path), name = trash_info.origin:match("([^/]+)/*$") or trash_info.origin, properties = { { discriminator = "text", name = trashed.PATH, text = trash_info.path }, { discriminator = "text", name = trashed.ORIGIN, text = trash_info.origin } } } --: is(row, Row)
	if trashed_at_unix_seconds then row.properties[3] = { discriminator = "time", name = trashed.TRASHED, unix_seconds = trashed_at_unix_seconds } end
	local listed_row = { row = row, version_tag = trash_info.origin .. "\0" .. tostring(trashed_at_unix_seconds) } --: is(listed_row, ListedRow)
	return listed_row
end

function M.create_trash_listing(o)
	--: is(o, Options)
	--: returns(Optional(trashed.Listing))
	local list_trash_items, list_trash_folders, event_loop = o.trash.list_trash_items, o.trash.list_trash_folders, o.event_loop
	if not list_trash_items or not list_trash_folders then return nil end
	local listed_row_by_key, is_listed = {}, false --: is(listed_row_by_key, Map(String, ListedRow))
	local subscribers = {} --: is(subscribers, List(results.EventListener(Changes)))
	-- The trash's folders that are followed, by path.
	local subscription_by_folder = {} --: is(subscription_by_folder, Map(String, Running))
	local is_relist_scheduled, scheduled_folder_check = false, nil --: is(scheduled_folder_check, Optional(Function({}, {})))

	-- done(rows): all there are now. Followers hear what is different from before.
	local function update_rows(callback)
		--: is(callback, Function({ List(Row) }, {}))
		--: returns()
		list_trash_items(function(trash_items)
			local new_row_by_key, rows, changes = {}, {}, { changed_rows = {}, gone = {} } --: is(new_row_by_key, Map(String, ListedRow)); is(rows, List(Row)); is(changes, Changes)
			for index, trash_info in ipairs(trash_items) do
				local listed_row = create_row(trash_info)
				local key, previous_row = listed_row.row.key, listed_row_by_key[listed_row.row.key]
				-- The same row as before, so that what compares rows finds it unchanged.
				if previous_row and previous_row.version_tag == listed_row.version_tag then listed_row = previous_row else changes.changed_rows[#changes.changed_rows + 1] = listed_row.row end
				new_row_by_key[key], rows[index] = listed_row, listed_row.row
			end
			for key in pairs(listed_row_by_key) do if not new_row_by_key[key] then changes.gone[#changes.gone + 1] = key end end
			local was_listed = is_listed
			listed_row_by_key, is_listed = new_row_by_key, true
			if was_listed and (#changes.changed_rows > 0 or #changes.gone > 0) then
				for start_index = 1, math.max(#changes.changed_rows, 1), PAGE_SIZE do
					local event = { changed_rows = {}, gone = start_index == 1 and changes.gone or {} } --: is(event, Changes)
					for i = start_index, math.min(start_index + PAGE_SIZE - 1, #changes.changed_rows) do event.changed_rows[#event.changed_rows + 1] = changes.changed_rows[i] end
					for _, subscriber in ipairs({ unpack(subscribers) }) do subscriber.on_event(event) end
				end
			end
			callback(rows)
		end)
	end

	local function schedule_update()
		--: returns()
		if is_relist_scheduled then return end
		is_relist_scheduled = true
		event_loop.schedule(function()
			is_relist_scheduled = false
			if #subscribers > 0 then update_rows(function() end) end
		end, event_loop.now_ms() + RELIST_DELAY_MS)
	end
	-- Follows the folders that the trash has now -> whether they are others than before.
	local function update_folder_subscriptions()
		--: returns(Boolean)
		local is_trash_folder, has_changed = {}, false --: is(is_trash_folder, Set(String))
		for _, path in ipairs(#subscribers > 0 and list_trash_folders() or {}) do is_trash_folder[path] = true end
		for path, subscription in pairs(subscription_by_folder) do
			if not is_trash_folder[path] then
				subscription_by_folder[path], has_changed = nil, true
				subscription.cancel()
			end
		end
		for path in pairs(is_trash_folder) do
			if subscription_by_folder[path] then continue end
			local subscribe_to_changes = o.get_folder(path).subscribe_to_changes
			has_changed = true
			subscription_by_folder[path] = subscribe_to_changes and subscribe_to_changes({ on_started = function() end, on_interrupted = function() end, on_event = function() schedule_update() end }) or { cancel = function() end }
		end
		return has_changed
	end
	local function check_folders()
		--: returns()
		if #subscribers == 0 then
			scheduled_folder_check = nil
			return
		end
		if update_folder_subscriptions() then schedule_update() end
		event_loop.schedule(check_folders, event_loop.now_ms() + FOLDER_CHECK_INTERVAL_MS)
	end

	local listing = { list = function(callback)
		local is_over = false
		update_rows(function(rows)
			if is_over then return end
			is_over = true
			local function create_page(start_index)
				--: is(start_index, Number)
				--: returns(results.Success(results.ListPage(Row)))
				local items = {} --: is(items, List(Row))
				for i = start_index, math.min(start_index + PAGE_SIZE - 1, #rows) do items[#items + 1] = rows[i] end
				local read_next_page = nil --: is(read_next_page, Optional(Function({ results.ResultCallback(results.ListPage(Row)) }, { Running })))
				if start_index + PAGE_SIZE <= #rows then read_next_page = function(page_callback) return results.deliver_later(event_loop, page_callback, create_page(start_index + PAGE_SIZE)) end end
				return results.success_with_list_page(items, read_next_page, {})
			end
			results.deliver_later(event_loop, callback, create_page(1))
		end)
		return { cancel = function()
			if is_over then return end
			is_over = true
			callback({ discriminator = "stopped" })
		end }
	end, find_row_by_key = function(key, callback)
		local is_over = false
		update_rows(function()
			if is_over then return end
			is_over = true
			local listed_row = listed_row_by_key[key]
			results.deliver_later(event_loop, callback, results.success(listed_row and listed_row.row or nil))
		end)
		return { cancel = function()
			if is_over then return end
			is_over = true
			callback({ discriminator = "stopped" })
		end }
	end, subscribe_to_changes = function(subscriber)
		subscribers[#subscribers + 1] = subscriber
		subscriber.on_started({ can_have_missed_events = false })
		update_folder_subscriptions()
		if not scheduled_folder_check then
			scheduled_folder_check = check_folders
			event_loop.schedule(check_folders, event_loop.now_ms() + FOLDER_CHECK_INTERVAL_MS)
		end
		return { cancel = function()
			for i, other_subscriber in ipairs(subscribers) do
				if other_subscriber == subscriber then
					table.remove(subscribers, i)
					break
				end
			end
			if #subscribers == 0 then update_folder_subscriptions() end
		end }
	end } --: is(listing, trashed.Listing)
	return listing
end

return M
