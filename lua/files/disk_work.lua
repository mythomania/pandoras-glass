-- The disk operations of folders.on_disk. They block, so they run in a separate process (files.disks). Steps that must not be separated, such as checking and renaming, are one operation.
--
--   disk_work(files, memory, random, now_ms) -> does(name, given) -> values, or nil and why not. files: files.on_disk's Files
--     Its second value, go_on() -> whether there is more: a short part of each measuring that isn't done. Called between requests, so that measuring doesn't wait for whoever asks.
--     STATUS: the status of a listed item, as Fields. Operations apply to exactly that item, and fail if another one has replaced it. FOLDER: two values: its path, and its STATUS, or
--       disk_work.OUTERMOST for the root that a user chose by path. The status can't be omitted
--     list(FOLDER): Items of texts. Each is apart.values' packed of up to LISTED entries: a name, then its status as a text (from_text). find_one(FOLDER, name): Fields, a Status with a name, and leads_to for a link; or NONE
--     glance(FOLDER, most): how many names there are that aren't hidden, then the first of them by name, up to `most`
--     is_there(path, STATUS): fails if it isn't
--     read_now(path, from, count): of the current file -> bytes, Status. read(path, STATUS, from, count)
--     begin(FOLDER, name): starts a new file, begin_again(path, STATUS): a replacement of this file. Both return an id for write(id, bytes), give_up(id) and finish(id) -> Status
--     remove(path, STATUS): anything but a folder. delete(path, STATUS): the same, but fails if the file has other places. remove_folder(path, STATUS)
--     add_folder(FOLDER, name) -> Status. add_link(FOLDER, name, leads_to) -> Status
--     add_name(from, STATUS, FOLDER, name): a hard link -> Status. rename(from, STATUS, FOLDER, name) -> Status
--     rename_all(FOLDER, FOLDER, packed): moves many from one folder to another, in this order. packed: apart.values' of three texts for each: its name; its status as a text, or "": whatever is there; and
--       its new name, or "": its own, with a number if that is taken. It ends at the first that can't be moved -> packed of two texts for each that was: its new name and status, and why it ended, or ""
--     set_is_program(path, STATUS, whether) -> Status. set_changed_at(path, STATUS, seconds, nanoseconds) -> Status
--     begin_copy(path, STATUS, FOLDER, name) -> id: of a file, or of a folder with everything in it, with its permissions, times, attributes and links. go_on_copying(id) -> done or not, files, bytes, and
--       when it's done Status, Items of Fields: what, why: what couldn't be read or kept. Each call does a part. Until all of it is on the disk, it's called NAME.part, also if the program is killed.
--       stop_copying(id): what was copied so far stays, for a folder
--     begin_copy(path, STATUS, FOLDER, name, true): moves between file systems. The originals are only removed when all of it was copied, is on the disk, and nothing of them has changed since; otherwise
--       the copy is removed. Rights, times and attributes that the other file system can't keep are only reported. go_on_copying(id) -> its 4th value: whether it's too late to stop
--     begin_measure(FOLDER, share, most_depth) -> id: of a pass of disks.space_use over all that is below the folder and on its file system; a folder on another one counts as empty.
--       go_on_measuring(id, with_uses) -> done or not, files, bytes so far, and when it's done or with_uses is true: packed of seven values for each Use: key, is_folder, bytes, files, unknown,
--       smaller_count, smaller_bytes. Each call does a part, less what go_on did since the call before. stop_measuring(id)
--     properties(path, STATUS): Items of Fields: name, text, as in files.named_texts. change_properties(path, STATUS, how, name, text): how: "set", "add another" or "remove"
--
-- Another item could take the place of the checked one before the operation. So operations on a file's content use a handle (files.hold), and folders are held while something in them
-- is changed. Removing a name only if it still belongs to the same item isn't possible, so the item is first renamed to an unguessable ".NAME.part-..." and checked again. If it's another
-- item, it gets its name back. Remaining race conditions:
--   Without files.exchange (NFS, Windows), what others write just before a file is replaced is lost
--   Where folders can't be renamed (overlayfs), another empty folder that has just taken the name is removed
--   On file systems without creation times, a new item can get the inode number of a deleted one. They then count as the same, except for a file's size and time
--   If the program is killed at that moment, an item that was to be removed is left as ".NAME.part-..."
local apart_values = require("apart.values")
local hash = require("web.hash")
local memories = require("bind.memory")
local paths = require("path")
local attribute_names = require("files.attribute_names")
local named_texts = require("files.named_texts")
local on_disk = require("files.on_disk")
local texts = require("unicode.texts")
local property = require("finding.property")
local space_use = require("disks.space_use")

--: local Value = apart_values.Value
--: Measuring = {
--:   tally = space_use.Tally,
--:   device = Number,
--:   paths = List(String),
--:   reading = List(on_disk.Sized),
--:   is_done = Boolean,
--:   worked_ms = Number,
--: }
--: local Status = on_disk.Status

local NONE = apart_values.NONE
local LISTED = 500
-- At least this much is read at once, as some files don't say their size, such as those in /proc.
local LEAST = 4096
-- Used in place of a STATUS.
local OUTERMOST = "outermost"
-- How much is read at once while copying, in bytes, and how long one step of it takes at least, unless it's the last (ms).
local COPIED_AT_ONCE, STEP_MS = 4 * 2 ^ 20, 100

local function text(value)
	--: is(value, Optional(Value))
	if type(value) ~= "string" then error("a text was expected", 0) end
	return value
end
local function number(value)
	--: is(value, Optional(Value))
	if type(value) ~= "number" then error("a number was expected", 0) end
	return value
end
local KINDS = { file = "file", dir = "dir", link = "link", other = "other" }
--: is(KINDS, Map(String, OneOf("file", "dir", "link", "other")))

local function to_value(status)
	--: is(status, Status)
	return { kind = "fields", fields = { kind = status.kind, rights = status.rights, number = status.number, device = status.device, places = status.places, size = status.size, mtime = status.mtime, mtime_ns = status.mtime_ns, ctime = status.ctime, ctime_ns = status.ctime_ns, born = status.born, is_hidden = status.is_hidden } }
end
--: is_function(to_value, { Status }, { apart_values.Fields })
local function to_status(value)
	--: is(value, Optional(Value))
	if type(value) ~= "table" or value.kind ~= "fields" then return nil end
	local own = value.fields
	return { kind = KINDS[text(own.kind)] or "other", rights = number(own.rights), number = number(own.number), device = number(own.device), places = number(own.places), size = number(own.size), mtime = number(own.mtime), mtime_ns = number(own.mtime_ns),
		ctime = number(own.ctime), ctime_ns = number(own.ctime_ns), born = text(own.born), is_hidden = own.is_hidden == true or nil }
end
--: is_function(to_status, { Optional(Value) }, { Optional(Status) })
-- A Status as a text of about 100 bytes, for long lists. leads_to: of a link.
local function to_text(status, leads_to)
	--: is(status, Status); is(leads_to, String)
	return ("%s\0%.0f\0%.0f\0%.0f\0%.0f\0%.0f\0%.0f\0%.0f\0%.0f\0%.0f\0%s\0%s\0%s"):format(status.kind, status.size, status.mtime, status.mtime_ns, status.rights, status.number, status.device, status.places, status.ctime, status.ctime_ns,
		status.is_hidden and "h" or "", status.born, leads_to)
end
--: is_function(to_text, { Status, String }, { String })
local function from_text(all)
	--: is(all, String)
	local parts, from = {}, 1 --: is(parts, List(String))
	for i = 1, 12 do
		local to = all:find("\0", from, true) or error("a status was expected", 0)
		parts[i], from = all:sub(from, to - 1), to + 1
	end
	local function at(i)
		--: is(i, Number)
		return tonumber(parts[i] or "") or error("a number was expected", 0)
	end
	--: is_function(at, { Number }, { Number })
	local status = { kind = KINDS[parts[1] or ""] or "other", size = at(2), mtime = at(3), mtime_ns = at(4), rights = at(5), number = at(6), device = at(7), places = at(8), ctime = at(9), ctime_ns = at(10),
		is_hidden = parts[11] == "h" or nil, born = parts[12] or "" } --: is(status, Status)
	return status, all:sub(from)
end
--: is_function(from_text, { String }, { Status, String })
-- Its kind, size, time of the last change in Unix seconds, and whether it's hidden, without the rest.
local function glance_at(all)
	--: is(all, String)
	local kind, size, mtime, ns = all:match("^(%w+)%z(%d+)%z(%-?%d+)%z(%d+)%z")
	return kind or "other", tonumber(size or "") or 0, (tonumber(mtime or "") or 0) + (tonumber(ns or "") or 0) / 1e9, all:find("^%w+%z%d+%z%-?%d+%z%d+%z%d+%z%d+%z%d+%z%d+%z%-?%d+%z%d+%zh") ~= nil
end
--: is_function(glance_at, { String }, { String, Number, Number, Boolean })
-- What a files.File of this item has as `version`: another text whenever the file is another one or was written to.
local function version_of(status)
	--: is(status, Status)
	return ("%.0f %.0f.%09.0f"):format(status.number, status.ctime, status.ctime_ns)
end
--: is_function(version_of, { Status }, { String })
local function status_of(value)
	--: is(value, Optional(Value))
	return to_status(value) or error("its previous status is missing", 0)
end
--: is_function(status_of, { Optional(Value) }, { Status })

-- Whether both are the same item, possibly changed.
local function is_same(one, other)
	--: is(one, Status); is(other, Status)
	return one.kind == other.kind and one.number == other.number and one.device == other.device and (one.born == other.born or one.born == "" or other.born == "")
end
--: is_function(is_same, { Status, Status }, { Boolean })
-- For files, the content must be unchanged too.
local function is_still(now, before)
	--: is(now, Optional(Status)); is(before, Status)
	return now ~= nil and is_same(now, before) and (now.kind ~= "file" or now.size == before.size and now.mtime == before.mtime and now.mtime_ns == before.mtime_ns)
end
--: is_function(is_still, { Optional(Status), Status }, { Boolean })

-- Sets the execute bit for user, group and others, each only if it has the read bit.
local function with_program(rights, is_program)
	--: is(rights, Number)
	--: is(is_program, Boolean)
	local all = 0
	for _, who in ipairs({ 64, 8, 1 }) do
		local own = math.floor(rights / who) % 8
		local without = own - own % 2
		all = all + who * (without + (is_program and own >= 4 and 1 or 0))
	end
	return all
end

--: Answer = Optional(List(Value))
--: local Held = on_disk.Held
-- status: of the temporary file, checked before it's removed. before: of the file that it replaces; nil: the name must be free
--: Writing = { file = on_disk.File, folder = Held, folder_path = String, name = String, part = String, status = Status, before = Optional(Status) }

local function work(disk, memory, random, now_ms)
	--: is(now_ms, Function({}, { Number }))
	--: is(disk, on_disk.Files)
	--: is(memory, memories.Memory)
	--: is(random, Function({ Number }, { String }))
	local does, writing = {}, {}
	--: is(does, Map(String, Function({ List(Value) }, { Answer, Optional(String) }))); is(writing, Map(String, Writing))
	local function name_of(path)
		--: is(path, String)
		return path:match("[^/]*$") or path
	end
	local function changed(name) return nil, name .. " has changed since it was loaded" end
	--: is_function(changed, { String }, { Answer, Optional(String) })
	local function taken(name) return nil, name .. " already exists" end
	--: is_function(taken, { String }, { Answer, Optional(String) })
	local function part_of(name)
		--: is(name, String)
		return "." .. name:sub(1, 200) .. ".part-" .. hash.hex(random(8))
	end
	local function at(held, name)
		--: is(held, Held); is(name, String)
		return held.path .. "/" .. name
	end
	local function at_path(path, name) return path .. "/" .. name end
	--: is_function(at_path, { String, String }, { String })

	-- Error messages show the original name, not the temporary one.
	local function with_name(why, ours, theirs)
		--: is(why, Optional(String)); is(ours, String); is(theirs, String)
		if not why then return nil end
		local from, to = why:find(ours, 1, true)
		if not from or not to then return why end
		return why:sub(1, from - 1) .. theirs .. why:sub(to + 1)
	end
	--: is_function(with_name, { Optional(String), String, String }, { Optional(String) })
	local function said(why, held, path)
		--: is(why, Optional(String)); is(held, Held); is(path, String)
		return with_name(why, why and why:find(held.path .. "/", 1, true) and path:sub(-1) == "/" and held.path .. "/" or held.path, path)
	end
	--: is_function(said, { Optional(String), Held, String }, { Optional(String) })

	-- was: its STATUS, or OUTERMOST
	local function hold_folder(path, was)
		--: is(path, String); is(was, Optional(Value))
		local before = nil --: is(before, Optional(Status))
		if was ~= OUTERMOST then before = status_of(was) end
		local held, why = disk.hold(path, before == nil)
		if not held then return nil, before and name_of(path) .. " has changed since it was loaded" or why end
		local now, trouble = held.status()
		if now and now.kind == "dir" and (not before or is_same(now, before)) then return held, nil end
		held.close()
		if not now then return nil, trouble end
		return nil, before and name_of(path) .. " has changed since it was loaded" or path .. " isn't a folder"
	end
	--: is_function(hold_folder, { String, Optional(Value) }, { Optional(Held), Optional(String) })
	local function in_folder(path, was, go_on)
		--: is(path, String); is(was, Optional(Value))
		--: is(go_on, Function({ Held }, { Answer, Optional(String) }))
		local held, why = hold_folder(path, was)
		if not held then return nil, why end
		local answer, trouble = go_on(held)
		held.close()
		return answer, said(trouble, held, path)
	end
	--: is_function(in_folder, { String, Optional(Value), Function({ Held }, { Answer, Optional(String) }) }, { Answer, Optional(String) })
	-- Calls go_on(held, name) with the parent folder. The parent isn't checked, because the item itself is.
	local function beside(path, go_on)
		--: is(path, String)
		--: is(go_on, Function({ Held, String }, { Answer, Optional(String) }))
		return in_folder(paths.dirname(path), OUTERMOST, function(held) return go_on(held, name_of(path)) end)
	end
	--: is_function(beside, { String, Function({ Held, String }, { Answer, Optional(String) }) }, { Answer, Optional(String) })
	-- Calls go_on(held) if the file is unchanged. held.path refers to that file even if it's renamed.
	local function with_file(path, before, go_on)
		--: is(path, String); is(before, Status)
		--: is(go_on, Function({ Held }, { Answer, Optional(String) }))
		local held = disk.hold(path, false)
		if not held then return changed(name_of(path)) end
		if not is_still(held.status(), before) then
			held.close()
			return changed(name_of(path))
		end
		local answer, why = go_on(held)
		held.close()
		return answer, with_name(why, held.path, path)
	end
	--: is_function(with_file, { String, Status, Function({ Held }, { Answer, Optional(String) }) }, { Answer, Optional(String) })

	-- Waits until a new name is stored on the disk.
	local function kept(held, name)
		--: is(held, Held); is(name, String)
		local ok, why = disk.sync_dir(held.path)
		if not ok then return nil, why end
		local now = disk.status(at(held, name))
		if not now then return changed(name) end
		return { to_value(now) }, nil
	end
	--: is_function(kept, { Held, String }, { Answer, Optional(String) })

	-- Restores the name of an item that turned out to be a different one.
	local function give_back(held, from, to_held, to)
		--: is(held, Held); is(from, String); is(to_held, Held); is(to, String)
		if disk.rename_to_free(at(held, from), at(to_held, to)) then return changed(to) end
		return nil, to .. " has changed since it was loaded. The changed version couldn't be renamed back, and is now called " .. from
	end
	--: is_function(give_back, { Held, String, Held, String }, { Answer, Optional(String) })

	-- remove(path): called after the check
	local function take_out(held, name, before, remove)
		--: is(held, Held); is(name, String); is(before, Status)
		--: is(remove, Function({ String }, { Optional(Boolean), Optional(String) }))
		if not is_still(disk.status(at(held, name)), before) then return changed(name) end
		local aside = part_of(name)
		local ok, why = disk.rename(at(held, name), at(held, aside))
		if not ok then
			-- For folders on overlayfs, which can't be renamed. Only empty ones are removed, so nothing is lost.
			if before.kind == "dir" and disk.remove_dir(at(held, name)) then return {}, nil end
			return nil, why
		end
		if not is_still(disk.status(at(held, aside)), before) then return give_back(held, aside, held, name) end
		local is_gone, trouble = remove(at(held, aside))
		if is_gone then return {}, nil end
		disk.rename_to_free(at(held, aside), at(held, name))
		return nil, with_name(trouble, aside, name)
	end
	--: is_function(take_out, { Held, String, Status, Function({ String }, { Optional(Boolean), Optional(String) }) }, { Answer, Optional(String) })

	function does.is_there(given)
		local path, before = text(given[1]), status_of(given[2])
		if is_still(disk.status(path), before) then return {}, nil end
		return changed(name_of(path))
	end
	local function named(full, name, status)
		--: is(full, String); is(name, String); is(status, Status)
		local own = to_value(status)
		own.fields.name = name
		if status.kind == "link" then own.fields.leads_to = disk.read_link(full) or "" end
		return own
	end
	function does.find_one(given)
		local name = text(given[3])
		return in_folder(text(given[1]), given[2], function(held)
			local now, why = disk.status(at(held, name))
			if now then return { named(at(held, name), name, now) }, nil end
			if disk.is_free(at(held, name)) then return { NONE }, nil end
			return nil, why
		end)
	end
	function does.list(given)
		return in_folder(text(given[1]), given[2], function(held)
			local found, why = disk.list(held.path)
			if not found then return nil, why end
			local parts, items = {}, {}
			--: is(parts, List(Value)); is(items, List(Value))
			for _, one in ipairs(found) do
				-- nil: removed in the meantime.
				local status = disk.status(at(held, one.name))
				if status then items[#items + 1], items[#items + 2] = one.name, to_text(status, status.kind == "link" and disk.read_link(at(held, one.name)) or "") end
				if #items == 2 * LISTED then parts[#parts + 1], items = apart_values.packed(items), {} end
			end
			if #items > 0 then parts[#parts + 1] = apart_values.packed(items) end
			return { { kind = "items", items = parts } }, nil
		end)
	end
	function does.glance(given)
		return in_folder(text(given[1]), given[2], function(held)
			local found, why = disk.list(held.path)
			if not found then return nil, why end
			-- Only the first ones are kept while looking, since a folder can have hundreds of thousands.
			local first, folds, count, most = {}, {}, 0, number(given[3]) --: is(first, List(String)); is(folds, List(String))
			for _, one in ipairs(found) do
				local name = one.name
				if name:sub(1, 1) == "." then continue end
				count = count + 1
				local fold, at = texts.fold(name), #first + 1
				while at > 1 do
					local before, before_name = folds[at - 1] or "", first[at - 1] or ""
					if before < fold or before == fold and before_name < name then break end
					at = at - 1
				end
				if at > most then continue end
				table.insert(first, at, name)
				table.insert(folds, at, fold)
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
	local function read(held, now, from, count)
		--: is(held, Held); is(now, Status); is(from, Number); is(count, Number)
		local own, why = disk.open(held.path)
		if not own then return nil, why end
		-- Not all of `count` at once, since providing memory for so much would take longer than reading a small file. One byte more than there should be, to notice when it has grown.
		local first = math.min(count, math.max(now.size - from + 1, LEAST))
		local bytes, cause = own:bytes(from, first)
		local text = bytes and bytes:text(0, bytes:size()) or ""
		if bytes and #text == first and first < count then
			bytes, cause = own:bytes(from + first, count - first)
			text = text .. (bytes and bytes:text(0, bytes:size()) or "")
		end
		own:close()
		if not bytes then return nil, cause end
		return { text, to_value(now) }, nil
	end
	--: is_function(read, { Held, Status, Number, Number }, { Answer, Optional(String) })
	function does.read(given)
		local before, from, count = status_of(given[2]), number(given[3]), number(given[4])
		return with_file(text(given[1]), before, function(held) return read(held, before, from, count) end)
	end
	function does.read_now(given)
		local path, from, count = text(given[1]), number(given[2]), number(given[3])
		local now, trouble = disk.status(path)
		if not now then return nil, trouble end
		-- Reading a pipe could block forever.
		if now.kind ~= "file" then return nil, name_of(path) .. " is no longer a file" end
		return with_file(path, now, function(held) return read(held, now, from, count) end)
	end
	-- Replacing a read-only file only needs write access to its folder, so this must be checked.
	local function is_closed(path) return disk.status(path) ~= nil and not disk.can_write(path) end
	--: is_function(is_closed, { String }, { Boolean })
	local function only_read(name) return nil, name .. " is read-only" end
	--: is_function(only_read, { String }, { Answer, Optional(String) })
	local function begin(held, folder_path, name, before)
		--: is(held, Held); is(folder_path, String); is(name, String); is(before, Optional(Status))
		local part = part_of(name)
		local made, why = disk.create(at(held, part))
		local status = made and disk.status(at(held, part))
		if not made or not status then
			held.close()
			return nil, said(why, held, folder_path)
		end
		writing[part] = { file = made, folder = held, folder_path = folder_path, name = name, part = part, status = status, before = before }
		return { part }, nil
	end
	--: is_function(begin, { Held, String, String, Optional(Status) }, { Answer, Optional(String) })
	-- Both check the target at once, so that nobody spends hours writing something that will be refused. The decisive check is at the end.
	function does.begin(given)
		local path, name = text(given[1]), text(given[3])
		local held, why = hold_folder(path, given[2])
		if not held then return nil, why end
		if disk.status(at(held, name)) then
			held.close()
			return taken(name)
		end
		return begin(held, path, name, nil)
	end
	function does.begin_again(given)
		local path, before = text(given[1]), status_of(given[2])
		local folder_path, name = paths.dirname(path), name_of(path)
		local held, why = hold_folder(folder_path, OUTERMOST)
		if not held then return nil, why end
		if not is_still(disk.status(at(held, name)), before) then
			held.close()
			return changed(name)
		end
		if is_closed(at(held, name)) then
			held.close()
			return only_read(name)
		end
		return begin(held, folder_path, name, before)
	end
	function does.write(given)
		local own = writing[text(given[1])]
		if not own then return nil, "this file is no longer being written" end
		local ok, why = own.file:write(memory.view(text(given[2])))
		if not ok then return nil, said(why, own.folder, own.folder_path) end
		return {}, nil
	end
	-- is_there: whether it still has its temporary name.
	local function close(own, is_there)
		--: is(own, Writing); is(is_there, Boolean)
		writing[own.part] = nil
		own.file:close()
		local now = is_there and disk.status(at(own.folder, own.part))
		if now and is_same(now, own.status) then disk.remove(at(own.folder, own.part)) end
		own.folder.close()
	end
	function does.give_up(given)
		local own = writing[text(given[1])]
		if own then close(own, true) end
		return {}, nil
	end
	-- Copies permissions and attributes from the file that it replaces.
	local function take_after(own, before)
		--: is(own, Writing); is(before, Status)
		local part = at(own.folder, own.part)
		return with_file(at(own.folder, own.name), before, function(held)
			local ok, why = disk.set_rights(part, before.rights)
			if not ok then return nil, why end
			local known, trouble = disk.attributes(held.path)
			if not known then return nil, trouble end
			for _, one in ipairs(known) do
				ok, why = disk.set_attribute(part, one.name, one.text)
				if not ok then return nil, why end
			end
			return {}, nil
		end)
	end
	--: is_function(take_after, { Writing, Status }, { Answer, Optional(String) })
	local function replace(own, before)
		--: is(own, Writing); is(before, Status)
		local held, name, part = own.folder, own.name, own.part
		local function is_that(called)
			--: is(called, String)
			local now = disk.status(at(held, called))
			-- If it has gained another hard link, only this one would be replaced.
			return now ~= nil and is_still(now, before) and now.places == before.places
		end
		if not is_that(name) then return changed(name) end
		if is_closed(at(held, name)) then return only_read(name) end
		if not disk.exchange(at(held, part), at(held, name)) then
			if not is_that(name) then return changed(name) end
			local ok, why = disk.rename(at(held, part), at(held, name))
			if not ok then return nil, why end
			return {}, nil
		end
		if is_that(part) then
			disk.remove(at(held, part))
			return {}, nil
		end
		if disk.exchange(at(held, part), at(held, name)) then return changed(name) end
		-- The other file was removed at the same time.
		return give_back(held, part, held, name)
	end
	--: is_function(replace, { Writing, Status }, { Answer, Optional(String) })
	function does.finish(given)
		local own = writing[text(given[1])]
		if not own then return nil, "this file is no longer being written" end
		local held, before, name = own.folder, own.before, own.name
		local function fail(why)
			--: is(why, Optional(String))
			close(own, true)
			return nil, said(why, held, own.folder_path)
		end
		--: is_function(fail, { Optional(String) }, { Answer, Optional(String) })
		local ok, why = own.file:sync()
		if not ok then return fail(why) end
		-- The result refers to the folder by its path, so that must still be this folder.
		local now, folder_now = held.status(), hold_folder(own.folder_path, OUTERMOST)
		local there = folder_now and folder_now.status()
		if folder_now then folder_now.close() end
		if not now or not there or not is_same(now, there) then return fail(name_of(own.folder_path) .. " was replaced while the file was being written") end
		if before then
			local done, trouble = take_after(own, before)
			if done then done, trouble = replace(own, before) end
			if not done then return fail(trouble) end
		else
			ok, why = disk.set_rights(at(held, own.part), 420) -- 0644
			if not ok then return fail(why) end
			ok, why = disk.rename_to_free(at(held, own.part), at(held, name))
			if not ok then
				return fail(disk.status(at(held, name)) and name .. " already exists" or why)
			end
		end
		local answer, trouble = kept(held, name)
		close(own, false)
		return answer, said(trouble, held, own.folder_path)
	end
	function does.remove(given)
		local before = status_of(given[2])
		return beside(text(given[1]), function(held, name) return take_out(held, name, before, disk.remove) end)
	end
	-- Only if the file has no other places.
	function does.delete(given)
		local path, before = text(given[1]), status_of(given[2])
		return beside(path, function(held, name)
			return take_out(held, name, before, function(aside)
				local now = disk.status(aside)
				if now and now.places > 1 then return nil, path .. " has hard links elsewhere that can't be found, so it can't be deleted completely" end
				return disk.remove(aside)
			end)
		end)
	end
	function does.remove_folder(given)
		local before = status_of(given[2])
		return beside(text(given[1]), function(held, name)
			-- Checked before renaming, so that a folder in use doesn't disappear for a moment.
			local found = disk.list(at(held, name))
			if found and #found > 0 and is_still(disk.status(at(held, name)), before) then return nil, name .. " isn't empty" end
			return take_out(held, name, before, disk.remove_dir)
		end)
	end
	function does.add_folder(given)
		local name = text(given[3])
		return in_folder(text(given[1]), given[2], function(held)
			local ok, why = disk.make_dir(at(held, name))
			local now = disk.status(at(held, name))
			if not ok and now then return taken(name) end
			if not ok or not now then return nil, why end
			return { to_value(now) }, nil
		end)
	end
	function does.add_link(given)
		local name, leads_to = text(given[3]), text(given[4])
		return in_folder(text(given[1]), given[2], function(held)
			local ok, why = disk.make_link(leads_to, at(held, name))
			if ok then return kept(held, name) end
			if disk.status(at(held, name)) then return taken(name) end
			return nil, why
		end)
	end
	-- go_on(from, from_name, to)
	local function between(given, go_on)
		--: is(given, List(Value))
		--: is(go_on, Function({ Held, String, Held }, { Answer, Optional(String) }))
		return beside(text(given[1]), function(from, from_name)
			return in_folder(text(given[3]), given[4], function(to) return go_on(from, from_name, to) end)
		end)
	end
	--: is_function(between, { List(Value), Function({ Held, String, Held }, { Answer, Optional(String) }) }, { Answer, Optional(String) })
	function does.add_name(given)
		local before, name = status_of(given[2]), text(given[5])
		return between(given, function(from, from_name, to)
			if not is_still(disk.status(at(from, from_name)), before) then return changed(from_name) end
			local ok, why = disk.add_name(at(from, from_name), at(to, name))
			local now = disk.status(at(to, name))
			if not ok and now then return taken(name) end
			if not ok or not now then return nil, why end
			if is_still(now, before) then return kept(to, name) end
			-- Another file was linked. It still has its own name.
			take_out(to, name, now, disk.remove)
			return changed(from_name)
		end)
	end
	function does.rename(given)
		local before, name = status_of(given[2]), text(given[5])
		return between(given, function(from, from_name, to)
			if not is_still(disk.status(at(from, from_name)), before) then return changed(from_name) end
			local ok, why = disk.rename_to_free(at(from, from_name), at(to, name))
			if not ok then
				local other = disk.status(at(to, name))
				if other and not is_same(other, before) then return taken(name) end
				return nil, why
			end
			if not is_still(disk.status(at(to, name)), before) then return give_back(to, name, from, from_name) end
			disk.sync_dir(from.path)
			return kept(to, name)
		end)
	end
	function does.rename_all(given)
		local wanted = apart_values.unpacked(text(given[5]))
		return in_folder(text(given[1]), given[2], function(from) return in_folder(text(given[3]), given[4], function(to)
			local out, ended = {}, "" --: is(out, List(Value))
			local function move(name, mark, asked)
				--: is(name, String); is(mark, String); is(asked, String)
				local before = mark ~= "" and mark ~= "file" and from_text(mark) or nil
				local now = disk.status(at(from, name))
				if not now then return nil, name .. " no longer exists" end
				if mark == "file" and now.kind ~= "file" or before and not is_still(now, before) then return nil, name .. " has changed since it was loaded" end
				local stem, ending = name:match("^(.+)(%.[^.]+)$")
				local first, last = name, "" --: is(first, String); is(last, String)
				if now.kind ~= "dir" and stem and ending then first, last = stem, ending end
				local new, number = asked ~= "" and asked or name, 1
				while true do
					local there = disk.status(at(to, new))
					if not there then
						local ok, why = disk.rename_to_free(at(from, name), at(to, new))
						if ok then break end
						there = disk.status(at(to, new))
						if not there or is_same(there, now) then return nil, why end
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
			--: is_function(move, { String, String, String }, { Optional(Boolean), Optional(String) })
			for i = 1, #wanted, 3 do
				local ok, why = move(text(wanted[i]), text(wanted[i + 1]), text(wanted[i + 2]))
				if not ok then ended = why or "unknown reason" break end
			end
			-- Both, once for all of them. If the computer stops before that, some can still be in their old place.
			if #out > 0 then
				disk.sync_dir(to.path)
				disk.sync_dir(from.path)
			end
			return { apart_values.packed(out), ended }, nil
		end) end)
	end
	function does.set_is_program(given)
		local path, before = text(given[1]), status_of(given[2])
		return with_file(path, before, function(held)
			local ok, why = disk.set_rights(held.path, with_program(before.rights, given[3] == true))
			if not ok then return nil, why end
			ok, why = disk.sync_dir(paths.dirname(path))
			local now = held.status()
			if not ok or not now then return nil, why end
			return { to_value(now) }, nil
		end)
	end

	function does.set_changed_at(given)
		local path, before = text(given[1]), status_of(given[2])
		return with_file(path, before, function(held)
			local set = disk.set_changed
			if not set then return nil, "timestamps can't be set here" end
			local ok, why = set(held.path, number(given[3]), number(given[4]))
			local now = held.status()
			if not ok or not now then return nil, why end
			return { to_value(now) }, nil
		end)
	end

	-- folder, name: where the original is. count: of what is in a folder. target: its copy
	--: Taken = { folder = String, name = String, status = Status, called = String, count = Number }
	-- takes: whether the originals go. all: these, what is inside a folder before it. made: the copies, in the order they were made. missing: why something has no copy
	--: Copying = { takes = Boolean, is_removing = Boolean, all = List(Taken), made = List({ path = String, is_folder = Boolean }), missing = Optional(String), undo = Function({}, {}), go_on = Function({}, { Boolean }), files = Number, bytes = Number, now = Optional(Status), lost = List(Value), why = Optional(String), give_up = Function({}, {}) }
	local copying, copy_count = {}, 0 --: is(copying, Map(String, Copying))
	local sync_all = disk.make_unsynced_dir and disk.make_unsynced_link and disk.sync_file_system or nil
	local make_dir, make_link = sync_all and disk.make_unsynced_dir or disk.make_dir, sync_all and disk.make_unsynced_link or disk.make_link
	-- What isn't the content. What the other disk can't keep is no reason to have no copy.
	local function copy_what_is_known(from, to, status, lose)
		--: is(from, String); is(to, String); is(status, Status); is(lose, Function({ Optional(String) }, {}))
		for _, one in ipairs(disk.attributes(from) or {}) do
			local ok, why = disk.set_attribute(to, one.name, one.text)
			if not ok then lose(why) end
		end
		local ok, why = disk.set_rights(to, status.rights)
		if not ok then lose(why) end
	end
	--: is_function(copy_what_is_known, { String, String, Status, Function({ Optional(String) }, {}) }, {})
	-- from, to: held folders, as others may rename them meanwhile
	local function copy(own, from, from_name, to, name, before, pause)
		--: is(own, Copying); is(from, Held); is(from_name, String); is(to, Held); is(name, String); is(before, Status); is(pause, Function({}, {}))
		local began = now_ms()
		-- Lets what was asked meanwhile happen, such as stopping. By time, since the program may take long to go on, while a step is a few files on one disk and thousands on another.
		local function rest()
			if now_ms() - began < STEP_MS then return end
			pause()
			began = now_ms()
		end
		--: is_function(rest, {}, {})
		-- Returns why nothing more can be written.
		local function copy_file(source, target, called, status)
			--: is(source, String); is(target, String); is(called, String); is(status, Status)
			local function lose(why) own.lost[#own.lost + 1] = { kind = "fields", fields = { what = called, why = why or "" } } end
			--: is_function(lose, { Optional(String) }, {})
			local function miss(why)
				--: is(why, Optional(String))
				own.missing = own.missing or called .. ": " .. (why or "can't be read")
				lose(why)
			end
			--: is_function(miss, { Optional(String) }, {})
			-- As something else, such as a pipe, may be there by now.
			local held, trouble = disk.hold(source, false)
			local now = held and held.status()
			if not held or not now or now.kind ~= "file" then
				if held then held.close() end
				miss(trouble or "it was replaced meanwhile")
				return nil
			end
			local function end_with(why)
				--: is(why, Optional(String))
				held.close()
				return why
			end
			--: is_function(end_with, { Optional(String) }, { Optional(String) })
			local input, cannot = disk.open(held.path)
			if not input then
				miss(with_name(cannot, held.path, called))
				return end_with(nil)
			end
			local output, why = disk.create(target)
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
					miss(with_name(unread, held.path, called))
					input:close()
					output:close()
					disk.remove(target)
					return end_with(nil)
				end
				if #piece > 0 then
					local ok, full = output:write(memory.view(piece))
					if not ok then
						input:close()
						output:close()
						disk.remove(target)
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
			copy_what_is_known(held.path, target, now, lose)
			if disk.set_changed then
				local kept_time, untimed = disk.set_changed(target, now.mtime, now.mtime_ns)
				if not kept_time then lose(untimed) end
			end
			own.files = own.files + 1
			rest()
			if own.takes then own.all[#own.all + 1] = { folder = paths.dirname(source), name = name_of(source), status = now, called = called, count = 0 } end
			return end_with(nil)
		end
		--: is_function(copy_file, { String, String, String, Status }, { Optional(String) })
		local function copy_dir(source, target, called, status)
			--: is(source, String); is(target, String); is(called, String); is(status, Status)
			local function lose(what, why) own.lost[#own.lost + 1] = { kind = "fields", fields = { what = what, why = why or "" } } end
			--: is_function(lose, { String, Optional(String) }, {})
			local function miss(what, why)
				--: is(what, String); is(why, Optional(String))
				own.missing = own.missing or what .. ": " .. (why or "can't be read")
				lose(what, why)
			end
			--: is_function(miss, { String, Optional(String) }, {})
			local ok, why = make_dir(target)
			if not ok then return why or "" end
			if own.takes then own.made[#own.made + 1] = { path = target, is_folder = true } end
			local all, trouble = disk.list(source)
			if not all then miss(called, trouble) end
			if own.takes and all and #all > 0 and not disk.can_write(source) then return called .. " is read-only" end
			for _, one in ipairs(all or {}) do
				local inside, there, path = at_path(source, one.name), at_path(target, one.name), called .. "/" .. one.name
				local now, unknown = disk.status(inside)
				if not now then miss(path, unknown)
				elseif own.takes and now.kind == "dir" and now.device ~= before.device then return path .. " is on another file system"
				elseif now.kind == "dir" then why = copy_dir(inside, there, path, now)
				elseif now.kind == "file" then why = copy_file(inside, there, path, now)
				elseif now.kind == "link" then
					local leads_to, unread = disk.read_link(inside)
					local made, unmade = false, unread --: is(made, Optional(Boolean))
					if leads_to then made, unmade = make_link(leads_to, there) end
					if not made then miss(path, unmade)
					elseif own.takes then
						own.made[#own.made + 1] = { path = there, is_folder = false }
						own.all[#own.all + 1] = { folder = source, name = one.name, status = now, called = path, count = 0 }
					end
				else miss(path, "it's neither a file, a folder nor a link") end
				if why then return why end
				rest()
			end
			-- Last, since nothing can be added to a folder that is read-only.
			copy_what_is_known(source, target, status, function(cause) lose(called, cause) end)
			if disk.set_changed then
				local kept_time, untimed = disk.set_changed(target, status.mtime, status.mtime_ns)
				if not kept_time then lose(called, untimed) end
			end
			if own.takes then own.all[#own.all + 1] = { folder = paths.dirname(source), name = name_of(source), status = status, called = called, count = #(all or {}) } end
			return nil
		end
		--: is_function(copy_dir, { String, String, String, Status }, { Optional(String) })
		local part = name .. ".part"
		if disk.status(at(to, part)) then part = name .. "." .. hash.hex(random(4)) .. ".part" end
		-- Whether nothing was changed, added or taken away since it was copied.
		local function is_unchanged()
			for _, one in ipairs(own.all) do
				local path = at_path(one.folder, one.name)
				if not is_still(disk.status(path), one.status) then return false, one.called end
				if one.status.kind == "dir" and #(disk.list(path) or {}) ~= one.count then return false, one.called end
				rest()
			end
			return true, ""
		end
		--: is_function(is_unchanged, {}, { Boolean, String })
		local function remove_originals()
			own.is_removing = true
			local held, held_path, is_told = nil, "", false --: is(held, Optional(Held))
			for _, one in ipairs(own.all) do
				if one.folder ~= held_path then
					if held then held.close() end
					held, held_path = disk.hold(one.folder, true), one.folder
				end
				local gone, trouble = nil, one.folder .. " can't be opened" --: is(gone, Answer); is(trouble, Optional(String))
				if held then gone, trouble = take_out(held, one.name, one.status, one.status.kind == "dir" and disk.remove_dir or disk.remove) end
				-- What is left in a folder also keeps those around it.
				if not gone and not is_told then
					is_told = true
					own.lost[#own.lost + 1] = { kind = "fields", fields = { what = one.called, why = "it was copied, but the original can't be removed: " .. (trouble or "") } }
				end
				rest()
			end
			if held then held.close() end
			disk.sync_dir(from.path)
		end
		--: is_function(remove_originals, {}, {})
		local source, target, why = at(from, from_name), at(to, part), nil --: is(why, Optional(String))
		-- Of what this has made, nothing else.
		function own.undo()
			for _, one in ipairs(own.made) do if one.is_folder then disk.set_rights(one.path, 448) end end
			for i = #own.made, 1, -1 do
				local one = own.made[i]
				if one and one.is_folder then disk.remove_dir(one.path) elseif one then disk.remove(one.path) end
			end
		end
		if before.kind == "dir" then why = copy_dir(source, target, name, before) else why = copy_file(source, target, name, before) end
		if not why and sync_all then
			local ok, unsaved = sync_all(to.path)
			if not ok then why = unsaved or "" end
		end
		if not why and own.takes then
			local is_so, called = is_unchanged()
			why = own.missing or not is_so and called .. " was changed while it was copied" or nil
		end
		if not why then
			local ok, cannot = disk.rename_to_free(target, at(to, name))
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
		if why and before.kind ~= "dir" and disk.status(target) then disk.remove(target) end
		own.why = with_name(why, target, name)
	end
	--: is_function(copy, { Copying, Held, String, Held, String, Status, Function({}, {}) }, {})
	function does.begin_copy(given)
		local path, before, name = text(given[1]), status_of(given[2]), text(given[5])
		local from, why = hold_folder(paths.dirname(path), OUTERMOST)
		if not from then return nil, why end
		local to, trouble = hold_folder(text(given[3]), given[4])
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
		if given[6] == true and not disk.can_write(from.path) then
			close_both()
			return nil, paths.dirname(path) .. " is read-only"
		end
		copy_count = copy_count + 1
		local id = tostring(copy_count)
		local own = { takes = given[6] == true, is_removing = false, all = {}, made = {}, missing = nil, undo = function() end, go_on = function() return true end, files = 0, bytes = 0, now = nil, lost = {}, why = nil, give_up = function() end } --: is(own, Copying)
		own.go_on = in_pieces(function(pause) copy(own, from, from_name, to, name, before, pause) end)
		own.give_up = close_both
		copying[id] = own
		return { id }, nil
	end
	function does.go_on_copying(given)
		local id = text(given[1])
		local own = copying[id]
		if not own then return nil, "it's no longer being copied" end
		local is_done, error_of = false, nil
		local ran, wrong = attempt(function()
			is_done = own.go_on()
			return true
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
		if error_of then own.lost[#own.lost + 1] = { kind = "fields", fields = { what = "it", why = "it was copied, but not all originals were removed: " .. error_of } } end
		return { true, own.files, own.bytes, to_value(now), { kind = "items", items = own.lost } }, nil
	end
	function does.stop_copying(given)
		local id = text(given[1])
		local own = copying[id]
		if own then
			if own.takes and not own.is_removing then own.undo() end
			own.give_up()
		end
		copying[id] = nil
		return {}, nil
	end

	-- As files.on_disk's list_sized, for a system that doesn't have it: all names at once, by name, and each asked about by its path.
	local function list_slowly(folder)
		--: is(folder, String)
		local status, names, why = disk.status(folder), disk.list(folder)
		if not status or not names then return nil, why end
		local at = 0
		return { device = status.device, next = function()
			while true do
				at = at + 1
				local one = names[at]
				if not one then return nil, false, 0 end
				local now = disk.status(at_path(folder, one.name))
				if now then return one.name, now.kind == "dir", now.kind == "file" and now.size or 0 end
			end
		end, close = function() end }
	end
	--: is_function(list_slowly, { String }, { Optional(on_disk.Sized), Optional(String) })
	local list_sized = disk.list_sized or list_slowly
	-- How many names a pass takes between two looks at the clock. BETWEEN_MS: how long it goes on between two looks for a request.
	local AT_ONCE, BETWEEN_MS = 256, 10
	-- A pass of disks.space_use over what is below a folder: where it is. paths, reading: the folders that it is in, and what gives the rest of each.
	-- device: of the folder; what is on another file system isn't looked into. worked_ms: how long it went on since go_on_measuring last answered.
	local measuring, measure_count = {}, 0 --: is(measuring, Map(String, Measuring))
	function does.begin_measure(given)
		local path, device = text(given[1]), nil --: is(device, Optional(Number))
		local answer, why = in_folder(path, given[2], function(held)
			local status = held.status()
			device = status and status.device
			return {}, nil
		end)
		local on = device
		if not answer or not on then return nil, why end
		measure_count = measure_count + 1
		local id = tostring(measure_count)
		measuring[id] = { tally = space_use.tally(number(given[3]), number(given[4])), device = on, paths = { path }, reading = {}, is_done = false, worked_ms = 0 }
		return { id }, nil
	end
	-- Goes on for about so long, once its folder is open.
	local function go_on_with(own, ms)
		--: is(own, Measuring); is(ms, Number)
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
					if depth > 1 then tally.leave() else own.is_done = true end
				elseif not is_folder then
					tally.add(name, size)
				else
					local full = at_path(paths_in[depth] or "", name)
					local inside = list_sized(full)
					if inside and inside.device == own.device then
						tally.enter(name)
						paths_in[depth + 1], reading[depth + 1] = full, inside
					elseif inside then
						inside.close()
						tally.enter(name)
						tally.leave()
					else
						-- Why it can't be listed. nil: removed in the meantime, or its path is longer than the system takes: it isn't looked into either way.
						local status = disk.status(full)
						if status and status.kind ~= "dir" then
							tally.add(name, status.kind == "file" and status.size or 0)
						else
							tally.enter(name)
							if not status or status.device == own.device then tally.fail() end
							tally.leave()
						end
					end
				end
			end
		end
		own.worked_ms = own.worked_ms + now_ms() - began
	end
	--: is_function(go_on_with, { Measuring, Number }, {})
	function does.go_on_measuring(given)
		local id = text(given[1])
		local own = measuring[id]
		if not own then return nil, "it's no longer being measured" end
		if not own.is_done and not own.reading[1] then
			local first, why = list_sized(own.paths[1] or "")
			if not first then
				measuring[id] = nil
				return nil, why
			end
			own.reading[1] = first
		end
		go_on_with(own, STEP_MS - own.worked_ms)
		own.worked_ms = 0
		local tally = own.tally
		local out = { own.is_done, tally.files(), tally.bytes() } --: is(out, List(Value))
		if own.is_done or given[2] == true then
			local uses = {} --: is(uses, List(Value))
			for _, use in ipairs(tally.uses()) do
				local n = #uses
				uses[n + 1], uses[n + 2], uses[n + 3], uses[n + 4], uses[n + 5], uses[n + 6], uses[n + 7] = use.key, use.is_folder, use.bytes, use.files, use.unknown, use.smaller_count, use.smaller_bytes
			end
			out[4] = apart_values.packed(uses)
		end
		if own.is_done then measuring[id] = nil end
		return out, nil
	end
	function does.stop_measuring(given)
		local id = text(given[1])
		local own = measuring[id]
		if own then for _, one in ipairs(own.reading) do one.close() end end
		measuring[id] = nil
		return {}, nil
	end

	function does.properties(given)
		return with_file(text(given[1]), status_of(given[2]), function(held)
			local known, why = disk.attributes(held.path)
			if not known then return nil, why end
			local items = {}
			--: is(items, List(Value))
			local all = {} --: is(all, List(named_texts.NamedText))
			for i, one in ipairs(known) do all[i] = { name = one.name, text = one.text } end
			for i, one in ipairs(attribute_names.read(all)) do items[i] = { kind = "fields", fields = { name = one.name, text = one.text } } end
			return { { kind = "items", items = items } }, nil
		end)
	end
	function does.change_properties(given)
		local how = text(given[3])
		local this_property = { is = "text", name = text(given[4]), text = text(given[5]) } --: is(this_property, property.Text)
		return with_file(text(given[1]), status_of(given[2]), function(held)
			local known, why = disk.attributes(held.path)
			if not known then return nil, why end
			local all = {} --: is(all, List(named_texts.NamedText))
			for i, one in ipairs(known) do all[i] = { name = one.name, text = one.text } end
			local change, problem = named_texts.change(attribute_names.read(all), how == "set" and "set" or how == "remove" and "remove" or "add another", this_property)
			if not change then return nil, problem end
			local written, no = attribute_names.write(all, change)
			if not written then return nil, no end
			for _, one in ipairs(written.set) do
				local ok, trouble = disk.set_attribute(held.path, one.name, one.text)
				if not ok then return nil, trouble end
			end
			for _, name in ipairs(written.remove) do
				local ok, trouble = disk.remove_attribute(held.path, name)
				if not ok then return nil, trouble end
			end
			return {}, nil
		end)
	end

	return function(name, given)
		--: is(name, String)
		--: is(given, List(Value))
		local own = does[name]
		if not own then return nil, "unknown operation: " .. name end
		return own(given)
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
--: is_function(work, { on_disk.Files, memories.Memory, Function({ Number }, { String }), Function({}, { Number }) }, { Function({ String, List(Value) }, { Optional(List(Value)), Optional(String) }), Function({}, { Boolean }) })

return { work = work, version_of = version_of, from_text = from_text, glance_at = glance_at, to_value = to_value, to_status = to_status, is_same = is_same, OUTERMOST = OUTERMOST }
