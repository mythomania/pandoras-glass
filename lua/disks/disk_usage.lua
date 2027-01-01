-- Measures what takes up the space in a folder on any storage, in one pass through everything below it. Keeps only what is large enough, so
-- that memory is bounded.
-- Symbolic links aren't followed. A file with several hard links is counted once for each of them.
local item_list = require("search.item_list")
local property = require("search.property")
local results = require("results")

local M = {}

-- The size of a folder or file.
-- key: The path relative to the measured folder, with "/" between names. "" is the measured folder itself.
-- contained_bytes: The sum of the sizes of all files in it, at any depth. The space on the disk can be more, or less for files with holes.
-- unreadable_folder_count: Folders in it that couldn't be read. If there are any, the other values are lower bounds.
-- omitted_item_count, omitted_bytes: What is directly in the folder and has no entry of its own, because it's too small or too deep.
--: DiskUsageEntry = {
--:   key = String,
--:   is_folder = Boolean,
--:   contained_bytes = Number,
--:   contained_file_count = Number,
--:   unreadable_folder_count = Number,
--:   omitted_item_count = Number,
--:   omitted_bytes = Number,
--: }
-- contained_bytes, contained_file_count, unreadable_folder_count: While the folder is open, without those of the open subfolder, which are
--   added when that is left. So adding a file takes the same time at any depth.
-- small_file_count, small_file_bytes: Files directly in the folder that are smaller than min_share of all bytes and that will be omitted at
--   the next pruning. They have no node of their own, because creating one for each took most of the time of a pass.
--: UsageNode = {
--:   name = String,
--:   depth = Number,
--:   is_folder = Boolean,
--:   is_open = Boolean,
--:   contained_bytes = Number,
--:   contained_file_count = Number,
--:   unreadable_folder_count = Number,
--:   omitted_item_count = Number,
--:   omitted_bytes = Number,
--:   child_nodes = List(UsageNode),
--:   small_file_count = Number,
--:   small_file_bytes = Number,
--: }
-- Receives the folders and files of a pass, depth first.
-- enter_folder(name): Opens a folder in the one that is open. add_item(name, size_bytes): Adds a file, or anything else that isn't a
--   folder, to it.
-- mark_folder_unreadable(): The open folder can't be read. leave_folder(): Closes the open folder.
-- list_entries(): Returns the entries so far, the measured folder first. Can be called during the pass.
--: DiskUsageAccumulator = {
--:   enter_folder = Function({ String }, {}),
--:   add_item = Function({ String, Number }, {}),
--:   mark_folder_unreadable = Function({}, {}),
--:   leave_folder = Function({}, {}),
--:   list_entries = Function({}, { List(DiskUsageEntry) }),
--:   get_file_count = Function({}, { Number }),
--:   get_total_bytes = Function({}, { Number }),
--: }
-- size_bytes: 0 for a folder.
--: ListedItem = {
--:   name = String,
--:   is_folder = Boolean,
--:   size_bytes = Number,
--: }
-- error_message: The measurement ended without a complete result.
--: DiskUsageMeasurement = {
--:   entries = List(DiskUsageEntry),
--:   measured_file_count = Number,
--:   measured_bytes = Number,
--:   is_finished = Boolean,
--:   error_message = Optional(String),
--: }
-- An open folder of measure_disk_usage. listed_items: nil until the folder is listed.
--: MeasuredFolder = {
--:   key = String,
--:   listed_items = Optional(List(ListedItem)),
--:   processed_item_count = Number,
--: }
-- Starts a pass and returns a function that stops it. Calls back repeatedly during the pass, and at its end with is_finished.
--: StartMeasurement = Function({ Function({ DiskUsageMeasurement }, {}) }, { Function({}, {}) })
-- list_folder(key, callback): Lists a folder by its key. Calls back with nil if it can't be read.
--: ListFolder = Function({ String, Function({ Optional(List(ListedItem)) }, {}) }, {})

-- Values for min_share and max_depth of which more detail than a view can show remains.
M.DEFAULT_MIN_SHARE, M.DEFAULT_MAX_DEPTH = 1 / 4096, 24
-- With fewer nodes than this, only single folders are pruned, not the whole tree.
local MIN_NODES_TO_PRUNE = 8192
local REPORT_INTERVAL_MS = 250

local NO_NODES = {} --: is(NO_NODES, List(UsageNode))

-- create_disk_usage_accumulator(min_share, max_depth): Calculates the entries of a folder from what a pass finds.
-- It has entries for the measured folder, everything directly in it, and below that for what isn't empty, has at least min_share of all
-- bytes, and is at most max_depth folders deep. Memory is bounded by 1 / min_share, max_depth and the number of items directly in the
-- measured folder.
function M.create_disk_usage_accumulator(min_share, max_depth)
	--: is(min_share, Number); is(max_depth, Number)
	--: returns(DiskUsageAccumulator)
	local root_node = { name = "", depth = 0, is_folder = true, is_open = true, contained_bytes = 0, contained_file_count = 0, unreadable_folder_count = 0, omitted_item_count = 0, omitted_bytes = 0, child_nodes = {}, small_file_count = 0, small_file_bytes = 0 } --: is(root_node, UsageNode)
	-- open_nodes: The path to the open folder, starting with the measured folder.
	-- node_count: Includes files without a node of their own.
	local open_nodes, node_count, node_count_after_pruning = { root_node }, 1, 0 --: is(open_nodes, List(UsageNode))
	local total_bytes, total_file_count = 0, 0
	local function count_nodes(node)
		--: is(node, UsageNode)
		--: returns(Number)
		local subtree_node_count = 1 + node.small_file_count
		for _, child_node in ipairs(node.child_nodes) do subtree_node_count = subtree_node_count + count_nodes(child_node) end
		return subtree_node_count
	end
	-- Keeps items directly in the measured folder, and open folders, because their final size isn't known.
	local function prune_children(node, min_bytes)
		--: is(node, UsageNode); is(min_bytes, Number)
		--: returns()
		if node.depth == 0 then return end
		node.omitted_item_count, node.omitted_bytes, node_count = node.omitted_item_count + node.small_file_count, node.omitted_bytes + node.small_file_bytes, node_count - node.small_file_count
		node.small_file_count, node.small_file_bytes = 0, 0
		local remaining_nodes = {} --: is(remaining_nodes, List(UsageNode))
		for _, child_node in ipairs(node.child_nodes) do
			-- Removes empty items even while min_bytes is 0. Otherwise, all would stay, and each new one would cause a search through all
			-- of them.
			if child_node.is_open or child_node.contained_bytes > 0 and child_node.contained_bytes >= min_bytes and child_node.depth <= max_depth then
				remaining_nodes[#remaining_nodes + 1] = child_node
			else
				node.omitted_item_count, node.omitted_bytes, node_count = node.omitted_item_count + 1, node.omitted_bytes + child_node.contained_bytes, node_count - count_nodes(child_node)
			end
		end
		node.child_nodes = remaining_nodes
	end
	local function prune_subtree(node, min_bytes)
		--: is(node, UsageNode); is(min_bytes, Number)
		--: returns()
		prune_children(node, min_bytes)
		for _, child_node in ipairs(node.child_nodes) do if #child_node.child_nodes > 0 or child_node.small_file_count > 0 then prune_subtree(child_node, min_bytes) end end
	end
	local function count_added_child(parent_node)
		--: is(parent_node, UsageNode)
		--: returns()
		node_count = node_count + 1
		-- In a folder with very many files, what is small compared to the folder is also small compared to everything.
		if #parent_node.child_nodes + parent_node.small_file_count > 2 / min_share then prune_children(parent_node, min_share * total_bytes) end
		if node_count > math.max(MIN_NODES_TO_PRUNE, 2 * node_count_after_pruning) then
			prune_subtree(root_node, min_share * total_bytes)
			node_count_after_pruning = node_count
		end
	end
	local function add_node(node)
		--: is(node, UsageNode)
		--: returns()
		local parent_node = open_nodes[#open_nodes] or root_node
		parent_node.child_nodes[#parent_node.child_nodes + 1] = node
		count_added_child(parent_node)
	end
	local accumulator = { enter_folder = function(name)
		local node = { name = name, depth = #open_nodes, is_folder = true, is_open = true, contained_bytes = 0, contained_file_count = 0, unreadable_folder_count = 0, omitted_item_count = 0, omitted_bytes = 0, child_nodes = {}, small_file_count = 0, small_file_bytes = 0 } --: is(node, UsageNode)
		add_node(node)
		open_nodes[#open_nodes + 1] = node
	end, add_item = function(name, bytes)
		local parent_node = open_nodes[#open_nodes] or root_node
		parent_node.contained_bytes, parent_node.contained_file_count, total_bytes, total_file_count = parent_node.contained_bytes + bytes, parent_node.contained_file_count + 1, total_bytes + bytes, total_file_count + 1
		if #open_nodes > max_depth then
			parent_node.omitted_item_count, parent_node.omitted_bytes = parent_node.omitted_item_count + 1, parent_node.omitted_bytes + bytes
			return
		end
		-- Items directly in the measured folder are never omitted.
		if parent_node.depth > 0 and (bytes == 0 or bytes < min_share * total_bytes) then
			parent_node.small_file_count, parent_node.small_file_bytes = parent_node.small_file_count + 1, parent_node.small_file_bytes + bytes
			return count_added_child(parent_node)
		end
		add_node({ name = name, depth = #open_nodes, is_folder = false, is_open = false, contained_bytes = bytes, contained_file_count = 1, unreadable_folder_count = 0, omitted_item_count = 0, omitted_bytes = 0, child_nodes = NO_NODES, small_file_count = 0, small_file_bytes = 0 })
	end, mark_folder_unreadable = function()
		local parent_node = open_nodes[#open_nodes] or root_node
		parent_node.unreadable_folder_count = parent_node.unreadable_folder_count + 1
	end, leave_folder = function()
		local node = open_nodes[#open_nodes]
		if #open_nodes < 2 or not node then return end
		table.remove(open_nodes)
		node.is_open = false
		local parent_node = open_nodes[#open_nodes] or root_node
		parent_node.contained_bytes, parent_node.contained_file_count, parent_node.unreadable_folder_count = parent_node.contained_bytes + node.contained_bytes, parent_node.contained_file_count + node.contained_file_count, parent_node.unreadable_folder_count + node.unreadable_folder_count
		prune_children(node, min_share * total_bytes)
	end, list_entries = function()
		local entries = {} --: is(entries, List(DiskUsageEntry))
		-- By depth in open_nodes: the sums of the open folders below that one.
		local bytes_in_open_subfolders, files_in_open_subfolders, unreadable_in_open_subfolders = {}, {}, {} --: is(bytes_in_open_subfolders, Map(Number, Number)); is(files_in_open_subfolders, Map(Number, Number)); is(unreadable_in_open_subfolders, Map(Number, Number))
		local bytes, file_count, unreadable_folder_count = 0, 0, 0
		for depth_index = #open_nodes, 1, -1 do
			local node = open_nodes[depth_index]
			bytes_in_open_subfolders[depth_index], files_in_open_subfolders[depth_index], unreadable_in_open_subfolders[depth_index] = bytes, file_count, unreadable_folder_count
			if node then bytes, file_count, unreadable_folder_count = bytes + node.contained_bytes, file_count + node.contained_file_count, unreadable_folder_count + node.unreadable_folder_count end
		end
		local function add_entries(node, key)
			--: is(node, UsageNode); is(key, String)
			--: returns()
			local depth_index = node.is_open and node.depth + 1 or 0
			entries[#entries + 1] = { key = key, is_folder = node.is_folder, contained_bytes = node.contained_bytes + (bytes_in_open_subfolders[depth_index] or 0), contained_file_count = node.contained_file_count + (files_in_open_subfolders[depth_index] or 0), unreadable_folder_count = node.unreadable_folder_count + (unreadable_in_open_subfolders[depth_index] or 0), omitted_item_count = node.omitted_item_count + node.small_file_count, omitted_bytes = node.omitted_bytes + node.small_file_bytes }
			for _, child_node in ipairs(node.child_nodes) do add_entries(child_node, key == "" and child_node.name or key .. "/" .. child_node.name) end
		end
		add_entries(root_node, "")
		return entries
	end, get_file_count = function() return total_file_count end, get_total_bytes = function() return total_bytes end } --: is(accumulator, DiskUsageAccumulator)
	return accumulator
end

-- measure_disk_usage(event_loop, min_share, max_depth, list_folder, callback): Measures a folder by listing everything below it. Calls back
--   at intervals and at the end, and returns a function that stops it without another call.
function M.measure_disk_usage(event_loop, min_share, max_depth, list_folder, callback)
	--: is(event_loop, results.EventLoop); is(min_share, Number); is(max_depth, Number); is(list_folder, ListFolder); is(callback, Function({ DiskUsageMeasurement }, {}))
	--: returns(Function({}, {}))
	local accumulator, is_over, last_report_ms = M.create_disk_usage_accumulator(min_share, max_depth), false, event_loop.now_ms()
	-- Starts with the measured folder.
	local folder_stack = { { key = "", listed_items = nil, processed_item_count = 0 } } --: is(folder_stack, List(MeasuredFolder))
	local function report(is_finished, error_message)
		--: is(is_finished, Boolean); is(error_message, Optional(String))
		--: returns()
		last_report_ms = event_loop.now_ms()
		callback({ entries = accumulator.list_entries(), measured_file_count = accumulator.get_file_count(), measured_bytes = accumulator.get_total_bytes(), is_finished = is_finished, error_message = error_message })
	end
	local measure_next_items
	-- Lists the folder that was entered last. Returns whether list_folder has already called back.
	local function list_current_folder()
		--: returns(Boolean)
		local folder, has_answer, is_starting = folder_stack[#folder_stack], false, true
		if not folder then return true end
		list_folder(folder.key, function(listed_items)
			if is_over then return end
			has_answer, folder.listed_items = true, listed_items or {}
			if not listed_items then
				if #folder_stack == 1 then
					is_over = true
					return report(true, "the folder can't be read")
				end
				accumulator.mark_folder_unreadable()
			end
			-- Doesn't continue from within the callback, because nested folders would make the stack deeper and deeper.
			if not is_starting then event_loop.schedule(measure_next_items, event_loop.now_ms()) end
		end)
		is_starting = false
		return has_answer
	end
	measure_next_items = function()
		while not is_over do
			local folder = folder_stack[#folder_stack]
			local listed_items = folder and folder.listed_items
			if not folder or not listed_items then
				if not list_current_folder() then return end
				continue
			end
			folder.processed_item_count = folder.processed_item_count + 1
			local listed_item = listed_items[folder.processed_item_count]
			if not listed_item then
				table.remove(folder_stack)
				if #folder_stack == 0 then
					is_over = true
					return report(true, nil)
				end
				accumulator.leave_folder()
			elseif listed_item.is_folder then
				accumulator.enter_folder(listed_item.name)
				folder_stack[#folder_stack + 1] = { key = folder.key == "" and listed_item.name or folder.key .. "/" .. listed_item.name, listed_items = nil, processed_item_count = 0 }
			else
				accumulator.add_item(listed_item.name, listed_item.size_bytes)
			end
			if event_loop.now_ms() - last_report_ms >= REPORT_INTERVAL_MS then
				report(false, nil)
				-- Gives other work in the event loop a turn.
				return event_loop.schedule(measure_next_items, event_loop.now_ms())
			end
		end
	end
	event_loop.schedule(measure_next_items, event_loop.now_ms())
	return function() is_over = true end
end

local PROPERTY_NAMES = { contained_bytes = "contained_bytes", contained_file_count = "file_count", unreadable_folder_count = "unknown_folder_count", omitted_item_count = "smaller_item_count", omitted_bytes = "smaller_items_bytes" }

local function row_from_entry(entry)
	--: is(entry, DiskUsageEntry)
	--: returns(item_list.Row)
	local key = entry.key
	local parent_key, name = key:match("^(.*)/([^/]*)$")
	local properties = { { discriminator = "number", name = PROPERTY_NAMES.contained_bytes, number = entry.contained_bytes }, { discriminator = "number", name = PROPERTY_NAMES.contained_file_count, number = entry.contained_file_count }, { discriminator = "number", name = PROPERTY_NAMES.unreadable_folder_count, number = entry.unreadable_folder_count },
		{ discriminator = "number", name = PROPERTY_NAMES.omitted_item_count, number = entry.omitted_item_count }, { discriminator = "number", name = PROPERTY_NAMES.omitted_bytes, number = entry.omitted_bytes } } --: is(properties, List(property.Property))
	if key ~= "" then properties[#properties + 1] = { discriminator = "text", name = item_list.PARENT_KEY_PROPERTY_NAME, text = parent_key or "" } end
	if entry.is_folder then properties[#properties + 1] = { discriminator = "text", name = "kind", text = "folder" } end
	local row = { key = key, name = name or key, properties = properties } --: is(row, item_list.Row)
	return row
end

-- disk_usage_entry_from_row(row): Converts a row of create_disk_usage_listing back to its entry.
function M.disk_usage_entry_from_row(row)
	--: is(row, item_list.Row)
	--: returns(DiskUsageEntry)
	local entry = { key = row.key, is_folder = false, contained_bytes = 0, contained_file_count = 0, unreadable_folder_count = 0, omitted_item_count = 0, omitted_bytes = 0 } --: is(entry, DiskUsageEntry)
	for _, row_property in ipairs(row.properties) do
		if row_property.discriminator == "text" then
			if row_property.name == "kind" and row_property.text == "folder" then entry.is_folder = true end
		elseif row_property.discriminator == "number" then
			local number = row_property.number
			if row_property.name == PROPERTY_NAMES.contained_bytes then entry.contained_bytes = number elseif row_property.name == PROPERTY_NAMES.contained_file_count then entry.contained_file_count = number elseif row_property.name == PROPERTY_NAMES.unreadable_folder_count then entry.unreadable_folder_count = number
			elseif row_property.name == PROPERTY_NAMES.omitted_item_count then entry.omitted_item_count = number elseif row_property.name == PROPERTY_NAMES.omitted_bytes then entry.omitted_bytes = number end
		else end
	end
	return entry
end

local function has_same_values(entry, other_entry)
	--: is(entry, DiskUsageEntry); is(other_entry, DiskUsageEntry)
	--: returns(Boolean)
	return entry.contained_bytes == other_entry.contained_bytes and entry.contained_file_count == other_entry.contained_file_count and entry.unreadable_folder_count == other_entry.unreadable_folder_count and entry.omitted_item_count == other_entry.omitted_item_count and entry.omitted_bytes == other_entry.omitted_bytes and entry.is_folder == other_entry.is_folder
end

-- create_disk_usage_listing(start_measurement): Returns a list with one row per entry. The row has the key of the entry and the properties
--   parent_key, contained_bytes, file_count, unknown_folder_count, smaller_item_count, smaller_items_bytes, and kind "folder" for a folder.
-- list and subscribe_to_changes each start a measurement. Their progress is the number of files so far, with a total once it's finished.
-- subscribe_to_changes reports rows during the measurement. find_row_by_key uses the last finished measurement.
function M.create_disk_usage_listing(start_measurement)
	--: is(start_measurement, StartMeasurement)
	--: returns(item_list.Listing)
	local last_entries = {} --: is(last_entries, List(DiskUsageEntry))
	local disk_usage_listing = { list = function(callback)
		local steps = results.create_operation_sequence_with_progress()
		local stop_measurement = start_measurement(function(measurement)
			steps.report_progress({ completed_count = measurement.measured_file_count, total_count = measurement.is_finished and measurement.measured_file_count or nil, unit = "files" })
			if not measurement.is_finished then return end
			local error_message = measurement.error_message
			if error_message then return callback(results.failed(error_message)) end
			local rows = {} --: is(rows, List(item_list.Row))
			for index, entry in ipairs(measurement.entries) do rows[index] = row_from_entry(entry) end
			last_entries = measurement.entries
			callback(results.success_with_list_page(rows, nil, nil))
		end)
		steps.set_current_operation({ cancel = function()
			stop_measurement()
			callback({ discriminator = "stopped" })
		end })
		return steps.operation
	end, find_row_by_key = function(key, callback)
		local found_row = nil --: is(found_row, Optional(item_list.Row))
		for _, entry in ipairs(last_entries) do if entry.key == key then found_row = row_from_entry(entry) end end
		callback(results.success(found_row))
		return { cancel = function() end }
	end, subscribe_to_changes = function(listener)
		local steps, known_entries_by_key = results.create_operation_sequence_with_progress(), {} --: is(known_entries_by_key, Map(String, DiskUsageEntry))
		listener.on_started({ can_have_missed_events = false })
		local stop_measurement = start_measurement(function(measurement)
			local changed_rows, deleted_keys, current_entries_by_key = {}, {}, {} --: is(changed_rows, List(item_list.Row)); is(deleted_keys, List(String)); is(current_entries_by_key, Map(String, DiskUsageEntry))
			for _, entry in ipairs(measurement.entries) do
				local known_entry = known_entries_by_key[entry.key]
				current_entries_by_key[entry.key] = entry
				if not known_entry or not has_same_values(known_entry, entry) then changed_rows[#changed_rows + 1] = row_from_entry(entry) end
			end
			for key in pairs(known_entries_by_key) do if not current_entries_by_key[key] then deleted_keys[#deleted_keys + 1] = key end end
			known_entries_by_key = current_entries_by_key
			if #changed_rows > 0 or #deleted_keys > 0 then listener.on_event({ changed_rows = changed_rows, deleted_keys = deleted_keys }) end
			if measurement.is_finished and not measurement.error_message then last_entries = measurement.entries end
			local error_message = measurement.error_message
			if error_message then listener.on_interrupted(error_message) end
			steps.report_progress({ completed_count = measurement.measured_file_count, total_count = measurement.is_finished and measurement.measured_file_count or nil, unit = "files" })
		end)
		steps.set_current_operation({ cancel = stop_measurement })
		return steps.operation
	end } --: is(disk_usage_listing, item_list.Listing)
	return disk_usage_listing
end

return M
