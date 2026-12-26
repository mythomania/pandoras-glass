-- What a folder on a disk (linux.folders) asks of it. Everything here waits for the disk, so it's done by a process that has nothing else to do
-- (linux.disks). What belongs together, such as looking and then renaming, is one of these.
--
--   disk_work(files, memory, random) -> does(name, given) -> values, or nil and why not. files: linux.files
--     status(path): a Status as Fields, or NONE
--     list(path): Items of Fields: a Status with a name, and leads_to for a link
--     read(path, status, from, count): fails if the file isn't as in status. status NONE: whatever it is now
--     begin(path): starts a file beside this one, ".NAME.part-...": its path. write(part, bytes). give_up(part)
--     finish(part, path, before): puts it there -> Status. before: the Status of what it replaces; NONE: nothing may be there
--     remove(path, status), remove_folder(path), add_folder(path), add_link(leads_to, path)
--     rename(from, status, to): status NONE: of a folder -> Status
--     set_is_program(path, status, whether) -> Status
local apart_values = require("apart.values")
local files = require("linux.files")
local hash = require("web.hash")
local memories = require("bind.memory")
local paths = require("path")

--: local Value = apart_values.Value
--: local Status = files.Status
--: Work = Function({ List(Value) }, { Optional(List(Value)), Optional(String) })

local NONE = apart_values.NONE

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
	return { kind = "fields", fields = { kind = status.kind, rights = status.rights, number = status.number, size = status.size, mtime = status.mtime, mtime_ns = status.mtime_ns } }
end
--: is_function(to_value, { Status }, { apart_values.Fields })
local function to_status(value)
	--: is(value, Optional(Value))
	if type(value) ~= "table" or value.kind ~= "fields" then return nil end
	local own = value.fields
	return { kind = KINDS[text(own.kind)] or "other", rights = number(own.rights), number = number(own.number), size = number(own.size), mtime = number(own.mtime), mtime_ns = number(own.mtime_ns) }
end
--: is_function(to_status, { Optional(Value) }, { Optional(Status) })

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

local function work(disk, memory, random)
	--: is(disk, files.M)
	--: is(memory, memories.Memory)
	--: is(random, Function({ Number }, { String }))
	local does, writing = {}, {}
	--: is(does, Map(String, Work)); is(writing, Map(String, files.File))
	local function name_of(path)
		--: is(path, String)
		return path:match("[^/]*$") or path
	end
	local function is_still(path, before)
		--: is(path, String)
		--: is(before, Status)
		local now = disk.status(path)
		return now ~= nil and now.kind == before.kind and now.number == before.number and (now.kind ~= "file" or now.size == before.size and now.mtime == before.mtime and now.mtime_ns == before.mtime_ns)
	end
	local function changed(path) return nil, name_of(path) .. " was changed since" end
	--: is_function(changed, { String }, { Optional(List(Value)), Optional(String) })
	local function there(path) return nil, "there is something called " .. name_of(path) .. " already" end
	--: is_function(there, { String }, { Optional(List(Value)), Optional(String) })
	-- Once something has a new name: until the disk has that, too.
	local function kept(path, why_not)
		--: is(path, String)
		--: is(why_not, Optional(String))
		if why_not then return nil, why_not end
		local ok, why = disk.sync_dir(paths.dirname(path))
		if not ok then return nil, why end
		local now = disk.status(path)
		if not now then return changed(path) end
		return { to_value(now) }, nil
	end
	--: is_function(kept, { String, Optional(String) }, { Optional(List(Value)), Optional(String) })

	function does.status(given)
		local now = disk.status(text(given[1]))
		if now then return { to_value(now) }, nil end
		return { NONE }, nil
	end
	function does.list(given)
		local path = text(given[1])
		local found, why = disk.list(path)
		if not found then return nil, why end
		local items = {}
		--: is(items, List(Value))
		for _, one in ipairs(found) do
			local full = path .. (path:sub(-1) == "/" and "" or "/") .. one.name
			-- nil: it was removed since.
			local status = disk.status(full)
			if status then
				local own = to_value(status)
				own.fields.name = one.name
				if status.kind == "link" then own.fields.leads_to = disk.read_link(full) or "" end
				items[#items + 1] = own
			end
		end
		return { { kind = "items", items = items } }, nil
	end
	function does.read(given)
		local path, before = text(given[1]), to_status(given[2])
		local now, trouble = disk.status(path)
		if not now then return nil, trouble end
		-- Another thing could be a pipe, which never ends.
		if now.kind ~= "file" then return nil, name_of(path) .. " isn't a file any more" end
		if before and not is_still(path, before) then return changed(path) end
		local own, why = disk.open(path)
		if not own then return nil, why end
		local bytes, cause = own:bytes(number(given[3]), number(given[4]))
		own:close()
		if not bytes then return nil, cause end
		return { bytes:text(0, bytes:size()), to_value(now) }, nil
	end
	function does.begin(given)
		local path = text(given[1])
		local name = name_of(path)
		local part = path:sub(1, #path - #name) .. "." .. name:sub(1, 200) .. ".part-" .. hash.hex(random(8))
		local made, why = disk.create(part)
		if not made then return nil, why end
		writing[part] = made
		return { part }, nil
	end
	function does.write(given)
		local own = writing[text(given[1])]
		if not own then return nil, "it isn't being written" end
		local ok, why = own:write(memory.view(text(given[2])))
		if not ok then return nil, why end
		return {}, nil
	end
	local function give_up(part)
		--: is(part, String)
		local own = writing[part]
		writing[part] = nil
		if own then
			own:close()
			disk.remove(part)
		end
	end
	function does.give_up(given)
		give_up(text(given[1]))
		return {}, nil
	end
	function does.finish(given)
		local part, path, before = text(given[1]), text(given[2]), to_status(given[3])
		local own = writing[part]
		if not own then return nil, "it isn't being written" end
		local ok, why = own:sync()
		if ok then ok, why = disk.set_rights(part, before and before.rights or 420) end -- 0644
		if ok and before and not is_still(path, before) then
			give_up(part)
			return changed(path)
		end
		if ok then
			if before then ok, why = disk.rename(part, path) else ok, why = disk.rename_to_free(part, path) end
		end
		if not ok then
			give_up(part)
			if not before and disk.status(path) then return there(path) end
			return nil, why
		end
		own:close()
		writing[part] = nil
		return kept(path, nil)
	end
	function does.remove(given)
		local path, before = text(given[1]), to_status(given[2])
		if before and not is_still(path, before) then return changed(path) end
		local ok, why = disk.remove(path)
		if not ok then return nil, why end
		return {}, nil
	end
	function does.remove_folder(given)
		local ok, why = disk.remove_dir(text(given[1]))
		if not ok then return nil, why end
		return {}, nil
	end
	function does.add_folder(given)
		local path = text(given[1])
		local ok, why = disk.make_dir(path)
		if not ok and disk.status(path) then return there(path) end
		if not ok then return nil, why end
		return {}, nil
	end
	function does.add_link(given)
		local path = text(given[2])
		local ok, why = disk.make_link(text(given[1]), path)
		if not ok and disk.status(path) then return there(path) end
		return kept(path, not ok and (why or "it can't be made") or nil)
	end
	function does.rename(given)
		local from, before, to = text(given[1]), to_status(given[2]), text(given[3])
		if before and not is_still(from, before) then return changed(from) end
		local ok, why = disk.rename_to_free(from, to)
		if not ok and from ~= to and disk.status(to) and disk.status(from) then return there(to) end
		if ok then disk.sync_dir(paths.dirname(from)) end
		return kept(to, not ok and (why or "it can't be renamed") or nil)
	end
	function does.set_is_program(given)
		local path, before = text(given[1]), to_status(given[2])
		if not before then return nil, "it isn't known what it was" end
		if not is_still(path, before) then return changed(path) end
		local ok, why = disk.set_rights(path, with_program(before.rights, given[3] == true))
		if not ok then return nil, why end
		return kept(path, nil)
	end

	return function(name, given)
		--: is(name, String)
		--: is(given, List(Value))
		local own = does[name]
		if not own then return nil, "there is no " .. name end
		return own(given)
	end
end
--: is_function(work, { files.M, memories.Memory, Function({ Number }, { String }) }, { Function({ String, List(Value) }, { Optional(List(Value)), Optional(String) }) })

return { work = work, to_value = to_value, to_status = to_status }
