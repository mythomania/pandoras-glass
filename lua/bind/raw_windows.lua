-- What raw.lua needs of the system, for Windows: what raw_linux.lua gives, where it's described. Like raw.lua, no type checker reads it, and it decides nothing.
--
-- Paths are in UTF-8, as the program says in its manifest (tools/windows/luajit.manifest):
-- https://learn.microsoft.com/en-us/windows/apps/design/globalizing/use-utf8-code-page
return function(ffi)
	local cast = ffi.cast
	ffi.cdef([[
		void *bind_CreateFileA(const char *path, uint32_t access, uint32_t sharing, void *security, uint32_t how, uint32_t flags, void *like) __asm__("CreateFileA");
		int bind_ReadFile(void *file, void *bytes, uint32_t size, uint32_t *count, void *overlapped) __asm__("ReadFile");
		int bind_CloseHandle(void *handle) __asm__("CloseHandle");
		int bind_SetFilePointerEx(void *file, int64_t distance, int64_t *place, uint32_t from) __asm__("SetFilePointerEx");
		uint32_t bind_GetLastError(void) __asm__("GetLastError");
		void bind_SetLastError(uint32_t code) __asm__("SetLastError");
		int bind_SetDefaultDllDirectories(uint32_t flags) __asm__("SetDefaultDllDirectories");
		void bind_RtlMoveMemory(void *to, const void *from, size_t n) __asm__("RtlMoveMemory");
	]])
	local kernel = ffi.load("kernel32")
	-- LOAD_LIBRARY_SEARCH_SYSTEM32: a library of ours that names others gets those of Windows, and never one from the working directory or PATH.
	kernel.bind_SetDefaultDllDirectories(0x800)
	local system = { build = "windows", last_errno = kernel.bind_GetLastError, move = kernel.bind_RtlMoveMemory }
	system.errno = setmetatable({}, { __newindex = function(_, _, code)
		kernel.bind_SetLastError(code)
	end })

	-- In these, each function is looked for in turn.
	local NAMES = { "kernel32", "advapi32", "ws2_32", "bcrypt", "user32", "gdi32", "shell32", "ole32", "userenv" }
	local all = nil
	function system.library()
		if not all then
			all = {}
			for index, name in ipairs(NAMES) do
				all[index] = ffi.load(name)
			end
		end
		local function get(library, name)
			return library[name]
		end
		return setmetatable({}, { __index = function(self, name)
			for _, library in ipairs(all) do
				local ok, found = pcall(get, library, name)
				if ok then
					self[name] = found
					return found
				end
			end
			error("Windows has no " .. name, 0)
		end })
	end

	local GENERIC_READ, FILE_SHARE_READ, OPEN_EXISTING = 0x80000000, 1, 3
	local count = ffi.new("uint32_t[1]")
	-- sharing: what others may do with the file while it's open here
	local function open(path, sharing)
		local file = kernel.bind_CreateFileA(path, GENERIC_READ, sharing, nil, OPEN_EXISTING, 0, nil)
		return cast("intptr_t", file) ~= -1 and file or nil
	end
	local function read(file, address, size)
		return kernel.bind_ReadFile(file, address, size, count, nil) ~= 0 and count[0] or 0
	end

	function system.open(path)
		-- All of FILE_SHARE_READ, FILE_SHARE_WRITE and FILE_SHARE_DELETE.
		local file = open(path, 7)
		if not file then
			return nil
		end
		return function(address, size)
			return read(file, address, size)
		end, function()
			kernel.bind_CloseHandle(file)
		end
	end

	-- Nobody can write to a file or replace it while it's open like this, and Windows itself keeps others from writing to one that is loaded:
	-- https://learn.microsoft.com/en-us/windows/win32/fileio/creating-and-opening-files
	function system.protect(path)
		local file = open(path, FILE_SHARE_READ)
		if not file then
			return nil
		end
		local place = ffi.new("int64_t[1]")
		kernel.bind_SetFilePointerEx(file, 0, place, 2)
		local size = tonumber(place[0])
		local protected = { size = size }
		function protected.with_content(f)
			local content, filled = ffi.new("uint64_t[?]", math.ceil(size / 8) + 1), 0
			kernel.bind_SetFilePointerEx(file, 0, nil, 0)
			while filled < size do
				local more = read(file, cast("char *", content) + filled, math.min(size - filled, 2 ^ 30))
				if more == 0 then
					return ""
				end
				filled = filled + more
			end
			return f(content)
		end
		function protected.close()
			if file then
				kernel.bind_CloseHandle(file)
			end
			file = nil
		end
		function protected.load()
			-- With a slash in it, LuaJIT takes a name as it is.
			return ffi.load(path)
		end
		return protected
	end

	function system.libc_image()
		return nil
	end
	-- Handles say what they are for themselves, so nothing is asked for one.
	function system.channel_test()
		return function()
			return false
		end
	end

	return system
end
