-- Finds the C library that a library of this system was built for: our own LuaJIT has another one (docs/c.md, "Where a library and its headers come
-- from"), so whoever loads such a library is started with this one's loader.
--
--   loaders(files, architecture) -> find(path) -> the path of the loader, or nil and why. files: linux.files; path: of the library, or only its name
--     "ours": as the loader, if it was built for ours
local linux_files = require("linux.files")

local NAMES = { x86_64 = "ld-linux-x86-64.so.2", aarch64 = "ld-linux-aarch64.so.1" }
-- Where distributions have it: the ABI's own place first (x86-64 psABI 5.2.1; Debian and Fedora link to it from there).
local USUAL = { "/lib64/", "/lib/", "/usr/lib64/", "/usr/lib/" }
local NEEDED, RUNPATH, RPATH, STRINGS = 1, 29, 15, 5


return function(files, architecture)
	--: is(files, linux_files.M)
	--: is(architecture, String)
	local name = NAMES[architecture] or ""

	-- What the library says: which others it needs, and where it looks for them. Its dynamic section, ELF-64, little-endian.
	local function asks(file)
		--: is(file, linux_files.File)
		local function bytes(at, count)
			local view = file:read_at(at, count)
			return view and view:text(0, view:size()) or ""
		end
		local function number(text, at, size)
			--: is(text, String); is(at, Number); is(size, Number)
			--: returns(Number)
			local value = 0
			for index = at + size, at + 1, -1 do value = value * 256 + (text:byte(index) or 0) end
			return value
		end
		local head = bytes(0, 64)
		if head:sub(1, 6) ~= "\127ELF\2\1" then return nil end
		local size, count = number(head, 54, 2), number(head, 56, 2)
		local segments = bytes(number(head, 32, 8), size * count)
		local dynamic = ""
		local loaded = {}
		--: is(loaded, List({ from = Number, at = Number, size = Number }))
		for index = 0, count - 1 do
			local at = index * size
			local kind, place, address, length = number(segments, at, 4), number(segments, at + 8, 8), number(segments, at + 16, 8), number(segments, at + 32, 8)
			if kind == 2 then dynamic = bytes(place, length) end
			if kind == 1 then loaded[#loaded + 1] = { from = place, at = address, size = length } end
		end
		local strings, needs, paths = 0, {}, {}
		--: is(needs, List(Number)); is(paths, List(Number))
		for at = 0, #dynamic - 16, 16 do
			local tag, value = number(dynamic, at, 8), number(dynamic, at + 8, 8)
			if tag == NEEDED then needs[#needs + 1] = value end
			if tag == RUNPATH or tag == RPATH then paths[#paths + 1] = value end
			if tag == STRINGS then strings = value end
		end
		for _, part in ipairs(loaded) do
			if strings >= part.at and strings < part.at + part.size then
				strings = strings - part.at + part.from
				break
			end
		end
		local function texts(list)
			--: is(list, List(Number))
			--: returns(List(String))
			local found = {}
			for index, at in ipairs(list) do found[index] = bytes(strings + at, 16384):match("^[^%z]*") or "" end
			return found
		end
		return { needs = texts(needs), paths = texts(paths) }
	end

	local function find(path)
		--: is(path, String)
		--: returns(Optional(String), Optional(String))
		local file = path:sub(1, 1) == "/" and files.open_file_for_reading(path) or nil
		if file then
			local said = asks(file)
			file:close()
			if not said then return nil, path .. " isn't a 64-bit library" end
			for _, need in ipairs(said.needs) do
				if need:find("^libc%.musl") then return "ours" end
			end
			for _, one in ipairs(said.paths) do
				for directory in one:gmatch("[^:]+") do
					if files.find_file_type(directory .. "/" .. name) then return directory .. "/" .. name end
				end
			end
		end
		for _, directory in ipairs(USUAL) do
			-- NixOS has one there that only says that it isn't meant to be used.
			local real = files.realpath(directory .. name)
			if real and not real:find("stub-ld", 1, true) then return real end
		end
		return nil, "this system has no " .. name
	end
	return find
end
