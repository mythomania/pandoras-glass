-- Finds the Vulkan drivers of this machine, and what starts a program that can
-- load them: a driver is built for the machine's own C library, which isn't
-- the one this program runs with (docs/screens.md, section 2).
--
--   drivers(outside) -> { list, starter }. outside, a Machine: list_directory, realpath
--     and open are those of linux.files; getenv; architecture: "x86_64" or
--     "aarch64"
--   list() -> the paths of the drivers' libraries, each once, in the order in
--     which Vulkan's own loader would find them
--   starter(library) -> a Starter, or nil and why there is none
--
-- Where drivers say that they are there, and what a manifest contains:
-- https://github.com/KhronosGroup/Vulkan-Loader/blob/main/docs/LoaderDriverInterface.md,
-- "Driver Discovery on Linux" and "Driver Manifest File Format".
local file_system = require("files.file_system")
local paths = require("path")

--: local File = file_system.OpenFile
local Machine = {} --: is_interface(Machine)
function Machine.list_directory(directory_path)
	--: is(directory_path, String)
	--: returns(Optional(List(paths.DirectoryEntry)), Optional(String))
end
function Machine.realpath(file_path)
	--: is(file_path, String)
	--: returns(Optional(String), Optional(String))
end
function Machine.open_file_for_reading(file_path)
	--: is(file_path, String)
	--: returns(Optional(File), Optional(String))
end
function Machine.getenv(variable_name)
	--: is(variable_name, String)
	--: returns(Optional(String))
end
Machine.architecture = {} --: is_interface_field(Machine.architecture, String)
-- libc: "glibc" or "musl", which the driver is built for. loader: the program
-- that starts others with that C library. directory: where that library is, if
-- the loader doesn't know it by itself.
--: Starter = { libc = String, loader = String, directory = Optional(String) }

-- The program that a program for glibc names as its loader.
-- https://sourceware.org/glibc/wiki/ABIList
local LOADERS = { x86_64 = "ld-linux-x86-64.so.2", aarch64 = "ld-linux-aarch64.so.1" }
local USUAL = { x86_64 = "/lib64/ld-linux-x86-64.so.2", aarch64 = "/lib/ld-linux-aarch64.so.1" }
local MACHINES = { x86_64 = 62, aarch64 = 183 }
-- NixOS builds Vulkan's loader to look here, too (SYSCONFDIR):
-- https://github.com/NixOS/nixpkgs/blob/master/pkgs/by-name/vu/vulkan-loader/package.nix
local NIXOS = "/run/opengl-driver/share"
-- A driver without manifests of this size is none, and nothing larger is read.
local LARGEST_MANIFEST = 65536

-- What a library needs, and where it looks for that: the "dynamic section" of
-- https://refspecs.linuxfoundation.org/elf/gabi4+/ch5.dynamic.html
local DYNAMIC, LOADED = 2, 1
local NEEDED, STRINGS, STRINGS_SIZE, RPATH, RUNPATH = 1, 5, 10, 15, 29

local function number(text, at, size)
	--: is(text, String)
	--: is(at, Number)
	--: is(size, Number)
	--: returns(Number)
	local value = 0
	for i = size, 1, -1 do value = value * 256 + (text:byte(at + i) or 0) end
	return value
end

return function(outside)
	--: is(outside, Machine)
	local M = {}

	-- Bytes [from, from + count) of a file, or nil if it has fewer.
	local function part(file, from, count)
		--: is(file, File)
		--: is(from, Number)
		--: is(count, Number)
		local size = file:size() or 0
		if not (from >= 0 and count >= 0 and from + count <= size) then return nil end
		local bytes = file:read_at(from, count)
		if not bytes or bytes:size() < count then return nil end
		return bytes:text(0, count)
	end

	-- What the file says that it needs and where that is, or nil and why not.
	local function dynamic(file)
		--: is(file, File)
		local head = part(file, 0, 64)
		if not head or head:sub(1, 6) ~= "\127ELF\2\1" then return nil, "it is no library for a machine with 64 bits" end
		if number(head, 18, 2) ~= MACHINES[outside.architecture] then return nil, "it is built for another processor" end
		local step, count = number(head, 54, 2), number(head, 56, 2)
		local entries = step >= 56 and part(file, number(head, 32, 8), step * count)
		if not entries then return nil, "it isn't whole" end
		local loaded, section = {}, nil
		--: is(loaded, List({ from = Number, address = Number, size = Number }))
		--: is(section, Optional(String))
		for i = 0, count - 1 do
			local at = i * step
			local kind, from, address, size = number(entries, at, 4), number(entries, at + 8, 8), number(entries, at + 16, 8),
				number(entries, at + 32, 8)
			if kind == LOADED then
				loaded[#loaded + 1] = { from = from, address = address, size = size }
			elseif kind == DYNAMIC then
				section = part(file, from, size)
			end
		end
		if not section then return nil, "it isn't whole" end
		local values, needs = {}, {}
		--: is(values, Map(Number, Number))
		--: is(needs, List(Number))
		for at = 0, #section - 16, 16 do
			local tag, value = number(section, at, 8), number(section, at + 8, 8)
			if tag == 0 then break end
			if tag == NEEDED then needs[#needs + 1] = value else values[tag] = value end
		end
		local address, size = values[STRINGS] or 0, values[STRINGS_SIZE] or 0
		local strings = nil
		--: is(strings, Optional(String))
		for _, one in ipairs(loaded) do
			if address >= one.address and address + size <= one.address + one.size then
				strings = part(file, address - one.address + one.from, size)
			end
		end
		if not strings then return nil, "it isn't whole" end
		local all = strings
		local function text(at)
			--: is(at, Optional(Number))
			--: returns(String)
			return at and all:match("^[^%z]*", at + 1) or ""
		end
		local names = {}
		--: is(names, Map(String, Boolean))
		for _, at in ipairs(needs) do names[text(at)] = true end
		return { needs = names, directories = text(values[RUNPATH] or values[RPATH]) }
	end

	local function directories()
		local list = {}
		--: is(list, List(String))
		local function add(text, fallback)
			--: is(text, Optional(String))
			--: is(fallback, String)
			--: returns()
			for dir in ((text and text ~= "") and text or fallback):gmatch("[^:]+") do
				list[#list + 1] = paths.join(dir, "vulkan/icd.d")
			end
		end
		local home = outside.getenv("HOME") or ""
		add(outside.getenv("XDG_CONFIG_HOME"), home ~= "" and home .. "/.config" or "")
		add(outside.getenv("XDG_CONFIG_DIRS"), "/etc/xdg")
		add(NIXOS, "")
		add("/etc", "")
		add(outside.getenv("XDG_DATA_HOME"), home ~= "" and home .. "/.local/share" or "")
		add(outside.getenv("XDG_DATA_DIRS"), "/usr/local/share:/usr/share")
		return list
	end

	local function manifests()
		local list = {}
		--: is(list, List(String))
		-- Returns whether it is a directory.
		local function add(dir)
			--: is(dir, String)
			--: returns(Boolean)
			local entries = outside.list_directory(dir)
			for _, entry in ipairs(entries or {}) do
				if entry.name:find("%.json$") then list[#list + 1] = paths.join(dir, entry.name) end
			end
			return entries ~= nil
		end
		local named = outside.getenv("VK_DRIVER_FILES") or outside.getenv("VK_ICD_FILENAMES")
		if named and named ~= "" then
			for one in named:gmatch("[^:]+") do
				if not add(one) then list[#list + 1] = one end
			end
			return list
		end
		for _, dir in ipairs(directories()) do add(dir) end
		return list
	end

	-- The library that a manifest names, or nil if this isn't one that could be
	-- used here.
	local function library_of(manifest)
		--: is(manifest, String)
		--: returns(Optional(String))
		local file = outside.open_file_for_reading(manifest)
		if not file then return nil end
		local size = file:size() or 0
		local text = size <= LARGEST_MANIFEST and part(file, 0, size) or ""
		file:close()
		local named = text:match('"library_path"%s*:%s*"([^"\\]+)"')
		if not named or text:match('"library_arch"%s*:%s*"([^"]*)"') == "32" then return nil end
		-- A name alone is looked up by the C library that loads it. Any other path
		-- that isn't absolute starts at the manifest.
		if not named:find("/", 1, true) or named:sub(1, 1) == "/" then return named end
		return paths.join(paths.dirname(manifest), named)
	end

	function M.list()
		local list, seen = {}, {}
		--: is(list, List(String))
		--: is(seen, Map(String, Boolean))
		for _, manifest in ipairs(manifests()) do
			local library = library_of(manifest)
			local real = library
			if library and library:find("/", 1, true) then real = outside.realpath(library) end
			if real and not seen[real] then
				seen[real] = true
				list[#list + 1] = real
			end
		end
		return list
	end

	function M.starter(library)
		--: is(library, String)
		--: returns(Optional(Starter), Optional(String))
		local name, usual = LOADERS[outside.architecture] or "", USUAL[outside.architecture] or ""
		-- Only the machine's C library knows where that is, so it's an ordinary one.
		if not library:find("/", 1, true) then return { libc = "glibc", loader = usual } end
		local file, why = outside.open_file_for_reading(library)
		if not file then return nil, why end
		local about, wrong = dynamic(file)
		file:close()
		if not about then return nil, library .. ": " .. (wrong or "") end
		if about.needs["libc.musl-" .. outside.architecture .. ".so.1"] then return { libc = "musl", loader = "" } end
		if not about.needs["libc.so.6"] then return nil, library .. ": it doesn't say which C library it needs" end
		-- A system that keeps several C libraries has the driver say which is its own.
		for dir in about.directories:gmatch("[^:]+") do
			local loader = dir:sub(1, 1) == "/" and outside.realpath(paths.join(dir, name))
			if loader then return { libc = "glibc", loader = loader, directory = paths.dirname(loader) } end
		end
		return { libc = "glibc", loader = usual }
	end

	return M
end
