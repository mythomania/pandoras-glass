-- Runs the tests:
--
--   bin/luajit tests/run.lua [pattern ...]
--
-- Each tests/*_test.lua returns a table of test functions by name; a test
-- fails by raising an error. With patterns, only tests whose "file: name"
-- contains one of them run. Prints each failure, what was skipped as something
-- it needs isn't there, and a summary, and exits non-zero when any test fails.
-- With TESTS_PART=2/5 in the environment, only the second of five parts of these.
-- tests/all runs all of them, several at the same time.
--
-- The tests run inside, as the library does. Each file is handed what
-- tests/support.lua returns, which is made from what this file hands it.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
if not os.getenv("TESTS_APART") then
	-- Again, as the same process, where no test can reach what the person has.
	local ffi = require("ffi")
	ffi.cdef('int tests_execv(const char *path, const char *const *words) __asm__("execv")')
	local words = { here .. "/apart", here .. "/../bin/luajit", unpack(arg, 0) }
	ffi.C.tests_execv(words[1], ffi.new("const char *[?]", #words + 1, words))
	error("tests/apart can't be run")
end
local root = here .. "/.."
local dump = string.dump
local sandbox = dofile(root .. "/lua/sandbox.lua")
local library = sandbox.modules(root .. "/lua/")
local modules = sandbox.modules(here .. "/", library)

local function wanted(label)
	if #arg == 0 then return true end
	for _, p in ipairs(arg) do
		if label:find(p, 1, true) then return true end
	end
	return false
end

-- The lines a shell command prints; "$1" in it is argument.
local function lines(command, argument)
	local p = io.popen("set -- '" .. argument:gsub("'", "'\\''") .. "'; " .. command)
	local list = {}
	for line in p:lines() do list[#list + 1] = line end
	p:close()
	return list
end

local arch = ({ x64 = "x86_64", arm64 = "aarch64" })[jit.arch]
local support = modules.load(here .. "/support.lua")({
	root = root, ffi = require("ffi"), jit_off = jit.off, jit_flush = jit.flush, clock = os.clock, collectgarbage = collectgarbage,
	library = library.require, compile = loadstring, architecture = arch,
	read = function(path)
		local file = io.open(path, "rb")
		local bytes = file and file:read("*a")
		if file then file:close() end
		return bytes
	end,
	remove = function(...)
		for _, path in ipairs({ ... }) do assert(os.remove(path)) end
	end,
	example = function(name) return library.load(root .. "/examples/" .. name .. ".lua")() end,
	library_files = lines('cd "$1" && find . -name "*.lua" ! -name computer.lua ! -name linux.lua ! -name windows.lua ! -name sandbox.lua ! -path ./locked/start.lua ! -path ./things/helping_start.lua ! -path ./files/disk_start.lua ! -path ./finding/filing_start.lua ! -path ./linux/terminal_keeper_start.lua ! -path ./loose/start.lua ! -path ./apart/start.lua ! -path ./apart/gir.lua ! -path ./apart/alsa.lua ! -path ./apart/archives.lua ! -path ./apart/database.lua', root .. "/lua"),
	-- Modules whose files are { [path] = source }, and the bytecode of a source.
	sandbox = function(files) return sandbox.modules("", nil, function(path) return files[path] end) end,
	bytecode = function(source) return dump(loadstring(source)) end,
})
local function quoted(text) return "'" .. text:gsub("'", "'\\''") .. "'" end
-- A new directory for what a test hands another program, which it takes away
-- itself: { path, write(name, text), read(name), remove() }.
function support.directory()
	local path = lines("mktemp -d", "")[1]
	assert(path and path:find("^/.*/tmp%."), "no directory for the test")
	return { path = path,
		write = function(name, text)
			local file = assert(io.open(path .. "/" .. name, "wb"))
			file:write(text)
			file:close()
		end,
		read = function(name)
			local file = assert(io.open(path .. "/" .. name, "rb"))
			local text = file:read("*a")
			file:close()
			return text
		end,
		remove = function() os.execute("rm -r " .. quoted(path)) end }
end
-- Seconds for a program that notices itself if something doesn't come (PATIENCE in tests/driver.js), or that has a set amount
-- to do: only for one that does neither any more, as nobody knows how busy the computer is.
support.LONGEST = 1800
-- Runs a program for at most so many seconds -> whether it went well, and all it printed.
function support.run(seconds, ...)
	local words = { "timeout", "-k", "5", tostring(seconds) }
	for _, word in ipairs({ ... }) do words[#words + 1] = quoted(word) end
	local printed = lines(table.concat(words, " ") .. " 2>&1; echo $?", "")
	local status = table.remove(printed)
	return status == "0", table.concat(printed, "\n")
end
-- Where a program is: what the environment variable says, or the first of names in PATH; nil if there is none.
function support.program(variable, ...)
	local path = os.getenv(variable)
	if path and path ~= "" then return path end
	for _, name in ipairs({ ... }) do
		path = name ~= "" and lines('command -v "$1"', name)[1] or nil
		if path then return path end
	end
end
-- Likewise a directory, or the first of these that has this file in it.
function support.directory_of(variable, file, ...)
	for _, path in ipairs({ os.getenv(variable) or "", ... }) do
		local found = path ~= "" and io.open(path .. "/" .. file, "rb")
		if found then
			found:close()
			return path
		end
	end
end
-- Where an error was, for a test that has to clean up before it passes it on.

support.traceback = debug.traceback
-- A number that whoever runs the tests can set in the environment.
function support.setting(variable, usual) return tonumber(os.getenv(variable)) or usual end
-- A file that something made, loaded as the files here are -> what it returned.
function support.made(path) return modules.load(path)() end
-- Ends a test that can't run here.
function support.skip(why) error({ skipped = why }, 0) end
support.compositor = modules.load(here .. "/compositor.lua")(support)

local part, parts = (os.getenv("TESTS_PART") or "1/1"):match("^(%d+)/(%d+)$")
part, parts = tonumber(part), tonumber(parts)
assert(part and part >= 1 and part <= parts, "TESTS_PART is written like 2/5")
local count = 0
local passed, failed, skipped = 0, 0, 0
-- Those in tests/vm change the computer that they run on, so only tests/in_vm runs them, in one that is made up.
local own = os.getenv("TESTS_IN_VM") and here .. "/vm" or here
for _, file in ipairs(lines('ls "$1"', own)) do
	if file:match("_test%.lua$") then
		local tests = modules.load(own .. "/" .. file)(support)
		local names = {}
		for name in pairs(tests) do names[#names + 1] = name end
		table.sort(names)
		for _, name in ipairs(names) do
			local label = file:gsub("_test%.lua$", "") .. ": " .. name
			local is_wanted = wanted(label)
			if is_wanted then count = count + 1 end
			if is_wanted and count % parts == part % parts then
				local ok, err = xpcall(tests[name], function(e) return type(e) == "table" and e.skipped and e or debug.traceback(e) end)
				if ok then
					passed = passed + 1
				elseif type(err) == "table" then
					skipped = skipped + 1
					io.stdout:write("SKIPPED ", label, ": ", err.skipped, "\n")
				else
					failed = failed + 1
					io.stdout:write("FAIL ", label, "\n", tostring(err), "\n\n")
				end
			end
		end
	end
end
io.stdout:write(passed, " passed, ", failed, " failed", skipped > 0 and ", " .. skipped .. " skipped" or "", "\n")
os.exit(failed == 0)
