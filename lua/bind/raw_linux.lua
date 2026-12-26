-- The parts of raw.lua that depend on the system, for Linux. Like raw.lua, it isn't type-checked and makes no decisions.
--
-- system(ffi) -> { errno, last_errno, move, open, protect, library, libc_image, channel_test }; raw_windows.lua has the same for Windows
--   errno[0] = 0: before a call. last_errno() -> why the last call failed
--   move(to, from, size): the ranges may overlap
--   open(path) -> read, close; or nil. read(address, size) -> the number of bytes read, 0 at the end
--   protect(path, name) -> an immutable copy of a file, or nil if it doesn't exist: { size, with_content(f), load(), close() }
--   library(): the symbols of the process
--   share(fd, size) -> the address of a file in memory (memfd) of that size, mapped until it's collected, and end_it(); or nil
--     if it has another size or can't be sealed. Its size can't change any more, as shortening it would kill the process.
--     end_it(): the file is given up, and zeros take its place
--   libc_image() -> bytes(from, count) of the C library as loaded in memory, or nil if its location is unknown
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
		long bind_lseek(int fd, long offset, int from) __asm__("lseek");
		typedef struct { const char *path; const uint8_t *base; const char *name; void *address; } bind_place;
		int bind_dladdr(const void *address, bind_place *place) __asm__("dladdr");
	]])
	local C = ffi.C
	local READ_AND_CLOEXEC = 0x80000
	-- errno: C's own variable for the thread that runs Lua. LuaJIT doesn't compile ffi.errno(0).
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

	-- If the program could write to a loaded library, it could change our code. So libraries are loaded from a sealed file
	-- in memory.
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

	function system.share(fd, size)
		local ADD_SEALS, SHRINK_AND_GROW, END = 1033, 6, 2
		local READ_AND_WRITE, SHARED, PRIVATE_FIXED_ANONYMOUS_NORESERVE = 3, 1, 0x4032
		if size <= 0 or C.bind_fcntl(fd, ADD_SEALS, cast("int", SHRINK_AND_GROW)) ~= 0 or tonumber(C.bind_lseek(fd, 0, END)) ~= size then
			return nil
		end
		local content = C.bind_mmap(nil, size, READ_AND_WRITE, SHARED, fd, 0)
		if cast("intptr_t", content) == -1 then
			return nil
		end
		ffi.gc(content, function(content)
			C.bind_munmap(content, size)
		end)
		return content, function()
			C.bind_mmap(content, size, READ_AND_WRITE, PRIVATE_FIXED_ANONYMOUS_NORESERVE, -1, 0)
		end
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

	-- is_channel(descriptor) -> whether it's a pipe or a socket, or was opened without write access, so that the
	-- kernel refuses writes by anyone who receives it. loaded: the C library, as returned by core.load
	function system.channel_test(loaded, constants)
		local stat, lstat, buffer = loaded.calls.stat, loaded.calls.lstat, loaded.new.stat(1)
		return function(number)
			local path = "/proc/self/fd/" .. ("%d"):format(number)
			-- The permissions of the link are those of the descriptor (tid_fd_update_inode in fs/proc/fd.c of Linux 7.3.5).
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
