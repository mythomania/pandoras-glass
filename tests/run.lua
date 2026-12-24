-- Runs the tests:
--
--   bin/luajit tests/run.lua [pattern ...]
--
-- Each tests/*_test.lua returns a table of test functions by name; a test
-- fails by raising an error. With patterns, only tests whose "file: name"
-- contains one of them run. Prints each failure and a summary, and exits
-- non-zero when any test fails.
--
-- The library's modules, all but the entry file linux.lua, run here without
-- what they must be handed: io, os, ffi and the rest of what reaches outside
-- are missing from their globals and refused by their require.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
local lua = here .. "/../lua/"
package.path = here .. "/?.lua"

local PURE = { "assert", "error", "getmetatable", "ipairs", "math", "next", "pairs", "pcall", "rawequal", "rawget",
	"rawset", "require", "select", "setmetatable", "string", "table", "tonumber", "tostring", "type", "unpack", "xpcall" }

local confined = {}
for _, name in ipairs(PURE) do confined[name] = _G[name] end

-- What a library module may require: another one, or bit.
local function library_file(name)
	local file = lua .. name:gsub("%.", "/") .. ".lua"
	local f = name ~= "linux" and io.open(file)
	if f then f:close() end
	return f and file
end
local loaded = { bit = require("bit") }
function confined.require(name)
	if loaded[name] == nil then
		local file = assert(library_file(name), "a library module requires " .. name)
		loaded[name] = setfenv(assert(loadfile(file)), confined)(name)
	end
	return loaded[name]
end
setmetatable(confined, { __index = function(_, name) error("a library module uses the global " .. name, 2) end,
	__newindex = function(_, name) error("a library module sets the global " .. name, 2) end })

table.insert(package.loaders, 2, function(name) return library_file(name) and confined.require or nil end)

local function wanted(label)
	if #arg == 0 then return true end
	for _, p in ipairs(arg) do
		if label:find(p, 1, true) then return true end
	end
	return false
end

local files = {}
local p = io.popen("ls '" .. here:gsub("'", "'\\''") .. "'")
for name in p:lines() do
	if name:match("_test%.lua$") then files[#files + 1] = name end
end
p:close()

local passed, failed = 0, 0
for _, file in ipairs(files) do
	local tests = dofile(here .. "/" .. file)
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
io.stdout:write(passed, " passed, ", failed, " failed\n")
os.exit(failed == 0)
