-- The disk operations of folders.disk_folder. They block, so they run in a separate process (files.disks). Checks and changes that must not
-- be separated are one task.
--
-- Another item can take the place of the checked one before the operation. So tasks that use the content of a file access it through an
-- item handle, and folders stay open while something in them is changed. No system call removes a name only if it still belongs to the same
-- item, so the item is first renamed to an unguessable ".NAME.part-..." and checked again. If it's another item, it gets its name back.
-- Remaining race conditions:
-- - Without FileSystem.exchange_names (NFS, Windows), what others write just before a file is replaced is lost.
-- - Where folders can't be renamed (overlayfs), another empty folder that has just taken the name is removed.
-- - On file systems without creation times, a new item can get the inode number of a deleted one. They then count as the same, except for
-- the size and time of a file.
-- - If the program is killed at that moment, an item that was to be removed stays as ".NAME.part-...".
local process_protocol = require("library_process.protocol")
local hash = require("web.hash")
local memories = require("bind.memory")
local paths = require("path")
local execute_permission = require("files.execute_permission")
local attribute_names = require("files.extended_attributes")
local text_properties = require("files.text_properties")
local file_system = require("files.file_system")
local folder_error_messages = require("folders.error_messages")
local text_operations = require("unicode.text_operations")
local property = require("search.property")
local disk_usage = require("disks.disk_usage")

--: local Value = process_protocol.Value
-- A pass of disks.disk_usage over everything below a folder.
-- device_id: Of that folder. Folders on other file systems count as empty.
-- open_folder_paths, directory_iterators: From the folder to the subfolder that is being read.
-- worked_ms_since_response: How long it was measured since continue_measurement last returned.
--: RunningMeasurement = {
--:   accumulator = disk_usage.DiskUsageAccumulator,
--:   device_id = Number,
--:   open_folder_paths = List(String),
--:   directory_iterators = List(file_system.DirectoryIterator),
--:   is_done = Boolean,
--:   worked_ms_since_response = Number,
--: }
--: local Status = file_system.FileStatus

local NO_ITEM = process_protocol.NONE
local ITEMS_PER_MESSAGE = 500
-- The least that is read at once, because some files report a wrong size, such as those in /proc.
local MIN_READ_BYTES = 4096
-- Stands for the status of a folder that the user chose by its path, so any folder there is accepted.
local OUTERMOST = "outermost"
-- STEP_MS: How long a task for copying or measuring runs before it responds, so that it can be stopped.
local COPY_CHUNK_BYTES, STEP_MS = 4 * 2 ^ 20, 100

local function require_text(value)
	--: is(value, Optional(Value))
	--: returns(String)
	if type(value) ~= "string" then error("a text was expected", 0) end
	return value
end
local function require_number(value)
	--: is(value, Optional(Value))
	--: returns(Number)
	if type(value) ~= "number" then error("a number was expected", 0) end
	return value
end
local FILE_TYPE_BY_NAME = { file = "file", dir = "dir", link = "link", other = "other" }
--: is(FILE_TYPE_BY_NAME, Map(String, OneOf("file", "dir", "link", "other")))

local function value_from_status(status)
	--: is(status, Status)
	--: returns(process_protocol.Fields)
	return { discriminator = "fields", fields = { file_type = status.file_type, permission_bits = status.permission_bits, inode_number = status.inode_number, device_id = status.device_id, hard_link_count = status.hard_link_count, size = status.size, mtime = status.mtime, mtime_nsec = status.mtime_nsec, ctime = status.ctime, ctime_nsec = status.ctime_nsec, birth_time = status.birth_time, is_hidden = status.is_hidden } }
end
local function status_from_value(value)
	--: is(value, Optional(Value))
	--: returns(Optional(Status))
	if type(value) ~= "table" or value.discriminator ~= "fields" then return nil end
	local fields = value.fields
	return { file_type = FILE_TYPE_BY_NAME[require_text(fields.file_type)] or "other", permission_bits = require_number(fields.permission_bits), inode_number = require_number(fields.inode_number), device_id = require_number(fields.device_id), hard_link_count = require_number(fields.hard_link_count), size = require_number(fields.size), mtime = require_number(fields.mtime), mtime_nsec = require_number(fields.mtime_nsec),
		ctime = require_number(fields.ctime), ctime_nsec = require_number(fields.ctime_nsec), birth_time = require_text(fields.birth_time), is_hidden = fields.is_hidden == true or nil }
end
-- Returns a text of about 100 bytes, for long lists. It is the version_tag of folder entries. link_target: "" if it isn't a link.
local function text_from_status(status, link_target)
	--: is(status, Status); is(link_target, String)
	--: returns(String)
	return ("%s\0%.0f\0%.0f\0%.0f\0%.0f\0%.0f\0%.0f\0%.0f\0%.0f\0%.0f\0%s\0%s\0%s"):format(status.file_type, status.size, status.mtime, status.mtime_nsec, status.permission_bits, status.inode_number, status.device_id, status.hard_link_count, status.ctime, status.ctime_nsec,
		status.is_hidden and "h" or "", status.birth_time, link_target)
end
-- Returns the status and the target of the link, as passed to text_from_status.
local function status_from_text(status_text)
	--: is(status_text, String)
	--: returns(Status, String)
	local parts, start = {}, 1 --: is(parts, List(String))
	for i = 1, 12 do
		local separator_position = status_text:find("\0", start, true) or error("a status was expected", 0)
		parts[i], start = status_text:sub(start, separator_position - 1), separator_position + 1
	end
	local function number_at(i)
		--: is(i, Number)
		--: returns(Number)
		return tonumber(parts[i] or "") or error("a number was expected", 0)
	end
	local status = { file_type = FILE_TYPE_BY_NAME[parts[1] or ""] or "other", size = number_at(2), mtime = number_at(3), mtime_nsec = number_at(4), permission_bits = number_at(5), inode_number = number_at(6), device_id = number_at(7), hard_link_count = number_at(8), ctime = number_at(9), ctime_nsec = number_at(10),
		is_hidden = parts[11] == "h" or nil, birth_time = parts[12] or "" } --: is(status, Status)
	return status, status_text:sub(start)
end
-- Returns the file type, the size in bytes, the modification time in Unix seconds and whether the item is hidden.
local function parse_status_summary(status_text)
	--: is(status_text, String)
	--: returns(String, Number, Number, Boolean)
	local file_type, size, modification_seconds, modification_nanoseconds = status_text:match("^(%w+)%z(%d+)%z(%-?%d+)%z(%d+)%z")
	return file_type or "other", tonumber(size or "") or 0, (tonumber(modification_seconds or "") or 0) + (tonumber(modification_nanoseconds or "") or 0) / 1e9, status_text:find("^%w+%z%d+%z%-?%d+%z%d+%z%d+%z%d+%z%d+%z%d+%z%-?%d+%z%d+%zh") ~= nil
end
-- Returns File.version, which changes whenever the file is replaced or written to.
local function version_from_status(status)
	--: is(status, Status)
	--: returns(String)
	return ("%.0f %.0f.%09.0f"):format(status.inode_number, status.ctime, status.ctime_nsec)
end
local function require_status(value)
	--: is(value, Optional(Value))
	--: returns(Status)
	return status_from_value(value) or error("its previous status is missing", 0)
end

-- Returns whether both are the same item, even if it was changed.
local function is_same_item(file_status, other_file_status)
	--: is(file_status, Status); is(other_file_status, Status)
	--: returns(Boolean)
	return file_status.file_type == other_file_status.file_type and file_status.inode_number == other_file_status.inode_number and file_status.device_id == other_file_status.device_id and (file_status.birth_time == other_file_status.birth_time or file_status.birth_time == "" or other_file_status.birth_time == "")
end
-- Returns whether it's the same item, and for a file, whether its size and modification time are the same too.
local function is_unchanged_since(current_status, earlier_status)
	--: is(current_status, Optional(Status)); is(earlier_status, Status)
	--: returns(Boolean)
	return current_status ~= nil and is_same_item(current_status, earlier_status) and (current_status.file_type ~= "file" or current_status.size == earlier_status.size and current_status.mtime == earlier_status.mtime and current_status.mtime_nsec == earlier_status.mtime_nsec)
end

--: TaskResult = Optional(List(Value))
--: local ItemHandle = file_system.ItemHandle
-- The content of a new or replaced file while it is being written.
-- status: Of the temporary file, to remove only that one.
-- replaced_status: nil for a new file, whose name must be free.
--: TemporaryFile = { open_file = file_system.OpenFile, folder_handle = ItemHandle, folder_path = String, target_name = String, temporary_name = String, status = Status, replaced_status = Optional(Status) }

-- Returns two functions:
-- run_task(task_name, values): Returns the result values, or nil and an error message. The tasks below describe their values.
-- measure_in_background(): Continues all measurements for a short time and returns whether there is more to measure. To be called between
--   tasks, so that measuring doesn't wait for the app.
--
-- In the values, STATUS is the status of a listed item (value_from_status). Tasks apply to exactly that item and fail if it was replaced or
-- changed. FOLDER is two values: a path and the STATUS of that folder, or OUTERMOST.
local function create_disk_worker_tasks(files, memory, get_random_bytes, now_ms)
	--: is(now_ms, Function({}, { Number }))
	--: is(files, file_system.FileSystem)
	--: is(memory, memories.Memory)
	--: is(get_random_bytes, Function({ Number }, { String }))
	--: returns(Function({ String, List(Value) }, { Optional(List(Value)), Optional(String) }), Function({}, { Boolean }))
	local tasks, temporary_file_by_name = {}, {}
	--: is(tasks, Map(String, Function({ List(Value) }, { TaskResult, Optional(String) }))); is(temporary_file_by_name, Map(String, TemporaryFile))
	local function get_item_name(path)
		--: is(path, String)
		--: returns(String)
		return path:match("[^/]*$") or path
	end
	local function fail_as_changed(name)
		--: is(name, String)
		--: returns(TaskResult, Optional(String))
		return nil, name .. " has changed since it was loaded"
	end
	local function fail_as_taken(name)
		--: is(name, String)
		--: returns(TaskResult, Optional(String))
		return nil, name .. " already exists"
	end
	local function create_temporary_name(name)
		--: is(name, String)
		--: returns(String)
		return "." .. name:sub(1, 200) .. ".part-" .. hash.hex_from_bytes(get_random_bytes(8))
	end
	local function path_in_directory(item_handle, name)
		--: is(item_handle, ItemHandle); is(name, String)
		--: returns(String)
		return item_handle.path .. "/" .. name
	end
	local function join_path(path, name)
		--: is(path, String); is(name, String)
		--: returns(String)
		return path .. "/" .. name
	end

	-- Error messages show the original name, not the temporary one.
	local function replace_in_error(error_message, text_to_replace, replacement)
		--: is(error_message, Optional(String)); is(text_to_replace, String); is(replacement, String)
		--: returns(Optional(String))
		if not error_message then return nil end
		local start_position, end_position = error_message:find(text_to_replace, 1, true)
		if not start_position or not end_position then return error_message end
		return error_message:sub(1, start_position - 1) .. replacement .. error_message:sub(end_position + 1)
	end
	local function error_with_folder_path(error_message, item_handle, path)
		--: is(error_message, Optional(String)); is(item_handle, ItemHandle); is(path, String)
		--: returns(Optional(String))
		return replace_in_error(error_message, error_message and error_message:find(item_handle.path .. "/", 1, true) and path:sub(-1) == "/" and item_handle.path .. "/" or item_handle.path, path)
	end

	local function error_message_naming_target_file(error_message, item_handle, folder_path, temporary_name, target_name)
		--: is(error_message, Optional(String)); is(item_handle, ItemHandle); is(folder_path, String); is(temporary_name, String); is(target_name, String)
		--: returns(Optional(String))
		return replace_in_error(error_with_folder_path(error_message, item_handle, folder_path), temporary_name, target_name)
	end

	-- listed_status_value: The second value of a FOLDER.
	local function open_folder(path, listed_status_value)
		--: is(path, String); is(listed_status_value, Optional(Value))
		--: returns(Optional(ItemHandle), Optional(String))
		local expected_status = nil --: is(expected_status, Optional(Status))
		if listed_status_value ~= OUTERMOST then expected_status = require_status(listed_status_value) end
		local item_handle, error_message = files.open_item_handle(path, expected_status == nil)
		if not item_handle then return nil, expected_status and get_item_name(path) .. " has changed since it was loaded" or error_message end
		local current_status, status_error = item_handle.status()
		if current_status and current_status.file_type == "dir" and (not expected_status or is_same_item(current_status, expected_status)) then return item_handle, nil end
		item_handle.close()
		if not current_status then return nil, status_error end
		return nil, expected_status and get_item_name(path) .. " has changed since it was loaded" or path .. " isn't a folder"
	end
	local function run_in_folder(path, listed_status_value, continuation)
		--: is(path, String); is(listed_status_value, Optional(Value))
		--: is(continuation, Function({ ItemHandle }, { TaskResult, Optional(String) }))
		--: returns(TaskResult, Optional(String))
		local item_handle, error_message = open_folder(path, listed_status_value)
		if not item_handle then return nil, error_message end
		local result, task_error = continuation(item_handle)
		item_handle.close()
		return result, error_with_folder_path(task_error, item_handle, path)
	end
	-- Passes the parent folder and the name to continuation. Any folder that is there now is accepted, because the item itself is checked.
	local function run_in_parent_folder(path, continuation)
		--: is(path, String)
		--: is(continuation, Function({ ItemHandle, String }, { TaskResult, Optional(String) }))
		--: returns(TaskResult, Optional(String))
		return run_in_folder(paths.dirname(path), OUTERMOST, function(item_handle) return continuation(item_handle, get_item_name(path)) end)
	end
	-- Calls continuation if the file is unchanged. The path of the item handle refers to that file even if it's renamed.
	local function run_with_file(path, expected_status, continuation)
		--: is(path, String); is(expected_status, Status)
		--: is(continuation, Function({ ItemHandle }, { TaskResult, Optional(String) }))
		--: returns(TaskResult, Optional(String))
		local item_handle = files.open_item_handle(path, false)
		if not item_handle then return fail_as_changed(get_item_name(path)) end
		if not is_unchanged_since(item_handle.status(), expected_status) then
			item_handle.close()
			return fail_as_changed(get_item_name(path))
		end
		local result, error_message = continuation(item_handle)
		item_handle.close()
		return result, replace_in_error(error_message, item_handle.path, path)
	end

	-- Waits until a new name is stored on the disk, and returns the STATUS.
	local function sync_and_get_status(item_handle, name)
		--: is(item_handle, ItemHandle); is(name, String)
		--: returns(TaskResult, Optional(String))
		local ok, error_message = files.sync_directory(item_handle.path)
		if not ok then return nil, error_message end
		local current_status = files.status(path_in_directory(item_handle, name))
		if not current_status then return fail_as_changed(name) end
		return { value_from_status(current_status) }, nil
	end

	-- Restores the name of an item that turned out to be a different one. Always returns an error message.
	local function restore_name(item_handle, name, original_folder_handle, original_name)
		--: is(item_handle, ItemHandle); is(name, String); is(original_folder_handle, ItemHandle); is(original_name, String)
		--: returns(TaskResult, Optional(String))
		if files.rename_without_replacing(path_in_directory(item_handle, name), path_in_directory(original_folder_handle, original_name)) then return fail_as_changed(original_name) end
		return nil, original_name .. " has changed since it was loaded. The changed version couldn't be renamed back, and is now called " .. name
	end

	-- remove(temporary_path): Called after the item was renamed and checked again.
	local function remove_if_unchanged(item_handle, name, expected_status, remove)
		--: is(item_handle, ItemHandle); is(name, String); is(expected_status, Status)
		--: is(remove, Function({ String }, { Optional(Boolean), Optional(String) }))
		--: returns(TaskResult, Optional(String))
		if not is_unchanged_since(files.status(path_in_directory(item_handle, name)), expected_status) then return fail_as_changed(name) end
		local temporary_name = create_temporary_name(name)
		local ok, error_message = files.rename_and_replace(path_in_directory(item_handle, name), path_in_directory(item_handle, temporary_name))
		if not ok then
			-- For folders on overlayfs, which can't be renamed. Only empty ones are removed, so nothing is lost.
			if expected_status.file_type == "dir" and files.remove_empty_directory(path_in_directory(item_handle, name)) then return {}, nil end
			return nil, error_message
		end
		if not is_unchanged_since(files.status(path_in_directory(item_handle, temporary_name)), expected_status) then return restore_name(item_handle, temporary_name, item_handle, name) end
		local is_gone, removal_error = remove(path_in_directory(item_handle, temporary_name))
		if is_gone then return {}, nil end
		files.rename_without_replacing(path_in_directory(item_handle, temporary_name), path_in_directory(item_handle, name))
		return nil, replace_in_error(removal_error, temporary_name, name)
	end

	-- Values: path, STATUS. Fails if the item was replaced or changed.
	function tasks.check_item(values)
		local path, expected_status = require_text(values[1]), require_status(values[2])
		if is_unchanged_since(files.status(path), expected_status) then return {}, nil end
		return fail_as_changed(get_item_name(path))
	end
	local function value_from_item(full, name, status)
		--: is(full, String); is(name, String); is(status, Status)
		--: returns(process_protocol.Fields)
		local value = value_from_status(status)
		value.fields.name = name
		if status.file_type == "link" then value.fields.link_target = files.read_link(full) or "" end
		return value
	end
	-- Values: FOLDER, name. Returns the STATUS with the additional field "name", and "link_target" for a link, or NO_ITEM.
	function tasks.find_item(values)
		local name = require_text(values[3])
		return run_in_folder(require_text(values[1]), values[2], function(item_handle)
			local current_status, error_message = files.status(path_in_directory(item_handle, name))
			if current_status then return { value_from_item(path_in_directory(item_handle, name), name, current_status) }, nil end
			if files.is_path_free(path_in_directory(item_handle, name)) then return { NO_ITEM }, nil end
			return nil, error_message
		end)
	end
	-- Values: FOLDER. Returns Items of packed texts (library_process.protocol): for each item its name and its text_from_status.
	function tasks.list_items(values)
		return run_in_folder(require_text(values[1]), values[2], function(item_handle)
			local directory_entries, error_message = files.list_directory(item_handle.path)
			if not directory_entries then return nil, error_message end
			local packed_items, items = {}, {}
			--: is(packed_items, List(Value)); is(items, List(Value))
			for _, directory_entry in ipairs(directory_entries) do
				-- nil: removed in the meantime.
				local status = files.status(path_in_directory(item_handle, directory_entry.name))
				if status then items[#items + 1], items[#items + 2] = directory_entry.name, text_from_status(status, status.file_type == "link" and files.read_link(path_in_directory(item_handle, directory_entry.name)) or "") end
				if #items == 2 * ITEMS_PER_MESSAGE then packed_items[#packed_items + 1], items = process_protocol.packed(items), {} end
			end
			if #items > 0 then packed_items[#packed_items + 1] = process_protocol.packed(items) end
			return { { discriminator = "items", items = packed_items } }, nil
		end)
	end
	-- Values: FOLDER, max_names. Returns how many items aren't hidden, then the first of their names in alphabetical order.
	function tasks.summarize_folder(values)
		return run_in_folder(require_text(values[1]), values[2], function(item_handle)
			local directory_entries, error_message = files.list_directory(item_handle.path)
			if not directory_entries then return nil, error_message end
			-- Only the first names are kept while reading, because a folder can have hundreds of thousands.
			local first_names, lowercase_names, count, max_names = {}, {}, 0, require_number(values[3]) --: is(first_names, List(String)); is(lowercase_names, List(String))
			for _, directory_entry in ipairs(directory_entries) do
				local name = directory_entry.name
				if name:sub(1, 1) == "." then continue end
				count = count + 1
				local lowercase_name, index = text_operations.lowercase_ascii(name), #first_names + 1
				while index > 1 do
					local previous_lowercase_name, previous_name = lowercase_names[index - 1] or "", first_names[index - 1] or ""
					if previous_lowercase_name < lowercase_name or previous_lowercase_name == lowercase_name and previous_name < name then break end
					index = index - 1
				end
				if index > max_names then continue end
				table.insert(first_names, index, name)
				table.insert(lowercase_names, index, lowercase_name)
				if #first_names > max_names then
					table.remove(first_names)
					table.remove(lowercase_names)
				end
			end
			local result = { count } --: is(result, List(Value))
			for _, name in ipairs(first_names) do result[#result + 1] = name end
			return result, nil
		end)
	end
	local function read(item_handle, status, start_offset, byte_count)
		--: is(item_handle, ItemHandle); is(status, Status); is(start_offset, Number); is(byte_count, Number)
		--: returns(TaskResult, Optional(String))
		local open_file, error_message = files.open_file_for_reading(item_handle.path)
		if not open_file then return nil, error_message end
		-- Reads less than byte_count first, because allocating that much memory takes longer than reading a small file. One byte more than
		-- the size shows whether the file has grown.
		local first_byte_count = math.min(byte_count, math.max(status.size - start_offset + 1, MIN_READ_BYTES))
		local bytes, read_error = open_file:read_at(start_offset, first_byte_count)
		local content = bytes and bytes:text(0, bytes:size()) or ""
		if bytes and #content == first_byte_count and first_byte_count < byte_count then
			bytes, read_error = open_file:read_at(start_offset + first_byte_count, byte_count - first_byte_count)
			content = content .. (bytes and bytes:text(0, bytes:size()) or "")
		end
		open_file:close()
		if not bytes then return nil, read_error end
		return { content, value_from_status(status) }, nil
	end
	-- Values: path, STATUS, start_offset, byte_count. Returns the bytes and the STATUS.
	function tasks.read_file(values)
		local expected_status, start_offset, byte_count = require_status(values[2]), require_number(values[3]), require_number(values[4])
		return run_with_file(require_text(values[1]), expected_status, function(item_handle) return read(item_handle, expected_status, start_offset, byte_count) end)
	end
	-- Values: path, start_offset, byte_count. Returns the bytes and STATUS of the file that is there now.
	function tasks.read_current_file(values)
		local path, start_offset, byte_count = require_text(values[1]), require_number(values[2]), require_number(values[3])
		local status, error_message = files.status(path)
		if not status then return nil, error_message end
		-- Reading a pipe could block forever.
		if status.file_type ~= "file" then return nil, get_item_name(path) .. " is no longer a file" end
		return run_with_file(path, status, function(item_handle) return read(item_handle, status, start_offset, byte_count) end)
	end
	-- Replacing a read-only file only requires write access to its folder, so this must be checked.
	local function is_read_only(path)
		--: is(path, String)
		--: returns(Boolean)
		return files.status(path) ~= nil and not files.can_write(path)
	end
	local function fail_as_read_only(name)
		--: is(name, String)
		--: returns(TaskResult, Optional(String))
		return nil, name .. " is read-only"
	end
	local function create_temporary_file(item_handle, folder_path, name, expected_status)
		--: is(item_handle, ItemHandle); is(folder_path, String); is(name, String); is(expected_status, Optional(Status))
		--: returns(TaskResult, Optional(String))
		local temporary_name = create_temporary_name(name)
		local open_file, error_message = files.create_private_file(path_in_directory(item_handle, temporary_name))
		local status = open_file and files.status(path_in_directory(item_handle, temporary_name))
		if not open_file or not status then
			item_handle.close()
			return nil, error_message_naming_target_file(error_message, item_handle, folder_path, temporary_name, name)
		end
		temporary_file_by_name[temporary_name] = { open_file = open_file, folder_handle = item_handle, folder_path = folder_path, target_name = name, temporary_name = temporary_name, status = status, replaced_status = expected_status }
		return { temporary_name }, nil
	end
	-- Values: FOLDER, name. Returns an ID for write_chunk, cancel_file and finish_file. Like start_replacement, it checks the target at
	--   once, so that nobody writes for hours what will be refused. finish_file checks it again.
	function tasks.start_new_file(values)
		local path, name = require_text(values[1]), require_text(values[3])
		local item_handle, error_message = open_folder(path, values[2])
		if not item_handle then return nil, error_message end
		if files.status(path_in_directory(item_handle, name)) then
			item_handle.close()
			return fail_as_taken(name)
		end
		return create_temporary_file(item_handle, path, name, nil)
	end
	-- Values: path, STATUS. Returns an ID like start_new_file.
	function tasks.start_replacement(values)
		local path, expected_status = require_text(values[1]), require_status(values[2])
		local folder_path, name = paths.dirname(path), get_item_name(path)
		local item_handle, error_message = open_folder(folder_path, OUTERMOST)
		if not item_handle then return nil, error_message end
		if not is_unchanged_since(files.status(path_in_directory(item_handle, name)), expected_status) then
			item_handle.close()
			return fail_as_changed(name)
		end
		if is_read_only(path_in_directory(item_handle, name)) then
			item_handle.close()
			return fail_as_read_only(name)
		end
		return create_temporary_file(item_handle, folder_path, name, expected_status)
	end
	-- Values: ID, bytes.
	function tasks.write_chunk(values)
		local temporary_file = temporary_file_by_name[require_text(values[1])]
		if not temporary_file then return nil, "this file is no longer being written" end
		local ok, error_message = temporary_file.open_file:write(memory.view(require_text(values[2])))
		if not ok then return nil, error_message_naming_target_file(error_message, temporary_file.folder_handle, temporary_file.folder_path, temporary_file.temporary_name, temporary_file.target_name) end
		return {}, nil
	end
	-- has_temporary_name: Whether the file has to be removed.
	local function close(temporary_file, has_temporary_name)
		--: is(temporary_file, TemporaryFile); is(has_temporary_name, Boolean)
		--: returns()
		temporary_file_by_name[temporary_file.temporary_name] = nil
		temporary_file.open_file:close()
		local current_status = has_temporary_name and files.status(path_in_directory(temporary_file.folder_handle, temporary_file.temporary_name))
		if current_status and is_same_item(current_status, temporary_file.status) then files.remove_file_or_link(path_in_directory(temporary_file.folder_handle, temporary_file.temporary_name)) end
		temporary_file.folder_handle.close()
	end
	-- Values: ID.
	function tasks.cancel_file(values)
		local temporary_file = temporary_file_by_name[require_text(values[1])]
		if temporary_file then close(temporary_file, true) end
		return {}, nil
	end
	-- Copies permissions and extended attributes.
	local function copy_metadata_of_replaced_file(temporary_file, replaced_status)
		--: is(temporary_file, TemporaryFile); is(replaced_status, Status)
		--: returns(TaskResult, Optional(String))
		local temporary_path = path_in_directory(temporary_file.folder_handle, temporary_file.temporary_name)
		return run_with_file(path_in_directory(temporary_file.folder_handle, temporary_file.target_name), replaced_status, function(item_handle)
			local ok, error_message = files.set_permissions(temporary_path, replaced_status.permission_bits)
			if not ok then return nil, error_message end
			local extended_attributes, list_error = files.list_extended_attributes(item_handle.path)
			if not extended_attributes then return nil, list_error end
			for _, extended_attribute in ipairs(extended_attributes) do
				ok, error_message = files.set_extended_attribute(temporary_path, extended_attribute.name, extended_attribute.text)
				if not ok then return nil, error_message end
			end
			return {}, nil
		end)
	end
	local function replace(temporary_file, replaced_status)
		--: is(temporary_file, TemporaryFile); is(replaced_status, Status)
		--: returns(TaskResult, Optional(String))
		local item_handle, name, temporary_name = temporary_file.folder_handle, temporary_file.target_name, temporary_file.temporary_name
		local function is_replaced_file(checked_name)
			--: is(checked_name, String)
			--: returns(Boolean)
			local current_status = files.status(path_in_directory(item_handle, checked_name))
			-- If it has gained another hard link, only this one would be replaced.
			return current_status ~= nil and is_unchanged_since(current_status, replaced_status) and current_status.hard_link_count == replaced_status.hard_link_count
		end
		if not is_replaced_file(name) then return fail_as_changed(name) end
		if is_read_only(path_in_directory(item_handle, name)) then return fail_as_read_only(name) end
		if not files.exchange_names(path_in_directory(item_handle, temporary_name), path_in_directory(item_handle, name)) then
			if not is_replaced_file(name) then return fail_as_changed(name) end
			local ok, error_message = files.rename_and_replace(path_in_directory(item_handle, temporary_name), path_in_directory(item_handle, name))
			if not ok then return nil, error_message end
			return {}, nil
		end
		if is_replaced_file(temporary_name) then
			files.remove_file_or_link(path_in_directory(item_handle, temporary_name))
			return {}, nil
		end
		if files.exchange_names(path_in_directory(item_handle, temporary_name), path_in_directory(item_handle, name)) then return fail_as_changed(name) end
		-- The other file was removed at the same time.
		return restore_name(item_handle, temporary_name, item_handle, name)
	end
	-- Values: ID. Returns the STATUS of the new file once the disk has stored it.
	function tasks.finish_file(values)
		local temporary_file = temporary_file_by_name[require_text(values[1])]
		if not temporary_file then return nil, "this file is no longer being written" end
		local item_handle, expected_status, name = temporary_file.folder_handle, temporary_file.replaced_status, temporary_file.target_name
		local function fail(error_message)
			--: is(error_message, Optional(String))
			--: returns(TaskResult, Optional(String))
			close(temporary_file, true)
			return nil, error_message_naming_target_file(error_message, item_handle, temporary_file.folder_path, temporary_file.temporary_name, name)
		end
		local ok, error_message = temporary_file.open_file:sync()
		if not ok then return fail(error_message) end
		-- The result refers to the folder by its path, so that must still be this folder.
		local current_status, current_folder_handle = item_handle.status(), open_folder(temporary_file.folder_path, OUTERMOST)
		local current_folder_status = current_folder_handle and current_folder_handle.status()
		if current_folder_handle then current_folder_handle.close() end
		if not current_status or not current_folder_status or not is_same_item(current_status, current_folder_status) then return fail(get_item_name(temporary_file.folder_path) .. " was replaced while the file was being written") end
		if expected_status then
			local result, replacement_error = copy_metadata_of_replaced_file(temporary_file, expected_status)
			if result then result, replacement_error = replace(temporary_file, expected_status) end
			if not result then return fail(replacement_error) end
		else
			ok, error_message = files.set_permissions(path_in_directory(item_handle, temporary_file.temporary_name), 420) -- 0644
			if not ok then return fail(error_message) end
			ok, error_message = files.rename_without_replacing(path_in_directory(item_handle, temporary_file.temporary_name), path_in_directory(item_handle, name))
			if not ok then
				return fail(files.status(path_in_directory(item_handle, name)) and name .. " already exists" or error_message)
			end
		end
		local result, sync_error = sync_and_get_status(item_handle, name)
		close(temporary_file, false)
		return result, error_with_folder_path(sync_error, item_handle, temporary_file.folder_path)
	end
	-- Values: path, STATUS. Removes anything except a folder.
	function tasks.remove_item(values)
		local expected_status = require_status(values[2])
		return run_in_parent_folder(require_text(values[1]), function(item_handle, name) return remove_if_unchanged(item_handle, name, expected_status, files.remove_file_or_link) end)
	end
	-- Values: path, STATUS. Fails if the file has other hard links.
	function tasks.delete_file_without_other_links(values)
		local path, expected_status = require_text(values[1]), require_status(values[2])
		return run_in_parent_folder(path, function(item_handle, name)
			return remove_if_unchanged(item_handle, name, expected_status, function(temporary_name)
				local current_status = files.status(temporary_name)
				if current_status and current_status.hard_link_count > 1 then return nil, path .. " has hard links elsewhere that can't be found, so it can't be deleted completely" end
				return files.remove_file_or_link(temporary_name)
			end)
		end)
	end
	-- Values: path, STATUS. Fails if the folder isn't empty.
	function tasks.remove_folder(values)
		local expected_status = require_status(values[2])
		return run_in_parent_folder(require_text(values[1]), function(item_handle, name)
			-- Checked before renaming, so that a folder in use doesn't disappear for a moment.
			local directory_entries = files.list_directory(path_in_directory(item_handle, name))
			if directory_entries and #directory_entries > 0 and is_unchanged_since(files.status(path_in_directory(item_handle, name)), expected_status) then return nil, name .. " isn't empty" end
			return remove_if_unchanged(item_handle, name, expected_status, files.remove_empty_directory)
		end)
	end
	-- Values: FOLDER, name. Returns the STATUS.
	function tasks.add_folder(values)
		local name = require_text(values[3])
		return run_in_folder(require_text(values[1]), values[2], function(item_handle)
			local ok, error_message = files.create_directory(path_in_directory(item_handle, name))
			local current_status = files.status(path_in_directory(item_handle, name))
			if not ok and current_status then return fail_as_taken(name) end
			if not ok or not current_status then return nil, error_message end
			return { value_from_status(current_status) }, nil
		end)
	end
	-- Values: FOLDER, name, link_target. Returns the STATUS.
	function tasks.add_link(values)
		local name, link_target = require_text(values[3]), require_text(values[4])
		return run_in_folder(require_text(values[1]), values[2], function(item_handle)
			local ok, error_message = files.create_link(link_target, path_in_directory(item_handle, name))
			if ok then return sync_and_get_status(item_handle, name) end
			if files.status(path_in_directory(item_handle, name)) then return fail_as_taken(name) end
			return nil, error_message
		end)
	end
	-- continuation(source_folder_handle, source_name, destination_folder_handle): Gets what the values path, STATUS and FOLDER refer to.
	local function run_in_both_folders(values, continuation)
		--: is(values, List(Value))
		--: is(continuation, Function({ ItemHandle, String, ItemHandle }, { TaskResult, Optional(String) }))
		--: returns(TaskResult, Optional(String))
		return run_in_parent_folder(require_text(values[1]), function(source_folder_handle, source_name)
			return run_in_folder(require_text(values[3]), values[4], function(destination_folder_handle) return continuation(source_folder_handle, source_name, destination_folder_handle) end)
		end)
	end
	-- Values: path, STATUS, FOLDER, name. Returns the STATUS.
	function tasks.add_hard_link(values)
		local expected_status, name = require_status(values[2]), require_text(values[5])
		return run_in_both_folders(values, function(source_folder_handle, source_name, destination_folder_handle)
			if not is_unchanged_since(files.status(path_in_directory(source_folder_handle, source_name)), expected_status) then return fail_as_changed(source_name) end
			local ok, error_message = files.create_hard_link(path_in_directory(source_folder_handle, source_name), path_in_directory(destination_folder_handle, name))
			local current_status = files.status(path_in_directory(destination_folder_handle, name))
			if not ok and current_status then return fail_as_taken(name) end
			if not ok or not current_status then return nil, error_message end
			if is_unchanged_since(current_status, expected_status) then return sync_and_get_status(destination_folder_handle, name) end
			-- Another file was linked. It still has its own name.
			remove_if_unchanged(destination_folder_handle, name, current_status, files.remove_file_or_link)
			return fail_as_changed(source_name)
		end)
	end
	-- Returns whether the item is this destination folder, or a folder that contains it.
	local function does_item_contain_destination_folder(source_folder_handle, name, destination_folder_handle)
		--: is(source_folder_handle, ItemHandle); is(name, String); is(destination_folder_handle, ItemHandle)
		--: returns(Boolean)
		local real_source_folder_path, real_destination_path = files.realpath(source_folder_handle.path), files.realpath(destination_folder_handle.path)
		if not real_source_folder_path or not real_destination_path then return false end
		local item_path = join_path(real_source_folder_path, name)
		return (real_destination_path .. "/"):sub(1, #item_path + 1) == item_path .. "/"
	end
	-- Values: path, STATUS, FOLDER, name. Returns the STATUS.
	function tasks.rename_item(values)
		local expected_status, name = require_status(values[2]), require_text(values[5])
		return run_in_both_folders(values, function(source_folder_handle, source_name, destination_folder_handle)
			if not is_unchanged_since(files.status(path_in_directory(source_folder_handle, source_name)), expected_status) then return fail_as_changed(source_name) end
			if expected_status.file_type == "dir" and does_item_contain_destination_folder(source_folder_handle, source_name, destination_folder_handle) then return nil, folder_error_messages.FOLDER_MOVED_INTO_ITSELF end
			local ok, error_message = files.rename_without_replacing(path_in_directory(source_folder_handle, source_name), path_in_directory(destination_folder_handle, name))
			if not ok then
				local other_file_status = files.status(path_in_directory(destination_folder_handle, name))
				if other_file_status and not is_same_item(other_file_status, expected_status) then return fail_as_taken(name) end
				return nil, error_message
			end
			if not is_unchanged_since(files.status(path_in_directory(destination_folder_handle, name)), expected_status) then return restore_name(destination_folder_handle, name, source_folder_handle, source_name) end
			files.sync_directory(source_folder_handle.path)
			return sync_and_get_status(destination_folder_handle, name)
		end)
	end
	-- Values: source FOLDER, destination FOLDER, packed texts: for each item its name, its text_from_status and its new name.
	-- Instead of text_from_status, "file" accepts any file, and "" any item. An empty new name keeps the name, with a number if it's taken.
	-- Stops at the first item that can't be moved.
	-- Returns packed texts, for each moved item its new name and text_from_status, and the error message, or "" if all were moved.
	function tasks.move_items(values)
		local request_values = process_protocol.unpacked(require_text(values[5]))
		return run_in_folder(require_text(values[1]), values[2], function(source_folder_handle) return run_in_folder(require_text(values[3]), values[4], function(destination_folder_handle)
			local moved_values, error_message_at_end = {}, "" --: is(moved_values, List(Value))
			local function move(name, expected_status_text, requested_name)
				--: is(name, String); is(expected_status_text, String); is(requested_name, String)
				--: returns(Optional(Boolean), Optional(String))
				local expected_status = expected_status_text ~= "" and expected_status_text ~= "file" and status_from_text(expected_status_text) or nil
				local current_status = files.status(path_in_directory(source_folder_handle, name))
				if not current_status then return nil, name .. " no longer exists" end
				if expected_status_text == "file" and current_status.file_type ~= "file" or expected_status and not is_unchanged_since(current_status, expected_status) then return nil, name .. " has changed since it was loaded" end
				if current_status.file_type == "dir" and does_item_contain_destination_folder(source_folder_handle, name, destination_folder_handle) then return nil, folder_error_messages.FOLDER_MOVED_INTO_ITSELF end
				local name_without_extension, extension = name:match("^(.+)(%.[^.]+)$")
				local name_before_number, name_after_number = name, "" --: is(name_before_number, String); is(name_after_number, String)
				if current_status.file_type ~= "dir" and name_without_extension and extension then name_before_number, name_after_number = name_without_extension, extension end
				local new_name, number_suffix = requested_name ~= "" and requested_name or name, 1
				while true do
					local file_status = files.status(path_in_directory(destination_folder_handle, new_name))
					if not file_status then
						local ok, error_message = files.rename_without_replacing(path_in_directory(source_folder_handle, name), path_in_directory(destination_folder_handle, new_name))
						if ok then break end
						file_status = files.status(path_in_directory(destination_folder_handle, new_name))
						if not file_status or is_same_item(file_status, current_status) then return nil, error_message end
					end
					if requested_name ~= "" then return nil, new_name .. " already exists" end
					number_suffix = number_suffix + 1
					new_name = name_before_number .. " " .. number_suffix .. name_after_number
				end
				local new_status = files.status(path_in_directory(destination_folder_handle, new_name))
				if new_status and is_unchanged_since(new_status, current_status) then
					moved_values[#moved_values + 1], moved_values[#moved_values + 2] = new_name, text_from_status(new_status, "")
					return true, nil
				end
				restore_name(destination_folder_handle, new_name, source_folder_handle, name)
				return nil, name .. " has changed since it was loaded"
			end
			for i = 1, #request_values, 3 do
				local ok, error_message = move(require_text(request_values[i]), require_text(request_values[i + 1]), require_text(request_values[i + 2]))
				if not ok then error_message_at_end = error_message or "unknown reason" break end
			end
			-- Once for all items. If the computer stops before that, some can still be in the source folder.
			if #moved_values > 0 then
				files.sync_directory(destination_folder_handle.path)
				files.sync_directory(source_folder_handle.path)
			end
			return { process_protocol.packed(moved_values), error_message_at_end }, nil
		end) end)
	end
	-- Values: path, STATUS, is_program. Returns the STATUS.
	function tasks.set_is_program(values)
		local path, expected_status = require_text(values[1]), require_status(values[2])
		return run_with_file(path, expected_status, function(item_handle)
			local ok, error_message = files.set_permissions(item_handle.path, execute_permission.permissions_with_execute_bits(expected_status.permission_bits, values[3] == true))
			if not ok then return nil, error_message end
			ok, error_message = files.sync_directory(paths.dirname(path))
			local current_status = item_handle.status()
			if not ok or not current_status then return nil, error_message end
			return { value_from_status(current_status) }, nil
		end)
	end

	-- Values: path, STATUS, Unix seconds, nanoseconds. Returns the STATUS.
	function tasks.set_modification_time(values)
		local path, expected_status = require_text(values[1]), require_status(values[2])
		return run_with_file(path, expected_status, function(item_handle)
			local set = files.set_modification_time
			if not set then return nil, "timestamps can't be set here" end
			local ok, error_message = set(item_handle.path, require_number(values[3]), require_number(values[4]))
			local current_status = item_handle.status()
			if not ok or not current_status then return nil, error_message end
			return { value_from_status(current_status) }, nil
		end)
	end

	-- folder_path, name: Of the original.
	-- display_path: For error messages, relative to the folder from which it is copied.
	-- item_count: How many items a folder contained when it was copied.
	--: CopiedItem = { folder_path = String, name = String, status = Status, display_path = String, item_count = Number }
	-- copied_items: Only filled for a move. What is in a folder comes before the folder.
	-- created_items: Only filled for a move. In the order of their creation.
	-- missing_item_error: Why an item couldn't be copied. A move is undone then.
	--: RunningCopy = { is_move = Boolean, is_removing_originals = Boolean, copied_items = List(CopiedItem), created_items = List({ path = String, is_folder = Boolean }), missing_item_error = Optional(String), remove_created_items = Function({}, {}), run_next_step = Function({}, { Boolean }), copied_file_count = Number, copied_byte_count = Number, new_status = Optional(Status), data_losses = List(Value), error_message = Optional(String), close_folders = Function({}, {}) }
	local copy_by_id, last_copy_number = {}, 0 --: is(copy_by_id, Map(String, RunningCopy))
	local sync_all = files.create_directory_without_sync and files.create_link_without_sync and files.sync_file_system or nil
	local create_directory, create_link = sync_all and files.create_directory_without_sync or files.create_directory, sync_all and files.create_link_without_sync or files.create_link
	-- Copies extended attributes and permissions. What the destination can't store is only reported.
	local function copy_metadata(source_path, destination_path, status, add_data_loss)
		--: is(source_path, String); is(destination_path, String); is(status, Status); is(add_data_loss, Function({ Optional(String) }, {}))
		--: returns()
		for _, extended_attribute in ipairs(files.list_extended_attributes(source_path) or {}) do
			local ok, error_message = files.set_extended_attribute(destination_path, extended_attribute.name, extended_attribute.text)
			if not ok then add_data_loss(error_message) end
		end
		local ok, error_message = files.set_permissions(destination_path, status.permission_bits)
		if not ok then add_data_loss(error_message) end
	end
	-- pause(): Returns after the next continue_copy.
	local function copy(running_copy, source_folder_handle, source_name, destination_folder_handle, name, expected_status, pause)
		--: is(running_copy, RunningCopy); is(source_folder_handle, ItemHandle); is(source_name, String); is(destination_folder_handle, ItemHandle); is(name, String); is(expected_status, Status); is(pause, Function({}, {}))
		--: returns()
		local step_started_ms = now_ms()
		-- Lets the process handle other requests, such as stop_copy. Depends on time and not on a number of files, because
		-- disks differ a lot in speed.
		local function pause_if_step_is_long()
			--: returns()
			if now_ms() - step_started_ms < STEP_MS then return end
			pause()
			step_started_ms = now_ms()
		end
		-- Returns an error message if nothing more can be written. A file that can't be read is only recorded.
		local function copy_file(source_path, destination_path, display_path, status)
			--: is(source_path, String); is(destination_path, String); is(display_path, String); is(status, Status)
			--: returns(Optional(String))
			local function add_data_loss(error_message)
				--: is(error_message, Optional(String))
				--: returns()
				running_copy.data_losses[#running_copy.data_losses + 1] = { discriminator = "fields", fields = { item_path = display_path, error_message = error_message or "" } }
			end
			local function add_missing_item(error_message)
				--: is(error_message, Optional(String))
				--: returns()
				running_copy.missing_item_error = running_copy.missing_item_error or display_path .. ": " .. (error_message or "can't be read")
				add_data_loss(error_message)
			end
			-- Checked again, because something else can be there now, such as a pipe.
			local item_handle, error_message = files.open_item_handle(source_path, false)
			local current_status = item_handle and item_handle.status()
			if not item_handle or not current_status or current_status.file_type ~= "file" then
				if item_handle then item_handle.close() end
				add_missing_item(error_message or "it was replaced meanwhile")
				return nil
			end
			local function close_and_return(error_message_to_return)
				--: is(error_message_to_return, Optional(String))
				--: returns(Optional(String))
				item_handle.close()
				return error_message_to_return
			end
			local input, open_error = files.open_file_for_reading(item_handle.path)
			if not input then
				add_missing_item(replace_in_error(open_error, item_handle.path, display_path))
				return close_and_return(nil)
			end
			local output, create_error = files.create_private_file(destination_path)
			if not output then
				input:close()
				return close_and_return(create_error or "")
			end
			if running_copy.is_move then running_copy.created_items[#running_copy.created_items + 1] = { path = destination_path, is_folder = false } end
			-- Allocating more memory takes longer than copying a small file. One byte more than the size shows whether the file has grown.
			local chunk_size = math.min(COPY_CHUNK_BYTES, current_status.size + 1)
			while true do
				local chunk, read_error = input:read(chunk_size)
				if not chunk then
					add_missing_item(replace_in_error(read_error, item_handle.path, display_path))
					input:close()
					output:close()
					files.remove_file_or_link(destination_path)
					return close_and_return(nil)
				end
				if #chunk > 0 then
					local ok, write_error = output:write(memory.view(chunk))
					if not ok then
						input:close()
						output:close()
						files.remove_file_or_link(destination_path)
						return close_and_return(write_error or "")
					end
				end
				running_copy.copied_byte_count = running_copy.copied_byte_count + #chunk
				pause_if_step_is_long()
				if #chunk < chunk_size then break end
				chunk_size = COPY_CHUNK_BYTES
			end
			input:close()
			local ok, sync_error = true, nil --: is(ok, Optional(Boolean)); is(sync_error, Optional(String))
			if not sync_all then ok, sync_error = output:sync() end
			output:close()
			if not ok then return close_and_return(sync_error or "") end
			copy_metadata(item_handle.path, destination_path, current_status, add_data_loss)
			if files.set_modification_time then
				local is_time_set, time_error = files.set_modification_time(destination_path, current_status.mtime, current_status.mtime_nsec)
				if not is_time_set then add_data_loss(time_error) end
			end
			running_copy.copied_file_count = running_copy.copied_file_count + 1
			pause_if_step_is_long()
			if running_copy.is_move then running_copy.copied_items[#running_copy.copied_items + 1] = { folder_path = paths.dirname(source_path), name = get_item_name(source_path), status = current_status, display_path = display_path, item_count = 0 } end
			return close_and_return(nil)
		end
		-- Of the copy itself, which can be inside the folder that is copied.
		local status_of_folder_copy = nil --: is(status_of_folder_copy, Optional(Status))
		local function copy_folder(source_path, destination_path, display_path, status)
			--: is(source_path, String); is(destination_path, String); is(display_path, String); is(status, Status)
			--: returns(Optional(String))
			local function add_data_loss(item_path, error_message)
				--: is(item_path, String); is(error_message, Optional(String))
				--: returns()
				running_copy.data_losses[#running_copy.data_losses + 1] = { discriminator = "fields", fields = { item_path = item_path, error_message = error_message or "" } }
			end
			local function add_missing_item(item_path, error_message)
				--: is(item_path, String); is(error_message, Optional(String))
				--: returns()
				running_copy.missing_item_error = running_copy.missing_item_error or item_path .. ": " .. (error_message or "can't be read")
				add_data_loss(item_path, error_message)
			end
			local ok, error_message = create_directory(destination_path)
			if not ok then return error_message or "" end
			status_of_folder_copy = status_of_folder_copy or files.status(destination_path)
			if running_copy.is_move then running_copy.created_items[#running_copy.created_items + 1] = { path = destination_path, is_folder = true } end
			local directory_entries, list_error = files.list_directory(source_path)
			if not directory_entries then add_missing_item(display_path, list_error) end
			if running_copy.is_move and directory_entries and #directory_entries > 0 and not files.can_write(source_path) then return display_path .. " is read-only" end
			for _, directory_entry in ipairs(directory_entries or {}) do
				local item_source_path, item_destination_path, item_display_path = join_path(source_path, directory_entry.name), join_path(destination_path, directory_entry.name), display_path .. "/" .. directory_entry.name
				local current_status, status_error = files.status(item_source_path)
				if status_of_folder_copy and current_status and is_same_item(current_status, status_of_folder_copy) then
					-- The copy isn't copied. A move to there is usually refused before, except through a second mount of the same file system.
					if running_copy.is_move then return folder_error_messages.FOLDER_MOVED_INTO_ITSELF end
				elseif not current_status then add_missing_item(item_display_path, status_error)
				elseif running_copy.is_move and current_status.file_type == "dir" and current_status.device_id ~= expected_status.device_id then return item_display_path .. " is on another file system"
				elseif current_status.file_type == "dir" then error_message = copy_folder(item_source_path, item_destination_path, item_display_path, current_status)
				elseif current_status.file_type == "file" then error_message = copy_file(item_source_path, item_destination_path, item_display_path, current_status)
				elseif current_status.file_type == "link" then
					local link_target, read_error = files.read_link(item_source_path)
					local is_link_created, link_error = false, read_error --: is(is_link_created, Optional(Boolean))
					if link_target then is_link_created, link_error = create_link(link_target, item_destination_path) end
					if not is_link_created then add_missing_item(item_display_path, link_error)
					elseif running_copy.is_move then
						running_copy.created_items[#running_copy.created_items + 1] = { path = item_destination_path, is_folder = false }
						running_copy.copied_items[#running_copy.copied_items + 1] = { folder_path = source_path, name = directory_entry.name, status = current_status, display_path = item_display_path, item_count = 0 }
					end
				else add_missing_item(item_display_path, "it's neither a file, a folder nor a link") end
				if error_message then return error_message end
				pause_if_step_is_long()
			end
			-- At the end, because nothing can be added to a read-only folder.
			copy_metadata(source_path, destination_path, status, function(metadata_error) add_data_loss(display_path, metadata_error) end)
			if files.set_modification_time then
				local is_time_set, time_error = files.set_modification_time(destination_path, status.mtime, status.mtime_nsec)
				if not is_time_set then add_data_loss(display_path, time_error) end
			end
			if running_copy.is_move then running_copy.copied_items[#running_copy.copied_items + 1] = { folder_path = paths.dirname(source_path), name = get_item_name(source_path), status = status, display_path = display_path, item_count = #(directory_entries or {}) } end
			return nil
		end
		local temporary_name = name .. ".part"
		if files.status(path_in_directory(destination_folder_handle, temporary_name)) then temporary_name = name .. "." .. hash.hex_from_bytes(get_random_bytes(4)) .. ".part" end
		-- Returns whether nothing was changed, added or removed since it was copied, or else false and the display path of the change.
		local function is_unchanged()
			--: returns(Boolean, String)
			for _, copied_item in ipairs(running_copy.copied_items) do
				local path = join_path(copied_item.folder_path, copied_item.name)
				if not is_unchanged_since(files.status(path), copied_item.status) then return false, copied_item.display_path end
				if copied_item.status.file_type == "dir" and #(files.list_directory(path) or {}) ~= copied_item.item_count then return false, copied_item.display_path end
				pause_if_step_is_long()
			end
			return true, ""
		end
		local function remove_originals()
			--: returns()
			running_copy.is_removing_originals = true
			local item_handle, open_folder_path, is_failure_reported = nil, "", false --: is(item_handle, Optional(ItemHandle))
			for _, copied_item in ipairs(running_copy.copied_items) do
				if copied_item.folder_path ~= open_folder_path then
					if item_handle then item_handle.close() end
					item_handle, open_folder_path = files.open_item_handle(copied_item.folder_path, true), copied_item.folder_path
				end
				local result, removal_error = nil, copied_item.folder_path .. " can't be opened" --: is(result, TaskResult); is(removal_error, Optional(String))
				if item_handle then result, removal_error = remove_if_unchanged(item_handle, copied_item.name, copied_item.status, copied_item.status.file_type == "dir" and files.remove_empty_directory or files.remove_file_or_link) end
				-- Only the first failure is reported, because what stays in a folder also prevents the removal of its parent folders.
				if not result and not is_failure_reported then
					is_failure_reported = true
					running_copy.data_losses[#running_copy.data_losses + 1] = { discriminator = "fields", fields = { item_path = copied_item.display_path, error_message = "it was copied, but the original can't be removed: " .. (removal_error or "") } }
				end
				pause_if_step_is_long()
			end
			if item_handle then item_handle.close() end
			files.sync_directory(source_folder_handle.path)
		end
		local source_path, temporary_path, error_message = path_in_directory(source_folder_handle, source_name), path_in_directory(destination_folder_handle, temporary_name), nil --: is(error_message, Optional(String))
		-- Removes only what this copy created.
		function running_copy.remove_created_items()
			for _, created_item in ipairs(running_copy.created_items) do if created_item.is_folder then files.set_permissions(created_item.path, 448) end end
			for i = #running_copy.created_items, 1, -1 do
				local created_item = running_copy.created_items[i]
				if created_item and created_item.is_folder then files.remove_empty_directory(created_item.path) elseif created_item then files.remove_file_or_link(created_item.path) end
			end
		end
		if expected_status.file_type == "dir" then error_message = copy_folder(source_path, temporary_path, name, expected_status) else error_message = copy_file(source_path, temporary_path, name, expected_status) end
		if not error_message and sync_all then
			local ok, sync_error = sync_all(destination_folder_handle.path)
			if not ok then error_message = sync_error or "" end
		end
		if not error_message and running_copy.is_move then
			local is_source_unchanged, changed_path = is_unchanged()
			error_message = running_copy.missing_item_error or not is_source_unchanged and changed_path .. " was changed while it was copied" or nil
		end
		if not error_message then
			local ok, rename_error = files.rename_without_replacing(temporary_path, path_in_directory(destination_folder_handle, name))
			if not ok then error_message = files.status(path_in_directory(destination_folder_handle, name)) and name .. " already exists" or rename_error or "" end
		end
		if not error_message then
			local values, sync_error = sync_and_get_status(destination_folder_handle, name)
			running_copy.new_status, error_message = values and status_from_value(values[1]) or nil, not values and (sync_error or "") or nil
			if not error_message and running_copy.is_move then remove_originals() end
		elseif running_copy.is_move then
			running_copy.remove_created_items()
		end
		-- An incomplete copy of a folder stays as NAME.part, because its files can be useful.
		if error_message and expected_status.file_type ~= "dir" and files.status(temporary_path) then files.remove_file_or_link(temporary_path) end
		running_copy.error_message = replace_in_error(error_message, temporary_path, name)
	end
	-- Values: path, STATUS, FOLDER, name, is_move. Returns an ID.
	-- Copies a file, or a folder with everything in it, with permissions, modification times, extended attributes and links. The copy is
	-- called NAME.part until the disk has stored everything, also if the program is killed.
	-- is_move: Removes the originals once everything is copied and stored and if nothing of them has changed meanwhile. Otherwise removes
	--   the copy. For moves between file systems.
	function tasks.start_copy(values)
		local path, expected_status, name = require_text(values[1]), require_status(values[2]), require_text(values[5])
		local source_folder_handle, error_message = open_folder(paths.dirname(path), OUTERMOST)
		if not source_folder_handle then return nil, error_message end
		local destination_folder_handle, open_error = open_folder(require_text(values[3]), values[4])
		if not destination_folder_handle then
			source_folder_handle.close()
			return nil, open_error
		end
		local function close_folders()
			source_folder_handle.close()
			destination_folder_handle.close()
		end
		local source_name = get_item_name(path)
		if not is_unchanged_since(files.status(path_in_directory(source_folder_handle, source_name)), expected_status) then
			close_folders()
			return fail_as_changed(source_name)
		end
		if files.status(path_in_directory(destination_folder_handle, name)) then
			close_folders()
			return fail_as_taken(name)
		end
		if values[6] == true and expected_status.file_type == "dir" and does_item_contain_destination_folder(source_folder_handle, source_name, destination_folder_handle) then
			close_folders()
			return nil, folder_error_messages.FOLDER_MOVED_INTO_ITSELF
		end
		if values[6] == true and not files.can_write(source_folder_handle.path) then
			close_folders()
			return nil, paths.dirname(path) .. " is read-only"
		end
		last_copy_number = last_copy_number + 1
		local copy_id = tostring(last_copy_number)
		local running_copy = { is_move = values[6] == true, is_removing_originals = false, copied_items = {}, created_items = {}, missing_item_error = nil, remove_created_items = function() end, run_next_step = function() return true end, copied_file_count = 0, copied_byte_count = 0, new_status = nil, data_losses = {}, error_message = nil, close_folders = function() end } --: is(running_copy, RunningCopy)
		running_copy.run_next_step = create_step_function(function(pause) copy(running_copy, source_folder_handle, source_name, destination_folder_handle, name, expected_status, pause) end)
		running_copy.close_folders = close_folders
		copy_by_id[copy_id] = running_copy
		return { copy_id }, nil
	end
	-- Values: ID. Copies for about STEP_MS. Returns false, the number of copied files and bytes, and whether the originals are being
	--   removed, so that it's too late to stop. At the end returns true, files, bytes, STATUS and Items of Fields with "item_path" and
	--   "error_message" for what couldn't be read or kept.
	function tasks.continue_copy(values)
		local copy_id = require_text(values[1])
		local running_copy = copy_by_id[copy_id]
		if not running_copy then return nil, "it's no longer being copied" end
		local is_done, step_error = false, nil
		local is_ok, raised_error = pcall(function()
			is_done = running_copy.run_next_step()
		end)
		if not is_ok then
			is_done, step_error = true, raised_error
			if running_copy.is_move and not running_copy.is_removing_originals then running_copy.remove_created_items() end
		end
		if not is_done then return { false, running_copy.copied_file_count, running_copy.copied_byte_count, running_copy.is_removing_originals }, nil end
		running_copy.close_folders()
		copy_by_id[copy_id] = nil
		local new_status, error_message = running_copy.new_status, running_copy.error_message or step_error
		if not new_status then return nil, error_message end
		if step_error then running_copy.data_losses[#running_copy.data_losses + 1] = { discriminator = "fields", fields = { item_path = "it", error_message = "it was copied, but not all originals were removed: " .. step_error } } end
		return { true, running_copy.copied_file_count, running_copy.copied_byte_count, value_from_status(new_status), { discriminator = "items", items = running_copy.data_losses } }, nil
	end
	-- Values: ID. What was copied of a folder stays, except for a move.
	function tasks.stop_copy(values)
		local copy_id = require_text(values[1])
		local running_copy = copy_by_id[copy_id]
		if running_copy then
			if running_copy.is_move and not running_copy.is_removing_originals then running_copy.remove_created_items() end
			running_copy.close_folders()
		end
		copy_by_id[copy_id] = nil
		return {}, nil
	end

	-- Replaces FileSystem.iterate_directory_with_sizes where it doesn't exist.
	local function iterate_directory_slowly(folder)
		--: is(folder, String)
		--: returns(Optional(file_system.DirectoryIterator), Optional(String))
		local status, names, error_message = files.status(folder), files.list_directory(folder)
		if not status or not names then return nil, error_message end
		local index = 0
		return { device_id = status.device_id, next = function()
			while true do
				index = index + 1
				local directory_entry = names[index]
				if not directory_entry then return nil, false, 0 end
				local current_status = files.status(join_path(folder, directory_entry.name))
				if current_status then return directory_entry.name, current_status.file_type == "dir", current_status.file_type == "file" and current_status.size or 0 end
			end
		end, close = function() end }
	end
	local iterate_directory = files.iterate_directory_with_sizes or iterate_directory_slowly
	-- BACKGROUND_STEP_MS: How long to measure between two checks for a new task.
	local ITEMS_PER_CLOCK_CHECK, BACKGROUND_STEP_MS = 256, 10
	--
	local measurement_by_id, last_measurement_number = {}, 0 --: is(measurement_by_id, Map(String, RunningMeasurement))
	-- Values: FOLDER, min_share, max_depth of disks.disk_usage. Returns an ID.
	function tasks.start_measurement(values)
		local path, device_id = require_text(values[1]), nil --: is(device_id, Optional(Number))
		local result, error_message = run_in_folder(path, values[2], function(item_handle)
			local status = item_handle.status()
			device_id = status and status.device_id
			return {}, nil
		end)
		local root_device_id = device_id
		if not result or not root_device_id then return nil, error_message end
		last_measurement_number = last_measurement_number + 1
		local measurement_id = tostring(last_measurement_number)
		measurement_by_id[measurement_id] = { accumulator = disk_usage.create_disk_usage_accumulator(require_number(values[3]), require_number(values[4])), device_id = root_device_id, open_folder_paths = { path }, directory_iterators = {}, is_done = false, worked_ms_since_response = 0 }
		return { measurement_id }, nil
	end
	-- Measures for about max_ms. The root folder must already be open.
	local function measure_for(measurement, max_ms)
		--: is(measurement, RunningMeasurement); is(max_ms, Number)
		--: returns()
		local accumulator, folder_paths, directory_iterators, started_ms = measurement.accumulator, measurement.open_folder_paths, measurement.directory_iterators, now_ms()
		while not measurement.is_done and directory_iterators[1] and now_ms() - started_ms < max_ms do
			for _ = 1, ITEMS_PER_CLOCK_CHECK do
				local depth = #directory_iterators
				local directory_iterator = directory_iterators[depth]
				if not directory_iterator then break end
				local name, is_folder, size = directory_iterator.next()
				if not name then
					directory_iterator.close()
					folder_paths[depth], directory_iterators[depth] = nil, nil
					if depth > 1 then accumulator.leave_folder() else measurement.is_done = true end
				elseif not is_folder then
					accumulator.add_item(name, size)
				else
					local folder_path = join_path(folder_paths[depth] or "", name)
					local subfolder_iterator = iterate_directory(folder_path)
					if subfolder_iterator and subfolder_iterator.device_id == measurement.device_id then
						accumulator.enter_folder(name)
						folder_paths[depth + 1], directory_iterators[depth + 1] = folder_path, subfolder_iterator
					elseif subfolder_iterator then
						subfolder_iterator.close()
						accumulator.enter_folder(name)
						accumulator.leave_folder()
					else
						-- nil if it was removed meanwhile or its path is too long.
						local status = files.status(folder_path)
						if status and status.file_type ~= "dir" then
							accumulator.add_item(name, status.file_type == "file" and status.size or 0)
						else
							accumulator.enter_folder(name)
							if not status or status.device_id == measurement.device_id then accumulator.mark_folder_unreadable() end
							accumulator.leave_folder()
						end
					end
				end
			end
		end
		measurement.worked_ms_since_response = measurement.worked_ms_since_response + now_ms() - started_ms
	end
	-- Values: ID, whether to include entries. Returns whether it's finished, and the number of files and bytes so far. At the end, or if
	--   requested, also packed values, seven for each DiskUsageEntry: key, is_folder, contained_bytes, contained_file_count,
	--   unreadable_folder_count, omitted_item_count, omitted_bytes.
	function tasks.continue_measurement(values)
		local measurement_id = require_text(values[1])
		local measurement = measurement_by_id[measurement_id]
		if not measurement then return nil, "it's no longer being measured" end
		if not measurement.is_done and not measurement.directory_iterators[1] then
			local root_iterator, error_message = iterate_directory(measurement.open_folder_paths[1] or "")
			if not root_iterator then
				measurement_by_id[measurement_id] = nil
				return nil, error_message
			end
			measurement.directory_iterators[1] = root_iterator
		end
		measure_for(measurement, STEP_MS - measurement.worked_ms_since_response)
		measurement.worked_ms_since_response = 0
		local accumulator = measurement.accumulator
		local result = { measurement.is_done, accumulator.get_file_count(), accumulator.get_total_bytes() } --: is(result, List(Value))
		if measurement.is_done or values[2] == true then
			local entry_values = {} --: is(entry_values, List(Value))
			for _, usage_entry in ipairs(accumulator.list_entries()) do
				local value_count = #entry_values
				entry_values[value_count + 1], entry_values[value_count + 2], entry_values[value_count + 3], entry_values[value_count + 4], entry_values[value_count + 5], entry_values[value_count + 6], entry_values[value_count + 7] = usage_entry.key, usage_entry.is_folder, usage_entry.contained_bytes, usage_entry.contained_file_count, usage_entry.unreadable_folder_count, usage_entry.omitted_item_count, usage_entry.omitted_bytes
			end
			result[4] = process_protocol.packed(entry_values)
		end
		if measurement.is_done then measurement_by_id[measurement_id] = nil end
		return result, nil
	end
	-- Values: ID.
	function tasks.stop_measurement(values)
		local measurement_id = require_text(values[1])
		local measurement = measurement_by_id[measurement_id]
		if measurement then for _, directory_iterator in ipairs(measurement.directory_iterators) do directory_iterator.close() end end
		measurement_by_id[measurement_id] = nil
		return {}, nil
	end

	-- Values: path, STATUS. Returns Items of Fields with "name" and "text", as in files.text_properties.
	function tasks.list_properties(values)
		return run_with_file(require_text(values[1]), require_status(values[2]), function(item_handle)
			local extended_attributes, error_message = files.list_extended_attributes(item_handle.path)
			if not extended_attributes then return nil, error_message end
			local items = {}
			--: is(items, List(Value))
			local stored_attributes = {} --: is(stored_attributes, List(text_properties.StoredProperty))
			for i, extended_attribute in ipairs(extended_attributes) do stored_attributes[i] = { name = extended_attribute.name, text = extended_attribute.text } end
			for i, stored_property in ipairs(attribute_names.stored_properties_from_extended_attributes(stored_attributes)) do items[i] = { discriminator = "fields", fields = { name = stored_property.name, text = stored_property.text } } end
			return { { discriminator = "items", items = items } }, nil
		end)
	end
	-- Values: path, STATUS, "set", "add another" or "remove", name, text.
	function tasks.change_property(values)
		local change_type = require_text(values[3])
		local this_property = { discriminator = "text", name = require_text(values[4]), text = require_text(values[5]) } --: is(this_property, property.TextProperty)
		return run_with_file(require_text(values[1]), require_status(values[2]), function(item_handle)
			local extended_attributes, error_message = files.list_extended_attributes(item_handle.path)
			if not extended_attributes then return nil, error_message end
			local stored_attributes = {} --: is(stored_attributes, List(text_properties.StoredProperty))
			for i, extended_attribute in ipairs(extended_attributes) do stored_attributes[i] = { name = extended_attribute.name, text = extended_attribute.text } end
			local change, plan_error = text_properties.plan_property_change(attribute_names.stored_properties_from_extended_attributes(stored_attributes), change_type == "set" and "set" or change_type == "remove" and "remove" or "add another", this_property)
			if not change then return nil, plan_error end
			local attribute_change, change_error = attribute_names.plan_extended_attribute_change(stored_attributes, change)
			if not attribute_change then return nil, change_error end
			for _, attribute in ipairs(attribute_change.attributes_to_set) do
				local ok, set_error = files.set_extended_attribute(item_handle.path, attribute.name, attribute.text)
				if not ok then return nil, set_error end
			end
			for _, name in ipairs(attribute_change.attribute_names_to_remove) do
				local ok, remove_error = files.remove_extended_attribute(item_handle.path, name)
				if not ok then return nil, remove_error end
			end
			return {}, nil
		end)
	end

	return function(name, values)
		--: is(name, String)
		--: is(values, List(Value))
		local task = tasks[name]
		if not task then return nil, "unknown operation: " .. name end
		return task(values)
	end, function()
		local has_more = false
		for _, measurement in pairs(measurement_by_id) do
			if not measurement.is_done and measurement.directory_iterators[1] then
				measure_for(measurement, BACKGROUND_STEP_MS)
				has_more = true
			end
		end
		return has_more
	end
end

return { create_disk_worker_tasks = create_disk_worker_tasks, version_from_status = version_from_status, status_from_text = status_from_text, parse_status_summary = parse_status_summary, value_from_status = value_from_status,
	status_from_value = status_from_value, is_same_item = is_same_item, OUTERMOST = OUTERMOST }
