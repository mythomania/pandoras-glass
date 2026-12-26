-- What raw.lua needs of the system, for Linux. Like raw.lua, no type checker reads it, and it decides nothing.
--
-- system(ffi) -> { errno, last_errno, move, open, protect, library, libc_image, channel_test }; raw_windows.lua has the same for Windows
--   errno[0] = 0: before a call. last_errno() -> why the last call failed
--   move(to, from, size): bytes that may overlap
--   open(path) -> read, close; or nil. read(address, size) -> how many bytes, 0 at the end
--   protect(path, name) -> a file that nobody can change any more, or nil if there's none: { size, with_content(f), load(), close() }
--   library(): what is in the process, by name
--   libc_image() -> bytes(from, count) of the C library as it is in memory, or nil if nobody knows where that is
return function(ffi)
	local cast, C_string = ffi.cast, ffi.string
	ffi.cdef([[
		int bind_memfd_create(const char *name, unsigned int flags) __asm__("memfd_create");
		int bind_fcntl(int fd, int command, ...) __asm__("fcntl");
		int bind_close(int fd) __asm__("close");
		int *bind_errno(void) __asm__("__errno_location");
		void *bind_memmove(void *to, const void *from, size_t n) __asm__("memmove");
		int bind_open(const char *path, int flags, ...) __asm__("open");
		long bind_read(int fd, void *bytes, size_t n) __asm__("read");
		long bind_sendfile(int to, int from, long *offset, size_t n) __asm__("sendfile");
		void *bind_mmap(void *address, size_t n, int protection, int flags, int fd, long offset) __asm__("mmap");
		int bind_munmap(void *address, size_t n) __asm__("munmap");
		typedef struct { const char *path; const uint8_t *base; const char *name; void *address; } bind_place;
		int bind_dladdr(const void *address, bind_place *place) __asm__("dladdr");
	]])
	local C = ffi.C
	local READ_AND_CLOEXEC = 0x80000
	-- errno: where C has it, for the thread that runs Lua. LuaJIT doesn't compile ffi.errno(0).
	local system = { errno = C.bind_errno(), last_errno = ffi.errno, move = C.bind_memmove }

	function system.library()
		return C
	end

	function system.open(path)
		local fd = C.bind_open(path, READ_AND_CLOEXEC)
		if fd < 0 then
			return nil
		end
		return function(address, size)
			return math.max(tonumber(C.bind_read(fd, address, size)), 0)
		end, function()
			C.bind_close(fd)
		end
	end

	-- A program that could write to a library that is loaded would write our code. So it's loaded from a file that is only
	-- in memory, and sealed.
	function system.protect(path, name)
		local CLOEXEC_AND_SEALING, ADD_SEALS, ALL_SEALS = 3, 1033, 15
		local READ, PRIVATE = 1, 2
		local from = C.bind_open(path, READ_AND_CLOEXEC)
		if from < 0 then
			return nil
		end
		local fd = C.bind_memfd_create(name, CLOEXEC_AND_SEALING)
		local size, count = 0, 0
		repeat
			count = fd < 0 and -1 or tonumber(C.bind_sendfile(fd, from, nil, 2 ^ 30))
			size = size + math.max(count, 0)
		until count <= 0
		C.bind_close(from)
		if count < 0 or C.bind_fcntl(fd, ADD_SEALS, cast("int", ALL_SEALS)) ~= 0 then
			C.bind_close(fd)
			error("the library " .. name .. " can't be copied to protected memory", 0)
		end
		local file = { size = size }
		function file.with_content(f)
			local content = size > 0 and C.bind_mmap(nil, size, READ, PRIVATE, fd, 0)
			if not content or cast("intptr_t", content) == -1 then
				return ""
			end
			local result = f(content)
			C.bind_munmap(content, size)
			return result
		end
		function file.close()
			C.bind_close(fd)
			fd = -1
		end
		function file.load()
			return ffi.load("/proc/self/fd/" .. fd)
		end
		return file
	end

	function system.libc_image()
		local place = ffi.new("bind_place")
		if C.bind_dladdr(cast("const void *", C.bind_memmove), place) == 0 then
			return nil
		end
		return function(from, count)
			return C_string(place.base + from, count)
		end
	end

	-- is_channel(descriptor) -> whether it's of a pipe or a socket, or was opened without the right to write, so that the
	-- kernel refuses that to everybody who gets it. loaded: the C library, as core.load gives it
	function system.channel_test(loaded, constants)
		local stat, lstat, buffer = loaded.calls.stat, loaded.calls.lstat, loaded.new.stat(1)
		return function(number)
			local path = "/proc/self/fd/" .. ("%d"):format(number)
			-- The link itself says what the descriptor may do (tid_fd_update_inode in fs/proc/fd.c of Linux 7.3.5).
			if not lstat(path, buffer) or bit.band(buffer:get_st_mode(0), constants.S_IFMT) ~= constants.S_IFLNK then
				return false
			elseif bit.band(buffer:get_st_mode(0), constants.S_IWUSR) == 0 then
				return true
			elseif not stat(path, buffer) then
				return false
			end
			local kind = bit.band(buffer:get_st_mode(0), constants.S_IFMT)
			return kind == constants.S_IFIFO or kind == constants.S_IFSOCK
		end
	end

	return system
end
