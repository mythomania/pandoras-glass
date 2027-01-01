-- Finding graphics drivers and what starts a program that loads them
-- (gpu.drivers), on machines made up here.
local drivers = require("gpu.drivers")
local support = ...

local eq, files = support.eq, support.files

-- n in `size` bytes, the lowest first.
local function word(n, size)
	local bytes = {}
	for i = 1, size do
		bytes[i] = string.char(n % 256)
		n = math.floor(n / 256)
	end
	return table.concat(bytes)
end

-- A library that needs `needs` and looks for it in `runpath`, with nothing in it but what says so.
local function library(needs, runpath, machine)
	local strings, section = "\0", ""
	local function text(s)
		local at = #strings
		strings = strings .. s .. "\0"
		return at
	end
	for _, name in ipairs(needs) do section = section .. word(1, 8) .. word(text(name), 8) end
	if runpath then section = section .. word(29, 8) .. word(text(runpath), 8) end
	-- Addresses aren't places in the file.
	local from, address = 64 + 2 * 56, 0x10000
	section = section .. word(5, 8) .. word(address + from, 8) .. word(10, 8) .. word(#strings, 8) .. word(0, 16)
	local function header(kind, at, size)
		return word(kind, 4) .. word(4, 4) .. word(at, 8) .. word(address + at, 8) .. word(0, 8) .. word(size, 8) .. word(size, 8)
			.. word(8, 8)
	end
	return "\127ELF\2\1" .. word(1, 10) .. word(3, 2) .. word(machine or 62, 2) .. word(1, 4) .. word(0, 8) .. word(64, 8) .. word(0, 8)
		.. word(0, 4) .. word(64, 2) .. word(56, 2) .. word(2, 2) .. word(0, 6)
		.. header(1, 0, from + #strings + #section) .. header(2, from + #strings, #section) .. strings .. section
end

-- A machine with these files and variables. links: where paths really lead
local function machine(contents, variables, links)
	return drivers({
		architecture = "x86_64",
		getenv = function(name) return (variables or {})[name] end,
		realpath = function(path) return links and links[path] or contents[path] and path or nil end,
		list_directory = function(dir)
			local list = {}
			for path in pairs(contents) do
				local name = path:sub(1, #dir + 1) == dir .. "/" and path:sub(#dir + 2)
				if name and not name:find("/") then list[#list + 1] = { name = name, file_type = "file" } end
			end
			table.sort(list, function(a, b) return a.name < b.name end)
			return #list > 0 and list or nil
		end,
		open_file_for_reading = function(path)
			local text = contents[path]
			if not text then return nil, "cannot open " .. path end
			return {
				size = function() return #text end, close = function() end,
				read_at = function(_, from, count)
					local own = text:sub(from + 1, from + count)
					return { size = function() return #own end, text = function(_, at, n) return own:sub(at + 1, at + n) end }
				end,
			}
		end,
	})
end

local function manifest(path, arch)
	return '{ "file_format_version": "1.0.1", "ICD": { "library_path": "' .. path .. '", "api_version": "1.3.0"'
		.. (arch and ', "library_arch": "' .. arch .. '"' or "") .. " } }"
end

local T = {}

function T.drivers_are_found_where_vulkan_looks_for_them()
	local found = machine({
		["/home/a/.local/share/vulkan/icd.d/own.json"] = manifest("/own.so"),
		["/usr/share/vulkan/icd.d/b.json"] = manifest("libvulkan_b.so", "64"),
		["/usr/share/vulkan/icd.d/a.json"] = manifest("../../../lib/libvulkan_a.so"),
		["/usr/share/vulkan/icd.d/a32.json"] = manifest("/usr/lib32/libvulkan_a.so", "32"),
		["/usr/share/vulkan/icd.d/broken.json"] = '{ "ICD": {',
		["/usr/share/vulkan/icd.d/readme.txt"] = manifest("/no.so"),
		["/usr/share/vulkan/icd.d/gone.json"] = manifest("/gone.so"),
		["/run/opengl-driver/share/vulkan/icd.d/a.json"] = manifest("/link/a.so"),
		["/own.so"] = "", ["/usr/lib/libvulkan_a.so"] = "",
	}, { HOME = "/home/a" }, { ["/usr/share/vulkan/icd.d/../../../lib/libvulkan_a.so"] = "/usr/lib/libvulkan_a.so",
		["/link/a.so"] = "/usr/lib/libvulkan_a.so" }).list()
	eq(table.concat(found, " "), "/usr/lib/libvulkan_a.so /own.so libvulkan_b.so")
end

function T.variables_say_which_drivers_there_are()
	local contents = { ["/x/1.json"] = manifest("/1.so"), ["/y/2.json"] = manifest("/2.so"), ["/z/vulkan/icd.d/3.json"] = manifest("/3.so"),
		["/1.so"] = "", ["/2.so"] = "", ["/3.so"] = "" }
	local function found(variables) return table.concat(machine(contents, variables).list(), " ") end
	eq(found({ VK_DRIVER_FILES = "/y/2.json:/x", VK_ICD_FILENAMES = "/z" }), "/2.so /1.so")
	eq(found({ VK_ICD_FILENAMES = "/x/1.json" }), "/1.so")
	eq(found({ XDG_DATA_DIRS = "/w:/z" }), "/3.so")
	eq(found({}), "")
end

function T.a_driver_says_with_which_c_library_it_starts()
	local contents = {
		["/usual.so"] = library({ "libdrm.so.2", "libc.so.6" }),
		["/elsewhere.so"] = library({ "libc.so.6" }, "/store/drm:/store/glibc"),
		["/store/glibc/ld-linux-x86-64.so.2"] = "",
		["/musl.so"] = library({ "libc.musl-x86_64.so.1" }),
		["/none.so"] = library({ "libm.so.6" }),
		["/arm.so"] = library({ "libc.so.6" }, nil, 183),
		["/cut.so"] = library({ "libc.so.6" }):sub(1, -40),
		["/text.so"] = "INPUT(libvulkan.so.1)",
	}
	local of = machine(contents).starter
	eq(of("/usual.so").loader, "/lib64/ld-linux-x86-64.so.2")
	eq(of("/usual.so").directory, nil)
	eq(of("/elsewhere.so").loader, "/store/glibc/ld-linux-x86-64.so.2")
	eq(of("/elsewhere.so").directory, "/store/glibc")
	eq(of("libvulkan_a.so").loader, "/lib64/ld-linux-x86-64.so.2")
	eq(of("/musl.so").libc, "musl")
	for path, why in pairs({ ["/none.so"] = "which C library", ["/arm.so"] = "another processor", ["/cut.so"] = "isn't whole",
		["/text.so"] = "no library", ["/gone.so"] = "cannot open" }) do
		local starter, reason = of(path)
		eq(starter, nil, path)
		assert(reason:find(why, 1, true), path .. ": " .. reason)
	end
end

function T.the_second_luajit_needs_no_more_than_glibc()
	local bin = support.root .. "/bin/"
	for _, name in ipairs({ "luajit-gnu-bin", "luajit-gnu-aarch64-bin" }) do
		local text = files.read_file(bin .. name)
		-- The oldest glibc with which it starts: docs/screens.md, section 2.
		for major, minor in text:gmatch("GLIBC_(%d+)%.(%d+)") do
			assert(major == "2" and tonumber(minor) <= 17, name .. " needs glibc " .. major .. "." .. minor)
		end
		assert(text:find("GLIBC_2", 1, true) and text:find("LuaJIT 2.1", 1, true))
	end
end

return T
