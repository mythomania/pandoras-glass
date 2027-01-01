-- Implements files.file_system on Linux. What the functions do is described there.
local libc = require("c.libc")
local memories = require("bind.memory")
local file_system = require("files.file_system")
local file_descriptors = require("linux.file_descriptors")
local paths = require("path")

-- For files that don't report their size.
local CHUNK_BYTES = 65536

--: local View = memories.View
--: local Descriptor = libc.Descriptor
--: local PathStat = paths.Stat
--: local DirectoryEntry = paths.DirectoryEntry
--: local ExtendedAttribute = file_system.ExtendedAttribute
--: local FileStatus = file_system.FileStatus
--: local ItemHandle = file_system.ItemHandle

-- Returns the path for C, where a zero byte would end it. No file has one in its name, but the text of a configuration file can contain
-- one. It becomes a path that can't exist, because /dev/null is no directory.
local function c_path_from_path(path)
	--: is(path, String)
	--: returns(String)
	return path:find("\0", 1, true) and "/dev/null/none" or path
end

return function(c, memory)
	--: is(c, libc.Library)
	--: is(memory, memories.Memory)
	local M = {}

	-- errno: nil if there is none.
	local function create_error_message(action, path, errno)
		--: is(action, String)
		--: is(path, String)
		--: is(errno, Optional(Number))
		--: returns(String)
		return action .. " " .. path .. ": " .. (errno and c.strerror(errno) or "unknown error")
	end

	local File = {}
	File.__index = File

	function File:read_into(buffer)
		--: is(buffer, memories.Bytes)
		--: returns(Optional(Number), Optional(String))
		local descriptor = self.fd
		if not descriptor then return nil, "cannot read " .. self.path .. ": it is closed" end
		local total_byte_count = 0
		while total_byte_count < buffer:size() do
			local read_byte_count, errno = c.read(descriptor, buffer:subarray(total_byte_count, buffer:size() - total_byte_count))
			if read_byte_count == 0 then break end
			if read_byte_count then
				total_byte_count = total_byte_count + read_byte_count
			elseif errno ~= c.EINTR then
				return nil, create_error_message("cannot read", self.path, errno)
			end
		end
		return total_byte_count
	end

	function File:read(max_byte_count)
		--: is(max_byte_count, Number)
		--: returns(Optional(String), Optional(String))
		local buffer = memory.Bytes(max_byte_count)
		local byte_count, error_message = self:read_into(buffer)
		if not byte_count then return nil, error_message end
		return buffer:text(0, byte_count)
	end

	function File:seek(offset)
		--: is(offset, Number)
		--: returns(Optional(Boolean), Optional(String))
		local descriptor = self.fd
		if not descriptor then return nil, "cannot seek in " .. self.path .. ": it is closed" end
		local new_offset, errno = c.lseek(descriptor, offset, c.SEEK_SET)
		if not new_offset then return nil, create_error_message("cannot seek in", self.path, errno) end
		return true
	end

	function File:size()
		--: returns(Optional(Number), Optional(String))
		local descriptor = self.fd
		if not descriptor then return nil, "cannot read " .. self.path .. ": it is closed" end
		local position, errno = c.lseek(descriptor, 0, c.SEEK_CUR)
		if not position then return nil, create_error_message("cannot seek in", self.path, errno) end
		local size, end_errno = c.lseek(descriptor, 0, c.SEEK_END)
		if not size then return nil, create_error_message("cannot seek in", self.path, end_errno) end
		local is_restored, restore_errno = c.lseek(descriptor, position, c.SEEK_SET)
		if not is_restored then return nil, create_error_message("cannot seek in", self.path, restore_errno) end
		return size
	end

	function File:read_at(offset, byte_count)
		--: is(offset, Number); is(byte_count, Number)
		--: returns(Optional(View), Optional(String))
		local descriptor = self.fd
		if not descriptor then return nil, "cannot read " .. self.path .. ": it is closed" end
		local buffer, total_byte_count = memory.Bytes(byte_count), 0
		while total_byte_count < byte_count do
			local read_byte_count, errno = c.pread(descriptor, buffer:subarray(total_byte_count, byte_count - total_byte_count), offset + total_byte_count)
			if read_byte_count == 0 then break end
			if read_byte_count then
				total_byte_count = total_byte_count + read_byte_count
			elseif errno ~= c.EINTR then
				return nil, create_error_message("cannot read", self.path, errno)
			end
		end
		return buffer:view(0, total_byte_count)
	end

	function File:close()
		--: returns()
		local descriptor = self.fd
		if descriptor then c.close(descriptor) end
		self.fd = nil
	end

	local function create_file(descriptor, path)
		--: is(descriptor, Descriptor)
		--: is(path, String)
		--: returns(File)
		local file = setmetatable({ fd = descriptor, path = path }, File)
		file_descriptors.register_descriptor(file, descriptor)
		return file
	end

	function M.open_file_for_reading(path)
		--: is(path, String)
		-- O_NONBLOCK: Otherwise, opening a named pipe waits for a program that writes to it. It makes no difference for files.
		local descriptor, errno = c.open(c_path_from_path(path), c.O_RDONLY + c.O_CLOEXEC + c.O_NONBLOCK)
		if not descriptor then return nil, create_error_message("cannot open", path, errno) end
		return create_file(descriptor, path)
	end

	function M.read_file(path)
		local file, error_message = M.open_file_for_reading(path)
		if not file then return nil, error_message end
		-- Normal files are read in one piece. The parts of a large one would be in memory twice. Pipes and the files in /proc report no
		-- size or 0.
		local size = file:size() or 0
		local parts = {}
		local max_byte_count = math.max(CHUNK_BYTES, size + 1)
		local chunk, read_error = file:read(max_byte_count)
		while chunk and #chunk == max_byte_count do
			parts[#parts + 1] = chunk
			max_byte_count = CHUNK_BYTES
			chunk, read_error = file:read(max_byte_count)
		end
		file:close()
		if not chunk then return nil, read_error end
		if #parts == 0 then return chunk end
		parts[#parts + 1] = chunk
		return table.concat(parts)
	end

	function M.stat(path)
		--: is(path, String)
		--: returns(Optional(PathStat), Optional(String))
		local stat_buffer = c.new.stat(1)
		local is_ok, errno = c.stat(c_path_from_path(path), stat_buffer)
		if not is_ok then return nil, create_error_message("cannot read file information of", path, errno) end
		return { size = stat_buffer:get_st_size(0), mtime = stat_buffer:get_st_mtime(0), mtime_nsec = stat_buffer:get_st_mtim_tv_nsec(0) }
	end

	function M.open_item_handle(path, follows_link)
		--: is(path, String)
		--: is(follows_link, Boolean)
		--: returns(Optional(ItemHandle), Optional(String))
		local descriptor, errno = c.open(c_path_from_path(path), c.O_RDONLY + c.O_PATH + c.O_CLOEXEC + (follows_link and 0 or c.O_NOFOLLOW))
		if not descriptor then return nil, create_error_message("cannot find", path, errno) end
		local item_descriptor = descriptor
		return { path = ("/proc/self/fd/%d"):format(item_descriptor:get_number()), status = function()
			local stat_buffer = c.new.statx(1)
			local is_ok, statx_errno = c.statx(item_descriptor, "", c.AT_EMPTY_PATH, c.STATX_BASIC_STATS + c.STATX_BTIME, stat_buffer)
			if not is_ok then return nil, create_error_message("cannot read file information of", path, statx_errno) end
			local mode, says_born = stat_buffer:get_stx_mode(0), stat_buffer:get_stx_mask(0) / c.STATX_BTIME % 2 >= 1
			local type_bits = mode - mode % 4096
			return { file_type = type_bits == c.S_IFREG and "file" or type_bits == c.S_IFDIR and "dir" or type_bits == c.S_IFLNK and "link" or "other", permission_bits = mode % 512, has_sticky_bit = math.floor(mode / 512) % 2 == 1 or nil, inode_number = stat_buffer:get_stx_ino(0),
				device_id = stat_buffer:get_stx_dev_major(0) * 2 ^ 32 + stat_buffer:get_stx_dev_minor(0), hard_link_count = stat_buffer:get_stx_nlink(0), size = stat_buffer:get_stx_size(0), mtime = stat_buffer:get_stx_mtime_tv_sec(0), mtime_nsec = stat_buffer:get_stx_mtime_tv_nsec(0),
				ctime = stat_buffer:get_stx_ctime_tv_sec(0), ctime_nsec = stat_buffer:get_stx_ctime_tv_nsec(0), birth_time = says_born and ("%.0f.%09.0f"):format(stat_buffer:get_stx_btime_tv_sec(0), stat_buffer:get_stx_btime_tv_nsec(0)) or "" }
		end, close = function() c.close(item_descriptor) end }
	end

	function M.status(path)
		--: is(path, String)
		--: returns(Optional(FileStatus), Optional(String))
		local handle, error_message = M.open_item_handle(path, false)
		if not handle then return nil, error_message end
		local status, status_error = handle.status()
		handle.close()
		return status, status_error
	end

	-- Consists of f_fsid, of which statvfs(3) only returns 32 bits with every C library, and the number of the subvolume (btrfs, bcachefs),
	-- because each subvolume has its own inode numbers. Device numbers can change with a restart on btrfs, but these don't.
	function M.find_volume_id(path)
		--: is(path, String)
		--: returns(Optional(String))
		local descriptor = c.open(c_path_from_path(path), c.O_RDONLY + c.O_PATH + c.O_CLOEXEC + c.O_NOFOLLOW)
		if not descriptor then return nil end
		local stat_buffer, file_system_buffer = c.new.statx(1), c.new.statvfs(1)
		local is_ok = c.statx(descriptor, "", c.AT_EMPTY_PATH, c.STATX_BASIC_STATS, stat_buffer)
		local is_known = is_ok and c.statvfs(("/proc/self/fd/%d"):format(descriptor:get_number()), file_system_buffer)
		c.close(descriptor)
		if not is_ok or not is_known then return nil end
		local says_subvolume = stat_buffer:get_stx_mask(0) / c.STATX_SUBVOL % 2 >= 1
		-- The upper 32 bits only repeat the sign of the lower ones.
		local low_bits = file_system_buffer:get_f_fsid(0)
		return ("%.0f.%.0f"):format(low_bits, says_subvolume and stat_buffer:get_stx_subvol(0) or 0)
	end

	-- Checks for TMPFS_MAGIC and RAMFS_MAGIC (statfs(2)).
	function M.is_on_memory_file_system(path)
		--: is(path, String)
		--: returns(Optional(Boolean))
		local file_system_buffer = c.new.statvfs(1)
		if not c.statvfs(c_path_from_path(path), file_system_buffer) then return nil end
		local file_system_type = file_system_buffer:get_f_type(0)
		return file_system_type == 0x01021994 or file_system_type == 0x858458f6
	end

	function M.is_path_free(path)
		--: is(path, String)
		--: returns(Boolean)
		local is_ok, errno = c.lstat(c_path_from_path(path), c.new.stat(1))
		return not is_ok and errno == c.ENOENT
	end

	-- Checks for fscrypt.
	function M.is_encrypted_individually(path)
		--: is(path, String)
		--: returns(Optional(Boolean))
		local file, stat_buffer = M.open_file_for_reading(path), c.new.statx(1)
		local descriptor = file and file.fd
		if not file or not descriptor then return nil end
		local is_ok = c.statx(descriptor, "", c.AT_EMPTY_PATH, c.STATX_BASIC_STATS, stat_buffer)
		file:close()
		if not is_ok then return nil end
		-- File systems without encryption don't set this bit.
		return stat_buffer:get_stx_attributes(0) / c.STATX_ATTR_ENCRYPTED % 2 >= 1
	end

	function M.find_file_type(path)
		--: is(path, String)
		--: returns(Optional(String))
		local stat_buffer = c.new.stat(1)
		if not c.stat(c_path_from_path(path), stat_buffer) then return nil end
		local mode = stat_buffer:get_st_mode(0)
		return mode - mode % 4096 == c.S_IFDIR and "dir" or "file"
	end

	function M.is_link(path)
		--: is(path, String)
		--: returns(Boolean)
		return c.readlink(c_path_from_path(path), memory.Bytes(1)) ~= nil
	end

	function M.list_directory(path)
		--: is(path, String)
		local directory, errno = c.opendir(c_path_from_path(path))
		if not directory then return nil, create_error_message("cannot list", path, errno) end
		local entries = {}
		--: is(entries, List(DirectoryEntry))
		local entry, read_error = c.readdir(directory)
		while entry do
			local name, type_ = entry:get_d_name(0), entry:get_d_type(0)
			if name ~= "." and name ~= ".." then
				local file_type
				if type_ == c.DT_DIR then
					file_type = "dir"
				elseif type_ == c.DT_REG then
					file_type = "file"
				elseif type_ == c.DT_LNK then
					file_type = "link"
				else -- a file system that doesn't say
					local entry_path = paths.join(path, name)
					file_type = M.is_link(entry_path) and "link" or M.find_file_type(entry_path) or "file"
				end
				entries[#entries + 1] = { name = name, file_type = file_type }
			end
			entry, read_error = c.readdir(directory)
		end
		c.closedir(directory)
		-- At the end of the directory, readdir(3) sets no error number.
		if read_error then return nil, create_error_message("cannot list", path, read_error) end
		table.sort(entries, function(a, b) return a.name < b.name end)
		return entries
	end

	-- One system call returns as many names with their types as fit into the buffer. So only files need a call of their own, which uses the
	-- name in the open directory instead of the whole path. The buffers are reused.
	local MAX_RECORD_BYTES = 65536
	local unused_buffers, shared_statx = {}, c.new.statx(1) --: is(unused_buffers, List(memories.Bytes))
	function M.iterate_directory_with_sizes(path)
		--: is(path, String)
		--: returns(Optional(file_system.DirectoryIterator), Optional(String))
		local descriptor, errno = c.open(c_path_from_path(path), c.O_RDONLY + c.O_DIRECTORY + c.O_CLOEXEC + c.O_NOFOLLOW)
		if not descriptor then return nil, create_error_message("cannot list", path, errno) end
		local stat_buffer = shared_statx
		local is_ok, statx_errno = c.statx(descriptor, "", c.AT_EMPTY_PATH, c.STATX_BASIC_STATS, stat_buffer)
		if not is_ok then
			c.close(descriptor)
			return nil, create_error_message("cannot read file information of", path, statx_errno)
		end
		local buffer = table.remove(unused_buffers) or memory.Bytes(MAX_RECORD_BYTES)
		-- next_record_offset, filled_byte_count: In the buffer.
		local next_record_offset, filled_byte_count, is_over = 0, 0, false
		local function close()
			if is_over then return end
			is_over = true
			c.close(descriptor)
			unused_buffers[#unused_buffers + 1] = buffer
		end
		local function next()
			--: returns(Optional(String), Boolean, Number)
			while not is_over do
				if next_record_offset >= filled_byte_count then
					-- 0: The end. nil: An error.
					local byte_count = c.posix_getdents(descriptor, buffer, 0)
					if not byte_count or byte_count <= 0 then return nil, false, 0 end
					next_record_offset, filled_byte_count = 0, byte_count
				end
				-- The kernel writes struct linux_dirent64 (getdents(2)): d_ino and d_off with 8 bytes each, d_reclen with 2, d_type with 1,
				-- and d_name, which ends with a zero byte. The bytes between that one and d_reclen are undefined (linux 7.3.5,
				-- fs/readdir.c:352-376), so the end of the name is searched from its start.
				local record_offset = next_record_offset
				local length = buffer:get(record_offset + 16) + 256 * buffer:get(record_offset + 17)
				if length < 20 or record_offset + length > filled_byte_count then return nil, false, 0 end
				next_record_offset = record_offset + length
				local entry_type, name_end_offset = buffer:get(record_offset + 18), record_offset + 19
				while name_end_offset < next_record_offset and buffer:get(name_end_offset) ~= 0 do name_end_offset = name_end_offset + 1 end
				local name_byte_count = name_end_offset - record_offset - 19
				-- "." and ".."
				if name_byte_count == 1 and buffer:get(record_offset + 19) == 46 or name_byte_count == 2 and buffer:get(record_offset + 19) == 46 and buffer:get(record_offset + 20) == 46 then continue end
				if entry_type == c.DT_DIR then return buffer:text(record_offset + 19, name_byte_count), true, 0 end
				-- DT_UNKNOWN: Some file systems don't report the type (getdents(2)).
				if entry_type ~= c.DT_REG and entry_type ~= c.DT_UNKNOWN then return buffer:text(record_offset + 19, name_byte_count), false, 0 end
				local name = buffer:text(record_offset + 19, name_byte_count)
				-- Fails if the file was removed in the meantime. Then it's skipped.
				if c.statx(descriptor, name, c.AT_EMPTY_PATH + c.AT_SYMLINK_NOFOLLOW, c.STATX_BASIC_STATS, stat_buffer) then
					local mode = stat_buffer:get_stx_mode(0)
					local type_bits = mode - mode % 4096
					if type_bits == c.S_IFDIR then return name, true, 0 end
					return name, false, type_bits == c.S_IFREG and stat_buffer:get_stx_size(0) or 0
				end
			end
			return nil, false, 0
		end
		return { device_id = stat_buffer:get_stx_dev_major(0) * 2 ^ 32 + stat_buffer:get_stx_dev_minor(0), next = next, close = close }
	end

	function M.realpath(path)
		--: is(path, String)
		local real, errno = c.realpath(c_path_from_path(path), memory.Bytes(c.PATH_MAX))
		if not real then return nil, create_error_message("cannot resolve", path, errno) end
		return real
	end

	function M.get_working_directory()
		local directory_path, errno = c.getcwd(memory.Bytes(c.PATH_MAX))
		if not directory_path then return nil, create_error_message("cannot find", "the working directory", errno) end
		return directory_path
	end

	-- Waits until the disk has the content, also if signals interrupt it.
	local function sync(descriptor)
		--: is(descriptor, Descriptor)
		--: returns(Optional(Boolean), Optional(Number))
		while true do
			local is_ok, errno = c.fsync(descriptor)
			if is_ok or errno ~= c.EINTR then return is_ok, errno end
		end
	end

	local function sync_directory(path)
		--: is(path, String)
		--: returns(Optional(Boolean), Optional(String))
		local descriptor, errno = c.open(path, c.O_RDONLY + c.O_DIRECTORY + c.O_CLOEXEC)
		if not descriptor then return nil, create_error_message("cannot sync directory", path, errno) end
		local is_ok, sync_errno = sync(descriptor)
		c.close(descriptor)
		-- EINVAL: The file system doesn't support this for directories (fsync(2)).
		if is_ok or sync_errno == c.EINVAL then return true end
		return nil, create_error_message("cannot sync directory", path, sync_errno)
	end

	-- mode: Of the last directory, if it has to be created. Its missing parents always get the default one, which nil also stands for.
	local function create_missing_directories(path, mode)
		--: is(path, String)
		--: is(mode, Optional(Number))
		--: returns(Optional(Boolean), Optional(String))
		if M.find_file_type(path) == "dir" then return true end
		local parent_path = paths.dirname(path)
		if parent_path ~= path then
			local is_ok, error_message = create_missing_directories(parent_path, nil)
			if not is_ok then return nil, error_message end
		end
		local is_ok, errno = c.mkdir(path, mode or 511) -- 0777, less the umask
		if is_ok then return sync_directory(parent_path) end
		if M.find_file_type(path) == "dir" then return true end
		return nil, create_error_message("cannot create directory", path, errno)
	end

	local function write_all(descriptor, bytes)
		--: is(descriptor, Descriptor)
		--: is(bytes, View)
		--: returns(Boolean, Optional(Number))
		local written_byte_count = 0
		while written_byte_count < bytes:size() do
			local byte_count, errno = c.write(descriptor, bytes:view(written_byte_count, bytes:size() - written_byte_count))
			if byte_count then
				written_byte_count = written_byte_count + byte_count
			elseif errno ~= c.EINTR then
				return false, errno
			end
		end
		return true
	end

	function M.create_memory_file(name, bytes)
		--: is(name, String)
		--: is(bytes, String)
		--: returns(Optional(File), Optional(String))
		local descriptor, errno = c.memfd_create(name, c.MFD_CLOEXEC)
		if not descriptor then return nil, create_error_message("cannot create", name, errno) end
		local is_ok, write_errno = write_all(descriptor, memory.view(bytes))
		if is_ok then return create_file(descriptor, name) end
		c.close(descriptor)
		return nil, create_error_message("cannot write", name, write_errno)
	end

	M.sync_directory = sync_directory

	function M.create_private_directories(path)
		--: is(path, String)
		--: returns(Optional(Boolean), Optional(String))
		return create_missing_directories(path, 448) -- 0700
	end

	function M.create_private_file(path)
		--: is(path, String)
		--: returns(Optional(File), Optional(String))
		local descriptor, errno = c.open_O_CREAT(c_path_from_path(path), c.O_WRONLY + c.O_CREAT + c.O_EXCL + c.O_CLOEXEC, 384) -- 0600
		if not descriptor then return nil, create_error_message("cannot create", path, errno) end
		return create_file(descriptor, path)
	end

	function File:write(bytes)
		--: is(bytes, View)
		--: returns(Optional(Boolean), Optional(String))
		local descriptor = self.fd
		if not descriptor then return nil, "cannot write " .. self.path .. ": it is closed" end
		local is_ok, errno = write_all(descriptor, bytes)
		if is_ok then return true end
		return nil, create_error_message("cannot write", self.path, errno)
	end

	function File:sync()
		--: returns(Optional(Boolean), Optional(String))
		local descriptor = self.fd
		if not descriptor then return nil, "cannot sync " .. self.path .. ": it is closed" end
		local is_ok, errno = sync(descriptor)
		if is_ok then return true end
		return nil, create_error_message("cannot sync", self.path, errno)
	end

	function M.rename_and_replace(old_path, new_path)
		--: is(old_path, String); is(new_path, String)
		--: returns(Optional(Boolean), Optional(String))
		local is_ok, errno = c.rename(c_path_from_path(old_path), c_path_from_path(new_path))
		if is_ok then return true end
		return nil, create_error_message("cannot rename", old_path, errno)
	end

	local function get_last_name(path)
		--: is(path, String)
		--: returns(String)
		return c_path_from_path(path):match("([^/]*)/*$") or ""
	end
	function M.rename_without_replacing(old_path, new_path)
		--: is(old_path, String); is(new_path, String)
		--: returns(Optional(Boolean), Optional(String))
		local old_directory, errno = c.open(paths.dirname(c_path_from_path(old_path)), c.O_RDONLY + c.O_DIRECTORY + c.O_CLOEXEC)
		if not old_directory then return nil, create_error_message("cannot rename", old_path, errno) end
		local new_directory, new_directory_errno = c.open(paths.dirname(c_path_from_path(new_path)), c.O_RDONLY + c.O_DIRECTORY + c.O_CLOEXEC)
		if not new_directory then
			c.close(old_directory)
			return nil, create_error_message("cannot rename to", new_path, new_directory_errno)
		end
		local is_ok, rename_errno = c.renameat2(old_directory, get_last_name(old_path), new_directory, get_last_name(new_path), c.RENAME_NOREPLACE)
		c.close(old_directory)
		c.close(new_directory)
		if is_ok then return true end
		if rename_errno == c.EXDEV then return nil, file_system.DIFFERENT_FILE_SYSTEM end
		if rename_errno == c.EINVAL then
			if M.status(new_path) then return nil, create_error_message("cannot create", new_path, c.EEXIST) end
			return M.rename_and_replace(old_path, new_path)
		end
		return nil, create_error_message(rename_errno == c.EEXIST and "cannot create" or "cannot rename", rename_errno == c.EEXIST and new_path or old_path, rename_errno)
	end

	function M.exchange_names(path, other_path)
		--: is(path, String); is(other_path, String)
		--: returns(Optional(Boolean), Optional(String))
		local directory, errno = c.open(paths.dirname(c_path_from_path(path)), c.O_RDONLY + c.O_DIRECTORY + c.O_CLOEXEC)
		if not directory then return nil, create_error_message("cannot rename", path, errno) end
		local other_directory, other_errno = c.open(paths.dirname(c_path_from_path(other_path)), c.O_RDONLY + c.O_DIRECTORY + c.O_CLOEXEC)
		if not other_directory then
			c.close(directory)
			return nil, create_error_message("cannot rename", other_path, other_errno)
		end
		local is_ok, rename_errno = c.renameat2(directory, get_last_name(path), other_directory, get_last_name(other_path), c.RENAME_EXCHANGE)
		c.close(directory)
		c.close(other_directory)
		if is_ok then return true end
		return nil, create_error_message("cannot rename", path, rename_errno)
	end

	function M.read_link(path)
		--: is(path, String)
		--: returns(Optional(String), Optional(String))
		local buffer = memory.Bytes(c.PATH_MAX)
		local byte_count, errno = c.readlink(c_path_from_path(path), buffer)
		if not byte_count then return nil, create_error_message("cannot read the link", path, errno) end
		return buffer:text(0, byte_count)
	end

	function M.create_link(link_target, path)
		--: is(link_target, String); is(path, String)
		--: returns(Optional(Boolean), Optional(String))
		if link_target == "" or link_target:find("%z") then return nil, "the target of the link is invalid" end
		local is_ok, errno = c.symlink(link_target, c_path_from_path(path))
		if is_ok then return true end
		return nil, create_error_message("cannot create", path, errno)
	end

	function M.create_hard_link(existing_path, new_path)
		--: is(existing_path, String); is(new_path, String)
		--: returns(Optional(Boolean), Optional(String))
		local is_ok, errno = c.link(c_path_from_path(existing_path), c_path_from_path(new_path))
		if is_ok then return true end
		return nil, create_error_message("cannot create", new_path, errno)
	end

	-- XATTR_SIZE_MAX and XATTR_LIST_MAX of linux/limits.h
	local MAX_EXTENDED_ATTRIBUTE_BYTES = 65536
	-- Skips attributes that are removed in the meantime.
	function M.list_extended_attributes(path)
		--: is(path, String)
		--: returns(Optional(List(ExtendedAttribute)), Optional(String))
		local buffer, attributes = memory.Bytes(MAX_EXTENDED_ATTRIBUTE_BYTES), {}
		--: is(attributes, List(ExtendedAttribute))
		local size, errno = c.listxattr(c_path_from_path(path), buffer)
		if not size then
			if errno == c.EOPNOTSUPP then return attributes end
			return nil, create_error_message("cannot read the extended attributes of", path, errno)
		end
		for full in buffer:text(0, size):gmatch("[^%z]+") do
			local name = full:match("^user%.(.+)$")
			if name then
				local byte_count, attribute_errno = c.getxattr(c_path_from_path(path), full, buffer)
				if byte_count then attributes[#attributes + 1] = { name = name, text = buffer:text(0, byte_count) } elseif attribute_errno ~= c.ENODATA then return nil, create_error_message("cannot read the extended attributes of", path, attribute_errno) end
			end
		end
		return attributes
	end

	function M.set_extended_attribute(path, name, text)
		--: is(path, String); is(name, String); is(text, String)
		--: returns(Optional(Boolean), Optional(String))
		if name == "" or name:find("%z") then return nil, ("%q isn't a valid name"):format(name) end
		local is_ok, errno = c.setxattr(c_path_from_path(path), "user." .. name, memory.view(text), 0)
		if is_ok then return true end
		return nil, create_error_message("cannot set attribute " .. name .. " on", path, errno)
	end

	function M.remove_extended_attribute(path, name)
		--: is(path, String); is(name, String)
		--: returns(Optional(Boolean), Optional(String))
		if name == "" or name:find("%z") then return true end
		local is_ok, errno = c.removexattr(c_path_from_path(path), "user." .. name)
		if is_ok or errno == c.ENODATA then return true end
		return nil, create_error_message("cannot remove attribute " .. name .. " from", path, errno)
	end

	function M.can_write(path)
		--: is(path, String)
		--: returns(Boolean)
		return (c.access(c_path_from_path(path), c.W_OK))
	end
	function M.set_permissions(path, permission_bits)
		--: is(path, String); is(permission_bits, Number)
		--: returns(Optional(Boolean), Optional(String))
		local is_ok, errno = c.chmod(c_path_from_path(path), permission_bits)
		if is_ok then return true end
		return nil, create_error_message("cannot change the permissions of", path, errno)
	end

	function M.create_directory_without_sync(path)
		--: is(path, String)
		--: returns(Optional(Boolean), Optional(String))
		local is_ok, errno = c.mkdir(c_path_from_path(path), 511) -- 0777, less the umask
		if is_ok then return true end
		return nil, create_error_message("cannot create directory", path, errno)
	end
	function M.create_link_without_sync(link_target, path)
		--: is(link_target, String); is(path, String)
		--: returns(Optional(Boolean), Optional(String))
		local is_ok, errno = c.symlink(link_target, c_path_from_path(path))
		if is_ok then return true end
		return nil, create_error_message("cannot create the link", path, errno)
	end
	function M.sync_file_system(path)
		--: is(path, String)
		--: returns(Optional(Boolean), Optional(String))
		local descriptor, errno = c.open(c_path_from_path(path), c.O_RDONLY + c.O_CLOEXEC)
		if not descriptor then return nil, create_error_message("cannot sync", path, errno) end
		local is_ok, sync_errno = c.syncfs(descriptor)
		c.close(descriptor)
		if is_ok then return true end
		return nil, create_error_message("cannot sync", path, sync_errno)
	end

	function M.set_modification_time(path, seconds, nanoseconds)
		--: is(path, String); is(seconds, Number); is(nanoseconds, Number)
		--: returns(Optional(Boolean), Optional(String))
		local descriptor, errno = c.open(c_path_from_path(path), c.O_RDONLY + c.O_CLOEXEC)
		if not descriptor then return nil, create_error_message("cannot change the time of", path, errno) end
		local times = c.new.timespec(2)
		times:set_tv_nsec(0, c.UTIME_OMIT)
		times:set_tv_sec(1, seconds)
		times:set_tv_nsec(1, nanoseconds)
		local is_ok, time_errno = c.futimens(descriptor, times)
		c.close(descriptor)
		if is_ok then return true end
		return nil, create_error_message("cannot change the time of", path, time_errno)
	end

	function M.create_directory(path)
		--: is(path, String)
		--: returns(Optional(Boolean), Optional(String))
		local is_ok, errno = c.mkdir(c_path_from_path(path), 511) -- 0777, less the umask
		if not is_ok then return nil, create_error_message("cannot create directory", path, errno) end
		return sync_directory(paths.dirname(path))
	end

	function M.remove_empty_directory(path)
		--: is(path, String)
		--: returns(Optional(Boolean), Optional(String))
		local is_ok, errno = c.rmdir(c_path_from_path(path))
		if is_ok then return true end
		return nil, create_error_message("cannot remove", path, errno)
	end

	function M.remove_file_or_link(path)
		--: is(path, String)
		--: returns(Optional(Boolean), Optional(String))
		local is_ok, errno = c.unlink(c_path_from_path(path))
		if is_ok then return true end
		return nil, create_error_message("cannot remove", path, errno)
	end

	-- Returns the permissions for a file that replaces this one, which are never wider than the old ones, and the old group. If the path is
	-- a link, its target counts.
	local function choose_replacement_permissions(path)
		--: is(path, String)
		--: returns(Number, Optional(Number))
		local stat_buffer = c.new.stat(1)
		local is_ok, errno = c.stat(c_path_from_path(path), stat_buffer)
		if is_ok then return bit.band(stat_buffer:get_st_mode(0), 420), stat_buffer:get_st_gid(0) end -- 0644
		-- If the old permissions are unknown, only this user gets access.
		return errno == c.ENOENT and 420 or 384, nil -- 0644, 0600
	end

	local function write_and_rename(path, bytes, waits_for_disk)
		--: is(path, String); is(bytes, String); is(waits_for_disk, Boolean)
		--: returns(Optional(Boolean), Optional(String))
		local is_ok, error_message = create_missing_directories(paths.dirname(path), nil)
		if not is_ok then return nil, error_message end
		local temporary_path = path .. ".tmp" .. c.getpid()
		-- A process with the same id can have left one when it was killed.
		c.unlink(temporary_path)
		local permission_bits, old_group_id = choose_replacement_permissions(path)
		-- The new file can belong to another group than the old one, so access for the group is only added once the group is known to be
		-- the same.
		local is_group_checked = permission_bits % 64 >= 32 and permission_bits % 8 < 4
		local descriptor, errno = c.open_O_CREAT(temporary_path, c.O_WRONLY + c.O_CREAT + c.O_EXCL + c.O_CLOEXEC, is_group_checked and permission_bits - 32 or permission_bits)
		if not descriptor then return nil, create_error_message("cannot create", temporary_path, errno) end
		if is_group_checked then
			local stat_buffer = c.new.statx(1)
			-- If this fails, the group has less access than before.
			if c.statx(descriptor, "", c.AT_EMPTY_PATH, c.STATX_BASIC_STATS, stat_buffer) and stat_buffer:get_stx_gid(0) == old_group_id then c.chmod(temporary_path, permission_bits) end
		end
		local is_written, write_errno = write_all(descriptor, memory.view(bytes))
		if is_written and waits_for_disk then
			-- Otherwise, some file systems store the new name before the content, and a power cut leaves an empty file.
			local is_synced, sync_errno = sync(descriptor)
			is_written, write_errno = is_synced == true, sync_errno
		end
		c.close(descriptor)
		if not is_written then
			c.unlink(temporary_path)
			return nil, create_error_message("cannot write", temporary_path, write_errno)
		end
		local is_renamed, rename_errno = c.rename(temporary_path, path)
		if not is_renamed then
			c.unlink(temporary_path)
			return nil, create_error_message("cannot replace", path, rename_errno)
		end
		if not waits_for_disk then return true end
		return sync_directory(paths.dirname(path))
	end

	function M.replace_file(path, bytes)
		--: is(path, String); is(bytes, String)
		--: returns(Optional(Boolean), Optional(String))
		return write_and_rename(path, bytes, true)
	end

	function M.replace_file_without_sync(path, bytes)
		--: is(path, String); is(bytes, String)
		--: returns(Optional(Boolean), Optional(String))
		return write_and_rename(path, bytes, false)
	end

	-- Returns bytes that nobody can predict (random(4)).
	function M.random(byte_count)
		--: is(byte_count, Number)
		--: returns(String)
		local random_source, error_message = M.open_file_for_reading("/dev/urandom")
		if not random_source then error(error_message or "no random bytes", 0) end
		local bytes, read_error = random_source:read(byte_count)
		random_source:close()
		if not bytes or #bytes < byte_count then error(read_error or "too few random bytes", 0) end
		return bytes
	end

	function M.native_path_from_path(path)
		--: is(path, String)
		--: returns(String)
		return path
	end

	function M.path_from_native_path(text)
		--: is(text, String)
		--: returns(Optional(String))
		if text == "" then return nil end
		if paths.is_absolute(text) then return paths.normalize(text) end
		local working_directory = M.get_working_directory()
		return working_directory and paths.normalize(paths.join(working_directory, text)) or nil
	end

	--: extends(File, file_system.OpenFile)
	function M.get_file_system()
		--: returns(file_system.FileSystem)
		return { find_volume_id = M.find_volume_id, is_on_memory_file_system = M.is_on_memory_file_system, open_file_for_reading = M.open_file_for_reading, create_private_file = M.create_private_file, create_memory_file = M.create_memory_file, read_file = M.read_file, replace_file = M.replace_file, replace_file_without_sync = M.replace_file_without_sync, stat = M.stat, status = M.status, find_file_type = M.find_file_type, is_link = M.is_link, is_path_free = M.is_path_free, list_directory = M.list_directory, iterate_directory_with_sizes = M.iterate_directory_with_sizes, realpath = M.realpath, get_working_directory = M.get_working_directory, sync_directory = M.sync_directory, create_private_directories = M.create_private_directories, rename_and_replace = M.rename_and_replace, rename_without_replacing = M.rename_without_replacing, is_encrypted_individually = M.is_encrypted_individually, exchange_names = M.exchange_names, open_item_handle = M.open_item_handle, create_hard_link = M.create_hard_link, create_link = M.create_link, read_link = M.read_link, list_extended_attributes = M.list_extended_attributes, set_extended_attribute = M.set_extended_attribute, remove_extended_attribute = M.remove_extended_attribute, can_write = M.can_write, set_permissions = M.set_permissions, create_directory = M.create_directory, create_directory_without_sync = M.create_directory_without_sync, create_link_without_sync = M.create_link_without_sync, sync_file_system = M.sync_file_system, set_modification_time = M.set_modification_time, remove_empty_directory = M.remove_empty_directory, remove_file_or_link = M.remove_file_or_link, native_path_from_path = M.native_path_from_path, path_from_native_path = M.path_from_native_path }
	end

	return M
end
