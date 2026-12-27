-- The files of this computer, as files.on_disk says, on Windows.
--
--   files(c, memory) -> { on_disk, random, about }; c: c.win; memory: bind.memory
--     on_disk: files.on_disk's Files. random(count): bytes that nobody can guess. about(what) -> one of c.WIN_DIRECTORY and so on, or nil
--
-- Rights there are lists of who may do what, and nothing of them is like 0644 but whether a file can be written at all. So `rights` has that and, for programs, what their
-- names end with, which is all that makes a file one. set_rights changes the first and leaves the second.
-- What programs have written about a file are streams of it beside its content, which only NTFS has. Links need "developer mode" to be switched on, or rights that a program doesn't have usually.
local memories = require("bind.memory")
local on_disk = require("files.on_disk")
local path = require("path")
local texts = require("windows.texts")
local handles = require("windows.opened")
local win = require("c.win")

local CHUNK, LISTED = 65536, 65536
local PROGRAMS = { exe = true, com = true, bat = true, cmd = true }

--: local View = memories.View
--: local Entry = path.Entry
--: local Attribute = on_disk.Attribute
--: local Status = on_disk.Status

-- What C is given for p: one with a zero byte would be cut there, and this is a name that no file can have.
local function named(p)
	--: is(p, String)
	return p:find("\0", 1, true) and "/C:/?" or p
end

return function(c, memory)
	--: is(c, win.Library)
	--: is(memory, memories.Memory)
	local text = texts(c, memory)
	local function message(what, p, code)
		--: is(what, String); is(p, String); is(code, Optional(Number))
		return what .. " " .. p .. ": " .. text.why(code)
	end

	local File = {}
	File.__index = File
	local function no_file(what, self)
		--: is(what, String); is(self, File)
		return "cannot " .. what .. " " .. self.path .. ": it is closed"
	end

	-- own: nil once it's closed, or for one in memory, which has `bytes_of`
	local function move(self, at)
		--: is(self, File); is(at, Number)
		local own = self.own
		if own then
			local ok, code = c.win_seek(own, at)
			if not ok then return nil, message("cannot seek in", self.path, code) end
		elseif not self.content then return nil, no_file("seek in", self) end
		return true, nil
	end
	--: is_function(move, { File, Number }, { Optional(Boolean), Optional(String) })
	local function fill(self, room)
		--: is(self, File); is(room, memories.Bytes)
		local own, content = self.own, self.content
		if own then
			local n, code = c.win_read(own, room)
			if not n then return nil, message("cannot read", self.path, code) end
			self.at = self.at + n
			return n, nil
		elseif not content then return nil, no_file("read", self) end
		local n = math.max(0, math.min(room:size(), #content - self.at))
		if n > 0 then room:put(0, content:sub(self.at + 1, self.at + n)) end
		self.at = self.at + n
		return n, nil
	end
	--: is_function(fill, { File, memories.Bytes }, { Optional(Number), Optional(String) })

	function File:fill(room)
		--: is(room, memories.Bytes)
		return fill(self, room)
	end
	function File:read(n)
		--: is(n, Number)
		local room = memory.Bytes(n)
		local got, why = fill(self, room)
		if not got then return nil, why end
		return room:text(0, got)
	end
	--: is_function(File.read, { File, Number }, { Optional(String), Optional(String) })
	function File:seek(offset)
		--: is(offset, Number)
		local ok, why = move(self, offset)
		if ok then self.at = offset end
		return ok, why
	end
	--: is_function(File.seek, { File, Number }, { Optional(Boolean), Optional(String) })
	function File:size()
		local own, content = self.own, self.content
		if content then return #content end
		if not own then return nil, no_file("read", self) end
		local size, code = c.win_size(own)
		if not size then return nil, message("cannot read", self.path, code) end
		return size
	end
	--: is_function(File.size, { File }, { Optional(Number), Optional(String) })
	function File:bytes(from, count)
		--: is(from, Number); is(count, Number)
		local at, room = self.at, memory.Bytes(count)
		local ok, why = File.seek(self, from)
		local got = nil
		if ok then got, why = fill(self, room) end
		File.seek(self, at)
		if not got then return nil, why end
		return room:view(0, got)
	end
	--: is_function(File.bytes, { File, Number, Number }, { Optional(View), Optional(String) })
	-- What is only a text becomes a file as soon as somebody writes it or another process gets it, and stays one, so that both have the same.
	local function made(self)
		--: is(self, File)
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
	--: is_function(made, { File }, { Optional(win.win_file), Optional(String) })
	function File:write(bytes)
		--: is(bytes, View)
		local own, why = made(self)
		if not own then return nil, why end
		local ok, code = c.win_write(own, bytes)
		if not ok then return nil, message("cannot write", self.path, code) end
		self.at = self.at + bytes:size()
		return true
	end
	--: is_function(File.write, { File, View }, { Optional(Boolean), Optional(String) })
	function File:sync()
		local own = self.own
		if not own then return nil, no_file("sync", self) end
		local ok, code = c.win_sync(own)
		if not ok then return nil, message("cannot sync", self.path, code) end
		return true
	end
	--: is_function(File.sync, { File }, { Optional(Boolean), Optional(String) })
	function File:close()
		local own = self.own
		self.own, self.content = nil, nil
		if own then c.win_close(own) end
	end
	--: extends(File, on_disk.File)

	local function opened(own, p, content)
		--: is(own, Optional(win.win_file)); is(p, String); is(content, Optional(String))
		local self = setmetatable({ own = own, path = p, at = 0, content = content }, File)
		--: is(self.own, Optional(win.win_file)); is(self.content, Optional(String))
		handles.note(self, function(use)
			--: is(use, Function({ win.win_file }, {}))
			local own_file, why = made(self)
			if not own_file then return why end
			use(own_file)
			return nil
		end)
		return self
	end
	--: is_function(opened, { Optional(win.win_file), String, Optional(String) }, { File })

	local M = {}
	function M.open(p)
		--: is(p, String)
		local own, code = c.win_open(named(p), c.WIN_READ)
		if not own then return nil, message("cannot open", p, code) end
		return opened(own, p, nil), nil
	end
	--: is_function(M.open, { String }, { Optional(on_disk.File), Optional(String) })
	local function create(p)
		--: is(p, String)
		local own, code = c.win_open(named(p), c.WIN_CREATE)
		if not own then return nil, message("cannot create", p, code) end
		return opened(own, p, nil), nil
	end
	--: is_function(create, { String }, { Optional(File), Optional(String) })
	-- For this user alone, as folders of a user hand on who may read what's in them.
	function M.create(p)
		--: is(p, String)
		return create(p)
	end
	--: is_function(M.create, { String }, { Optional(on_disk.File), Optional(String) })
	function M.in_memory(name, bytes)
		--: is(name, String); is(bytes, String)
		return opened(nil, name, bytes), nil
	end
	--: is_function(M.in_memory, { String, String }, { Optional(on_disk.File), Optional(String) })

	local function rest_of(file)
		--: is(file, File)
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
	--: is_function(rest_of, { File }, { Optional(String), Optional(String) })
	function M.read_file(p)
		--: is(p, String)
		local own, code = c.win_open(named(p), c.WIN_READ)
		if not own then return nil, message("cannot open", p, code) end
		return rest_of(opened(own, p, nil))
	end
	--: is_function(M.read_file, { String }, { Optional(String), Optional(String) })

	-- What win_look says, from 0 on.
	local function look(p, follows)
		--: is(p, String); is(follows, Boolean)
		local room = memory.Doubles(c.WIN_ABOUT)
		local ok, code = c.win_look(named(p), follows and 1 or 0, room)
		if not ok then return nil, code end
		return room, nil
	end
	--: is_function(look, { String, Boolean }, { Optional(memories.Doubles), Optional(Number) })
	function M.stat(p)
		--: is(p, String)
		local about, code = look(p, true)
		if not about then return nil, message("cannot read file information of", p, code) end
		return { size = about:get(2), mtime = about:get(3), mtime_ns = about:get(4) }, nil
	end
	--: is_function(M.stat, { String }, { Optional(path.Stat), Optional(String) })
	local function status_from(p, about)
		--: is(p, String); is(about, memories.Doubles)
		local kind = about:get(0)
		local is_program = kind == c.WIN_FOLDER or kind == c.WIN_FILE and PROGRAMS[(p:match("%.(%w+)$") or ""):lower()] == true
		return { kind = kind == c.WIN_FILE and "file" or kind == c.WIN_FOLDER and "dir" or kind == c.WIN_LINK and "link" or "other",
			rights = 256 + (about:get(1) ~= 0 and 128 or 0) + (is_program and 64 or 0),
			-- The upper 16 bits of NTFS' 64 count how often the lower ones were given to another file, and all of them don't fit into a Number: they are in `born`. When it was made can be set by programs, and a new file gets it from one of the same name that is just gone.
			number = about:get(7) % 65536 * 2 ^ 32 + about:get(6), device = about:get(5), places = about:get(8), size = about:get(2), mtime = about:get(3), mtime_ns = about:get(4), ctime = about:get(9), ctime_ns = about:get(10),
			born = ("%.0f %.0f.%09.0f"):format(math.floor(about:get(7) / 65536), about:get(11), about:get(12)), is_hidden = about:get(14) ~= 0 or nil }
	end
	--: is_function(status_from, { String, memories.Doubles }, { Status })
	function M.status(p)
		--: is(p, String)
		local about, code = look(p, false)
		if not about then return nil, message("cannot read file information of", p, code) end
		return status_from(p, about), nil
	end
	--: is_function(M.status, { String }, { Optional(Status), Optional(String) })
	function M.hold(p, follows)
		--: is(p, String); is(follows, Boolean)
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
	--: is_function(M.hold, { String, Boolean }, { Optional(on_disk.Held), Optional(String) })
	-- NTFS can't.
	function M.exchange(p, _)
		--: is(p, String); is(_, String)
		return nil, "cannot rename " .. p .. ": Windows can't exchange two names"
	end
	--: is_function(M.exchange, { String, String }, { Optional(Boolean), Optional(String) })
	function M.is_encrypted(p)
		--: is(p, String)
		local about = look(p, true)
		if not about then return nil end
		return about:get(13) ~= 0
	end
	--: is_function(M.is_encrypted, { String }, { Optional(Boolean) })
	function M.kind(p)
		--: is(p, String)
		local about = look(p, true)
		return about and (about:get(0) == c.WIN_FOLDER and "dir" or "file") or nil
	end
	--: is_function(M.kind, { String }, { Optional(String) })
	function M.is_link(p)
		--: is(p, String)
		local about = look(p, false)
		return about ~= nil and about:get(0) == c.WIN_LINK
	end
	--: is_function(M.is_link, { String }, { Boolean })
	function M.is_free(p)
		--: is(p, String)
		local about, code = look(p, false)
		-- ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND
		return not about and (math.abs(code or 0) == 2 or math.abs(code or 0) == 3)
	end
	--: is_function(M.is_free, { String }, { Boolean })

	function M.list(p)
		--: is(p, String)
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
				out[#out + 1] = { name = name, kind = number == c.WIN_LINK and "link" or number == c.WIN_FOLDER and "dir" or "file" }
			end
		end
		c.win_list_close(list)
		table.sort(out, function(a, b) return a.name < b.name end)
		return out, nil
	end
	--: is_function(M.list, { String }, { Optional(List(Entry)), Optional(String) })

	function M.realpath(p)
		--: is(p, String)
		local real, code = text.take(function(room) return c.win_real_path(named(p), room) end)
		if not real then return nil, message("cannot resolve", p, code) end
		return real, nil
	end
	--: is_function(M.realpath, { String }, { Optional(String), Optional(String) })
	local function about(what)
		--: is(what, Number)
		return (text.take(function(room) return c.win_about(what, room) end))
	end
	--: is_function(about, { Number }, { Optional(String) })
	function M.cwd()
		local own = about(c.WIN_DIRECTORY)
		if not own then return nil, "cannot find the working directory" end
		return own, nil
	end
	--: is_function(M.cwd, {}, { Optional(String), Optional(String) })

	-- NTFS keeps its names in a log, so that they are there or not, and what renames here waits for it.
	function M.sync_dir() return true, nil end
	--: is_function(M.sync_dir, { String }, { Optional(Boolean), Optional(String) })

	local function done(what, p, ok, code)
		--: is(what, String); is(p, String); is(ok, Optional(Number)); is(code, Optional(Number))
		if ok then return true, nil end
		return nil, message(what, p, code)
	end
	--: is_function(done, { String, String, Optional(Number), Optional(Number) }, { Optional(Boolean), Optional(String) })

	-- is_own: whether p itself is for this user alone, if it has to be made
	local function make_dirs(p, is_own)
		--: is(p, String); is(is_own, Boolean)
		if M.kind(p) == "dir" then return true, nil end
		local up = path.dirname(p)
		if up ~= p then
			local ok, why = make_dirs(up, false)
			if not ok then return nil, why end
		end
		local ok, code = c.win_do(is_own and c.WIN_MAKE_OWN_FOLDER or c.WIN_MAKE_FOLDER, "", named(p))
		if not ok and M.kind(p) == "dir" then return true, nil end
		return done("cannot create directory", p, ok, code)
	end
	--: is_function(make_dirs, { String, Boolean }, { Optional(Boolean), Optional(String) })
	function M.make_private(p)
		--: is(p, String)
		return make_dirs(p, true)
	end
	--: is_function(M.make_private, { String }, { Optional(Boolean), Optional(String) })

	function M.rename(from, to)
		--: is(from, String); is(to, String)
		return done("cannot rename", from, c.win_do(c.WIN_RENAME, named(from), named(to)))
	end
	--: is_function(M.rename, { String, String }, { Optional(Boolean), Optional(String) })
	function M.rename_to_free(from, to)
		--: is(from, String); is(to, String)
		return done("cannot rename", from, c.win_do(c.WIN_RENAME_TO_FREE, named(from), named(to)))
	end
	--: is_function(M.rename_to_free, { String, String }, { Optional(Boolean), Optional(String) })
	function M.add_name(from, to)
		--: is(from, String); is(to, String)
		return done("cannot create", to, c.win_do(c.WIN_ADD_NAME, named(from), named(to)))
	end
	--: is_function(M.add_name, { String, String }, { Optional(Boolean), Optional(String) })

	function M.shown(p)
		--: is(p, String)
		return (text.take(function(room) return c.win_shown(named(p), room) end)) or p
	end
	--: is_function(M.shown, { String }, { String })
	function M.written(as)
		--: is(as, String)
		if as == "" or as:find("%z") then return nil end
		return (text.take(function(room) return c.win_written(as, room) end))
	end
	--: is_function(M.written, { String }, { Optional(String) })

	-- A link's text is Windows' own path there; here it's one of ours, or from the link's folder on.
	function M.make_link(leads_to, p)
		--: is(leads_to, String); is(p, String)
		if leads_to == "" or leads_to:find("%z") then return nil, "the target of the link is invalid" end
		return done("cannot create", p, c.win_do(c.WIN_LINK_TO, path.is_abs(leads_to) and M.shown(leads_to) or (leads_to:gsub("/", "\\")), named(p)))
	end
	--: is_function(M.make_link, { String, String }, { Optional(Boolean), Optional(String) })
	function M.read_link(p)
		--: is(p, String)
		local own, code = text.take(function(room) return c.win_read_link(named(p), room) end)
		if not own then return nil, message("cannot read the link", p, code) end
		if own:find("^%a:[\\/]") or own:find("^\\\\") then return M.written(own) or own, nil end
		return (own:gsub("\\", "/")), nil
	end
	--: is_function(M.read_link, { String }, { Optional(String), Optional(String) })

	function M.attributes(p)
		--: is(p, String)
		local list, code = c.win_open_note(named(p), "", c.WIN_READ)
		if not list then return nil, message("cannot read the extended attributes of", p, code) end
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
	--: is_function(M.attributes, { String }, { Optional(List(Attribute)), Optional(String) })
	function M.set_attribute(p, name, content)
		--: is(p, String); is(name, String); is(content, String)
		if name == "" or name:find("%z") then return nil, ("%q isn't a valid name"):format(name) end
		local own, code = c.win_open_note(named(p), name, c.WIN_CREATE)
		if not own then return nil, message("cannot set attribute " .. name .. " on", p, code) end
		local file = opened(own, p, nil)
		local ok, why = file:write(memory.view(content))
		file:close()
		return ok, why
	end
	--: is_function(M.set_attribute, { String, String, String }, { Optional(Boolean), Optional(String) })
	function M.remove_attribute(p, name)
		--: is(p, String); is(name, String)
		if name == "" or name:find("%z") then return true, nil end
		local ok, code = c.win_do(c.WIN_REMOVE_NOTE, name, named(p))
		-- ERROR_FILE_NOT_FOUND
		if not ok and code == -2 and look(p, false) then return true, nil end
		return done("cannot remove attribute " .. name .. " from", p, ok, code)
	end
	--: is_function(M.remove_attribute, { String, String }, { Optional(Boolean), Optional(String) })

	function M.set_rights(p, rights)
		--: is(p, String); is(rights, Number)
		return done("cannot change the permissions of", p, c.win_do(math.floor(rights / 128) % 2 == 1 and c.WIN_THAW or c.WIN_FREEZE, "", named(p)))
	end
	--: is_function(M.set_rights, { String, Number }, { Optional(Boolean), Optional(String) })
	function M.can_write(p)
		--: is(p, String)
		return c.win_can_write(named(p)) == 1
	end
	--: is_function(M.can_write, { String }, { Boolean })
	function M.make_dir(p)
		--: is(p, String)
		return done("cannot create directory", p, c.win_do(c.WIN_MAKE_FOLDER, "", named(p)))
	end
	--: is_function(M.make_dir, { String }, { Optional(Boolean), Optional(String) })
	function M.remove_dir(p)
		--: is(p, String)
		return done("cannot remove", p, c.win_do(c.WIN_REMOVE_FOLDER, "", named(p)))
	end
	--: is_function(M.remove_dir, { String }, { Optional(Boolean), Optional(String) })
	function M.remove(p)
		--: is(p, String)
		return done("cannot remove", p, c.win_do(c.WIN_REMOVE, "", named(p)))
	end
	--: is_function(M.remove, { String }, { Optional(Boolean), Optional(String) })

	function M.replace_file(p, bytes, may_be_lost)
		--: is(p, String); is(bytes, String); is(may_be_lost, Optional(Boolean))
		local ok, why = make_dirs(path.dirname(p), false)
		if not ok then return nil, why end
		local tmp = p .. ".tmp" .. c.win_process_id()
		-- One left by a process that had this id and died.
		c.win_do(c.WIN_REMOVE, "", named(tmp))
		local file, trouble = create(tmp)
		if not file then return nil, trouble end
		ok, why = file:write(memory.view(bytes))
		if ok and not may_be_lost then ok, why = file:sync() end
		file:close()
		if ok then ok, why = done("cannot replace", p, c.win_do(c.WIN_RENAME, named(tmp), named(p))) end
		if not ok then c.win_do(c.WIN_REMOVE, "", named(tmp)) end
		return ok, why
	end
	--: is_function(M.replace_file, { String, String, Optional(Boolean) }, { Optional(Boolean), Optional(String) })

	local function random(count)
		--: is(count, Number)
		local room = memory.Bytes(count)
		if not c.win_random(room) then error("no random bytes", 0) end
		return room:text(0, count)
	end
	--: is_function(random, { Number }, { String })

	local own = { open = M.open, create = M.create, in_memory = M.in_memory, read_file = M.read_file, replace_file = M.replace_file, stat = M.stat, status = M.status, kind = M.kind, is_link = M.is_link, is_free = M.is_free, list = M.list, realpath = M.realpath, cwd = M.cwd, sync_dir = M.sync_dir, make_private = M.make_private, rename = M.rename, rename_to_free = M.rename_to_free, is_encrypted = M.is_encrypted, exchange = M.exchange, hold = M.hold, add_name = M.add_name, make_link = M.make_link, read_link = M.read_link, attributes = M.attributes, set_attribute = M.set_attribute, remove_attribute = M.remove_attribute, can_write = M.can_write, set_rights = M.set_rights, make_dir = M.make_dir, remove_dir = M.remove_dir, remove = M.remove, shown = M.shown, written = M.written } --: is(own, on_disk.Files)
	return { on_disk = own, random = random, about = about }
end
