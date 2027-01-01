-- The files of this computer, as files.file_system says, on Windows.
--
--   files(c, memory) -> { on_disk, random, about }; c: c.win; memory: bind.memory
--     on_disk: files.file_system's Files. random(count): bytes that nobody can guess. about(what) -> one of c.WIN_DIRECTORY and so on, or nil
--
-- Rights there are lists of who may do what, and nothing of them is like 0644 but whether a file can be written at all. So `rights` has that and, for programs, what their
-- names end with, which is all that makes a file one. set_rights changes the first and leaves the second.
-- What programs have written about a file are streams of it beside its content, which only NTFS has. Links need "developer mode" to be switched on, or rights that a program doesn't have usually.
local memories = require("bind.memory")
local on_disk = require("files.file_system")
local path = require("path")
local texts = require("windows.buffer_strings")
local handles = require("windows.file_handles")
local win = require("c.win")

local CHUNK, LISTED = 65536, 65536
local PROGRAMS = { exe = true, com = true, bat = true, cmd = true }

--: local View = memories.View
--: local Entry = path.DirectoryEntry
--: local Attribute = on_disk.ExtendedAttribute
--: local Status = on_disk.FileStatus

-- What C is given for p: one with a zero byte would be cut there, and this is a name that no file can have.
local function named(p)
	--: is(p, String)
	--: returns(String)
	return p:find("\0", 1, true) and "/C:/?" or p
end

return function(c, memory)
	--: is(c, win.Library)
	--: is(memory, memories.Memory)
	local text = texts(c, memory)
	local function message(what, p, code)
		--: is(what, String); is(p, String); is(code, Optional(Number))
		--: returns(String)
		return what .. " " .. p .. ": " .. text.why(code)
	end

	local File = {}
	File.__index = File
	local function no_file(what, self)
		--: is(what, String); is(self, File)
		--: returns(String)
		return "cannot " .. what .. " " .. self.path .. ": it is closed"
	end

	-- own: nil once it's closed, or for one in memory, which has `bytes_of`
	local function move(self, at)
		--: is(self, File); is(at, Number)
		--: returns(Optional(Boolean), Optional(String))
		local own = self.own
		if own then
			local ok, code = c.win_seek(own, at)
			if not ok then return nil, message("cannot seek in", self.path, code) end
		elseif not self.content then return nil, no_file("seek in", self) end
		return true, nil
	end
	local function fill(self, room)
		--: is(self, File); is(room, memories.Bytes)
		--: returns(Optional(Number), Optional(String))
		local own, content = self.own, self.content
		if own then
			local n, code = c.win_read(own, room)
			if not n then return nil, message("cannot read", self.path, code) end
			self.at = self.at + n
			return n, nil
		elseif not content then return nil, no_file("read", self) end
		local n = math.max(0, math.min(room:size(), #content - self.at))
		if n > 0 then room:write_string(0, content:sub(self.at + 1, self.at + n)) end
		self.at = self.at + n
		return n, nil
	end

	function File:read_into(room)
		--: is(room, memories.Bytes)
		--: returns(Optional(Number), Optional(String))
		return fill(self, room)
	end
	function File:read(n)
		--: is(n, Number)
		--: returns(Optional(String), Optional(String))
		local room = memory.Bytes(n)
		local got, why = fill(self, room)
		if not got then return nil, why end
		return room:text(0, got)
	end
	function File:seek(offset)
		--: is(offset, Number)
		--: returns(Optional(Boolean), Optional(String))
		local ok, why = move(self, offset)
		if ok then self.at = offset end
		return ok, why
	end
	function File:size()
		--: returns(Optional(Number), Optional(String))
		local own, content = self.own, self.content
		if content then return #content end
		if not own then return nil, no_file("read", self) end
		local size, code = c.win_size(own)
		if not size then return nil, message("cannot read", self.path, code) end
		return size
	end
	function File:read_at(from, count)
		--: is(from, Number); is(count, Number)
		--: returns(Optional(View), Optional(String))
		local at, room = self.at, memory.Bytes(count)
		local ok, why = File.seek(self, from)
		local got = nil
		if ok then got, why = fill(self, room) end
		File.seek(self, at)
		if not got then return nil, why end
		return room:view(0, got)
	end
	-- What is only a text becomes a file as soon as somebody writes it or another process gets it, and stays one, so that both have the same.
	local function made(self)
		--: is(self, File)
		--: returns(Optional(win.win_file), Optional(String))
		local content = self.content
		if self.own or not content then return self.own, no_file("write", self) end
		local own, code = c.win_open_passing()
		if not own then return nil, message("cannot make a file for", self.path, code) end
		local ok, reason = c.win_write(own, memory.view(content))
		if ok then ok, reason = c.win_seek(own, self.at) end
		if not ok then
			c.win_close(own)
			return nil, message("cannot write", self.path, reason)
		end
		self.own, self.content = own, nil
		return own, nil
	end
	function File:write(bytes)
		--: is(bytes, View)
		--: returns(Optional(Boolean), Optional(String))
		local own, why = made(self)
		if not own then return nil, why end
		local ok, code = c.win_write(own, bytes)
		if not ok then return nil, message("cannot write", self.path, code) end
		self.at = self.at + bytes:size()
		return true
	end
	function File:sync()
		--: returns(Optional(Boolean), Optional(String))
		local own = self.own
		if not own then return nil, no_file("sync", self) end
		local ok, code = c.win_sync(own)
		if not ok then return nil, message("cannot sync", self.path, code) end
		return true
	end
	function File:close()
		local own = self.own
		self.own, self.content = nil, nil
		if own then c.win_close(own) end
	end
	--: extends(File, on_disk.OpenFile)

	local function opened(own, p, content)
		--: is(own, Optional(win.win_file)); is(p, String); is(content, Optional(String))
		--: returns(File)
		local self = setmetatable({ own = own, path = p, at = 0, content = content }, File)
		--: is(self.own, Optional(win.win_file)); is(self.content, Optional(String))
		handles.register_handle_access(self, function(use)
			--: is(use, Function({ win.win_file }, {}))
			local own_file, why = made(self)
			if not own_file then return why end
			use(own_file)
			return nil
		end)
		return self
	end

	local M = {}
	function M.open_file_for_reading(p)
		--: is(p, String)
		--: returns(Optional(on_disk.OpenFile), Optional(String))
		local own, code = c.win_open(named(p), c.WIN_READ)
		if not own then return nil, message("cannot open", p, code) end
		return opened(own, p, nil), nil
	end
	local function create(p)
		--: is(p, String)
		--: returns(Optional(File), Optional(String))
		local own, code = c.win_open(named(p), c.WIN_CREATE)
		if not own then return nil, message("cannot create", p, code) end
		return opened(own, p, nil), nil
	end
	-- For this user alone, as folders of a user hand on who may read what's in them.
	function M.create_private_file(p)
		--: is(p, String)
		--: returns(Optional(on_disk.OpenFile), Optional(String))
		return create(p)
	end
	function M.create_memory_file(name, bytes)
		--: is(name, String); is(bytes, String)
		--: returns(Optional(on_disk.OpenFile), Optional(String))
		return opened(nil, name, bytes), nil
	end

	local function rest_of(file)
		--: is(file, File)
		--: returns(Optional(String), Optional(String))
		local parts = {}
		--: is(parts, List(String))
		while true do
			local chunk, why = file:read(CHUNK)
			if not chunk then
				file:close()
				return nil, why
			end
			parts[#parts + 1] = chunk
			if #chunk < CHUNK then break end
		end
		file:close()
		return table.concat(parts), nil
	end
	function M.read_file(p)
		--: is(p, String)
		--: returns(Optional(String), Optional(String))
		local own, code = c.win_open(named(p), c.WIN_READ)
		if not own then return nil, message("cannot open", p, code) end
		return rest_of(opened(own, p, nil))
	end

	-- What win_look says, from 0 on.
	local function look(p, follows)
		--: is(p, String); is(follows, Boolean)
		--: returns(Optional(memories.Doubles), Optional(Number))
		local room = memory.Doubles(c.WIN_ABOUT)
		local ok, code = c.win_look(named(p), follows and 1 or 0, room)
		if not ok then return nil, code end
		return room, nil
	end
	function M.stat(p)
		--: is(p, String)
		--: returns(Optional(path.Stat), Optional(String))
		local about, code = look(p, true)
		if not about then return nil, message("cannot read file information of", p, code) end
		return { size = about:get(2), mtime = about:get(3), mtime_nsec = about:get(4) }, nil
	end
	local function status_from(p, about)
		--: is(p, String); is(about, memories.Doubles)
		--: returns(Status)
		local kind = about:get(0)
		local is_program = kind == c.WIN_FOLDER or kind == c.WIN_FILE and PROGRAMS[(p:match("%.(%w+)$") or ""):lower()] == true
		return { file_type = kind == c.WIN_FILE and "file" or kind == c.WIN_FOLDER and "dir" or kind == c.WIN_LINK and "link" or "other",
			permission_bits = 256 + (about:get(1) ~= 0 and 128 or 0) + (is_program and 64 or 0),
			-- The upper 16 bits of NTFS' 64 count how often the lower ones were given to another file, and all of them don't fit into a Number: they are in `born`. When it was made can be set by programs, and a new file gets it from one of the same name that is just gone.
			inode_number = about:get(7) % 65536 * 2 ^ 32 + about:get(6), device_id = about:get(5), hard_link_count = about:get(8), size = about:get(2), mtime = about:get(3), mtime_nsec = about:get(4), ctime = about:get(9), ctime_nsec = about:get(10),
			birth_time = ("%.0f %.0f.%09.0f"):format(math.floor(about:get(7) / 65536), about:get(11), about:get(12)), is_hidden = about:get(14) ~= 0 or nil }
	end
	function M.status(p)
		--: is(p, String)
		--: returns(Optional(Status), Optional(String))
		local about, code = look(p, false)
		if not about then return nil, message("cannot read file information of", p, code) end
		return status_from(p, about), nil
	end
	function M.open_item_handle(p, follows)
		--: is(p, String); is(follows, Boolean)
		--: returns(Optional(on_disk.ItemHandle), Optional(String))
		local held, code = c.win_open(named(p), follows and c.WIN_HOLD_TARGET or c.WIN_HOLD)
		if not held then return nil, message("cannot find", p, code) end
		local own = held
		return { path = p, status = function()
			local about = memory.Doubles(c.WIN_ABOUT)
			local ok, why = c.win_look_open(own, about)
			if not ok then return nil, message("cannot read file information of", p, why) end
			return status_from(p, about), nil
		end, close = function() c.win_close(own) end }, nil
	end
	-- NTFS can't.
	function M.exchange_names(p, _)
		--: is(p, String); is(_, String)
		--: returns(Optional(Boolean), Optional(String))
		return nil, "cannot rename " .. p .. ": Windows can't exchange two names"
	end
	function M.is_encrypted_individually(p)
		--: is(p, String)
		--: returns(Optional(Boolean))
		local about = look(p, true)
		if not about then return nil end
		return about:get(13) ~= 0
	end
	function M.find_file_type(p)
		--: is(p, String)
		--: returns(Optional(String))
		local about = look(p, true)
		return about and (about:get(0) == c.WIN_FOLDER and "dir" or "file") or nil
	end
	function M.is_link(p)
		--: is(p, String)
		--: returns(Boolean)
		local about = look(p, false)
		return about ~= nil and about:get(0) == c.WIN_LINK
	end
	function M.is_path_free(p)
		--: is(p, String)
		--: returns(Boolean)
		local about, code = look(p, false)
		-- ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND
		return not about and (math.abs(code or 0) == 2 or math.abs(code or 0) == 3)
	end

	function M.list_directory(p)
		--: is(p, String)
		--: returns(Optional(List(Entry)), Optional(String))
		local list, code = c.win_list_open(named(p))
		if not list then return nil, message("cannot list", p, code) end
		local room, out = memory.Bytes(LISTED), {}
		--: is(out, List(Entry))
		while true do
			local size, why = c.win_list_next(list, room)
			if not size then
				c.win_list_close(list)
				return nil, message("cannot list", p, why)
			end
			if size == 0 then break end
			for kind, name in room:text(0, size):gmatch("(.)([^%z]+)%z") do
				local number = kind:byte()
				out[#out + 1] = { name = name, file_type = number == c.WIN_LINK and "link" or number == c.WIN_FOLDER and "dir" or "file" }
			end
		end
		c.win_list_close(list)
		table.sort(out, function(a, b) return a.name < b.name end)
		return out, nil
	end

	function M.realpath(p)
		--: is(p, String)
		--: returns(Optional(String), Optional(String))
		local real, code = text.take(function(room) return c.win_real_path(named(p), room) end)
		if not real then return nil, message("cannot resolve", p, code) end
		return real, nil
	end
	local function about(what)
		--: is(what, Number)
		--: returns(Optional(String))
		return (text.take(function(room) return c.win_about(what, room) end))
	end
	function M.get_working_directory()
		--: returns(Optional(String), Optional(String))
		local own = about(c.WIN_DIRECTORY)
		if not own then return nil, "cannot find the working directory" end
		return own, nil
	end

	-- NTFS keeps its names in a log, so that they are there or not, and what renames here waits for it.
	function M.sync_directory()
		--: returns(Optional(Boolean), Optional(String))
		return true, nil
	end

	local function done(what, p, ok, code)
		--: is(what, String); is(p, String); is(ok, Optional(Number)); is(code, Optional(Number))
		--: returns(Optional(Boolean), Optional(String))
		if ok then return true, nil end
		return nil, message(what, p, code)
	end

	-- is_own: whether p itself is for this user alone, if it has to be made
	local function make_dirs(p, is_own)
		--: is(p, String); is(is_own, Boolean)
		--: returns(Optional(Boolean), Optional(String))
		if M.find_file_type(p) == "dir" then return true, nil end
		local up = path.dirname(p)
		if up ~= p then
			local ok, why = make_dirs(up, false)
			if not ok then return nil, why end
		end
		local ok, code = c.win_do(is_own and c.WIN_MAKE_OWN_FOLDER or c.WIN_MAKE_FOLDER, "", named(p))
		if not ok and M.find_file_type(p) == "dir" then return true, nil end
		return done("cannot create directory", p, ok, code)
	end
	function M.create_private_directories(p)
		--: is(p, String)
		--: returns(Optional(Boolean), Optional(String))
		return make_dirs(p, true)
	end

	function M.rename_and_replace(from, to)
		--: is(from, String); is(to, String)
		--: returns(Optional(Boolean), Optional(String))
		return done("cannot rename", from, c.win_do(c.WIN_RENAME, named(from), named(to)))
	end
	function M.rename_without_replacing(from, to)
		--: is(from, String); is(to, String)
		--: returns(Optional(Boolean), Optional(String))
		return done("cannot rename", from, c.win_do(c.WIN_RENAME_TO_FREE, named(from), named(to)))
	end
	function M.create_hard_link(from, to)
		--: is(from, String); is(to, String)
		--: returns(Optional(Boolean), Optional(String))
		return done("cannot create", to, c.win_do(c.WIN_ADD_NAME, named(from), named(to)))
	end

	function M.native_path_from_path(p)
		--: is(p, String)
		--: returns(String)
		return (text.take(function(room) return c.win_shown(named(p), room) end)) or p
	end
	function M.path_from_native_path(as)
		--: is(as, String)
		--: returns(Optional(String))
		if as == "" or as:find("%z") then return nil end
		return (text.take(function(room) return c.win_written(as, room) end))
	end

	-- A link's text is Windows' own path there; here it's one of ours, or from the link's folder on.
	function M.create_link(leads_to, p)
		--: is(leads_to, String); is(p, String)
		--: returns(Optional(Boolean), Optional(String))
		if leads_to == "" or leads_to:find("%z") then return nil, "the target of the link is invalid" end
		return done("cannot create", p, c.win_do(c.WIN_LINK_TO, path.is_absolute(leads_to) and M.native_path_from_path(leads_to) or (leads_to:gsub("/", "\\")), named(p)))
	end
	function M.read_link(p)
		--: is(p, String)
		--: returns(Optional(String), Optional(String))
		local own, code = text.take(function(room) return c.win_read_link(named(p), room) end)
		if not own then return nil, message("cannot read the link", p, code) end
		if own:find("^%a:[\\/]") or own:find("^\\\\") then return M.path_from_native_path(own) or own, nil end
		return (own:gsub("\\", "/")), nil
	end

	function M.list_extended_attributes(p)
		--: is(p, String)
		--: returns(Optional(List(Attribute)), Optional(String))
		local list, code = c.win_open_note(named(p), "", c.WIN_READ)
		if not list then return nil, message("cannot read the attributes of", p, code) end
		local names, why = rest_of(opened(list, p, nil))
		if not names then return nil, why end
		local found = {}
		--: is(found, List(Attribute))
		for name in names:gmatch("[^%z]+") do
			local own = c.win_open_note(named(p), name, c.WIN_READ)
			-- nil: it was removed since.
			local content = own and rest_of(opened(own, p, nil))
			if content then found[#found + 1] = { name = name, text = content } end
		end
		return found, nil
	end
	function M.set_extended_attribute(p, name, content)
		--: is(p, String); is(name, String); is(content, String)
		--: returns(Optional(Boolean), Optional(String))
		if name == "" or name:find("%z") then return nil, ("%q isn't a valid name"):format(name) end
		local own, code = c.win_open_note(named(p), name, c.WIN_CREATE)
		if not own then return nil, message("cannot set attribute " .. name .. " on", p, code) end
		local file = opened(own, p, nil)
		local ok, why = file:write(memory.view(content))
		file:close()
		return ok, why
	end
	function M.remove_extended_attribute(p, name)
		--: is(p, String); is(name, String)
		--: returns(Optional(Boolean), Optional(String))
		if name == "" or name:find("%z") then return true, nil end
		local ok, code = c.win_do(c.WIN_REMOVE_NOTE, name, named(p))
		-- ERROR_FILE_NOT_FOUND
		if not ok and code == -2 and look(p, false) then return true, nil end
		return done("cannot remove attribute " .. name .. " from", p, ok, code)
	end

	function M.set_permissions(p, rights)
		--: is(p, String); is(rights, Number)
		--: returns(Optional(Boolean), Optional(String))
		return done("cannot change the read-only attribute of", p, c.win_do(math.floor(rights / 128) % 2 == 1 and c.WIN_THAW or c.WIN_FREEZE, "", named(p)))
	end
	function M.can_write(p)
		--: is(p, String)
		--: returns(Boolean)
		return c.win_can_write(named(p)) == 1
	end
	function M.create_directory(p)
		--: is(p, String)
		--: returns(Optional(Boolean), Optional(String))
		return done("cannot create directory", p, c.win_do(c.WIN_MAKE_FOLDER, "", named(p)))
	end
	function M.remove_empty_directory(p)
		--: is(p, String)
		--: returns(Optional(Boolean), Optional(String))
		return done("cannot remove", p, c.win_do(c.WIN_REMOVE_FOLDER, "", named(p)))
	end
	function M.remove_file_or_link(p)
		--: is(p, String)
		--: returns(Optional(Boolean), Optional(String))
		return done("cannot remove", p, c.win_do(c.WIN_REMOVE, "", named(p)))
	end

	local function write_and_rename(p, bytes, waits_for_disk)
		--: is(p, String); is(bytes, String); is(waits_for_disk, Boolean)
		--: returns(Optional(Boolean), Optional(String))
		local ok, why = make_dirs(path.dirname(p), false)
		if not ok then return nil, why end
		local tmp = p .. ".tmp" .. c.win_process_id()
		-- One left by a process that had this id and died.
		c.win_do(c.WIN_REMOVE, "", named(tmp))
		local file, trouble = create(tmp)
		if not file then return nil, trouble end
		ok, why = file:write(memory.view(bytes))
		if ok and waits_for_disk then ok, why = file:sync() end
		file:close()
		if ok then ok, why = done("cannot replace", p, c.win_do(c.WIN_RENAME, named(tmp), named(p))) end
		if not ok then c.win_do(c.WIN_REMOVE, "", named(tmp)) end
		return ok, why
	end
	function M.replace_file(p, bytes)
		--: is(p, String); is(bytes, String)
		--: returns(Optional(Boolean), Optional(String))
		return write_and_rename(p, bytes, true)
	end
	function M.replace_file_without_sync(p, bytes)
		--: is(p, String); is(bytes, String)
		--: returns(Optional(Boolean), Optional(String))
		return write_and_rename(p, bytes, false)
	end

	local function random(count)
		--: is(count, Number)
		--: returns(String)
		local room = memory.Bytes(count)
		if not c.win_random(room) then error("no random bytes", 0) end
		return room:text(0, count)
	end

	local own = { open_file_for_reading = M.open_file_for_reading, create_private_file = M.create_private_file, create_memory_file = M.create_memory_file, read_file = M.read_file, replace_file = M.replace_file, replace_file_without_sync = M.replace_file_without_sync, stat = M.stat, status = M.status, find_file_type = M.find_file_type, is_link = M.is_link, is_path_free = M.is_path_free, list_directory = M.list_directory, realpath = M.realpath, get_working_directory = M.get_working_directory, sync_directory = M.sync_directory, create_private_directories = M.create_private_directories, rename_and_replace = M.rename_and_replace, rename_without_replacing = M.rename_without_replacing, is_encrypted_individually = M.is_encrypted_individually, exchange_names = M.exchange_names, open_item_handle = M.open_item_handle, create_hard_link = M.create_hard_link, create_link = M.create_link, read_link = M.read_link, list_extended_attributes = M.list_extended_attributes, set_extended_attribute = M.set_extended_attribute, remove_extended_attribute = M.remove_extended_attribute, can_write = M.can_write, set_permissions = M.set_permissions, create_directory = M.create_directory, remove_empty_directory = M.remove_empty_directory, remove_file_or_link = M.remove_file_or_link, native_path_from_path = M.native_path_from_path, path_from_native_path = M.path_from_native_path } --: is(own, on_disk.FileSystem)
	return { on_disk = own, random = random, about = about }
end
