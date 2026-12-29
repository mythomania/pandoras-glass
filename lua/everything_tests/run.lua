-- run.lua <name> [pattern]...: runs lua/everything_tests/<name>_test.lua, which returns its tests by name. A test fails by raising an error.
-- With patterns, only the tests whose names contain one of them.
--
-- A file that passed whole isn't run again before something that it can depend on is another: what it read, by name and content.
-- If it started a process or read a file past `read`, that is also all of lua/, data/, native/ and bin/ but for the checker, which no process that they
-- start loads. KEEP=no runs it anyway.
-- lua/annotated_lua/cache.lua keeps that, where the type checker's results are.
--
-- Those in lua/everything_tests/by_hand/ are slow or use a program of the development shell (flake.nix): lua/everything_tests/all.lua runs them, there, and check/all
-- doesn't. One of them alone: run.lua by_hand/<name>. They run each time.
--
-- The tests run inside, as the library does. Each file is handed what lua/everything_tests/support.lua returns.
local root = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/../.."
local name = assert(arg[1], "which test?")
local ffi = require("ffi")
-- sandbox.lua takes it away.
local dump = string.dump
local sandbox = dofile(root .. "/lua/sandbox.lua")
local architecture = ({ x64 = "x86_64", arm64 = "aarch64" })[jit.arch]

local function read(path)
	local file = io.open(path, "rb")
	local bytes = file and file:read("*a")
	if file then file:close() end
	return bytes
end
local function quoted(text) return "'" .. tostring(text):gsub("'", "'\\''") .. "'" end
local function lines(command)
	local process, list = assert(io.popen(command)), {}
	for line in process:lines() do list[#list + 1] = line end
	process:close()
	return list
end

-- What is kept ------------------------------------------------------------------------------------------------------------

-- Outside of lua/everything_tests/apart.lua this only looks whether the file has to run at all, as the place for what is kept is the person's.
local is_apart = os.getenv("TESTS_APART") ~= nil
local plain = sandbox.modules(root .. "/lua/")
local sha256 = plain.require("web.hash").sha256
local digest
do
	local bind = plain.require("bind.core")({ ffi = ffi, uncompiled = jit.off, compile = loadstring, read = read,
		require = plain.require, platform = "linux-" .. architecture, provided = {} })
	digest = bind.digest
end
-- Everything that a process of ours can depend on, as one digest. What a test reads of the checker itself is noted as any file is.
local function digest_of_all()
	local all = {}
	for _, path in ipairs(lines("cd " .. quoted(root) .. " && find lua data native bin -type f ! -path 'lua/annotated_lua/*' ! -path 'data/tests/annotated_lua/*' ! -path lua/everything/conventions.lua | LC_ALL=C sort")) do
		all[#all + 1] = path .. " " .. digest(root .. "/" .. path)
	end
	return (sha256(table.concat(all, "\n")):gsub(".", function(byte) return ("%02x"):format(byte:byte()) end))
end
local ALL = "*"
local function digest_now(path) return path == ALL and digest_of_all() or digest(path) end

local place = os.getenv("TESTS_KEPT") or os.getenv("XDG_CACHE_HOME") or (os.getenv("HOME") or "") .. "/.cache"
local is_whole = #arg == 1 and not name:find("/", 1, true) and os.getenv("KEEP") ~= "no" and place:sub(1, 1) == "/"
local store, key
local function open_store()
	-- cache.lua finds its place in the environment, which is another one in here.
	local getenv = os.getenv
	os.getenv = function(variable) return variable == "XDG_CACHE_HOME" and place or getenv(variable) end
	store = is_whole and dofile(root .. "/lua/annotated_lua/cache.lua")(sha256(read(root .. "/lua/everything_tests/run.lua") .. jit.version .. digest(arg[-1] or "")), sha256) or nil
	os.getenv = getenv
	-- What a file read is kept with its path, so each checkout has its own results.
	key = store and store.key("tests", lines("cd " .. quoted(root) .. " && pwd -P")[1], name)
end

if not is_apart then
	open_store()
	local known = store and store.get(key)
	local is_same = known ~= nil
	for _, one in ipairs(known and known.inputs or {}) do is_same = is_same and digest_now(one[1]) == one[2] end
	if is_same then
		print(("%s: %d tests, passed before"):format(name, known.count))
		os.exit(true)
	end
	-- Again, as the same process, where no test can reach what the person has.
	local programs = dofile(root .. "/lua/programs.lua")(root, plain)
	programs.replace(programs.luajit({ root .. "/lua/everything_tests/apart.lua", unpack(programs.luajit({ root .. "/lua/everything_tests/run.lua", unpack(arg) })) }), { set = { TESTS_KEPT = place } })
end

-- The tests ---------------------------------------------------------------------------------------------------------------

local inputs = {}
local function note(path) inputs[path] = true end
local function noted_read(path)
	note(path)
	return read(path)
end
local library = sandbox.modules(root .. "/lua/", nil, noted_read)
local support = library.load(root .. "/lua/everything_tests/support.lua")({
	load = function(own) return library.load(root .. "/lua/everything_tests/" .. own) end,
	root = root, ffi = ffi, jit_off = jit.off, jit_flush = jit.flush, clock = os.clock, collectgarbage = collectgarbage,
	library = library.require, compile = loadstring, architecture = architecture, read = noted_read, note = note,
	note_all = function() note(ALL) end,
	remove = function(...)
		for _, path in ipairs({ ... }) do assert(os.remove(path)) end
	end,
	-- Modules whose files are { [path] = source }, and the bytecode of a source.
	sandbox = function(files) return sandbox.modules("", nil, function(path) return files[path] end) end,
	bytecode = function(source) return dump(loadstring(source)) end,
})
-- A new directory for what a test hands another program, which it takes away itself.
function support.directory()
	local path = lines("mktemp -d -p " .. quoted(os.getenv("TESTS_APART")))[1]
	return { path = path,
		write = function(own, text)
			local file = assert(io.open(path .. "/" .. own, "wb"))
			file:write(text)
			file:close()
		end,
		read = function(own) return assert(read(path .. "/" .. own)) end,
		remove = function() os.execute("rm -r " .. quoted(path)) end }
end
-- Runs a program for at most so many seconds -> whether it went well, and all it printed.
function support.run(seconds, ...)
	note(ALL)
	local words = { "timeout", "-k", "5", tostring(seconds) }
	for _, word in ipairs({ ... }) do words[#words + 1] = quoted(word) end
	local printed = lines(table.concat(words, " ") .. " 2>&1; echo $?")
	local status = table.remove(printed)
	return status == "0", table.concat(printed, "\n")
end
-- Where a program of the development shell is: what this variable of the environment says, or the first of these names in PATH.
function support.program(variable, ...)
	note(ALL)
	local path = os.getenv(variable)
	if path and path ~= "" then return path end
	for _, own in ipairs({ ... }) do
		path = lines("command -v " .. quoted(own))[1]
		if path then return path end
	end
	error("there is no " .. ((...) or variable) .. ": this test needs the development shell (flake.nix)", 2)
end
-- A number that whoever runs the tests can set in the environment.
function support.setting(variable, usual) return tonumber(os.getenv(variable)) or usual end
support.traceback = debug.traceback

local tests, names = library.load(root .. "/lua/everything_tests/" .. name .. "_test.lua")(support), {}
for test in pairs(tests) do
	local is_wanted = #arg == 1
	for index = 2, #arg do is_wanted = is_wanted or test:find(arg[index], 1, true) ~= nil end
	names[#names + 1] = is_wanted and test or nil
end
table.sort(names)
assert(#names > 0, "there is no such test")
local failed = 0
for _, test in ipairs(names) do
	local ok, why = xpcall(tests[test], debug.traceback)
	if not ok then
		failed = failed + 1
		io.stdout:write("FAIL ", name, ": ", test, "\n", tostring(why), "\n\n")
	end
end
io.stdout:write(name, ": ", #names, " tests, ", failed, " failures\n")
if failed == 0 then
	open_store()
	if store then
		local list = {}
		if inputs[ALL] then list[1] = { ALL, digest_of_all() } end
		for path in pairs(inputs) do
			-- With ALL, files outside of the repository were the test's own.
			if path ~= ALL and (not inputs[ALL] or path:sub(1, #root + 1) == root .. "/") then list[#list + 1] = { path, digest(path) } end
		end
		store.put(key, { count = #names, inputs = list })
		store.finish()
	end
end
os.exit(failed == 0)
