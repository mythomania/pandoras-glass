-- The disk operations of folders.disk_folder. They block, so they run in a separate process (files.disks). Steps that must not be separated, such as checking and renaming, are one operation.
--
--   disk_work(files, memory, random, now_ms) -> does(name, given) -> values, or nil and why not. files: files.file_system's Files
--     Its second value, go_on() -> whether there is more: a short part of each measuring that isn't done. Called between requests, so that measuring doesn't wait for whoever asks.
--     STATUS: the status of a listed item, as Fields. Operations apply to exactly that item, and fail if another one has replaced it. FOLDER: two values: its path, and its STATUS, or
--       disk_work.OUTERMOST for the root that a user chose by path. The status can't be omitted
--     list(FOLDER): Items of texts. Each is library_process.protocol' packed of up to LISTED entries: a name, then its status as a text (from_text). find_one(FOLDER, name): Fields, a Status with a name, and leads_to for a link; or NONE
--     glance(FOLDER, most): how many names there are that aren't hidden, then the first of them by name, up to `most`
--     is_there(path, STATUS): fails if it isn't
--     read_now(path, from, count): of the current file -> bytes, Status. read(path, STATUS, from, count)
--     begin(FOLDER, name): starts a new file, begin_again(path, STATUS): a replacement of this file. Both return an id for write(id, bytes), give_up(id) and finish(id) -> Status
--     remove(path, STATUS): anything but a folder. delete(path, STATUS): the same, but fails if the file has other places. remove_folder(path, STATUS)
--     add_folder(FOLDER, name) -> Status. add_link(FOLDER, name, leads_to) -> Status
--     add_name(from, STATUS, FOLDER, name): a hard link -> Status. rename(from, STATUS, FOLDER, name) -> Status
--     rename_all(FOLDER, FOLDER, packed): moves many from one folder to another, in this order. packed: library_process.protocol' of three texts for each: its name; its status as a text, or "": whatever is there; and
--       its new name, or "": its own, with a number if that is taken. It ends at the first that can't be moved -> packed of two texts for each that was: its new name and status, and why it ended, or ""
--     set_is_program(path, STATUS, whether) -> Status. set_changed_at(path, STATUS, seconds, nanoseconds) -> Status
--     begin_copy(path, STATUS, FOLDER, name) -> id: of a file, or of a folder with everything in it, with its permissions, times, attributes and links. go_on_copying(id) -> done or not, files, bytes, and
--       when it's done Status, Items of Fields: what, why: what couldn't be read or kept. Each call does a part. Until all of it is on the disk, it's called NAME.part, also if the program is killed.
--       stop_copying(id): what was copied so far stays, for a folder
--     begin_copy(path, STATUS, FOLDER, name, true): moves between file systems. The originals are only removed when all of it was copied, is on the disk, and nothing of them has changed since; otherwise
--       the copy is removed. Rights, times and attributes that the other file system can't keep are only reported. go_on_copying(id) -> its 4th value: whether it's too late to stop
--     begin_measure(FOLDER, share, most_depth) -> id: of a pass of disks.disk_usage over all that is below the folder and on its file system; a folder on another one counts as empty.
--       go_on_measuring(id, with_uses) -> done or not, files, bytes so far, and when it's done or with_uses is true: packed of seven values for each Use: key, is_folder, bytes, files, unknown,
--       smaller_count, smaller_bytes. Each call does a part, less what go_on did since the call before. stop_measuring(id)
--     properties(path, STATUS): Items of Fields: name, text, as in files.text_properties. change_properties(path, STATUS, how, name, text): how: "set", "add another" or "remove"
--
-- Another item could take the place of the checked one before the operation. So operations on a file's content use a handle (files.hold), and folders are held while something in them
-- is changed. Removing a name only if it still belongs to the same item isn't possible, so the item is first renamed to an unguessable ".NAME.part-..." and checked again. If it's another
-- item, it gets its name back. Remaining race conditions:
--   Without files.exchange (NFS, Windows), what others write just before a file is replaced is lost
--   Where folders can't be renamed (overlayfs), another empty folder that has just taken the name is removed
--   On file systems without creation times, a new item can get the inode number of a deleted one. They then count as the same, except for a file's size and time
--   If the program is killed at that moment, an item that was to be removed is left as ".NAME.part-..."
local process_protocol = require("library_process.protocol")
local hash = require("web.hash")
local memories = require("bind.memory")
local paths = require("path")
local attribute_names = require("files.extended_attributes")
local text_properties = require("files.text_properties")
local file_system = require("files.file_system")
local text_operations = require("unicode.text_operations")
local property = require("search.property")
local disk_usage = require("disks.disk_usage")

--: local Value = process_protocol.Value
--: Measuring = {
--:   tally = disk_usage.DiskUsageAccumulator,
--:   device = Number,
--:   paths = List(String),
--:   reading = List(file_system.DirectoryIterator),
--:   is_done = Boolean,
--:   worked_ms = Number,
--: }
--: local Status = file_system.FileStatus

local NONE = process_protocol.NONE
local LISTED = 500
-- At least this much is read at once, as some files don't say their size, such as those in /proc.
local LEAST = 4096
-- Used in place of a STATUS.
local OUTERMOST = "outermost"
-- How much is read at once while copying, in bytes, and how long one step of it takes at least, unless it's the last (ms).
local COPIED_AT_ONCE, STEP_MS = 4 * 2 ^ 20, 100

local function text(value)
	--: is(value, Optional(Value))
	--: returns(String)
	if type(value) ~= "string" then error("a text was expected", 0) end
	return value
end
local function number(value)
	--: is(value, Optional(Value))
	--: returns(Number)
	if type(value) ~= "number" then error("a number was expected", 0) end
	return value
end
local KINDS = { file = "file", dir = "dir", link = "link", other = "other" }
--: is(KINDS, Map(String, OneOf("file", "dir", "link", "other")))

local function to_value(status)
	--: is(status, Status)
	--: returns(process_protocol.Fields)
	return { discriminator = "fields", fields = { kind = status.file_type, rights = status.permission_bits, number = status.inode_number, device = status.device_id, places = status.hard_link_count, size = status.size, mtime = status.mtime, mtime_nsec = status.mtime_nsec, ctime = status.ctime, ctime_nsec = status.ctime_nsec, born = status.birth_time, is_hidden = status.is_hidden } }
end
local function to_status(value)
	--: is(value, Optional(Value))
	--: returns(Optional(Status))
	if type(value) ~= "table" or value.discriminator ~= "fields" then return nil end
	local own = value.fields
	return { file_type = KINDS[text(own.kind)] or "other", permission_bits = number(own.rights), inode_number = number(own.number), device_id = number(own.device), hard_link_count = number(own.places), size = number(own.size), mtime = number(own.mtime), mtime_nsec = number(own.mtime_nsec),
		ctime = number(own.ctime), ctime_nsec = number(own.ctime_nsec), birth_time = text(own.born), is_hidden = own.is_hidden == true or nil }
end
-- A Status as a text of about 100 bytes, for long lists. leads_to: of a link.
local function to_text(status, leads_to)
	--: is(status, Status); is(leads_to, String)
	--: returns(String)
	return ("%s\0%.0f\0%.0f\0%.0f\0%.0f\0%.0f\0%.0f\0%.0f\0%.0f\0%.0f\0%s\0%s\0%s"):format(status.file_type, status.size, status.mtime, status.mtime_nsec, status.permission_bits, status.inode_number, status.device_id, status.hard_link_count, status.ctime, status.ctime_nsec,
		status.is_hidden and "h" or "", status.birth_time, leads_to)
end
local function from_text(all)
	--: is(all, String)
	--: returns(Status, String)
	local parts, from = {}, 1 --: is(parts, List(String))
	for i = 1, 12 do
		local to = all:find("\0", from, true) or error("a status was expected", 0)
		parts[i], from = all:sub(from, to - 1), to + 1
	end
	local function at(i)
		--: is(i, Number)
		--: returns(Number)
		return tonumber(parts[i] or "") or error("a number was expected", 0)
	end
	local status = { file_type = KINDS[parts[1] or ""] or "other", size = at(2), mtime = at(3), mtime_nsec = at(4), permission_bits = at(5), inode_number = at(6), device_id = at(7), hard_link_count = at(8), ctime = at(9), ctime_nsec = at(10),
		is_hidden = parts[11] == "h" or nil, birth_time = parts[12] or "" } --: is(status, Status)
	return status, all:sub(from)
end
-- Its kind, size, time of the last change in Unix seconds, and whether it's hidden, without the rest.
local function glance_at(all)
	--: is(all, String)
	--: returns(String, Number, Number, Boolean)
	local kind, size, mtime, ns = all:match("^(%w+)%z(%d+)%z(%-?%d+)%z(%d+)%z")
	return kind or "other", tonumber(size or "") or 0, (tonumber(mtime or "") or 0) + (tonumber(ns or "") or 0) / 1e9, all:find("^%w+%z%d+%z%-?%d+%z%d+%z%d+%z%d+%z%d+%z%d+%z%-?%d+%z%d+%zh") ~= nil
end
-- What a files.File of this item has as `version`: another text whenever the file is another one or was written to.
local function version_of(status)
	--: is(status, Status)
	--: returns(String)
	return ("%.0f %.0f.%09.0f"):format(status.inode_number, status.ctime, status.ctime_nsec)
end
local function status_of(value)
	--: is(value, Optional(Value))
	--: returns(Status)
	return to_status(value) or error("its previous status is missing", 0)
end

-- Whether both are the same item, possibly changed.
local function is_same(file_status, other_file_status)
	--: is(file_status, Status); is(other_file_status, Status)
	--: returns(Boolean)
	return file_status.file_type == other_file_status.file_type and file_status.inode_number == other_file_status.inode_number and file_status.device_id == other_file_status.device_id and (file_status.birth_time == other_file_status.birth_time or file_status.birth_time == "" or other_file_status.birth_time == "")
end
-- For files, the content must be unchanged too.
local function is_still(now, before)
	--: is(now, Optional(Status)); is(before, Status)
	--: returns(Boolean)
	return now ~= nil and is_same(now, before) and (now.file_type ~= "file" or now.size == before.size and now.mtime == before.mtime and now.mtime_nsec == before.mtime_nsec)
end

-- Sets the execute bit for user, group and others, each only if it has the read bit.
local function with_program(rights, is_program)
	--: is(rights, Number)
	--: is(is_program, Boolean)
	--: returns(Number)
	local all = 0
	for _, who in ipairs({ 64, 8, 1 }) do
		local own = math.floor(rights / who) % 8
		local without = own - own % 2
		all = all + who * (without + (is_program and own >= 4 and 1 or 0))
	end
	return all
end

--: Answer = Optional(List(Value))
--: local Held = file_system.ItemHandle
-- status: of the temporary file, checked before it's removed. before: of the file that it replaces; nil: the name must be free
--: Writing = { file = file_system.OpenFile, folder = Held, folder_path = String, name = String, part = String, status = Status, before = Optional(Status) }

local function work(disk, memory, random, now_ms)
	--: is(now_ms, Function({}, { Number }))
	--: is(disk, file_system.FileSystem)
	--: is(memory, memories.Memory)
	--: is(random, Function({ Number }, { String }))
	--: returns(Function({ String, List(Value) }, { Optional(List(Value)), Optional(String) }), Function({}, { Boolean }))
	local does, writing = {}, {}
	--: is(does, Map(String, Function({ List(Value) }, { Answer, Optional(String) }))); is(writing, Map(String, Writing))
	local function name_of(path)
		--: is(path, String)
		--: returns(String)
		return path:match("[^/]*$") or path
	end
	local function changed(name)
		--: is(name, String)
		--: returns(Answer, Optional(String))
		return nil, name .. " has changed since it was loaded"
	end
	local function taken(name)
		--: is(name, String)
		--: returns(Answer, Optional(String))
		return nil, name .. " already exists"
	end
	local function part_of(name)
		--: is(name, String)
		--: returns(String)
		return "." .. name:sub(1, 200) .. ".part-" .. hash.hex_from_bytes(random(8))
	end
	local function at(item_handle, name)
		--: is(item_handle, Held); is(name, String)
		--: returns(String)
		return item_handle.path .. "/" .. name
	end
	local function at_path(path, name)
		--: is(path, String); is(name, String)
		--: returns(String)
		return path .. "/" .. name
	end

	-- Error messages show the original name, not the temporary one.
	local function with_name(error_message, ours, theirs)
		--: is(error_message, Optional(String)); is(ours, String); is(theirs, String)
		--: returns(Optional(String))
		if not error_message then return nil end
		local from, to = error_message:find(ours, 1, true)
		if not from or not to then return error_message end
		return error_message:sub(1, from - 1) .. theirs .. error_message:sub(to + 1)
	end
	local function said(error_message, item_handle, path)
		--: is(error_message, Optional(String)); is(item_handle, Held); is(path, String)
		--: returns(Optional(String))
		return with_name(error_message, error_message and error_message:find(item_handle.path .. "/", 1, true) and path:sub(-1) == "/" and item_handle.path .. "/" or item_handle.path, path)
	end

	-- was: its STATUS, or OUTERMOST
	local function hold_folder(path, was)
		--: is(path, String); is(was, Optional(Value))
		--: returns(Optional(Held), Optional(String))
		local before = nil --: is(before, Optional(Status))
		if was ~= OUTERMOST then before = status_of(was) end
		local item_handle, error_message = disk.open_item_handle(path, before == nil)
		if not item_handle then return nil, before and name_of(path) .. " has changed since it was loaded" or error_message end
		local now, trouble = item_handle.status()
		if now and now.file_type == "dir" and (not before or is_same(now, before)) then return item_handle, nil end
		item_handle.close()
		if not now then return nil, trouble end
		return nil, before and name_of(path) .. " has changed since it was loaded" or path .. " isn't a folder"
	end
	local function in_folder(path, was, go_on)
		--: is(path, String); is(was, Optional(Value))
		--: is(go_on, Function({ Held }, { Answer, Optional(String) }))
		--: returns(Answer, Optional(String))
		local item_handle, error_message = hold_folder(path, was)
		if not item_handle then return nil, error_message end
		local answer, trouble = go_on(item_handle)
		item_handle.close()
		return answer, said(trouble, item_handle, path)
	end
	-- Calls go_on(held, name) with the parent folder. The parent isn't checked, because the item itself is.
	local function beside(path, go_on)
		--: is(path, String)
		--: is(go_on, Function({ Held, String }, { Answer, Optional(String) }))
		--: returns(Answer, Optional(String))
		return in_folder(paths.dirname(path), OUTERMOST, function(item_handle) return go_on(item_handle, name_of(path)) end)
	end
	-- Calls go_on(held) if the file is unchanged. held.path refers to that file even if it's renamed.
	local function with_file(path, before, go_on)
		--: is(path, String); is(before, Status)
		--: is(go_on, Function({ Held }, { Answer, Optional(String) }))
		--: returns(Answer, Optional(String))
		local item_handle = disk.open_item_handle(path, false)
		if not item_handle then return changed(name_of(path)) end
		if not is_still(item_handle.status(), before) then
			item_handle.close()
			return changed(name_of(path))
		end
		local answer, error_message = go_on(item_handle)
		item_handle.close()
		return answer, with_name(error_message, item_handle.path, path)
	end

	-- Waits until a new name is stored on the disk.
	local function kept(item_handle, name)
		--: is(item_handle, Held); is(name, String)
		--: returns(Answer, Optional(String))
		local ok, error_message = disk.sync_directory(item_handle.path)
		if not ok then return nil, error_message end
		local now = disk.status(at(item_handle, name))
		if not now then return changed(name) end
		return { to_value(now) }, nil
	end

	-- Restores the name of an item that turned out to be a different one.
	local function give_back(item_handle, from, to_held, to)
		--: is(item_handle, Held); is(from, String); is(to_held, Held); is(to, String)
		--: returns(Answer, Optional(String))
		if disk.rename_without_replacing(at(item_handle, from), at(to_held, to)) then return changed(to) end
		return nil, to .. " has changed since it was loaded. The changed version couldn't be renamed back, and is now called " .. from
	end

	-- remove(path): called after the check
	local function take_out(item_handle, name, before, remove)
		--: is(item_handle, Held); is(name, String); is(before, Status)
		--: is(remove, Function({ String }, { Optional(Boolean), Optional(String) }))
		--: returns(Answer, Optional(String))
		if not is_still(disk.status(at(item_handle, name)), before) then return changed(name) end
		local aside = part_of(name)
		local ok, error_message = disk.rename_and_replace(at(item_handle, name), at(item_handle, aside))
		if not ok then
			-- For folders on overlayfs, which can't be renamed. Only empty ones are removed, so nothing is lost.
			if before.file_type == "dir" and disk.remove_empty_directory(at(item_handle, name)) then return {}, nil end
			return nil, error_message
		end
		if not is_still(disk.status(at(item_handle, aside)), before) then return give_back(item_handle, aside, item_handle, name) end
		local is_gone, trouble = remove(at(item_handle, aside))
		if is_gone then return {}, nil end
		disk.rename_without_replacing(at(item_handle, aside), at(item_handle, name))
		return nil, with_name(trouble, aside, name)
	end

	function does.is_there(values)
		local path, before = text(values[1]), status_of(values[2])
		if is_still(disk.status(path), before) then return {}, nil end
		return changed(name_of(path))
	end
	local function named(full, name, status)
		--: is(full, String); is(name, String); is(status, Status)
		--: returns(process_protocol.Fields)
		local own = to_value(status)
		own.fields.name = name
		if status.file_type == "link" then own.fields.leads_to = disk.read_link(full) or "" end
		return own
	end
	function does.find_one(values)
		local name = text(values[3])
		return in_folder(text(values[1]), values[2], function(item_handle)
			local now, error_message = disk.status(at(item_handle, name))
			if now then return { named(at(item_handle, name), name, now) }, nil end
			if disk.is_path_free(at(item_handle, name)) then return { NONE }, nil end
			return nil, error_message
		end)
	end
	function does.list(values)
		return in_folder(text(values[1]), values[2], function(item_handle)
			local directory_entries, error_message = disk.list_directory(item_handle.path)
			if not directory_entries then return nil, error_message end
			local parts, items = {}, {}
			--: is(parts, List(Value)); is(items, List(Value))
			for _, directory_entry in ipairs(directory_entries) do
				-- nil: removed in the meantime.
				local status = disk.status(at(item_handle, directory_entry.name))
				if status then items[#items + 1], items[#items + 2] = directory_entry.name, to_text(status, status.file_type == "link" and disk.read_link(at(item_handle, directory_entry.name)) or "") end
				if #items == 2 * LISTED then parts[#parts + 1], items = process_protocol.packed(items), {} end
			end
			if #items > 0 then parts[#parts + 1] = process_protocol.packed(items) end
			return { { discriminator = "items", items = parts } }, nil
		end)
	end
	function does.glance(values)
		return in_folder(text(values[1]), values[2], function(item_handle)
			local directory_entries, error_message = disk.list_directory(item_handle.path)
			if not directory_entries then return nil, error_message end
			-- Only the first ones are kept while looking, since a folder can have hundreds of thousands.
			local first, folds, count, most = {}, {}, 0, number(values[3]) --: is(first, List(String)); is(folds, List(String))
			for _, directory_entry in ipairs(directory_entries) do
				local name = directory_entry.name
				if name:sub(1, 1) == "." then continue end
				count = count + 1
				local fold, index = text_operations.lowercase_ascii(name), #first + 1
				while index > 1 do
					local before, before_name = folds[index - 1] or "", first[index - 1] or ""
					if before < fold or before == fold and before_name < name then break end
					index = index - 1
				end
				if index > most then continue end
				table.insert(first, index, name)
				table.insert(folds, index, fold)
				if #first > most then
					table.remove(first)
					table.remove(folds)
				end
			end
			local out = { count } --: is(out, List(Value))
			for _, name in ipairs(first) do out[#out + 1] = name end
			return out, nil
		end)
	end
	local function read(item_handle, now, from, count)
		--: is(item_handle, Held); is(now, Status); is(from, Number); is(count, Number)
		--: returns(Answer, Optional(String))
		local open_file, error_message = disk.open_file_for_reading(item_handle.path)
		if not open_file then return nil, error_message end
		-- Not all of `count` at once, since providing memory for so much would take longer than reading a small file. One byte more than there should be, to notice when it has grown.
		local first = math.min(count, math.max(now.size - from + 1, LEAST))
		local bytes, cause = open_file:read_at(from, first)
		local text = bytes and bytes:text(0, bytes:size()) or ""
		if bytes and #text == first and first < count then
			bytes, cause = open_file:read_at(from + first, count - first)
			text = text .. (bytes and bytes:text(0, bytes:size()) or "")
		end
		open_file:close()
		if not bytes then return nil, cause end
		return { text, to_value(now) }, nil
	end
	function does.read(values)
		local before, from, count = status_of(values[2]), number(values[3]), number(values[4])
		return with_file(text(values[1]), before, function(item_handle) return read(item_handle, before, from, count) end)
	end
	function does.read_now(values)
		local path, from, count = text(values[1]), number(values[2]), number(values[3])
		local now, error_message = disk.status(path)
		if not now then return nil, error_message end
		-- Reading a pipe could block forever.
		if now.file_type ~= "file" then return nil, name_of(path) .. " is no longer a file" end
		return with_file(path, now, function(item_handle) return read(item_handle, now, from, count) end)
	end
	-- Replacing a read-only file only needs write access to its folder, so this must be checked.
	local function is_closed(path)
		--: is(path, String)
		--: returns(Boolean)
		return disk.status(path) ~= nil and not disk.can_write(path)
	end
	local function only_read(name)
		--: is(name, String)
		--: returns(Answer, Optional(String))
		return nil, name .. " is read-only"
	end
	local function begin(item_handle, folder_path, name, before)
		--: is(item_handle, Held); is(folder_path, String); is(name, String); is(before, Optional(Status))
		--: returns(Answer, Optional(String))
		local part = part_of(name)
		local open_file, error_message = disk.create_private_file(at(item_handle, part))
		local status = open_file and disk.status(at(item_handle, part))
		if not open_file or not status then
			item_handle.close()
			return nil, said(error_message, item_handle, folder_path)
		end
		writing[part] = { file = open_file, folder = item_handle, folder_path = folder_path, name = name, part = part, status = status, before = before }
		return { part }, nil
	end
	-- Both check the target at once, so that nobody spends hours writing something that will be refused. The decisive check is at the end.
	function does.begin(values)
		local path, name = text(values[1]), text(values[3])
		local item_handle, error_message = hold_folder(path, values[2])
		if not item_handle then return nil, error_message end
		if disk.status(at(item_handle, name)) then
			item_handle.close()
			return taken(name)
		end
		return begin(item_handle, path, name, nil)
	end
	function does.begin_again(values)
		local path, before = text(values[1]), status_of(values[2])
		local folder_path, name = paths.dirname(path), name_of(path)
		local item_handle, error_message = hold_folder(folder_path, OUTERMOST)
		if not item_handle then return nil, error_message end
		if not is_still(disk.status(at(item_handle, name)), before) then
			item_handle.close()
			return changed(name)
		end
		if is_closed(at(item_handle, name)) then
			item_handle.close()
			return only_read(name)
		end
		return begin(item_handle, folder_path, name, before)
	end
	function does.write(values)
		local own = writing[text(values[1])]
		if not own then return nil, "this file is no longer being written" end
		local ok, error_message = own.file:write(memory.view(text(values[2])))
		if not ok then return nil, said(error_message, own.folder, own.folder_path) end
		return {}, nil
	end
	-- is_there: whether it still has its temporary name.
	local function close(own, is_there)
		--: is(own, Writing); is(is_there, Boolean)
		--: returns()
		writing[own.part] = nil
		own.file:close()
		local now = is_there and disk.status(at(own.folder, own.part))
		if now and is_same(now, own.status) then disk.remove_file_or_link(at(own.folder, own.part)) end
		own.folder.close()
	end
	function does.give_up(values)
		local own = writing[text(values[1])]
		if own then close(own, true) end
		return {}, nil
	end
	-- Copies permissions and attributes from the file that it replaces.
	local function take_after(own, before)
		--: is(own, Writing); is(before, Status)
		--: returns(Answer, Optional(String))
		local part = at(own.folder, own.part)
		return with_file(at(own.folder, own.name), before, function(item_handle)
			local ok, error_message = disk.set_permissions(part, before.permission_bits)
			if not ok then return nil, error_message end
			local extended_attributes, trouble = disk.list_extended_attributes(item_handle.path)
			if not extended_attributes then return nil, trouble end
			for _, extended_attribute in ipairs(extended_attributes) do
				ok, error_message = disk.set_extended_attribute(part, extended_attribute.name, extended_attribute.text)
				if not ok then return nil, error_message end
			end
			return {}, nil
		end)
	end
	local function replace(own, before)
		--: is(own, Writing); is(before, Status)
		--: returns(Answer, Optional(String))
		local item_handle, name, part = own.folder, own.name, own.part
		local function is_that(called)
			--: is(called, String)
			--: returns(Boolean)
			local now = disk.status(at(item_handle, called))
			-- If it has gained another hard link, only this one would be replaced.
			return now ~= nil and is_still(now, before) and now.hard_link_count == before.hard_link_count
		end
		if not is_that(name) then return changed(name) end
		if is_closed(at(item_handle, name)) then return only_read(name) end
		if not disk.exchange_names(at(item_handle, part), at(item_handle, name)) then
			if not is_that(name) then return changed(name) end
			local ok, error_message = disk.rename_and_replace(at(item_handle, part), at(item_handle, name))
			if not ok then return nil, error_message end
			return {}, nil
		end
		if is_that(part) then
			disk.remove_file_or_link(at(item_handle, part))
			return {}, nil
		end
		if disk.exchange_names(at(item_handle, part), at(item_handle, name)) then return changed(name) end
		-- The other file was removed at the same time.
		return give_back(item_handle, part, item_handle, name)
	end
	function does.finish(values)
		local own = writing[text(values[1])]
		if not own then return nil, "this file is no longer being written" end
		local item_handle, before, name = own.folder, own.before, own.name
		local function fail(error_message)
			--: is(error_message, Optional(String))
			--: returns(Answer, Optional(String))
			close(own, true)
			return nil, said(error_message, item_handle, own.folder_path)
		end
		local ok, error_message = own.file:sync()
		if not ok then return fail(error_message) end
		-- The result refers to the folder by its path, so that must still be this folder.
		local now, folder_now = item_handle.status(), hold_folder(own.folder_path, OUTERMOST)
		local file_status = folder_now and folder_now.status()
		if folder_now then folder_now.close() end
		if not now or not file_status or not is_same(now, file_status) then return fail(name_of(own.folder_path) .. " was replaced while the file was being written") end
		if before then
			local done, trouble = take_after(own, before)
			if done then done, trouble = replace(own, before) end
			if not done then return fail(trouble) end
		else
			ok, error_message = disk.set_permissions(at(item_handle, own.part), 420) -- 0644
			if not ok then return fail(error_message) end
			ok, error_message = disk.rename_without_replacing(at(item_handle, own.part), at(item_handle, name))
			if not ok then
				return fail(disk.status(at(item_handle, name)) and name .. " already exists" or error_message)
			end
		end
		local answer, trouble = kept(item_handle, name)
		close(own, false)
		return answer, said(trouble, item_handle, own.folder_path)
	end
	function does.remove(values)
		local before = status_of(values[2])
		return beside(text(values[1]), function(item_handle, name) return take_out(item_handle, name, before, disk.remove_file_or_link) end)
	end
	-- Only if the file has no other places.
	function does.delete(values)
		local path, before = text(values[1]), status_of(values[2])
		return beside(path, function(item_handle, name)
			return take_out(item_handle, name, before, function(aside)
				local now = disk.status(aside)
				if now and now.hard_link_count > 1 then return nil, path .. " has hard links elsewhere that can't be found, so it can't be deleted completely" end
				return disk.remove_file_or_link(aside)
			end)
		end)
	end
	function does.remove_folder(values)
		local before = status_of(values[2])
		return beside(text(values[1]), function(item_handle, name)
			-- Checked before renaming, so that a folder in use doesn't disappear for a moment.
			local directory_entries = disk.list_directory(at(item_handle, name))
			if directory_entries and #directory_entries > 0 and is_still(disk.status(at(item_handle, name)), before) then return nil, name .. " isn't empty" end
			return take_out(item_handle, name, before, disk.remove_empty_directory)
		end)
	end
	function does.add_folder(values)
		local name = text(values[3])
		return in_folder(text(values[1]), values[2], function(item_handle)
			local ok, error_message = disk.create_directory(at(item_handle, name))
			local now = disk.status(at(item_handle, name))
			if not ok and now then return taken(name) end
			if not ok or not now then return nil, error_message end
			return { to_value(now) }, nil
		end)
	end
	function does.add_link(values)
		local name, leads_to = text(values[3]), text(values[4])
		return in_folder(text(values[1]), values[2], function(item_handle)
			local ok, error_message = disk.create_link(leads_to, at(item_handle, name))
			if ok then return kept(item_handle, name) end
			if disk.status(at(item_handle, name)) then return taken(name) end
			return nil, error_message
		end)
	end
	-- go_on(from, from_name, to)
	local function between(values, go_on)
		--: is(values, List(Value))
		--: is(go_on, Function({ Held, String, Held }, { Answer, Optional(String) }))
		--: returns(Answer, Optional(String))
		return beside(text(values[1]), function(from, from_name)
			return in_folder(text(values[3]), values[4], function(to) return go_on(from, from_name, to) end)
		end)
	end
	function does.add_name(values)
		local before, name = status_of(values[2]), text(values[5])
		return between(values, function(from, from_name, to)
			if not is_still(disk.status(at(from, from_name)), before) then return changed(from_name) end
			local ok, error_message = disk.create_hard_link(at(from, from_name), at(to, name))
			local now = disk.status(at(to, name))
			if not ok and now then return taken(name) end
			if not ok or not now then return nil, error_message end
			if is_still(now, before) then return kept(to, name) end
			-- Another file was linked. It still has its own name.
			take_out(to, name, now, disk.remove_file_or_link)
			return changed(from_name)
		end)
	end
	function does.rename(values)
		local before, name = status_of(values[2]), text(values[5])
		return between(values, function(from, from_name, to)
			if not is_still(disk.status(at(from, from_name)), before) then return changed(from_name) end
			local ok, error_message = disk.rename_without_replacing(at(from, from_name), at(to, name))
			if not ok then
				local other_file_status = disk.status(at(to, name))
				if other_file_status and not is_same(other_file_status, before) then return taken(name) end
				return nil, error_message
			end
			if not is_still(disk.status(at(to, name)), before) then return give_back(to, name, from, from_name) end
			disk.sync_directory(from.path)
			return kept(to, name)
		end)
	end
	function does.rename_all(values)
		local wanted = process_protocol.unpacked(text(values[5]))
		return in_folder(text(values[1]), values[2], function(from) return in_folder(text(values[3]), values[4], function(to)
			local out, ended = {}, "" --: is(out, List(Value))
			local function move(name, mark, asked)
				--: is(name, String); is(mark, String); is(asked, String)
				--: returns(Optional(Boolean), Optional(String))
				local before = mark ~= "" and mark ~= "file" and from_text(mark) or nil
				local now = disk.status(at(from, name))
				if not now then return nil, name .. " no longer exists" end
				if mark == "file" and now.file_type ~= "file" or before and not is_still(now, before) then return nil, name .. " has changed since it was loaded" end
				local stem, ending = name:match("^(.+)(%.[^.]+)$")
				local first, last = name, "" --: is(first, String); is(last, String)
				if now.file_type ~= "dir" and stem and ending then first, last = stem, ending end
				local new, number = asked ~= "" and asked or name, 1
				while true do
					local file_status = disk.status(at(to, new))
					if not file_status then
						local ok, error_message = disk.rename_without_replacing(at(from, name), at(to, new))
						if ok then break end
						file_status = disk.status(at(to, new))
						if not file_status or is_same(file_status, now) then return nil, error_message end
					end
					if asked ~= "" then return nil, new .. " already exists" end
					number = number + 1
					new = first .. " " .. number .. last
				end
				local after = disk.status(at(to, new))
				if after and is_still(after, now) then
					out[#out + 1], out[#out + 2] = new, to_text(after, "")
					return true, nil
				end
				give_back(to, new, from, name)
				return nil, name .. " has changed since it was loaded"
			end
			for i = 1, #wanted, 3 do
				local ok, error_message = move(text(wanted[i]), text(wanted[i + 1]), text(wanted[i + 2]))
				if not ok then ended = error_message or "unknown reason" break end
			end
			-- Both, once for all of them. If the computer stops before that, some can still be in their old place.
			if #out > 0 then
				disk.sync_directory(to.path)
				disk.sync_directory(from.path)
			end
			return { process_protocol.packed(out), ended }, nil
		end) end)
	end
	function does.set_is_program(values)
		local path, before = text(values[1]), status_of(values[2])
		return with_file(path, before, function(item_handle)
			local ok, error_message = disk.set_permissions(item_handle.path, with_program(before.permission_bits, values[3] == true))
			if not ok then return nil, error_message end
			ok, error_message = disk.sync_directory(paths.dirname(path))
			local now = item_handle.status()
			if not ok or not now then return nil, error_message end
			return { to_value(now) }, nil
		end)
	end

	function does.set_changed_at(values)
		local path, before = text(values[1]), status_of(values[2])
		return with_file(path, before, function(item_handle)
			local set = disk.set_modification_time
			if not set then return nil, "timestamps can't be set here" end
			local ok, error_message = set(item_handle.path, number(values[3]), number(values[4]))
			local now = item_handle.status()
			if not ok or not now then return nil, error_message end
			return { to_value(now) }, nil
		end)
	end

	-- folder, name: where the original is. count: of what is in a folder. target: its copy
	--: Taken = { folder = String, name = String, status = Status, called = String, count = Number }
	-- takes: whether the originals go. all: these, what is inside a folder before it. made: the copies, in the order they were made. missing: why something has no copy
	--: Copying = { takes = Boolean, is_removing = Boolean, all = List(Taken), made = List({ path = String, is_folder = Boolean }), missing = Optional(String), undo = Function({}, {}), go_on = Function({}, { Boolean }), files = Number, bytes = Number, now = Optional(Status), lost = List(Value), why = Optional(String), give_up = Function({}, {}) }
	local copying, copy_count = {}, 0 --: is(copying, Map(String, Copying))
	local sync_all = disk.create_directory_without_sync and disk.create_link_without_sync and disk.sync_file_system or nil
	local make_dir, make_link = sync_all and disk.create_directory_without_sync or disk.create_directory, sync_all and disk.create_link_without_sync or disk.create_link
	-- What isn't the content. What the other disk can't keep is no reason to have no copy.
	local function copy_what_is_known(from, to, status, lose)
		--: is(from, String); is(to, String); is(status, Status); is(lose, Function({ Optional(String) }, {}))
		--: returns()
		for _, extended_attribute in ipairs(disk.list_extended_attributes(from) or {}) do
			local ok, error_message = disk.set_extended_attribute(to, extended_attribute.name, extended_attribute.text)
			if not ok then lose(error_message) end
		end
		local ok, error_message = disk.set_permissions(to, status.permission_bits)
		if not ok then lose(error_message) end
	end
	-- from, to: held folders, as others may rename them meanwhile
	local function copy(own, from, from_name, to, name, before, pause)
		--: is(own, Copying); is(from, Held); is(from_name, String); is(to, Held); is(name, String); is(before, Status); is(pause, Function({}, {}))
		--: returns()
		local began = now_ms()
		-- Lets what was asked meanwhile happen, such as stopping. By time, since the program may take long to go on, while a step is a few files on one disk and thousands on another.
		local function rest()
			--: returns()
			if now_ms() - began < STEP_MS then return end
			pause()
			began = now_ms()
		end
		-- Returns why nothing more can be written.
		local function copy_file(source, target, called, status)
			--: is(source, String); is(target, String); is(called, String); is(status, Status)
			--: returns(Optional(String))
			local function lose(error_message)
				--: is(error_message, Optional(String))
				--: returns()
				own.lost[#own.lost + 1] = { discriminator = "fields", fields = { what = called, why = error_message or "" } }
			end
			local function miss(error_message)
				--: is(error_message, Optional(String))
				--: returns()
				own.missing = own.missing or called .. ": " .. (error_message or "can't be read")
				lose(error_message)
			end
			-- As something else, such as a pipe, may be there by now.
			local item_handle, error_message = disk.open_item_handle(source, false)
			local now = item_handle and item_handle.status()
			if not item_handle or not now or now.file_type ~= "file" then
				if item_handle then item_handle.close() end
				miss(error_message or "it was replaced meanwhile")
				return nil
			end
			local function end_with(why)
				--: is(why, Optional(String))
				--: returns(Optional(String))
				item_handle.close()
				return why
			end
			local input, cannot = disk.open_file_for_reading(item_handle.path)
			if not input then
				miss(with_name(cannot, item_handle.path, called))
				return end_with(nil)
			end
			local output, why = disk.create_private_file(target)
			if not output then
				input:close()
				return end_with(why or "")
			end
			if own.takes then own.made[#own.made + 1] = { path = target, is_folder = false } end
			-- Providing memory for more takes longer than copying a small file. One byte more than there should be, to notice when it has grown.
			local at_once = math.min(COPIED_AT_ONCE, now.size + 1)
			while true do
				local piece, unread = input:read(at_once)
				if not piece then
					miss(with_name(unread, item_handle.path, called))
					input:close()
					output:close()
					disk.remove_file_or_link(target)
					return end_with(nil)
				end
				if #piece > 0 then
					local ok, full = output:write(memory.view(piece))
					if not ok then
						input:close()
						output:close()
						disk.remove_file_or_link(target)
						return end_with(full or "")
					end
				end
				own.bytes = own.bytes + #piece
				rest()
				if #piece < at_once then break end
				at_once = COPIED_AT_ONCE
			end
			input:close()
			local ok, unsaved = true, nil --: is(ok, Optional(Boolean)); is(unsaved, Optional(String))
			if not sync_all then ok, unsaved = output:sync() end
			output:close()
			if not ok then return end_with(unsaved or "") end
			copy_what_is_known(item_handle.path, target, now, lose)
			if disk.set_modification_time then
				local kept_time, untimed = disk.set_modification_time(target, now.mtime, now.mtime_nsec)
				if not kept_time then lose(untimed) end
			end
			own.files = own.files + 1
			rest()
			if own.takes then own.all[#own.all + 1] = { folder = paths.dirname(source), name = name_of(source), status = now, called = called, count = 0 } end
			return end_with(nil)
		end
		local function copy_dir(source, target, called, status)
			--: is(source, String); is(target, String); is(called, String); is(status, Status)
			--: returns(Optional(String))
			local function lose(what, error_message)
				--: is(what, String); is(error_message, Optional(String))
				--: returns()
				own.lost[#own.lost + 1] = { discriminator = "fields", fields = { what = what, why = error_message or "" } }
			end
			local function miss(what, error_message)
				--: is(what, String); is(error_message, Optional(String))
				--: returns()
				own.missing = own.missing or what .. ": " .. (error_message or "can't be read")
				lose(what, error_message)
			end
			local ok, error_message = make_dir(target)
			if not ok then return error_message or "" end
			if own.takes then own.made[#own.made + 1] = { path = target, is_folder = true } end
			local all, trouble = disk.list_directory(source)
			if not all then miss(called, trouble) end
			if own.takes and all and #all > 0 and not disk.can_write(source) then return called .. " is read-only" end
			for _, directory_entry in ipairs(all or {}) do
				local inside, there, path = at_path(source, directory_entry.name), at_path(target, directory_entry.name), called .. "/" .. directory_entry.name
				local now, unknown = disk.status(inside)
				if not now then miss(path, unknown)
				elseif own.takes and now.file_type == "dir" and now.device_id ~= before.device_id then return path .. " is on another file system"
				elseif now.file_type == "dir" then error_message = copy_dir(inside, there, path, now)
				elseif now.file_type == "file" then error_message = copy_file(inside, there, path, now)
				elseif now.file_type == "link" then
					local leads_to, unread = disk.read_link(inside)
					local made, unmade = false, unread --: is(made, Optional(Boolean))
					if leads_to then made, unmade = make_link(leads_to, there) end
					if not made then miss(path, unmade)
					elseif own.takes then
						own.made[#own.made + 1] = { path = there, is_folder = false }
						own.all[#own.all + 1] = { folder = source, name = directory_entry.name, status = now, called = path, count = 0 }
					end
				else miss(path, "it's neither a file, a folder nor a link") end
				if error_message then return error_message end
				rest()
			end
			-- Last, since nothing can be added to a folder that is read-only.
			copy_what_is_known(source, target, status, function(cause) lose(called, cause) end)
			if disk.set_modification_time then
				local kept_time, untimed = disk.set_modification_time(target, status.mtime, status.mtime_nsec)
				if not kept_time then lose(called, untimed) end
			end
			if own.takes then own.all[#own.all + 1] = { folder = paths.dirname(source), name = name_of(source), status = status, called = called, count = #(all or {}) } end
			return nil
		end
		local part = name .. ".part"
		if disk.status(at(to, part)) then part = name .. "." .. hash.hex_from_bytes(random(4)) .. ".part" end
		-- Whether nothing was changed, added or taken away since it was copied.
		local function is_unchanged()
			--: returns(Boolean, String)
			for _, one in ipairs(own.all) do
				local path = at_path(one.folder, one.name)
				if not is_still(disk.status(path), one.status) then return false, one.called end
				if one.status.file_type == "dir" and #(disk.list_directory(path) or {}) ~= one.count then return false, one.called end
				rest()
			end
			return true, ""
		end
		local function remove_originals()
			--: returns()
			own.is_removing = true
			local item_handle, held_path, is_told = nil, "", false --: is(item_handle, Optional(Held))
			for _, one in ipairs(own.all) do
				if one.folder ~= held_path then
					if item_handle then item_handle.close() end
					item_handle, held_path = disk.open_item_handle(one.folder, true), one.folder
				end
				local gone, trouble = nil, one.folder .. " can't be opened" --: is(gone, Answer); is(trouble, Optional(String))
				if item_handle then gone, trouble = take_out(item_handle, one.name, one.status, one.status.file_type == "dir" and disk.remove_empty_directory or disk.remove_file_or_link) end
				-- What is left in a folder also keeps those around it.
				if not gone and not is_told then
					is_told = true
					own.lost[#own.lost + 1] = { discriminator = "fields", fields = { what = one.called, why = "it was copied, but the original can't be removed: " .. (trouble or "") } }
				end
				rest()
			end
			if item_handle then item_handle.close() end
			disk.sync_directory(from.path)
		end
		local source, target, why = at(from, from_name), at(to, part), nil --: is(why, Optional(String))
		-- Of what this has made, nothing else.
		function own.undo()
			for _, one in ipairs(own.made) do if one.is_folder then disk.set_permissions(one.path, 448) end end
			for i = #own.made, 1, -1 do
				local one = own.made[i]
				if one and one.is_folder then disk.remove_empty_directory(one.path) elseif one then disk.remove_file_or_link(one.path) end
			end
		end
		if before.file_type == "dir" then why = copy_dir(source, target, name, before) else why = copy_file(source, target, name, before) end
		if not why and sync_all then
			local ok, unsaved = sync_all(to.path)
			if not ok then why = unsaved or "" end
		end
		if not why and own.takes then
			local is_so, called = is_unchanged()
			why = own.missing or not is_so and called .. " was changed while it was copied" or nil
		end
		if not why then
			local ok, cannot = disk.rename_without_replacing(target, at(to, name))
			if not ok then why = disk.status(at(to, name)) and name .. " already exists" or cannot or "" end
		end
		if not why then
			local values, unsaved = kept(to, name)
			own.now, why = values and to_status(values[1]) or nil, not values and (unsaved or "") or nil
			if not why and own.takes then remove_originals() end
		elseif own.takes then
			own.undo()
		end
		-- The one of a folder that is stopped has something in it that may be of use.
		if why and before.file_type ~= "dir" and disk.status(target) then disk.remove_file_or_link(target) end
		own.why = with_name(why, target, name)
	end
	function does.begin_copy(values)
		local path, before, name = text(values[1]), status_of(values[2]), text(values[5])
		local from, error_message = hold_folder(paths.dirname(path), OUTERMOST)
		if not from then return nil, error_message end
		local to, trouble = hold_folder(text(values[3]), values[4])
		if not to then
			from.close()
			return nil, trouble
		end
		local function close_both()
			from.close()
			to.close()
		end
		local from_name = name_of(path)
		if not is_still(disk.status(at(from, from_name)), before) then
			close_both()
			return changed(from_name)
		end
		if disk.status(at(to, name)) then
			close_both()
			return taken(name)
		end
		if values[6] == true and not disk.can_write(from.path) then
			close_both()
			return nil, paths.dirname(path) .. " is read-only"
		end
		copy_count = copy_count + 1
		local id = tostring(copy_count)
		local own = { takes = values[6] == true, is_removing = false, all = {}, made = {}, missing = nil, undo = function() end, go_on = function() return true end, files = 0, bytes = 0, now = nil, lost = {}, why = nil, give_up = function() end } --: is(own, Copying)
		own.go_on = create_step_function(function(pause) copy(own, from, from_name, to, name, before, pause) end)
		own.give_up = close_both
		copying[id] = own
		return { id }, nil
	end
	function does.go_on_copying(values)
		local id = text(values[1])
		local own = copying[id]
		if not own then return nil, "it's no longer being copied" end
		local is_done, error_of = false, nil
		local ran, wrong = pcall(function()
			is_done = own.go_on()
		end)
		if not ran then
			is_done, error_of = true, wrong
			if own.takes and not own.is_removing then own.undo() end
		end
		if not is_done then return { false, own.files, own.bytes, own.is_removing }, nil end
		own.give_up()
		copying[id] = nil
		local now, why = own.now, own.why or error_of
		if not now then return nil, why end
		if error_of then own.lost[#own.lost + 1] = { discriminator = "fields", fields = { what = "it", why = "it was copied, but not all originals were removed: " .. error_of } } end
		return { true, own.files, own.bytes, to_value(now), { discriminator = "items", items = own.lost } }, nil
	end
	function does.stop_copying(values)
		local id = text(values[1])
		local own = copying[id]
		if own then
			if own.takes and not own.is_removing then own.undo() end
			own.give_up()
		end
		copying[id] = nil
		return {}, nil
	end

	-- As files.file_system's list_sized, for a system that doesn't have it: all names at once, by name, and each asked about by its path.
	local function list_slowly(folder)
		--: is(folder, String)
		--: returns(Optional(file_system.DirectoryIterator), Optional(String))
		local status, names, error_message = disk.status(folder), disk.list_directory(folder)
		if not status or not names then return nil, error_message end
		local index = 0
		return { device_id = status.device_id, next = function()
			while true do
				index = index + 1
				local directory_entry = names[index]
				if not directory_entry then return nil, false, 0 end
				local now = disk.status(at_path(folder, directory_entry.name))
				if now then return directory_entry.name, now.file_type == "dir", now.file_type == "file" and now.size or 0 end
			end
		end, close = function() end }
	end
	local list_sized = disk.iterate_directory_with_sizes or list_slowly
	-- How many names a pass takes between two looks at the clock. BETWEEN_MS: how long it goes on between two looks for a request.
	local AT_ONCE, BETWEEN_MS = 256, 10
	-- A pass of disks.disk_usage over what is below a folder: where it is. paths, reading: the folders that it is in, and what gives the rest of each.
	-- device: of the folder; what is on another file system isn't looked into. worked_ms: how long it went on since go_on_measuring last answered.
	local measuring, measure_count = {}, 0 --: is(measuring, Map(String, Measuring))
	function does.begin_measure(values)
		local path, device = text(values[1]), nil --: is(device, Optional(Number))
		local answer, error_message = in_folder(path, values[2], function(item_handle)
			local status = item_handle.status()
			device = status and status.device_id
			return {}, nil
		end)
		local on = device
		if not answer or not on then return nil, error_message end
		measure_count = measure_count + 1
		local id = tostring(measure_count)
		measuring[id] = { tally = disk_usage.create_disk_usage_accumulator(number(values[3]), number(values[4])), device = on, paths = { path }, reading = {}, is_done = false, worked_ms = 0 }
		return { id }, nil
	end
	-- Goes on for about so long, once its folder is open.
	local function go_on_with(own, ms)
		--: is(own, Measuring); is(ms, Number)
		--: returns()
		local tally, paths_in, reading, began = own.tally, own.paths, own.reading, now_ms()
		while not own.is_done and reading[1] and now_ms() - began < ms do
			for _ = 1, AT_ONCE do
				local depth = #reading
				local here = reading[depth]
				if not here then break end
				local name, is_folder, size = here.next()
				if not name then
					here.close()
					paths_in[depth], reading[depth] = nil, nil
					if depth > 1 then tally.leave_folder() else own.is_done = true end
				elseif not is_folder then
					tally.add_item(name, size)
				else
					local full = at_path(paths_in[depth] or "", name)
					local inside = list_sized(full)
					if inside and inside.device_id == own.device then
						tally.enter_folder(name)
						paths_in[depth + 1], reading[depth + 1] = full, inside
					elseif inside then
						inside.close()
						tally.enter_folder(name)
						tally.leave_folder()
					else
						-- Why it can't be listed. nil: removed in the meantime, or its path is longer than the system takes: it isn't looked into either way.
						local status = disk.status(full)
						if status and status.file_type ~= "dir" then
							tally.add_item(name, status.file_type == "file" and status.size or 0)
						else
							tally.enter_folder(name)
							if not status or status.device_id == own.device then tally.mark_folder_unreadable() end
							tally.leave_folder()
						end
					end
				end
			end
		end
		own.worked_ms = own.worked_ms + now_ms() - began
	end
	function does.go_on_measuring(values)
		local id = text(values[1])
		local own = measuring[id]
		if not own then return nil, "it's no longer being measured" end
		if not own.is_done and not own.reading[1] then
			local first, error_message = list_sized(own.paths[1] or "")
			if not first then
				measuring[id] = nil
				return nil, error_message
			end
			own.reading[1] = first
		end
		go_on_with(own, STEP_MS - own.worked_ms)
		own.worked_ms = 0
		local tally = own.tally
		local out = { own.is_done, tally.get_file_count(), tally.get_total_bytes() } --: is(out, List(Value))
		if own.is_done or values[2] == true then
			local uses = {} --: is(uses, List(Value))
			for _, use in ipairs(tally.list_entries()) do
				local n = #uses
				uses[n + 1], uses[n + 2], uses[n + 3], uses[n + 4], uses[n + 5], uses[n + 6], uses[n + 7] = use.key, use.is_folder, use.contained_bytes, use.contained_file_count, use.unreadable_folder_count, use.omitted_item_count, use.omitted_bytes
			end
			out[4] = process_protocol.packed(uses)
		end
		if own.is_done then measuring[id] = nil end
		return out, nil
	end
	function does.stop_measuring(values)
		local id = text(values[1])
		local own = measuring[id]
		if own then for _, one in ipairs(own.reading) do one.close() end end
		measuring[id] = nil
		return {}, nil
	end

	function does.properties(values)
		return with_file(text(values[1]), status_of(values[2]), function(item_handle)
			local extended_attributes, error_message = disk.list_extended_attributes(item_handle.path)
			if not extended_attributes then return nil, error_message end
			local items = {}
			--: is(items, List(Value))
			local all = {} --: is(all, List(text_properties.StoredProperty))
			for i, extended_attribute in ipairs(extended_attributes) do all[i] = { name = extended_attribute.name, text = extended_attribute.text } end
			for i, named_text in ipairs(attribute_names.stored_properties_from_extended_attributes(all)) do items[i] = { discriminator = "fields", fields = { name = named_text.name, text = named_text.text } } end
			return { { discriminator = "items", items = items } }, nil
		end)
	end
	function does.change_properties(values)
		local how = text(values[3])
		local this_property = { discriminator = "text", name = text(values[4]), text = text(values[5]) } --: is(this_property, property.TextProperty)
		return with_file(text(values[1]), status_of(values[2]), function(item_handle)
			local extended_attributes, error_message = disk.list_extended_attributes(item_handle.path)
			if not extended_attributes then return nil, error_message end
			local all = {} --: is(all, List(text_properties.StoredProperty))
			for i, extended_attribute in ipairs(extended_attributes) do all[i] = { name = extended_attribute.name, text = extended_attribute.text } end
			local change, problem = text_properties.plan_property_change(attribute_names.stored_properties_from_extended_attributes(all), how == "set" and "set" or how == "remove" and "remove" or "add another", this_property)
			if not change then return nil, problem end
			local written, no = attribute_names.plan_extended_attribute_change(all, change)
			if not written then return nil, no end
			for _, named_text in ipairs(written.attributes_to_set) do
				local ok, trouble = disk.set_extended_attribute(item_handle.path, named_text.name, named_text.text)
				if not ok then return nil, trouble end
			end
			for _, name in ipairs(written.attribute_names_to_remove) do
				local ok, trouble = disk.remove_extended_attribute(item_handle.path, name)
				if not ok then return nil, trouble end
			end
			return {}, nil
		end)
	end

	return function(name, values)
		--: is(name, String)
		--: is(values, List(Value))
		local own = does[name]
		if not own then return nil, "unknown operation: " .. name end
		return own(values)
	end, function()
		local has_more = false
		for _, own in pairs(measuring) do
			if not own.is_done and own.reading[1] then
				go_on_with(own, BETWEEN_MS)
				has_more = true
			end
		end
		return has_more
	end
end

return { work = work, version_of = version_of, from_text = from_text, glance_at = glance_at, to_value = to_value, to_status = to_status, is_same = is_same, OUTERMOST = OUTERMOST }
