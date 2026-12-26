-- What a folder on a disk (folders.on_disk) asks of it. Everything here waits for the disk, so it's done by a process that has nothing else to do
-- (files.disks). What belongs together, such as looking and then renaming, is one of these.
--
--   disk_work(files, memory, random) -> does(name, given) -> values, or nil and why not. files: files.on_disk's Files
--     STATUS: what was found out about something that was listed, as Fields. Whatever is asked about it is done to that very thing, and fails if another one is there by now. FOLDER:
--       two values: its path, and its STATUS, or disk_work.OUTERMOST for the one that somebody chose by its path. There is no way to leave out which
--     list(FOLDER): Items of Fields: a Status with a name, and leads_to for a link. find_one(FOLDER, name): one of these, or NONE
--     is_there(path, STATUS): fails if it isn't
--     read_now(path, from, count): of the file that is there now -> bytes, Status. read(path, STATUS, from, count)
--     begin(FOLDER, name): starts a file that isn't there yet, begin_again(path, STATUS): one that replaces this file: what to call it. write(it, bytes). give_up(it)
--     finish(it): puts it there -> Status
--     remove(path, STATUS): anything but a folder. delete(path, STATUS): the same, but fails if the file has another place. remove_folder(path, STATUS)
--     add_folder(FOLDER, name) -> Status. add_link(FOLDER, name, leads_to) -> Status
--     add_name(from, STATUS, FOLDER, name): a second name for the file -> Status. rename(from, STATUS, FOLDER, name) -> Status
--     set_is_program(path, STATUS, whether) -> Status
--     properties(path, STATUS): Items of Fields: name, text, as files.named_texts has them. change_properties(path, STATUS, how, name, text): how: "set", "add another" or "remove"; a
--       property with this name and text
--
-- Between looking whether it's that thing and doing something with it, another one could take its place. So what is done to a file itself is done to what is held (files.hold), and
-- a folder is held while something in it is done. A name can't be removed on the condition that it's still that of the same thing, so it's changed to ".NAME.part-..." first, which
-- nobody else knows, and what has that by then is looked at: if it's another thing, it gets its name back. Only where that isn't possible:
--   Without files.exchange (NFS, Windows), what somebody else writes in the moment before a file is replaced is lost
--   Where a folder can't be renamed (overlayfs), another empty one that takes its place in that moment is removed
--   A file system that doesn't say when something was made can give a new one the number of the one that's gone; then they are the same here, but for the size and time of a file
--   If the program is killed just then, what was to be removed is called ".NAME.part-..."
local apart_values = require("apart.values")
local hash = require("web.hash")
local memories = require("bind.memory")
local paths = require("path")
local named_texts = require("files.named_texts")
local on_disk = require("files.on_disk")
local property = require("finding.property")

--: local Value = apart_values.Value
--: local Status = on_disk.Status

local NONE = apart_values.NONE
-- Instead of a STATUS.
local OUTERMOST = "outermost"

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
	return { kind = "fields", fields = { kind = status.kind, rights = status.rights, number = status.number, device = status.device, places = status.places, size = status.size, mtime = status.mtime, mtime_ns = status.mtime_ns, ctime = status.ctime, ctime_ns = status.ctime_ns, born = status.born } }
end
--: is_function(to_value, { Status }, { apart_values.Fields })
local function to_status(value)
	--: is(value, Optional(Value))
	if type(value) ~= "table" or value.kind ~= "fields" then return nil end
	local own = value.fields
	return { kind = KINDS[text(own.kind)] or "other", rights = number(own.rights), number = number(own.number), device = number(own.device), places = number(own.places), size = number(own.size), mtime = number(own.mtime), mtime_ns = number(own.mtime_ns),
		ctime = number(own.ctime), ctime_ns = number(own.ctime_ns), born = text(own.born) }
end
--: is_function(to_status, { Optional(Value) }, { Optional(Status) })
local function status_of(value)
	--: is(value, Optional(Value))
	return to_status(value) or error("it wasn't said what it was", 0)
end
--: is_function(status_of, { Optional(Value) }, { Status })

-- Whether both are of one thing, whatever was changed about it since.
local function is_same(one, other)
	--: is(one, Status); is(other, Status)
	return one.kind == other.kind and one.number == other.number and one.device == other.device and (one.born == other.born or one.born == "" or other.born == "")
end
--: is_function(is_same, { Status, Status }, { Boolean })
-- before: as it was. Of a file it has to be the same content, too.
local function is_still(now, before)
	--: is(now, Optional(Status)); is(before, Status)
	return now ~= nil and is_same(now, before) and (now.kind ~= "file" or now.size == before.size and now.mtime == before.mtime and now.mtime_ns == before.mtime_ns)
end
--: is_function(is_still, { Optional(Status), Status }, { Boolean })

-- 0100, 0010 and 0001 of a mode, each of which is only set where 0400 and so on are: who may read it may run it.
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
-- status: of what it is, to be looked at before it's removed. before: of what it replaces; nil: nothing may be there
--: Writing = { file = on_disk.File, folder = Held, folder_path = String, name = String, part = String, status = Status, before = Optional(Status) }

local function work(disk, memory, random)
	--: is(disk, on_disk.Files)
	--: is(memory, memories.Memory)
	--: is(random, Function({ Number }, { String }))
	local does, writing = {}, {}
	--: is(does, Map(String, Function({ List(Value) }, { Answer, Optional(String) }))); is(writing, Map(String, Writing))
	local function name_of(path)
		--: is(path, String)
		return path:match("[^/]*$") or path
	end
	local function changed(name) return nil, name .. " was changed since" end
	--: is_function(changed, { String }, { Answer, Optional(String) })
	local function taken(name) return nil, "there is something called " .. name .. " already" end
	--: is_function(taken, { String }, { Answer, Optional(String) })
	local function part_of(name)
		--: is(name, String)
		return "." .. name:sub(1, 200) .. ".part-" .. hash.hex(random(8))
	end
	local function at(held, name)
		--: is(held, Held); is(name, String)
		return held.path .. "/" .. name
	end

	-- What people get to read has the names that they know.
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

	-- Holds the folder at this path. was: its STATUS, or OUTERMOST
	local function hold_folder(path, was)
		--: is(path, String); is(was, Optional(Value))
		local before = nil --: is(before, Optional(Status))
		if was ~= OUTERMOST then before = status_of(was) end
		local held, why = disk.hold(path, before == nil)
		if not held then return nil, before and name_of(path) .. " was changed since" or why end
		local now, trouble = held.status()
		if now and now.kind == "dir" and (not before or is_same(now, before)) then return held, nil end
		held.close()
		if not now then return nil, trouble end
		return nil, before and name_of(path) .. " was changed since" or path .. " isn't a folder"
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
	-- In the folder that has what is at this path: go_on(held, name). Which one that is doesn't count, as the thing itself is looked at.
	local function beside(path, go_on)
		--: is(path, String)
		--: is(go_on, Function({ Held, String }, { Answer, Optional(String) }))
		return in_folder(paths.dirname(path), OUTERMOST, function(held) return go_on(held, name_of(path)) end)
	end
	--: is_function(beside, { String, Function({ Held, String }, { Answer, Optional(String) }) }, { Answer, Optional(String) })
	-- The file itself, if it's still as it was: go_on(held), whose path leads to it whatever has its name.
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

	-- Once something has a new name: until the disk has that, too.
	local function kept(held, name)
		--: is(held, Held); is(name, String)
		local ok, why = disk.sync_dir(held.path)
		if not ok then return nil, why end
		local now = disk.status(at(held, name))
		if not now then return changed(name) end
		return { to_value(now) }, nil
	end
	--: is_function(kept, { Held, String }, { Answer, Optional(String) })

	-- What was taken for another thing gets the name back that it had.
	local function give_back(held, from, to_held, to)
		--: is(held, Held); is(from, String); is(to_held, Held); is(to, String)
		if disk.rename_to_free(at(held, from), at(to_held, to)) then return changed(to) end
		return nil, to .. " was changed since. What had that name is called " .. from .. " now"
	end
	--: is_function(give_back, { Held, String, Held, String }, { Answer, Optional(String) })

	-- remove(path): what is done to it once it's sure
	local function take_out(held, name, before, remove)
		--: is(held, Held); is(name, String); is(before, Status)
		--: is(remove, Function({ String }, { Optional(Boolean), Optional(String) }))
		if not is_still(disk.status(at(held, name)), before) then return changed(name) end
		local aside = part_of(name)
		local ok, why = disk.rename(at(held, name), at(held, aside))
		if not ok then
			-- Else a folder on an overlayfs could never be removed. What is in one can't get lost by this.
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
			local items = {}
			--: is(items, List(Value))
			for _, one in ipairs(found) do
				-- nil: it was removed since.
				local status = disk.status(at(held, one.name))
				if status then items[#items + 1] = named(at(held, one.name), one.name, status) end
			end
			return { { kind = "items", items = items } }, nil
		end)
	end
	local function read(held, now, from, count)
		--: is(held, Held); is(now, Status); is(from, Number); is(count, Number)
		local own, why = disk.open(held.path)
		if not own then return nil, why end
		local bytes, cause = own:bytes(from, count)
		own:close()
		if not bytes then return nil, cause end
		return { bytes:text(0, bytes:size()), to_value(now) }, nil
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
		-- Another thing could be a pipe, which never ends.
		if now.kind ~= "file" then return nil, name_of(path) .. " isn't a file any more" end
		return with_file(path, now, function(held) return read(held, now, from, count) end)
	end
	-- Another file in its place would get around what somebody has said about it.
	local function is_closed(path) return disk.status(path) ~= nil and not disk.can_write(path) end
	--: is_function(is_closed, { String }, { Boolean })
	local function only_read(name) return nil, name .. " is only for reading" end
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
	-- So that nobody writes for hours what can't stay, both look at what is there. What counts is looked at again at the end.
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
		if not own then return nil, "it isn't being written" end
		local ok, why = own.file:write(memory.view(text(given[2])))
		if not ok then return nil, said(why, own.folder, own.folder_path) end
		return {}, nil
	end
	-- is_there: whether it still has its own name.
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
	-- Its rights and all that is known about it, from what it replaces.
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
			-- With another name since, it could only be replaced at this one.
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
		-- It was removed at the same time.
		return give_back(held, part, held, name)
	end
	--: is_function(replace, { Writing, Status }, { Answer, Optional(String) })
	function does.finish(given)
		local own = writing[text(given[1])]
		if not own then return nil, "it isn't being written" end
		local held, before, name = own.folder, own.before, own.name
		local function fail(why)
			--: is(why, Optional(String))
			close(own, true)
			return nil, said(why, held, own.folder_path)
		end
		--: is_function(fail, { Optional(String) }, { Answer, Optional(String) })
		local ok, why = own.file:sync()
		if not ok then return fail(why) end
		-- What is told has the path of its folder, so that has to be still this one's.
		local now, folder_now = held.status(), hold_folder(own.folder_path, OUTERMOST)
		local there = folder_now and folder_now.status()
		if folder_now then folder_now.close() end
		if not now or not there or not is_same(now, there) then return fail(name_of(own.folder_path) .. " was changed since") end
		if before then
			local done, trouble = take_after(own, before)
			if done then done, trouble = replace(own, before) end
			if not done then return fail(trouble) end
		else
			ok, why = disk.set_rights(at(held, own.part), 420) -- 0644
			if not ok then return fail(why) end
			ok, why = disk.rename_to_free(at(held, own.part), at(held, name))
			if not ok then
				return fail(disk.status(at(held, name)) and "there is something called " .. name .. " already" or why)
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
	-- Only if that's all of it.
	function does.delete(given)
		local path, before = text(given[1]), status_of(given[2])
		return beside(path, function(held, name)
			return take_out(held, name, before, function(aside)
				local now = disk.status(aside)
				if now and now.places > 1 then return nil, path .. " is in several places, and only this one is known" end
				return disk.remove(aside)
			end)
		end)
	end
	function does.remove_folder(given)
		local before = status_of(given[2])
		return beside(text(given[1]), function(held, name)
			-- Before it's renamed for that: who works in it would miss it.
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
	-- From one folder to another: go_on(from, from_name, to)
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
			-- Another file has got this name; it has its own, too.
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

	function does.properties(given)
		return with_file(text(given[1]), status_of(given[2]), function(held)
			local known, why = disk.attributes(held.path)
			if not known then return nil, why end
			local items = {}
			--: is(items, List(Value))
			for i, one in ipairs(known) do items[i] = { kind = "fields", fields = { name = one.name, text = one.text } } end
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
			local change, problem = named_texts.change(all, how == "set" and "set" or how == "remove" and "remove" or "add another", this_property)
			if not change then return nil, problem end
			for _, one in ipairs(change.put) do
				local ok, trouble = disk.set_attribute(held.path, one.name, one.text)
				if not ok then return nil, trouble end
			end
			for _, name in ipairs(change.take) do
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
		if not own then return nil, "there is no " .. name end
		return own(given)
	end
end
--: is_function(work, { on_disk.Files, memories.Memory, Function({ Number }, { String }) }, { Function({ String, List(Value) }, { Optional(List(Value)), Optional(String) }) })

return { work = work, to_value = to_value, to_status = to_status, is_same = is_same, OUTERMOST = OUTERMOST }
