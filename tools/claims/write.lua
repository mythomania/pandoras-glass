-- Writes the claims that programs read from their sources, into data/c/claims:
--
--   bin/luajit tools/claims/write.lua <directory> [library [notes]]
--
-- The directory holds the sources, by the names below. Only needed when a source or a header changes.
local ROOT = arg[0]:match("^(.*)/tools/claims/[^/]*$") or "."
local SOURCES = {
	{ library = "libc", reader = "man-pages", directory = "manpages/", version = "man-pages 6d4c5b67b948",
		url = "https://git.kernel.org/pub/scm/docs/man-pages/man-pages.git" },
	{ library = "libc", reader = "syzkaller", directory = "syzkaller/", version = "syzkaller a52fedbfba45",
		url = "https://github.com/google/syzkaller" },
	-- The version is the hash that git has for the file.
	{ library = "libc", reader = "llvm", directory = "llvm/", version = "llvm 573a78150ff3",
		url = "https://github.com/llvm/llvm-project" },
	{ library = "libc", reader = "vala", directory = "vala/", version = "vala f9cc077c678b",
		url = "https://gitlab.gnome.org/GNOME/vala" },
	{ library = "harfbuzz", reader = "comments", directory = "harfbuzz-15.2.0/src/", version = "harfbuzz 15.2.0",
		url = "https://github.com/harfbuzz/harfbuzz" },
	-- What only the code says holds for this version alone.
	{ library = "box2d", reader = "checks", directory = "box2d-3.2.0/", version = "box2d 3.2.0", is_code = true, digit = "2",
		url = "https://github.com/erincatto/box2d" },
	{ library = "box3d", reader = "checks", directory = "box3d-0.1.0/", version = "box3d 0.1.0", is_code = true, digit = "3",
		url = "https://github.com/erincatto/box3d" },
}
-- `notes` as the last argument also prints what a reader saw and didn't understand.

local modules = dofile(ROOT .. "/lua/sandbox.lua").modules(ROOT .. "/lua/")
local readers = modules.load(ROOT .. "/tools/claims/readers.lua")(modules.require("bind.comments"),
	modules.load(ROOT .. "/tools/claims/checks.lua")())
local open_library = modules.require("bind.library")
local libraries = modules.require("bind.libraries")(ROOT .. "/")

local function read(path)
	local file = io.open(path, "rb")
	if not file then
		return nil
	end
	local text = file:read("*a")
	file:close()
	return text
end

local directory = assert(arg[1], "the directory of the sources is missing"):gsub("/?$", "/")
for _, source in ipairs(SOURCES) do
	if arg[2] and arg[2] ~= source.library then
		continue
	end
	local entry = {}
	for key, value in pairs(libraries[source.library]) do
		entry[key] = value
	end
	entry.claims = {}
	if source.library == "libc" then
		-- All of its headers but those that need others or that stand for another one.
		entry.headers = {}
		local names = io.popen("cd '" .. ROOT .. "/data/c/libc' && ls *.h sys/*.h")
		for name in names:lines() do
			if not name:match("^sys/(%a+)%.h$") or not ("kd vt soundcard quota acct"):find(name:match("^sys/(%a+)%.h$"), 1, true) then
				if name ~= "link.h" and name ~= "tgmath.h" then
					entry.headers[#entry.headers + 1] = name
				end
			end
		end
		names:close()
	end
	local library, trouble = open_library(entry, read, "linux-x86_64")
	assert(library, trouble and trouble.file .. ": " .. trouble.message)
	local found = {}
	readers[source.reader](function(path)
		return assert(read(directory .. source.directory .. path), source.directory .. path)
	end, function(path, ending)
		local names = {}
		local pipe = io.popen("LC_ALL=C ls '" .. directory .. source.directory .. path .. "'")
		for name in pipe:lines() do
			if name:sub(-#ending) == ending then
				names[#names + 1] = name
			end
		end
		pipe:close()
		return names
	end, library.header, function(name, params, place, list)
		local seen, lines = {}, {}
		for index, one in ipairs(params) do
			params[index] = one ~= "" and one or "_" .. index
		end
		for _, claim in ipairs(list) do
			if not seen[claim] then
				seen[claim] = true
				lines[#lines + 1] = claim
			end
		end
		if #lines > 0 then
			found[#found + 1] = { name = name, params = params, place = place, claims = lines, at = #found }
		end
	end, function(place, text)
		if arg[3] == "notes" then
			print("not understood", place, text)
		end
	end, source.digit)
	table.sort(found, function(a, b)
		if a.name ~= b.name then
			return a.name < b.name
		end
		return a.at < b.at
	end)
	local lines = { "-- What " .. source.version:match("%S+") .. " says, read by tools/claims/write.lua from " .. source.url,
		"-- Changes go into looked-up.claims, as this file is written again.", "" }
	local before
	for index, one in ipairs(found) do
		local head = one.name .. "(" .. table.concat(one.params, ", ") .. ")"
		if head ~= before and one.name ~= "" then
			lines[#lines + 1] = "--: function c." .. head
		end
		local indent = one.name ~= "" and "  " or ""
		if one.name ~= "" and not source.is_code then
			lines[#lines + 1] = '--:   from("' .. source.version .. '", "' .. one.place .. '")'
		end
		for _, claim in ipairs(one.claims) do
			lines[#lines + 1] = "--: " .. indent .. claim
			if one.name == "" then
				lines[#lines + 1] = (source.is_code and '--:   seen_in_code("' or '--:   documented("') .. source.version .. '", "' .. one.place .. '")'
			elseif source.is_code then
				lines[#lines + 1] = '--:     seen_in_code("' .. source.version .. '", "' .. one.place .. '")'
			end
		end
		before = head
		local following = found[index + 1]
		if one.name ~= "" and (not following or following.name .. "(" .. table.concat(following.params, ", ") .. ")" ~= head) then
			lines[#lines + 1] = "--: end"
		end
	end
	local name = ROOT .. "/data/c/claims/" .. source.library .. "/" .. source.reader .. ".claims"
	local file = assert(io.open(name, "wb"))
	file:write(table.concat(lines, "\n"), "\n")
	file:close()
	print(source.library, source.reader, #found)
end
