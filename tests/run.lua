-- Runs the tests:
--
--   bin/luajit tests/run.lua [pattern ...]
--
-- Each tests/*_test.lua returns a table of test functions by name; a test
-- fails by raising an error. With patterns, only tests whose "file: name"
-- contains one of them run. Prints each failure and a summary, and exits
-- non-zero when any test fails.
--
-- The tests run inside, as the library does. Each file is handed what
-- tests/support.lua returns, which is made from what this file hands it.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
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
	library_files = lines('cd "$1" && find . -name "*.lua" ! -name linux.lua ! -name sandbox.lua', root .. "/lua"),
	-- Modules whose files are { [path] = source }, and the bytecode of a source.
	sandbox = function(files) return sandbox.modules("", nil, function(path) return files[path] end) end,
	bytecode = function(source) return dump(loadstring(source)) end,
})
support.compositor = modules.load(here .. "/compositor.lua")(support)

local passed, failed = 0, 0
for _, file in ipairs(lines('ls "$1"', here)) do
	if file:match("_test%.lua$") then
		local tests = modules.load(here .. "/" .. file)(support)
		local names = {}
		for name in pairs(tests) do names[#names + 1] = name end
		table.sort(names)
		for _, name in ipairs(names) do
			local label = file:gsub("_test%.lua$", "") .. ": " .. name
			if wanted(label) then
				local ok, err = xpcall(tests[name], debug.traceback)
				if ok then
					passed = passed + 1
				else
					failed = failed + 1
					io.stdout:write("FAIL ", label, "\n", tostring(err), "\n\n")
				end
			end
		end
	end
end
io.stdout:write(passed, " passed, ", failed, " failed\n")
os.exit(failed == 0)
