-- What of bin/ and native/ is built from which pins, for .github/workflows/build-vendored.yml.
--
-- data/built_from_source/sources.txt is the pin: the version, address and SHA-256 of each download, checked when it's fetched (lua/built_from_source/pinned_downloads.lua). data/built_from_source/vendored.txt is the
-- record: for each unit that is in the repository, the pin it was built from, what built it, and the SHA-256 of each of its files. A unit is one library or
-- LuaJIT for one target.
--
--   bin/luajit lua/built_from_source/vendored.lua list                         every unit: "<target> <unit>"
--   bin/luajit lua/built_from_source/vendored.lua pin TARGET UNIT              its pin as it is in this tree
--   bin/luajit lua/built_from_source/vendored.lua stale                        the units whose pin isn't the recorded one, as list prints them
--   bin/luajit lua/built_from_source/vendored.lua matrix                       those as JSON for a workflow, each with the runner that builds it
--   bin/luajit lua/built_from_source/vendored.lua verify                       fails if a recorded file isn't there with its recorded SHA-256
--   bin/luajit lua/built_from_source/vendored.lua build TARGET UNIT OUT        builds it into OUT as it lies in the repository. Needs docker and curl
--   bin/luajit lua/built_from_source/vendored.lua place FOLDER BY              copies what build made (FOLDER/<unit>-<target>/...) into the tree and records it. Needs git
--   bin/luajit lua/built_from_source/vendored.lua record TARGET UNIT BY        records the unit as it is in this tree. Needs git, as pin, stale and matrix do
--
-- A unit's pin is a SHA-256 over: the lines of data/built_from_source/sources.txt it is built from, the line of the Alpine Linux it is built in, and the files of this
-- repository that go into it (ours in C, patches, headers). What builds (lua/built_from_source/native.lua, lua/built_from_source/luajit.lua, this one) is not in it, so that a change to one
-- of them doesn't make every binary anew: to build a unit again without a change of its pin, delete its lines from data/built_from_source/vendored.txt.
--
-- BY says what made the files: "by-hand" for what was in the repository before there was a record, and "run-<id>.<attempt>@<commit>" for a run of the workflow.
--
-- A build runs in the Alpine Linux that data/built_from_source/sources.txt pins, as lua/built_from_source/ffmpeg_build.lua and lua/built_from_source/image_encoder_build.lua do it, on a computer of the target's processor:
-- nothing is cross-compiled but what is for Windows (MinGW-w64) and LuaJIT for glibc (clang against Debian 8's packages). The packages that apk adds there
-- aren't pinned beyond Alpine's version; the build prints which ones it had.
local ROOT = arg[0]:match("^(.*)/lua/built_from_source/[^/]*$") or "."
local modules = dofile(ROOT .. "/lua/sandbox.lua").modules(ROOT .. "/lua/")
local programs = dofile(ROOT .. "/lua/script_host.lua")(ROOT, modules)
local sources = modules.load_file(ROOT .. "/lua/built_from_source/pinned_downloads.lua")()(programs)
local platforms = modules.load_file(ROOT .. "/lua/built_from_source/build_platforms.lua")()(programs)
local hash = modules.require("web.hash")
local fail, files, must, root = programs.fail, programs.files, programs.run_or_fail, programs.root
local RECORD = root .. "/data/built_from_source/vendored.txt"

local UNITS = {}
for target, units in ([[
	linux-x86_64: luajit zlib harfbuzz box3d ffmpeg ffmpeg_small sqlite tls colors languages
	linux-aarch64: luajit zlib harfbuzz box3d ffmpeg sqlite tls colors
	linux-gnu-x86_64: luajit
	linux-gnu-aarch64: luajit
	windows-x86_64: luajit win shut harfbuzz ffmpeg sqlite tls colors
]]):gmatch("(%S+): ([^\n]*)") do
	for unit in units:gmatch("%S+") do UNITS[#UNITS + 1] = { target = target, name = unit } end
end

local function add(list, more)
	for word in more:gmatch("%S+") do list[#list + 1] = word end
end
local LUAJIT = {
	["linux-x86_64"] = "bin/luajit-bin bin/ld-musl-x86_64.so.1", ["linux-aarch64"] = "bin/luajit-aarch64-bin bin/ld-musl-aarch64.so.1",
	["linux-gnu-x86_64"] = "bin/luajit-gnu-bin", ["linux-gnu-aarch64"] = "bin/luajit-gnu-aarch64-bin", ["windows-x86_64"] = "bin/luajit.exe bin/pdog.exe",
}
-- sources: the names in data/built_from_source/sources.txt it is built from. files: the files and folders of the repository that go into it. packages: what apk adds to build it
local FFMPEG = { sources = "zlib dav1d ffmpeg", files = "data/c/ffmpeg/source/ffmpeg.patch data/c/ffmpeg/source/comb.c data/c/ffmpeg/comb.h", packages = "meson nasm patch pkgconf" }
local KINDS = {
	zlib = { sources = "zlib" }, harfbuzz = { sources = "harfbuzz" }, box3d = { sources = "box3d" }, ffmpeg = FFMPEG, ffmpeg_small = FFMPEG,
	sqlite = { sources = "sqlite" },
	tls = { sources = "mbedtls", files = "data/c/tls/source/tls.c data/c/tls/source/tls_config.h data/c/tls" },
	-- data/c/linux: the kernel's headers, which Alpine's compiler doesn't bring
	colors = { sources = "tree-sitter zlib", files = "data/c/colors/source/colors.c data/c/colors data/c/linux" },
	languages = { sources = table.concat(sources.names("^arborium%-.*$"), " ") .. " tree-sitter-rust tree-sitter-markdown jinja2-parser jinja2-scanner" },
	win = { files = "data/c/win/source data/c/win" }, shut = { files = "data/c/shut/source/shut.c data/c/shut" },
}
local WINDOWS_COLORS = { sources = "tree-sitter musl", files = "data/c/colors/source/colors.c data/c/colors" }

-- -> { target, name, sources, files, packages, outputs, alpine }, lists of those above. outputs: the files and folders it consists of. alpine: the name in
-- data/built_from_source/sources.txt of the Alpine Linux it is built in
local function describe(target, name)
	local is_known = false
	for _, unit in ipairs(UNITS) do is_known = is_known or unit.target == target and unit.name == name end
	if not is_known then fail("no unit " .. tostring(name) .. " for " .. tostring(target)) end
	local is_windows = target:find("^windows%-") ~= nil
	local unit = { target = target, name = name, sources = {}, files = {}, packages = { "build-base", "curl" }, outputs = {}, alpine = target:find("%-aarch64$") and "alpine-aarch64" or "alpine" }
	if is_windows then add(unit.packages, "mingw-w64-gcc") end
	if name == "luajit" then
		add(unit.sources, "luajit")
		add(unit.outputs, LUAJIT[target])
		-- Shared by all targets, so if the build for one makes another one of these, verify fails for the others.
		add(unit.outputs, "bin/lua/jit")
		local arch = target:match("^linux%-gnu%-(.*)$")
		if arch then
			for _, package in ipairs({ "libc6-", "libc6-dev-", "libgcc-dev-", "linux-libc-dev-" }) do add(unit.sources, package .. arch) end
			add(unit.packages, "clang lld llvm")
		elseif is_windows then add(unit.files, "data/built_from_source/windows/pdog.c data/built_from_source/windows/pdog.ico data/built_from_source/windows/luajit.manifest") end
		return unit
	end
	local kind = is_windows and name == "colors" and WINDOWS_COLORS or KINDS[name]
	add(unit.sources, kind.sources or "")
	add(unit.files, kind.files or "")
	add(unit.packages, kind.packages or "")
	add(unit.outputs, "native/" .. target .. "/" .. (name == "languages" and name or is_windows and name .. ".dll" or name == "zlib" and "libz.so" or "lib" .. name .. ".so"))
	return unit
end

-- What git says of these files and folders, one path each, sorted
local function listed(options, paths)
	local words, all, last = { "git", "ls-files", "-z" }, {}, nil
	for _, list in ipairs({ options, { "--" }, paths }) do for _, word in ipairs(list) do words[#words + 1] = word end end
	for path in must(words, { working_directory = root, output = "text" }):gmatch("[^%z]+") do all[#all + 1] = path end
	table.sort(all)
	for index = #all, 1, -1 do
		if all[index] == last then table.remove(all, index) end
		last = all[index]
	end
	return all
end

local function pin_of(unit)
	local lines = {}
	for _, list in ipairs({ { unit.alpine }, unit.sources }) do
		for _, name in ipairs(list) do lines[#lines + 1] = "source " .. table.concat(sources.line(name) or fail("data/built_from_source/sources.txt has no " .. name), " ") .. "\n" end
	end
	-- Only what git has, so that nothing that happens to lie in the folder counts.
	if #unit.files > 0 then
		for _, path in ipairs(listed({}, unit.files)) do lines[#lines + 1] = "file " .. programs.sha256_hex_from_file(root .. "/" .. path) .. " " .. path .. "\n" end
	end
	return hash.hex_from_bytes(hash.sha256(table.concat(lines)))
end

-- The record's lines, each a list of its fields; no comments
local function record()
	local lines = {}
	for line in (files.find_file_type(RECORD) and programs.read_file(RECORD) or ""):gmatch("[^\n]+") do
		local fields = {}
		add(fields, line)
		if line:sub(1, 1) ~= "#" then lines[#lines + 1] = fields end
	end
	return lines
end

-- The units to build. Says of each on the standard error whether it is one.
local function stale()
	local recorded, all = {}, {}
	for _, line in ipairs(record()) do
		if line[1] == "unit" then recorded[line[2] .. " " .. line[3]] = line[4] end
	end
	for _, unit in ipairs(UNITS) do
		local pin, before = pin_of(describe(unit.target, unit.name)), recorded[unit.target .. " " .. unit.name]
		if pin == before then
			io.stderr:write("Skipping ", unit.name, " for ", unit.target, ": its pin (", pin, ") is already vendored\n")
		else
			io.stderr:write("Building ", unit.name, " for ", unit.target, ": its pin (", pin, ") isn't the vendored one (", before or "none", ")\n")
			all[#all + 1] = unit
		end
	end
	return all
end

local function record_unit(unit, by)
	-- What git has or would take
	local found = listed({ "--cached", "--others", "--exclude-standard" }, unit.outputs)
	for _, output in ipairs(unit.outputs) do
		local is_there = false
		for _, path in ipairs(found) do is_there = is_there or path == output or path:sub(1, #output + 1) == output .. "/" end
		if not is_there then fail(unit.name .. " for " .. unit.target .. " has no " .. output) end
	end
	local lines = { { "unit", unit.target, unit.name, pin_of(unit), by } }
	for _, path in ipairs(found) do lines[#lines + 1] = { "file", unit.target, unit.name, programs.sha256_hex_from_file(root .. "/" .. path), path } end
	for _, line in ipairs(record()) do
		if line[2] ~= unit.target or line[3] ~= unit.name then lines[#lines + 1] = line end
	end
	table.sort(lines, function(a, b)
		-- "unit" before "file"
		for _, field in ipairs({ 2, 3, 1, 5 }) do
			if a[field] ~= b[field] then
				if field == 1 then return a[1] > b[1] end
				return a[field] < b[field]
			end
		end
		return false
	end)
	for index, line in ipairs(lines) do lines[index] = table.concat(line, " ") .. "\n" end
	programs.replace_file(RECORD, "# What of bin/ and native/ was built from which pin, by what: lua/built_from_source/vendored.lua writes and explains it.\n" .. table.concat(lines))
end

local commands = {}
function commands.list()
	for _, unit in ipairs(UNITS) do print(unit.target .. " " .. unit.name) end
end
function commands.pin(target, name) print(pin_of(describe(target, name))) end
function commands.stale()
	for _, unit in ipairs(stale()) do print(unit.target .. " " .. unit.name) end
end
function commands.matrix()
	local all = stale()
	for index, unit in ipairs(all) do
		-- Each on a computer of its target's processor.
		all[index] = ('{"target":"%s","unit":"%s","os":"%s"}'):format(unit.target, unit.name, unit.target:find("%-aarch64$") and "ubuntu-24.04-arm" or "ubuntu-latest")
	end
	print("[" .. table.concat(all, ",") .. "]")
end
function commands.verify()
	if not files.find_file_type(RECORD) then
		print("nothing is recorded: there is no data/built_from_source/vendored.txt")
		return 0
	end
	local count, result = 0, 0
	for _, line in ipairs(record()) do
		if line[1] == "file" then
			local path, about = line[5], line[5] .. " (" .. line[3] .. " for " .. line[2] .. ")"
			count = count + 1
			if files.find_file_type(root .. "/" .. path) ~= "file" then
				io.stderr:write("FAIL ", about, " is recorded but isn't there\n")
				result = 1
			elseif programs.sha256_hex_from_file(root .. "/" .. path) ~= line[4] then
				io.stderr:write("FAIL ", about, " isn't the file that was recorded: somebody changed it without lua/built_from_source/vendored.lua\n")
				result = 1
			end
		end
	end
	if result == 0 then print("OK: " .. count .. " files are the recorded ones") end
	return result
end
function commands.build(target, name, out)
	local unit = describe(target, name)
	local own = platforms.host():match("%-(.*)$")
	if own ~= (unit.alpine == "alpine" and "x86_64" or "aarch64") then fail(name .. " for " .. target .. " is built on a computer of that processor, not on " .. own) end
	out = platforms.folder(out)
	programs.with_temporary_folder(function(work)
		local image = "pdog-build-" .. unit.alpine
		must({ "docker", "import", sources.download(unit.alpine, work), image }, { output = "text" })
		-- The repository can't be written from in there. JOBS: see lua/built_from_source/native.lua.
		must({ "docker", "run", "--rm", "-v", root .. ":/pdog:ro", "-v", out .. ":/out", "-e", "JOBS", image, "/pdog/bin/luajit", "/pdog/lua/built_from_source/vendored.lua", "inside", target, name })
	end)
	for _, output in ipairs(unit.outputs) do
		if not files.find_file_type(out .. "/" .. output) then fail("the build of " .. name .. " for " .. target .. " made no " .. output) end
	end
end
-- What build runs in the Alpine Linux: /pdog is the repository, /out is for what is made.
function commands.inside(target, name)
	local unit = describe(target, name)
	must({ "apk", "add", "--quiet", "--no-cache", unpack(unit.packages) })
	local packages = {}
	add(packages, must({ "apk", "info", "-v" }, { output = "text" }))
	table.sort(packages)
	print("Built with:\n" .. table.concat(packages, "\n"))
	if name == "luajit" then must(programs.create_luajit_command({ root .. "/lua/built_from_source/luajit.lua", "/out/bin", target }))
	else must(programs.create_luajit_command({ root .. "/lua/built_from_source/native.lua", "/out/native/" .. target, target, name })) end
	-- For whoever takes it from here, who isn't root: like chmod a+rX.
	local function open(path)
		local permission_bits, is_folder = assert(files.status(path)).permission_bits % 4096, files.find_file_type(path) == "dir"
		-- 0444, and 0111 if it's a folder or somebody can run it
		local wanted = bit.bor(permission_bits, 292, (is_folder or bit.band(permission_bits, 73) ~= 0) and 73 or 0)
		if wanted ~= permission_bits then assert(files.set_permissions(path, wanted)) end
		if is_folder then for _, entry in ipairs(programs.list_names(path)) do open(path .. "/" .. entry) end end
	end
	open("/out")
end
function commands.place(from, by)
	if files.find_file_type(from) ~= "dir" and files.find_file_type(assert(files.path_from_native_path(from))) ~= "dir" then fail("there is no " .. from) end
	from = assert(files.realpath(files.path_from_native_path(from)))
	for _, folder in ipairs(programs.list_names(from)) do
		if files.find_file_type(from .. "/" .. folder) == "dir" then
			local name, target = folder:match("^([^-]*)%-(.*)$")
			local unit = describe(target, name)
			local function put(below)
				for _, entry in ipairs(programs.list_names(from .. "/" .. folder .. below)) do
					local path = below .. "/" .. entry
					if files.find_file_type(from .. "/" .. folder .. path) == "dir" then put(path)
					else
						-- What carries a file between jobs drops whether it can be run: as git has it, and if git doesn't have it yet, like the others.
						local mode = must({ "git", "ls-files", "-s", "--", path:sub(2) }, { working_directory = root, output = "text" }):match("^%d%d%d(%d%d%d)")
							or (path:find("%.gz$") or path:find("%.txt$") or path:find("%.lua$")) and "644" or "755"
						programs.replace_file(root .. path, programs.read_file(from .. "/" .. folder .. path))
						assert(files.set_permissions(root .. path, tonumber(mode, 8)))
					end
				end
			end
			put("")
			record_unit(unit, by)
			print("placed " .. name .. " for " .. target)
		end
	end
end
function commands.record(target, name, by) record_unit(describe(target, name), by) end

local USAGE = { pin = "TARGET UNIT", build = "TARGET UNIT OUT", inside = "TARGET UNIT", place = "FOLDER BY", record = "TARGET UNIT BY" }
programs.run_main_and_exit("vendored.lua", function()
	local name = arg[1] or ""
	if not commands[name] then
		-- What stands at the top of this file
		for line in programs.read_file(root .. "/lua/built_from_source/vendored.lua"):gmatch("([^\n]*)\n") do
			if line:sub(1, 2) ~= "--" then break end
			io.stderr:write(line:sub(4), "\n")
		end
		return 1
	end
	local _, wanted = (USAGE[name] or ""):gsub("%S+", "")
	if #arg - 1 ~= wanted then fail(name .. " " .. (USAGE[name] or "takes nothing else")) end
	return commands[name](unpack(arg, 2))
end)
