-- The files of this computer, as files.on_disk says, on Linux.
--
--   files(c, memory) -> the functions below; c: the C library (c.libc);
--     memory: bind.memory
local libc = require("c.libc")
local memories = require("bind.memory")
local on_disk = require("files.on_disk")
local opened = require("linux.opened")
local path = require("path")

-- What is read at once from a file whose size isn't known.
local CHUNK = 65536

--: local View = memories.View
--: local Descriptor = libc.Descriptor
--: local Stat = path.Stat
--: local Entry = path.Entry
--: local Attribute = on_disk.Attribute
--: local Status = on_disk.Status
--: local Held = on_disk.Held

-- What C is given for p. No file has a zero byte in its name, but a
-- configuration file or a theme can name one that does: that is given as a
-- name below a file, where nothing is.
local function named(p)
	--: is(p, String)
	return p:find("\0", 1, true) and "/dev/null/none" or p
end

return function(c, memory)
	--: is(c, libc.Library)
	--: is(memory, memories.Memory)
	local M = {}

	-- reason: what C put in errno, or nil if it gave none.
	local function message(what, p, reason)
		--: is(what, String)
		--: is(p, String)
		--: is(reason, Optional(Number))
		return what .. " " .. p .. ": " .. (reason and c.strerror(reason) or "unknown error")
	end

	local File = {}
	File.__index = File

	-- Reads bytes into room, as many as fit unless the file ends before.
	-- Returns how many, or nil and why.
	function File:fill(room)
		--: is(room, memories.Bytes)
		local fd = self.fd
		if not fd then return nil, "cannot read " .. self.path .. ": it is closed" end
		local got = 0
		while got < room:size() do
			local n, reason = c.read(fd, room:part(got, room:size() - got))
			if n == 0 then break end
			if n then
				got = got + n
			elseif reason ~= c.EINTR then
				return nil, message("cannot read", self.path, reason)
			end
		end
		return got
	end

	-- At most n bytes, "" at the end.
	function File:read(n)
		local room = memory.Bytes(n)
		local got, err = self:fill(room)
		if not got then return nil, err end
		return room:text(0, got)
	end

	function File:seek(offset)
		local fd = self.fd
		if not fd then return nil, "cannot seek in " .. self.path .. ": it is closed" end
		local at, reason = c.lseek(fd, offset, c.SEEK_SET)
		if not at then return nil, message("cannot seek in", self.path, reason) end
		return true
	end

	-- Bytes of the whole file. Reading goes on at its start.
	function File:size()
		local fd = self.fd
		if not fd then return nil, "cannot read " .. self.path .. ": it is closed" end
		local size, reason = c.lseek(fd, 0, c.SEEK_END)
		if not size then return nil, message("cannot seek in", self.path, reason) end
		c.lseek(fd, 0, c.SEEK_SET)
		return size
	end

	-- Bytes [from, from + count), fewer at the end of the file. No String is
	-- made of them, and reading on isn't affected.
	function File:bytes(from, count)
		local fd = self.fd
		if not fd then return nil, "cannot read " .. self.path .. ": it is closed" end
		local room, got = memory.Bytes(count), 0
		while got < count do
			local n, reason = c.pread(fd, room:part(got, count - got), from + got)
			if n == 0 then break end
			if n then
				got = got + n
			elseif reason ~= c.EINTR then
				return nil, message("cannot read", self.path, reason)
			end
		end
		return room:view(0, got)
	end
	--: is_function(File.bytes, { File, Number, Number }, { Optional(View), Optional(String) })

	function File:close()
		local fd = self.fd
		if fd then c.close(fd) end
		self.fd = nil
	end

	local function opened_as(fd, p)
		--: is(fd, Descriptor)
		--: is(p, String)
		local file = setmetatable({ fd = fd, path = p }, File)
		opened.note(file, fd)
		return file
	end
	--: is_function(opened_as, { Descriptor, String }, { File })

	function M.open(p)
		--: is(p, String)
		-- O_NONBLOCK: a pipe with nobody at its other end would be waited for. Files don't mind.
		local fd, reason = c.open(named(p), c.O_RDONLY + c.O_CLOEXEC + c.O_NONBLOCK)
		if not fd then return nil, message("cannot open", p, reason) end
		return opened_as(fd, p)
	end

	function M.read_file(p)
		local f, err = M.open(p)
		if not f then return nil, err end
		-- What it says about its size is enough for a file on a disk; pipes and what /proc has say nothing or 0. Parts of a long one would be in memory twice.
		local size = f:size() or 0
		local parts = {}
		local most = math.max(CHUNK, size + 1)
		local chunk, why = f:read(most)
		while chunk and #chunk == most do
			parts[#parts + 1] = chunk
			most = CHUNK
			chunk, why = f:read(most)
		end
		f:close()
		if not chunk then return nil, why end
		if #parts == 0 then return chunk end
		parts[#parts + 1] = chunk
		return table.concat(parts)
	end

	-- Of what p links to.
	function M.stat(p)
		--: is(p, String)
		local st = c.new.stat(1)
		local ok, reason = c.stat(named(p), st)
		if not ok then return nil, message("cannot read file information of", p, reason) end
		return { size = st:get_st_size(0), mtime = st:get_st_mtime(0), mtime_ns = st:get_st_mtim_tv_nsec(0) }
	end
	--: is_function(M.stat, { String }, { Optional(Stat), Optional(String) })

	-- p itself, until it's closed, whatever has its name by then: held.path leads to this very thing. In a directory that is held, held.path .. "/NAME" is what has that name
	-- there. held.status(): as it is now, as M.status. follows: what a link leads to is held, and not the link.
	function M.hold(p, follows)
		--: is(p, String)
		--: is(follows, Boolean)
		local fd, reason = c.open(named(p), c.O_RDONLY + c.O_PATH + c.O_CLOEXEC + (follows and 0 or c.O_NOFOLLOW))
		if not fd then return nil, message("cannot find", p, reason) end
		local own = fd
		return { path = ("/proc/self/fd/%d"):format(own:get_number()), status = function()
			local st = c.new.statx(1)
			local ok, why = c.statx(own, "", c.AT_EMPTY_PATH, c.STATX_BASIC_STATS + c.STATX_BTIME, st)
			if not ok then return nil, message("cannot read file information of", p, why) end
			local mode, says_born = st:get_stx_mode(0), st:get_stx_mask(0) / c.STATX_BTIME % 2 >= 1
			local kind = mode - mode % 4096
			return { kind = kind == c.S_IFREG and "file" or kind == c.S_IFDIR and "dir" or kind == c.S_IFLNK and "link" or "other", rights = mode % 512, is_sticky = math.floor(mode / 512) % 2 == 1 or nil, number = st:get_stx_ino(0),
				device = st:get_stx_dev_major(0) * 2 ^ 32 + st:get_stx_dev_minor(0), places = st:get_stx_nlink(0), size = st:get_stx_size(0), mtime = st:get_stx_mtime_tv_sec(0), mtime_ns = st:get_stx_mtime_tv_nsec(0),
				ctime = st:get_stx_ctime_tv_sec(0), ctime_ns = st:get_stx_ctime_tv_nsec(0), born = says_born and ("%.0f.%09.0f"):format(st:get_stx_btime_tv_sec(0), st:get_stx_btime_tv_nsec(0)) or "" }
		end, close = function() c.close(own) end }
	end
	--: is_function(M.hold, { String, Boolean }, { Optional(Held), Optional(String) })

	-- Of p itself, even if it's a link. kind: "dir", "file", "link" or "other". rights: the lowest 9 bits of its mode. number: no two files of one
	-- file system, which is `device`, have the same at one time, but the next one can get it as soon as one is gone. born: when it was made, which no change of it changes, or "" if the
	-- file system doesn't say. places: how many names it has. ctime: when anything about it was changed, which nobody can set.
	function M.status(p)
		--: is(p, String)
		local held, why = M.hold(p, false)
		if not held then return nil, why end
		local status, trouble = held.status()
		held.close()
		return status, trouble
	end
	--: is_function(M.status, { String }, { Optional(Status), Optional(String) })

	-- Of the file system that p itself is on: 32 bits that the file system derives from its own identifier (statvfs gives no more with every C library), and on file systems with
	-- subvolumes (btrfs, bcachefs) the number of the subvolume, as each has inode numbers of its own. Neither changes when the computer starts anew, as device numbers do on btrfs.
	function M.volume(p)
		--: is(p, String)
		local fd = c.open(named(p), c.O_RDONLY + c.O_PATH + c.O_CLOEXEC + c.O_NOFOLLOW)
		if not fd then return nil end
		local st, about = c.new.statx(1), c.new.statvfs(1)
		local ok = c.statx(fd, "", c.AT_EMPTY_PATH, c.STATX_BASIC_STATS, st)
		local is_known = ok and c.statvfs(("/proc/self/fd/%d"):format(fd:get_number()), about)
		c.close(fd)
		if not ok or not is_known then return nil end
		local says_subvolume = st:get_stx_mask(0) / c.STATX_SUBVOL % 2 >= 1
		-- The upper half only repeats the sign of the lower.
		local low = about:get_f_fsid(0)
		return ("%.0f.%.0f"):format(low, says_subvolume and st:get_stx_subvol(0) or 0)
	end
	--: is_function(M.volume, { String }, { Optional(String) })

	-- Whether the file system that p is on is only in memory (statfs(2): TMPFS_MAGIC, RAMFS_MAGIC), so that all of it is gone when the computer starts anew. nil: it can't be looked at.
	function M.is_in_memory(p)
		--: is(p, String)
		local about = c.new.statvfs(1)
		if not c.statvfs(named(p), about) then return nil end
		local kind = about:get_f_type(0)
		return kind == 0x01021994 or kind == 0x858458f6
	end
	--: is_function(M.is_in_memory, { String }, { Optional(Boolean) })

	-- That nothing has this path: not that it can't be looked at.
	function M.is_free(p)
		--: is(p, String)
		local ok, reason = c.lstat(named(p), c.new.stat(1))
		return not ok and reason == c.ENOENT
	end

	-- Whether its file system encrypts it by itself, with a key of its own (fscrypt), apart from what the whole disk is. nil: nobody knows.
	function M.is_encrypted(p)
		--: is(p, String)
		local file, st = M.open(p), c.new.statx(1)
		local fd = file and file.fd
		if not file or not fd then return nil end
		local ok = c.statx(fd, "", c.AT_EMPTY_PATH, c.STATX_BASIC_STATS, st)
		file:close()
		if not ok then return nil end
		-- One that can't encrypt says nothing about it.
		return st:get_stx_attributes(0) / c.STATX_ATTR_ENCRYPTED % 2 >= 1
	end
	--: is_function(M.is_encrypted, { String }, { Optional(Boolean) })

	-- "dir", "file" (anything else that exists) or nil, following links.
	function M.kind(p)
		--: is(p, String)
		local dir = c.opendir(named(p))
		if dir then
			c.closedir(dir)
			return "dir"
		end
		return c.access(named(p), c.F_OK) and "file" or nil
	end

	function M.is_link(p)
		--: is(p, String)
		return c.readlink(named(p), memory.Bytes(1)) ~= nil
	end

	-- What a directory holds, sorted by name.
	function M.list(p)
		--: is(p, String)
		local dir, reason = c.opendir(named(p))
		if not dir then return nil, message("cannot list", p, reason) end
		local out = {}
		--: is(out, List(Entry))
		local e = c.readdir(dir)
		while e do
			local name, type_ = e:get_d_name(0), e:get_d_type(0)
			if name ~= "." and name ~= ".." then
				local kind
				if type_ == c.DT_DIR then
					kind = "dir"
				elseif type_ == c.DT_REG then
					kind = "file"
				elseif type_ == c.DT_LNK then
					kind = "link"
				else -- a file system that doesn't say
					local full = path.join(p, name)
					kind = M.is_link(full) and "link" or M.kind(full) or "file"
				end
				out[#out + 1] = { name = name, kind = kind }
			end
			e = c.readdir(dir)
		end
		c.closedir(dir)
		table.sort(out, function(a, b) return a.name < b.name end)
		return out
	end

	-- What a directory holds, with the size of each file, read as it's asked for and not sorted: for going through very many (files.on_disk's list_sized).
	-- One call of the kernel gives all names that fit into NAMES bytes, with what kind each is, so only a file is asked about by itself, and by its name in the open
	-- directory, not by a path from the root. The memory for the names is used again by the next directory that is opened after this one is closed.
	local NAMES = 65536
	local spare, sized_st = {}, c.new.statx(1) --: is(spare, List(memories.Bytes))
	function M.list_sized(p)
		--: is(p, String)
		local fd, reason = c.open(named(p), c.O_RDONLY + c.O_DIRECTORY + c.O_CLOEXEC + c.O_NOFOLLOW)
		if not fd then return nil, message("cannot list", p, reason) end
		local st = sized_st
		local ok, why = c.statx(fd, "", c.AT_EMPTY_PATH, c.STATX_BASIC_STATS, st)
		if not ok then
			c.close(fd)
			return nil, message("cannot read file information of", p, why)
		end
		local room = table.remove(spare) or memory.Bytes(NAMES)
		-- at, filled: where the next record begins in `room`, and how much of it the kernel wrote. is_over: nothing more is read.
		local at, filled, is_over = 0, 0, false
		local function close()
			if is_over then return end
			is_over = true
			c.close(fd)
			spare[#spare + 1] = room
		end
		local function next()
			while not is_over do
				if at >= filled then
					-- 0: the end. nil: it can't be read, or no longer.
					local count = c.posix_getdents(fd, room, 0)
					if not count or count <= 0 then return nil, false, 0 end
					at, filled = 0, count
				end
				-- A record, as the kernel writes it (struct linux_dirent64, man2/getdents.2:179-185; musl's struct dirent, arch/generic/bits/dirent.h): the inode's number and
				-- an offset, 8 bytes each; d_reclen, how long the record is, 2 bytes; d_type, 1 byte; then the name, which ends with a zero. What follows that zero
				-- up to d_reclen isn't written (linux 7.3.5, fs/readdir.c:352-376), so the name's end is looked for from its beginning.
				local from = at
				local length = room:get(from + 16) + 256 * room:get(from + 17)
				if length < 20 or from + length > filled then return nil, false, 0 end
				at = from + length
				local kind, to = room:get(from + 18), from + 19
				while to < at and room:get(to) ~= 0 do to = to + 1 end
				local count = to - from - 19
				-- "." and "..".
				if count == 1 and room:get(from + 19) == 46 or count == 2 and room:get(from + 19) == 46 and room:get(from + 20) == 46 then continue end
				if kind == c.DT_DIR then return room:text(from + 19, count), true, 0 end
				-- A file system that doesn't say what kind something is (DT_UNKNOWN, man2/getdents.2:132-152) is asked as for a file. A link is asked about itself.
				if kind ~= c.DT_REG and kind ~= c.DT_UNKNOWN then return room:text(from + 19, count), false, 0 end
				local name = room:text(from + 19, count)
				-- It fails for one that was removed in the meantime, which is then left out.
				if c.statx(fd, name, c.AT_EMPTY_PATH + c.AT_SYMLINK_NOFOLLOW, c.STATX_BASIC_STATS, st) then
					local mode = st:get_stx_mode(0)
					local is = mode - mode % 4096
					if is == c.S_IFDIR then return name, true, 0 end
					return name, false, is == c.S_IFREG and st:get_stx_size(0) or 0
				end
			end
			return nil, false, 0
		end
		--: is_function(next, {}, { Optional(String), Boolean, Number })
		return { device = st:get_stx_dev_major(0) * 2 ^ 32 + st:get_stx_dev_minor(0), next = next, close = close }
	end
	--: is_function(M.list_sized, { String }, { Optional(on_disk.Sized), Optional(String) })

	function M.realpath(p)
		--: is(p, String)
		local real, reason = c.realpath(named(p), memory.Bytes(c.PATH_MAX))
		if not real then return nil, message("cannot resolve", p, reason) end
		return real
	end

	-- The working directory.
	function M.cwd()
		local dir, reason = c.getcwd(memory.Bytes(c.PATH_MAX))
		if not dir then return nil, message("cannot find", "the working directory", reason) end
		return dir
	end

	-- Waits until the disk has what was written to fd. EINTR: a signal came first.
	local function sync(fd)
		--: is(fd, Descriptor)
		while true do
			local ok, reason = c.fsync(fd)
			if ok or reason ~= c.EINTR then return ok, reason end
		end
	end
	--: is_function(sync, { Descriptor }, { Optional(Boolean), Optional(Number) })

	-- Waits until the disk has the names in a directory, which is stored apart from the files.
	local function sync_dir(p)
		--: is(p, String)
		local fd, reason = c.open(p, c.O_RDONLY + c.O_DIRECTORY + c.O_CLOEXEC)
		if not fd then return nil, message("cannot sync directory", p, reason) end
		local ok, why = sync(fd)
		c.close(fd)
		-- EINVAL: a file system that can't do this for directories (fsync(2)).
		if ok or why == c.EINVAL then return true end
		return nil, message("cannot sync directory", p, why)
	end
	--: is_function(sync_dir, { String }, { Optional(Boolean), Optional(String) })

	-- mode: of p itself, if it has to be made; nil: as usual
	local function make_dirs(p, mode)
		--: is(p, String)
		--: is(mode, Optional(Number))
		if M.kind(p) == "dir" then return true end
		local up = path.dirname(p)
		if up ~= p then
			local ok, err = make_dirs(up, nil)
			if not ok then return nil, err end
		end
		local ok, reason = c.mkdir(p, mode or 511) -- 0777, less the umask
		if ok then return sync_dir(up) end
		if M.kind(p) == "dir" then return true end
		return nil, message("cannot create directory", p, reason)
	end
	--: is_function(make_dirs, { String, Optional(Number) }, { Optional(Boolean), Optional(String) })

	local function write_all(fd, bytes)
		--: is(fd, Descriptor)
		--: is(bytes, View)
		local sent = 0
		while sent < bytes:size() do
			local n, reason = c.write(fd, bytes:view(sent, bytes:size() - sent))
			if n then
				sent = sent + n
			elseif reason ~= c.EINTR then
				return false, reason
			end
		end
		return true
	end

	-- A file that only is in memory, with these bytes. name: for what goes wrong.
	function M.in_memory(name, bytes)
		--: is(name, String)
		--: is(bytes, String)
		local fd, reason = c.memfd_create(name, c.MFD_CLOEXEC)
		if not fd then return nil, message("cannot create", name, reason) end
		local ok, why = write_all(fd, memory.view(bytes))
		if ok then return opened_as(fd, name) end
		c.close(fd)
		return nil, message("cannot write", name, why)
	end
	--: is_function(M.in_memory, { String, String }, { Optional(File), Optional(String) })

	M.sync_dir = sync_dir

	-- Makes a directory that only this user can look into, unless it's there. It survives a power cut when this returns true.
	function M.make_private(p)
		--: is(p, String)
		return make_dirs(p, 448) -- 0700
	end
	--: is_function(M.make_private, { String }, { Optional(Boolean), Optional(String) })

	-- A new file, to be written, which only this user can read. There must be none with this name.
	function M.create(p)
		--: is(p, String)
		local fd, reason = c.open_O_CREAT(named(p), c.O_WRONLY + c.O_CREAT + c.O_EXCL + c.O_CLOEXEC, 384) -- 0600
		if not fd then return nil, message("cannot create", p, reason) end
		return opened_as(fd, p)
	end
	--: is_function(M.create, { String }, { Optional(File), Optional(String) })

	-- Where reading and writing goes on.
	function File:write(bytes)
		--: is(bytes, View)
		local fd = self.fd
		if not fd then return nil, "cannot write " .. self.path .. ": it is closed" end
		local ok, reason = write_all(fd, bytes)
		if ok then return true end
		return nil, message("cannot write", self.path, reason)
	end
	--: is_function(File.write, { File, View }, { Optional(Boolean), Optional(String) })

	-- Waits until the disk has all of it. Its name is stored apart: sync_dir.
	function File:sync()
		local fd = self.fd
		if not fd then return nil, "cannot sync " .. self.path .. ": it is closed" end
		local ok, reason = sync(fd)
		if ok then return true end
		return nil, message("cannot sync", self.path, reason)
	end
	--: is_function(File.sync, { File }, { Optional(Boolean), Optional(String) })

	-- What has the new name already is gone then.
	function M.rename(from, to)
		--: is(from, String); is(to, String)
		local ok, reason = c.rename(named(from), named(to))
		if ok then return true end
		return nil, message("cannot rename", from, reason)
	end
	--: is_function(M.rename, { String, String }, { Optional(Boolean), Optional(String) })

	local function last_of(p)
		--: is(p, String)
		return named(p):match("([^/]*)/*$") or ""
	end
	-- Fails if there is something with the new name. Some file systems, such as NFS, can't do that in one step: there it's looked for before.
	function M.rename_to_free(from, to)
		--: is(from, String); is(to, String)
		local from_dir, reason = c.open(path.dirname(named(from)), c.O_RDONLY + c.O_DIRECTORY + c.O_CLOEXEC)
		if not from_dir then return nil, message("cannot rename", from, reason) end
		local to_dir, why = c.open(path.dirname(named(to)), c.O_RDONLY + c.O_DIRECTORY + c.O_CLOEXEC)
		if not to_dir then
			c.close(from_dir)
			return nil, message("cannot rename to", to, why)
		end
		local ok, cause = c.renameat2(from_dir, last_of(from), to_dir, last_of(to), c.RENAME_NOREPLACE)
		c.close(from_dir)
		c.close(to_dir)
		if ok then return true end
		if cause == c.EXDEV then return nil, on_disk.ELSEWHERE end
		if cause == c.EINVAL then
			if M.status(to) then return nil, message("cannot create", to, c.EEXIST) end
			return M.rename(from, to)
		end
		return nil, message(cause == c.EEXIST and "cannot create" or "cannot rename", cause == c.EEXIST and to or from, cause)
	end
	--: is_function(M.rename_to_free, { String, String }, { Optional(Boolean), Optional(String) })

	-- Each gets the other's name, in one step. Fails if one of them isn't there, and where the file system can't do that, such as NFS.
	function M.exchange(p, other)
		--: is(p, String); is(other, String)
		local dir, reason = c.open(path.dirname(named(p)), c.O_RDONLY + c.O_DIRECTORY + c.O_CLOEXEC)
		if not dir then return nil, message("cannot rename", p, reason) end
		local other_dir, why = c.open(path.dirname(named(other)), c.O_RDONLY + c.O_DIRECTORY + c.O_CLOEXEC)
		if not other_dir then
			c.close(dir)
			return nil, message("cannot rename", other, why)
		end
		local ok, cause = c.renameat2(dir, last_of(p), other_dir, last_of(other), c.RENAME_EXCHANGE)
		c.close(dir)
		c.close(other_dir)
		if ok then return true end
		return nil, message("cannot rename", p, cause)
	end
	--: is_function(M.exchange, { String, String }, { Optional(Boolean), Optional(String) })

	-- Where a link leads, as it's written.
	function M.read_link(p)
		--: is(p, String)
		local room = memory.Bytes(c.PATH_MAX)
		local count, reason = c.readlink(named(p), room)
		if not count then return nil, message("cannot read the link", p, reason) end
		return room:text(0, count)
	end
	--: is_function(M.read_link, { String }, { Optional(String), Optional(String) })

	-- leads_to: as it's to be written. Fails if there is something called p.
	function M.make_link(leads_to, p)
		--: is(leads_to, String); is(p, String)
		if leads_to == "" or leads_to:find("%z") then return nil, "the target of the link is invalid" end
		local ok, reason = c.symlink(leads_to, named(p))
		if ok then return true end
		return nil, message("cannot create", p, reason)
	end
	--: is_function(M.make_link, { String, String }, { Optional(Boolean), Optional(String) })

	-- A second name for a file. Unlike rename, it fails if there is something called that. So do file systems without second names, such as FAT.
	function M.add_name(from, to)
		--: is(from, String); is(to, String)
		local ok, reason = c.link(named(from), named(to))
		if ok then return true end
		return nil, message("cannot create", to, reason)
	end
	--: is_function(M.add_name, { String, String }, { Optional(Boolean), Optional(String) })

	-- XATTR_SIZE_MAX and XATTR_LIST_MAX of linux/limits.h
	local MOST_KNOWN = 65536
	-- What programs have written about p, with their names without the "user." that all of them have: extended attributes, xattr(7). None where the file
	-- system doesn't have them. Those that go in between are left out.
	function M.attributes(p)
		--: is(p, String)
		local room, found = memory.Bytes(MOST_KNOWN), {}
		--: is(found, List(Attribute))
		local size, reason = c.listxattr(named(p), room)
		if not size then
			if reason == c.EOPNOTSUPP then return found end
			return nil, message("cannot read the extended attributes of", p, reason)
		end
		for full in room:text(0, size):gmatch("[^%z]+") do
			local name = full:match("^user%.(.+)$")
			if name then
				local count, why = c.getxattr(named(p), full, room)
				if count then found[#found + 1] = { name = name, text = room:text(0, count) } elseif why ~= c.ENODATA then return nil, message("cannot read the extended attributes of", p, why) end
			end
		end
		return found
	end
	--: is_function(M.attributes, { String }, { Optional(List(Attribute)), Optional(String) })

	function M.set_attribute(p, name, text)
		--: is(p, String); is(name, String); is(text, String)
		if name == "" or name:find("%z") then return nil, ("%q isn't a valid name"):format(name) end
		local ok, reason = c.setxattr(named(p), "user." .. name, memory.view(text), 0)
		if ok then return true end
		return nil, message("cannot set attribute " .. name .. " on", p, reason)
	end
	--: is_function(M.set_attribute, { String, String, String }, { Optional(Boolean), Optional(String) })

	-- true, too, if there is none.
	function M.remove_attribute(p, name)
		--: is(p, String); is(name, String)
		if name == "" or name:find("%z") then return true end
		local ok, reason = c.removexattr(named(p), "user." .. name)
		if ok or reason == c.ENODATA then return true end
		return nil, message("cannot remove attribute " .. name .. " from", p, reason)
	end
	--: is_function(M.remove_attribute, { String, String }, { Optional(Boolean), Optional(String) })

	-- rights: as status has them
	function M.can_write(p)
		--: is(p, String)
		return (c.access(named(p), c.W_OK))
	end
	--: is_function(M.can_write, { String }, { Boolean })
	function M.set_rights(p, rights)
		--: is(p, String); is(rights, Number)
		local ok, reason = c.chmod(named(p), rights)
		if ok then return true end
		return nil, message("cannot change the permissions of", p, reason)
	end
	--: is_function(M.set_rights, { String, Number }, { Optional(Boolean), Optional(String) })

	-- Only where all that is written goes to the disk at once later: sync_file_system.
	function M.make_unsynced_dir(p)
		--: is(p, String)
		local ok, reason = c.mkdir(named(p), 511) -- 0777, less the umask
		if ok then return true end
		return nil, message("cannot create directory", p, reason)
	end
	--: is_function(M.make_unsynced_dir, { String }, { Optional(Boolean), Optional(String) })
	function M.make_unsynced_link(leads_to, p)
		--: is(leads_to, String); is(p, String)
		local ok, reason = c.symlink(leads_to, named(p))
		if ok then return true end
		return nil, message("cannot create the link", p, reason)
	end
	--: is_function(M.make_unsynced_link, { String, String }, { Optional(Boolean), Optional(String) })
	-- Waits until everything that was written so far to the file system of p is on the disk.
	function M.sync_file_system(p)
		--: is(p, String)
		local fd, reason = c.open(named(p), c.O_RDONLY + c.O_CLOEXEC)
		if not fd then return nil, message("cannot sync", p, reason) end
		local ok, why = c.syncfs(fd)
		c.close(fd)
		if ok then return true end
		return nil, message("cannot sync", p, why)
	end
	--: is_function(M.sync_file_system, { String }, { Optional(Boolean), Optional(String) })

	-- When it was last changed.
	function M.set_changed(p, seconds, ns)
		--: is(p, String); is(seconds, Number); is(ns, Number)
		local fd, reason = c.open(named(p), c.O_RDONLY + c.O_CLOEXEC)
		if not fd then return nil, message("cannot change the time of", p, reason) end
		local times = c.new.timespec(2)
		times:set_tv_nsec(0, c.UTIME_OMIT)
		times:set_tv_sec(1, seconds)
		times:set_tv_nsec(1, ns)
		local ok, why = c.futimens(fd, times)
		c.close(fd)
		if ok then return true end
		return nil, message("cannot change the time of", p, why)
	end
	--: is_function(M.set_changed, { String, Number, Number }, { Optional(Boolean), Optional(String) })

	-- One directory, in one that is there. It fails if there is something called that.
	function M.make_dir(p)
		--: is(p, String)
		local ok, reason = c.mkdir(named(p), 511) -- 0777, less the umask
		if not ok then return nil, message("cannot create directory", p, reason) end
		return sync_dir(path.dirname(p))
	end
	--: is_function(M.make_dir, { String }, { Optional(Boolean), Optional(String) })

	-- Fails if something is in it.
	function M.remove_dir(p)
		--: is(p, String)
		local ok, reason = c.rmdir(named(p))
		if ok then return true end
		return nil, message("cannot remove", p, reason)
	end
	--: is_function(M.remove_dir, { String }, { Optional(Boolean), Optional(String) })

	function M.remove(p)
		--: is(p, String)
		local ok, reason = c.unlink(named(p))
		if ok then return true end
		return nil, message("cannot remove", p, reason)
	end
	--: is_function(M.remove, { String }, { Optional(Boolean), Optional(String) })

	-- Writes p in one step, making its directory. A reader sees the old contents or the new, and so does who starts the
	-- computer after a power cut, unless it may be lost then. When it returns true, those are the new ones.
	function M.replace_file(p, bytes, may_be_lost)
		--: is(p, String); is(may_be_lost, Optional(Boolean))
		local ok, err = make_dirs(path.dirname(p), nil)
		if not ok then return nil, err end
		local tmp = p .. ".tmp" .. c.getpid()
		-- One left by a process that had this id and died.
		c.unlink(tmp)
		local fd, reason = c.open_O_CREAT(tmp, c.O_WRONLY + c.O_CREAT + c.O_EXCL + c.O_CLOEXEC, 420) -- 0644
		if not fd then return nil, message("cannot create", tmp, reason) end
		local written, why = write_all(fd, memory.view(bytes))
		if written and not may_be_lost then
			-- Else some file systems store the new name before the bytes, and a power cut leaves an empty file.
			local kept, cause = sync(fd)
			written, why = kept == true, cause
		end
		c.close(fd)
		if not written then
			c.unlink(tmp)
			return nil, message("cannot write", tmp, why)
		end
		local renamed, cause = c.rename(tmp, p)
		if not renamed then
			c.unlink(tmp)
			return nil, message("cannot replace", p, cause)
		end
		if may_be_lost then return true end
		return sync_dir(path.dirname(p))
	end

	-- Bytes that nobody can guess (random.4).
	function M.random(count)
		--: is(count, Number)
		local source, why = M.open("/dev/urandom")
		if not source then error(why or "no random bytes", 0) end
		local bytes, reason = source:read(count)
		source:close()
		if not bytes or #bytes < count then error(reason or "too few random bytes", 0) end
		return bytes
	end
	--: is_function(M.random, { Number }, { String })

	function M.shown(p) return p end
	--: is_function(M.shown, { String }, { String })

	function M.written(text)
		--: is(text, String)
		if text == "" then return nil end
		if path.is_abs(text) then return path.normalize(text) end
		local from = M.cwd()
		return from and path.normalize(path.join(from, text)) or nil
	end
	--: is_function(M.written, { String }, { Optional(String) })

	--: extends(File, on_disk.File)
	-- These, as files.on_disk has them.
	function M.on_disk()
		return { volume = M.volume, is_in_memory = M.is_in_memory, open = M.open, create = M.create, in_memory = M.in_memory, read_file = M.read_file, replace_file = M.replace_file, stat = M.stat, status = M.status, kind = M.kind, is_link = M.is_link, is_free = M.is_free, list = M.list, list_sized = M.list_sized, realpath = M.realpath, cwd = M.cwd, sync_dir = M.sync_dir, make_private = M.make_private, rename = M.rename, rename_to_free = M.rename_to_free, is_encrypted = M.is_encrypted, exchange = M.exchange, hold = M.hold, add_name = M.add_name, make_link = M.make_link, read_link = M.read_link, attributes = M.attributes, set_attribute = M.set_attribute, remove_attribute = M.remove_attribute, can_write = M.can_write, set_rights = M.set_rights, make_dir = M.make_dir, make_unsynced_dir = M.make_unsynced_dir, make_unsynced_link = M.make_unsynced_link, sync_file_system = M.sync_file_system, set_changed = M.set_changed, remove_dir = M.remove_dir, remove = M.remove, shown = M.shown, written = M.written }
	end
	--: is_function(M.on_disk, {}, { on_disk.Files })

	return M
end
