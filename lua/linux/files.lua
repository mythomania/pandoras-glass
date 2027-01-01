-- The files of this computer, as files.file_system says, on Linux.
--
--   files(c, memory) -> the functions below; c: the C library (c.libc);
--     memory: bind.memory
local libc = require("c.libc")
local memories = require("bind.memory")
local file_system = require("files.file_system")
local file_descriptors = require("linux.file_descriptors")
local path = require("path")

-- What is read at once from a file whose size isn't known.
local CHUNK = 65536

--: local View = memories.View
--: local Descriptor = libc.Descriptor
--: local Stat = path.Stat
--: local Entry = path.DirectoryEntry
--: local Attribute = file_system.ExtendedAttribute
--: local Status = file_system.FileStatus
--: local Held = file_system.ItemHandle

-- What C is given for p. No file has a zero byte in its name, but a
-- configuration file or a theme can name one that does: that is given as a
-- name below a file, where nothing is.
local function named(p)
	--: is(p, String)
	--: returns(String)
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
		--: returns(String)
		return what .. " " .. p .. ": " .. (reason and c.strerror(reason) or "unknown error")
	end

	local File = {}
	File.__index = File

	-- Reads bytes into room, as many as fit unless the file ends before.
	-- Returns how many, or nil and why.
	function File:read_into(room)
		--: is(room, memories.Bytes)
		--: returns(Optional(Number), Optional(String))
		local fd = self.fd
		if not fd then return nil, "cannot read " .. self.path .. ": it is closed" end
		local got = 0
		while got < room:size() do
			local n, reason = c.read(fd, room:subarray(got, room:size() - got))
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
		local got, err = self:read_into(room)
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

	function File:size()
		--: returns(Optional(Number), Optional(String))
		local fd = self.fd
		if not fd then return nil, "cannot read " .. self.path .. ": it is closed" end
		local position, reason = c.lseek(fd, 0, c.SEEK_CUR)
		if not position then return nil, message("cannot seek in", self.path, reason) end
		local size, end_reason = c.lseek(fd, 0, c.SEEK_END)
		if not size then return nil, message("cannot seek in", self.path, end_reason) end
		local is_restored, restore_reason = c.lseek(fd, position, c.SEEK_SET)
		if not is_restored then return nil, message("cannot seek in", self.path, restore_reason) end
		return size
	end

	-- Bytes [from, from + count), fewer at the end of the file. No String is
	-- made of them, and reading on isn't affected.
	function File:read_at(from, count)
		--: is(from, Number); is(count, Number)
		--: returns(Optional(View), Optional(String))
		local fd = self.fd
		if not fd then return nil, "cannot read " .. self.path .. ": it is closed" end
		local room, got = memory.Bytes(count), 0
		while got < count do
			local n, reason = c.pread(fd, room:subarray(got, count - got), from + got)
			if n == 0 then break end
			if n then
				got = got + n
			elseif reason ~= c.EINTR then
				return nil, message("cannot read", self.path, reason)
			end
		end
		return room:view(0, got)
	end

	function File:close()
		local fd = self.fd
		if fd then c.close(fd) end
		self.fd = nil
	end

	local function opened_as(fd, p)
		--: is(fd, Descriptor)
		--: is(p, String)
		--: returns(File)
		local file = setmetatable({ fd = fd, path = p }, File)
		file_descriptors.register_descriptor(file, fd)
		return file
	end

	function M.open_file_for_reading(p)
		--: is(p, String)
		-- O_NONBLOCK: a pipe with nobody at its other end would be waited for. Files don't mind.
		local fd, reason = c.open(named(p), c.O_RDONLY + c.O_CLOEXEC + c.O_NONBLOCK)
		if not fd then return nil, message("cannot open", p, reason) end
		return opened_as(fd, p)
	end

	function M.read_file(p)
		local f, err = M.open_file_for_reading(p)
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
		--: returns(Optional(Stat), Optional(String))
		local st = c.new.stat(1)
		local ok, reason = c.stat(named(p), st)
		if not ok then return nil, message("cannot read file information of", p, reason) end
		return { size = st:get_st_size(0), mtime = st:get_st_mtime(0), mtime_nsec = st:get_st_mtim_tv_nsec(0) }
	end

	-- p itself, until it's closed, whatever has its name by then: held.path leads to this very thing. In a directory that is held, held.path .. "/NAME" is what has that name
	-- there. held.status(): as it is now, as M.status. follows: what a link leads to is held, and not the link.
	function M.open_item_handle(p, follows)
		--: is(p, String)
		--: is(follows, Boolean)
		--: returns(Optional(Held), Optional(String))
		local fd, reason = c.open(named(p), c.O_RDONLY + c.O_PATH + c.O_CLOEXEC + (follows and 0 or c.O_NOFOLLOW))
		if not fd then return nil, message("cannot find", p, reason) end
		local own = fd
		return { path = ("/proc/self/fd/%d"):format(own:get_number()), status = function()
			local st = c.new.statx(1)
			local ok, why = c.statx(own, "", c.AT_EMPTY_PATH, c.STATX_BASIC_STATS + c.STATX_BTIME, st)
			if not ok then return nil, message("cannot read file information of", p, why) end
			local mode, says_born = st:get_stx_mode(0), st:get_stx_mask(0) / c.STATX_BTIME % 2 >= 1
			local kind = mode - mode % 4096
			return { file_type = kind == c.S_IFREG and "file" or kind == c.S_IFDIR and "dir" or kind == c.S_IFLNK and "link" or "other", permission_bits = mode % 512, has_sticky_bit = math.floor(mode / 512) % 2 == 1 or nil, inode_number = st:get_stx_ino(0),
				device_id = st:get_stx_dev_major(0) * 2 ^ 32 + st:get_stx_dev_minor(0), hard_link_count = st:get_stx_nlink(0), size = st:get_stx_size(0), mtime = st:get_stx_mtime_tv_sec(0), mtime_nsec = st:get_stx_mtime_tv_nsec(0),
				ctime = st:get_stx_ctime_tv_sec(0), ctime_nsec = st:get_stx_ctime_tv_nsec(0), birth_time = says_born and ("%.0f.%09.0f"):format(st:get_stx_btime_tv_sec(0), st:get_stx_btime_tv_nsec(0)) or "" }
		end, close = function() c.close(own) end }
	end

	-- Of p itself, even if it's a link. kind: "dir", "file", "link" or "other". rights: the lowest 9 bits of its mode. number: no two files of one
	-- file system, which is `device`, have the same at one time, but the next one can get it as soon as one is gone. born: when it was made, which no change of it changes, or "" if the
	-- file system doesn't say. places: how many names it has. ctime: when anything about it was changed, which nobody can set.
	function M.status(p)
		--: is(p, String)
		--: returns(Optional(Status), Optional(String))
		local held, why = M.open_item_handle(p, false)
		if not held then return nil, why end
		local status, trouble = held.status()
		held.close()
		return status, trouble
	end

	-- Of the file system that p itself is on: 32 bits that the file system derives from its own identifier (statvfs gives no more with every C library), and on file systems with
	-- subvolumes (btrfs, bcachefs) the number of the subvolume, as each has inode numbers of its own. Neither changes when the computer starts anew, as device numbers do on btrfs.
	function M.find_volume_id(p)
		--: is(p, String)
		--: returns(Optional(String))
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

	-- Whether the file system that p is on is only in memory (statfs(2): TMPFS_MAGIC, RAMFS_MAGIC), so that all of it is gone when the computer starts anew. nil: it can't be looked at.
	function M.is_on_memory_file_system(p)
		--: is(p, String)
		--: returns(Optional(Boolean))
		local about = c.new.statvfs(1)
		if not c.statvfs(named(p), about) then return nil end
		local kind = about:get_f_type(0)
		return kind == 0x01021994 or kind == 0x858458f6
	end

	-- That nothing has this path: not that it can't be looked at.
	function M.is_path_free(p)
		--: is(p, String)
		--: returns(Boolean)
		local ok, reason = c.lstat(named(p), c.new.stat(1))
		return not ok and reason == c.ENOENT
	end

	-- Whether its file system encrypts it by itself, with a key of its own (fscrypt), apart from what the whole disk is. nil: nobody knows.
	function M.is_encrypted_individually(p)
		--: is(p, String)
		--: returns(Optional(Boolean))
		local file, st = M.open_file_for_reading(p), c.new.statx(1)
		local fd = file and file.fd
		if not file or not fd then return nil end
		local ok = c.statx(fd, "", c.AT_EMPTY_PATH, c.STATX_BASIC_STATS, st)
		file:close()
		if not ok then return nil end
		-- One that can't encrypt says nothing about it.
		return st:get_stx_attributes(0) / c.STATX_ATTR_ENCRYPTED % 2 >= 1
	end

	-- "dir", "file" (anything else that exists) or nil, following links.
	function M.find_file_type(p)
		--: is(p, String)
		--: returns(Optional(String))
		local st = c.new.stat(1)
		if not c.stat(named(p), st) then return nil end
		local mode = st:get_st_mode(0)
		return mode - mode % 4096 == c.S_IFDIR and "dir" or "file"
	end

	function M.is_link(p)
		--: is(p, String)
		--: returns(Boolean)
		return c.readlink(named(p), memory.Bytes(1)) ~= nil
	end

	-- What a directory holds, sorted by name.
	function M.list_directory(p)
		--: is(p, String)
		local dir, reason = c.opendir(named(p))
		if not dir then return nil, message("cannot list", p, reason) end
		local out = {}
		--: is(out, List(Entry))
		local e, read_error = c.readdir(dir)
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
					kind = M.is_link(full) and "link" or M.find_file_type(full) or "file"
				end
				out[#out + 1] = { name = name, file_type = kind }
			end
			e, read_error = c.readdir(dir)
		end
		c.closedir(dir)
		-- At the end, readdir(3) gives no error number.
		if read_error then return nil, message("cannot list", p, read_error) end
		table.sort(out, function(a, b) return a.name < b.name end)
		return out
	end

	-- What a directory holds, with the size of each file, read as it's asked for and not sorted: for going through very many (files.file_system's list_sized).
	-- One call of the kernel gives all names that fit into NAMES bytes, with what kind each is, so only a file is asked about by itself, and by its name in the open
	-- directory, not by a path from the root. The memory for the names is used again by the next directory that is opened after this one is closed.
	local NAMES = 65536
	local spare, sized_st = {}, c.new.statx(1) --: is(spare, List(memories.Bytes))
	function M.iterate_directory_with_sizes(p)
		--: is(p, String)
		--: returns(Optional(file_system.DirectoryIterator), Optional(String))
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
			--: returns(Optional(String), Boolean, Number)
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
		return { device_id = st:get_stx_dev_major(0) * 2 ^ 32 + st:get_stx_dev_minor(0), next = next, close = close }
	end

	function M.realpath(p)
		--: is(p, String)
		local real, reason = c.realpath(named(p), memory.Bytes(c.PATH_MAX))
		if not real then return nil, message("cannot resolve", p, reason) end
		return real
	end

	-- The working directory.
	function M.get_working_directory()
		local dir, reason = c.getcwd(memory.Bytes(c.PATH_MAX))
		if not dir then return nil, message("cannot find", "the working directory", reason) end
		return dir
	end

	-- Waits until the disk has what was written to fd. EINTR: a signal came first.
	local function sync(fd)
		--: is(fd, Descriptor)
		--: returns(Optional(Boolean), Optional(Number))
		while true do
			local ok, reason = c.fsync(fd)
			if ok or reason ~= c.EINTR then return ok, reason end
		end
	end

	-- Waits until the disk has the names in a directory, which is stored apart from the files.
	local function sync_dir(p)
		--: is(p, String)
		--: returns(Optional(Boolean), Optional(String))
		local fd, reason = c.open(p, c.O_RDONLY + c.O_DIRECTORY + c.O_CLOEXEC)
		if not fd then return nil, message("cannot sync directory", p, reason) end
		local ok, why = sync(fd)
		c.close(fd)
		-- EINVAL: a file system that can't do this for directories (fsync(2)).
		if ok or why == c.EINVAL then return true end
		return nil, message("cannot sync directory", p, why)
	end

	-- mode: of p itself, if it has to be made; nil: as usual
	local function make_dirs(p, mode)
		--: is(p, String)
		--: is(mode, Optional(Number))
		--: returns(Optional(Boolean), Optional(String))
		if M.find_file_type(p) == "dir" then return true end
		local up = path.dirname(p)
		if up ~= p then
			local ok, err = make_dirs(up, nil)
			if not ok then return nil, err end
		end
		local ok, reason = c.mkdir(p, mode or 511) -- 0777, less the umask
		if ok then return sync_dir(up) end
		if M.find_file_type(p) == "dir" then return true end
		return nil, message("cannot create directory", p, reason)
	end

	local function write_all(fd, bytes)
		--: is(fd, Descriptor)
		--: is(bytes, View)
		--: returns(Boolean, Optional(Number))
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
	function M.create_memory_file(name, bytes)
		--: is(name, String)
		--: is(bytes, String)
		--: returns(Optional(File), Optional(String))
		local fd, reason = c.memfd_create(name, c.MFD_CLOEXEC)
		if not fd then return nil, message("cannot create", name, reason) end
		local ok, why = write_all(fd, memory.view(bytes))
		if ok then return opened_as(fd, name) end
		c.close(fd)
		return nil, message("cannot write", name, why)
	end

	M.sync_directory = sync_dir

	-- Makes a directory that only this user can look into, unless it's there. It survives a power cut when this returns true.
	function M.create_private_directories(p)
		--: is(p, String)
		--: returns(Optional(Boolean), Optional(String))
		return make_dirs(p, 448) -- 0700
	end

	-- A new file, to be written, which only this user can read. There must be none with this name.
	function M.create_private_file(p)
		--: is(p, String)
		--: returns(Optional(File), Optional(String))
		local fd, reason = c.open_O_CREAT(named(p), c.O_WRONLY + c.O_CREAT + c.O_EXCL + c.O_CLOEXEC, 384) -- 0600
		if not fd then return nil, message("cannot create", p, reason) end
		return opened_as(fd, p)
	end

	-- Where reading and writing goes on.
	function File:write(bytes)
		--: is(bytes, View)
		--: returns(Optional(Boolean), Optional(String))
		local fd = self.fd
		if not fd then return nil, "cannot write " .. self.path .. ": it is closed" end
		local ok, reason = write_all(fd, bytes)
		if ok then return true end
		return nil, message("cannot write", self.path, reason)
	end

	-- Waits until the disk has all of it. Its name is stored apart: sync_dir.
	function File:sync()
		--: returns(Optional(Boolean), Optional(String))
		local fd = self.fd
		if not fd then return nil, "cannot sync " .. self.path .. ": it is closed" end
		local ok, reason = sync(fd)
		if ok then return true end
		return nil, message("cannot sync", self.path, reason)
	end

	-- What has the new name already is gone then.
	function M.rename_and_replace(from, to)
		--: is(from, String); is(to, String)
		--: returns(Optional(Boolean), Optional(String))
		local ok, reason = c.rename(named(from), named(to))
		if ok then return true end
		return nil, message("cannot rename", from, reason)
	end

	local function last_of(p)
		--: is(p, String)
		--: returns(String)
		return named(p):match("([^/]*)/*$") or ""
	end
	-- Fails if there is something with the new name. Some file systems, such as NFS, can't do that in one step: there it's looked for before.
	function M.rename_without_replacing(from, to)
		--: is(from, String); is(to, String)
		--: returns(Optional(Boolean), Optional(String))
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
		if cause == c.EXDEV then return nil, file_system.DIFFERENT_FILE_SYSTEM end
		if cause == c.EINVAL then
			if M.status(to) then return nil, message("cannot create", to, c.EEXIST) end
			return M.rename_and_replace(from, to)
		end
		return nil, message(cause == c.EEXIST and "cannot create" or "cannot rename", cause == c.EEXIST and to or from, cause)
	end

	-- Each gets the other's name, in one step. Fails if one of them isn't there, and where the file system can't do that, such as NFS.
	function M.exchange_names(p, other)
		--: is(p, String); is(other, String)
		--: returns(Optional(Boolean), Optional(String))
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

	-- Where a link leads, as it's written.
	function M.read_link(p)
		--: is(p, String)
		--: returns(Optional(String), Optional(String))
		local room = memory.Bytes(c.PATH_MAX)
		local count, reason = c.readlink(named(p), room)
		if not count then return nil, message("cannot read the link", p, reason) end
		return room:text(0, count)
	end

	-- leads_to: as it's to be written. Fails if there is something called p.
	function M.create_link(leads_to, p)
		--: is(leads_to, String); is(p, String)
		--: returns(Optional(Boolean), Optional(String))
		if leads_to == "" or leads_to:find("%z") then return nil, "the target of the link is invalid" end
		local ok, reason = c.symlink(leads_to, named(p))
		if ok then return true end
		return nil, message("cannot create", p, reason)
	end

	-- A second name for a file. Unlike rename, it fails if there is something called that. So do file systems without second names, such as FAT.
	function M.create_hard_link(from, to)
		--: is(from, String); is(to, String)
		--: returns(Optional(Boolean), Optional(String))
		local ok, reason = c.link(named(from), named(to))
		if ok then return true end
		return nil, message("cannot create", to, reason)
	end

	-- XATTR_SIZE_MAX and XATTR_LIST_MAX of linux/limits.h
	local MOST_KNOWN = 65536
	-- What programs have written about p, with their names without the "user." that all of them have: extended attributes, xattr(7). None where the file
	-- system doesn't have them. Those that go in between are left out.
	function M.list_extended_attributes(p)
		--: is(p, String)
		--: returns(Optional(List(Attribute)), Optional(String))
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

	function M.set_extended_attribute(p, name, text)
		--: is(p, String); is(name, String); is(text, String)
		--: returns(Optional(Boolean), Optional(String))
		if name == "" or name:find("%z") then return nil, ("%q isn't a valid name"):format(name) end
		local ok, reason = c.setxattr(named(p), "user." .. name, memory.view(text), 0)
		if ok then return true end
		return nil, message("cannot set attribute " .. name .. " on", p, reason)
	end

	-- true, too, if there is none.
	function M.remove_extended_attribute(p, name)
		--: is(p, String); is(name, String)
		--: returns(Optional(Boolean), Optional(String))
		if name == "" or name:find("%z") then return true end
		local ok, reason = c.removexattr(named(p), "user." .. name)
		if ok or reason == c.ENODATA then return true end
		return nil, message("cannot remove attribute " .. name .. " from", p, reason)
	end

	-- rights: as status has them
	function M.can_write(p)
		--: is(p, String)
		--: returns(Boolean)
		return (c.access(named(p), c.W_OK))
	end
	function M.set_permissions(p, rights)
		--: is(p, String); is(rights, Number)
		--: returns(Optional(Boolean), Optional(String))
		local ok, reason = c.chmod(named(p), rights)
		if ok then return true end
		return nil, message("cannot change the permissions of", p, reason)
	end

	-- Only where all that is written goes to the disk at once later: sync_file_system.
	function M.create_directory_without_sync(p)
		--: is(p, String)
		--: returns(Optional(Boolean), Optional(String))
		local ok, reason = c.mkdir(named(p), 511) -- 0777, less the umask
		if ok then return true end
		return nil, message("cannot create directory", p, reason)
	end
	function M.create_link_without_sync(leads_to, p)
		--: is(leads_to, String); is(p, String)
		--: returns(Optional(Boolean), Optional(String))
		local ok, reason = c.symlink(leads_to, named(p))
		if ok then return true end
		return nil, message("cannot create the link", p, reason)
	end
	-- Waits until everything that was written so far to the file system of p is on the disk.
	function M.sync_file_system(p)
		--: is(p, String)
		--: returns(Optional(Boolean), Optional(String))
		local fd, reason = c.open(named(p), c.O_RDONLY + c.O_CLOEXEC)
		if not fd then return nil, message("cannot sync", p, reason) end
		local ok, why = c.syncfs(fd)
		c.close(fd)
		if ok then return true end
		return nil, message("cannot sync", p, why)
	end

	-- When it was last changed.
	function M.set_modification_time(p, seconds, ns)
		--: is(p, String); is(seconds, Number); is(ns, Number)
		--: returns(Optional(Boolean), Optional(String))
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

	-- One directory, in one that is there. It fails if there is something called that.
	function M.create_directory(p)
		--: is(p, String)
		--: returns(Optional(Boolean), Optional(String))
		local ok, reason = c.mkdir(named(p), 511) -- 0777, less the umask
		if not ok then return nil, message("cannot create directory", p, reason) end
		return sync_dir(path.dirname(p))
	end

	-- Fails if something is in it.
	function M.remove_empty_directory(p)
		--: is(p, String)
		--: returns(Optional(Boolean), Optional(String))
		local ok, reason = c.rmdir(named(p))
		if ok then return true end
		return nil, message("cannot remove", p, reason)
	end

	function M.remove_file_or_link(p)
		--: is(p, String)
		--: returns(Optional(Boolean), Optional(String))
		local ok, reason = c.unlink(named(p))
		if ok then return true end
		return nil, message("cannot remove", p, reason)
	end

	-- Returns the permissions for a file that replaces p, which are never wider than those of p, and the group of p. If p is a link, its target
	-- counts.
	local function choose_replacement_permissions(p)
		--: is(p, String)
		--: returns(Number, Optional(Number))
		local st = c.new.stat(1)
		local ok, reason = c.stat(named(p), st)
		if ok then return bit.band(st:get_st_mode(0), 420), st:get_st_gid(0) end -- 0644
		-- If the old permissions are unknown, only this user gets access.
		return reason == c.ENOENT and 420 or 384, nil -- 0644, 0600
	end

	local function write_and_rename(p, bytes, waits_for_disk)
		--: is(p, String); is(bytes, String); is(waits_for_disk, Boolean)
		--: returns(Optional(Boolean), Optional(String))
		local ok, err = make_dirs(path.dirname(p), nil)
		if not ok then return nil, err end
		local tmp = p .. ".tmp" .. c.getpid()
		-- One left by a process that had this id and died.
		c.unlink(tmp)
		local permission_bits, old_group_id = choose_replacement_permissions(p)
		-- The new file can belong to another group than the old one. So what only the group may do waits until the group is known.
		local is_group_checked = permission_bits % 64 >= 32 and permission_bits % 8 < 4
		local fd, reason = c.open_O_CREAT(tmp, c.O_WRONLY + c.O_CREAT + c.O_EXCL + c.O_CLOEXEC, is_group_checked and permission_bits - 32 or permission_bits)
		if not fd then return nil, message("cannot create", tmp, reason) end
		if is_group_checked then
			local st = c.new.statx(1)
			-- If this fails, the group has less access than before.
			if c.statx(fd, "", c.AT_EMPTY_PATH, c.STATX_BASIC_STATS, st) and st:get_stx_gid(0) == old_group_id then c.chmod(tmp, permission_bits) end
		end
		local written, why = write_all(fd, memory.view(bytes))
		if written and waits_for_disk then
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
		if not waits_for_disk then return true end
		return sync_dir(path.dirname(p))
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

	-- Bytes that nobody can guess (random.4).
	function M.random(count)
		--: is(count, Number)
		--: returns(String)
		local source, why = M.open_file_for_reading("/dev/urandom")
		if not source then error(why or "no random bytes", 0) end
		local bytes, reason = source:read(count)
		source:close()
		if not bytes or #bytes < count then error(reason or "too few random bytes", 0) end
		return bytes
	end

	function M.native_path_from_path(p)
		--: is(p, String)
		--: returns(String)
		return p
	end

	function M.path_from_native_path(text)
		--: is(text, String)
		--: returns(Optional(String))
		if text == "" then return nil end
		if path.is_absolute(text) then return path.normalize(text) end
		local from = M.get_working_directory()
		return from and path.normalize(path.join(from, text)) or nil
	end

	--: extends(File, file_system.OpenFile)
	-- These, as files.file_system has them.
	function M.get_file_system()
		--: returns(file_system.FileSystem)
		return { find_volume_id = M.find_volume_id, is_on_memory_file_system = M.is_on_memory_file_system, open_file_for_reading = M.open_file_for_reading, create_private_file = M.create_private_file, create_memory_file = M.create_memory_file, read_file = M.read_file, replace_file = M.replace_file, replace_file_without_sync = M.replace_file_without_sync, stat = M.stat, status = M.status, find_file_type = M.find_file_type, is_link = M.is_link, is_path_free = M.is_path_free, list_directory = M.list_directory, iterate_directory_with_sizes = M.iterate_directory_with_sizes, realpath = M.realpath, get_working_directory = M.get_working_directory, sync_directory = M.sync_directory, create_private_directories = M.create_private_directories, rename_and_replace = M.rename_and_replace, rename_without_replacing = M.rename_without_replacing, is_encrypted_individually = M.is_encrypted_individually, exchange_names = M.exchange_names, open_item_handle = M.open_item_handle, create_hard_link = M.create_hard_link, create_link = M.create_link, read_link = M.read_link, list_extended_attributes = M.list_extended_attributes, set_extended_attribute = M.set_extended_attribute, remove_extended_attribute = M.remove_extended_attribute, can_write = M.can_write, set_permissions = M.set_permissions, create_directory = M.create_directory, create_directory_without_sync = M.create_directory_without_sync, create_link_without_sync = M.create_link_without_sync, sync_file_system = M.sync_file_system, set_modification_time = M.set_modification_time, remove_empty_directory = M.remove_empty_directory, remove_file_or_link = M.remove_file_or_link, native_path_from_path = M.native_path_from_path, path_from_native_path = M.path_from_native_path }
	end

	return M
end
