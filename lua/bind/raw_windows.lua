-- The parts of raw.lua that depend on the system, for Windows. raw_linux.lua documents the functions. Like raw.lua, it isn't type-checked and makes no decisions.
--
-- Paths are in UTF-8, as set in the program's manifest (data/built_from_source/windows/luajit.manifest):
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
	-- LOAD_LIBRARY_SEARCH_SYSTEM32: dependencies of our libraries are only loaded from Windows itself, never from the working directory or PATH.
	kernel.bind_SetDefaultDllDirectories(0x800)
	local system = { build = "windows", last_errno = kernel.bind_GetLastError, move = kernel.bind_RtlMoveMemory }
	system.errno = setmetatable({}, { __newindex = function(_, _, code)
		kernel.bind_SetLastError(code)
	end })

	-- Lua code calls Windows itself through a library of ours (data/c/win/source), like any other library.
	function system.library()
		error("libraries of Windows aren't supported yet", 0)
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
		-- FILE_SHARE_READ, FILE_SHARE_WRITE and FILE_SHARE_DELETE.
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

	-- While a file is open with this sharing mode, it can't be written or replaced, and Windows itself prevents writing to loaded ones:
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
			-- LuaJIT uses names that contain a slash unchanged.
			return ffi.load(path)
		end
		return protected
	end

	function system.libc_image()
		return nil
	end
	-- Handles have access rights of their own, so no check is needed.
	function system.channel_test()
		return function()
			return false
		end
	end

	return system
end
