-- LuaJIT's own Lua files (bin/lua/jit): its options find them from any folder, and they belong to the executables of this computer.
local handed = require("pdog_tests.handed")
local support = ... or error("lua/pdog_tests/run.lua runs this", 0)
--: is(support, handed.Support)

local eq = support.eq

local LOOP = "local sum = 0 for i = 1, 1000 do sum = sum + i end print(sum)"
-- Compares the names in jit.vmdef with the functions that are built in, by the number that each has in the executable.
local NAMES = [[
local names, util, count, seen = require("jit.vmdef").ffnames, require("jit.util"), 0, {}
local function look(library)
	if seen[library] then return end
	seen[library] = true
	for name, value in pairs(library) do
		local id = type(value) == "function" and util.funcinfo(value).ffid
		if type(value) == "table" and value ~= package.loaded then look(value)
		elseif id then
			count = count + 1
			assert(names[id] and names[id]:match("[^._]*$") == name:match("[^._]*$"), name .. " is called " .. tostring(names[id]))
		end
	end
end
look(_G)
assert(count > 100, count)
print("they fit")]]

-- body(run): run(...) starts it with these arguments, in a folder that has nothing to do with the repository -> all it printed
local function with_each(body)
	local own = support.directory()
	own.write("loop.lua", LOOP)
	for _, name in ipairs({ "luajit", "luajit-gnu" }) do
		local function run(...)
			local ok, printed = support.run(60, "sh", "-c", 'cd "$1" && shift && exec "$@"', "sh", own.path, assert((support.files.realpath(support.root))) .. "/bin/" .. name, ...)
			return printed, ok
		end
		local printed = run("-e", "print(1)")
		-- There is no glibc on a system like Alpine.
		if name == "luajit" or not printed:find("don't use glibc", 1, true) then
			eq(printed, "1", name)
			body(run, own)
		end
	end
	own.remove()
end

local T = {}

function T.the_options_work_from_any_folder()
	with_each(function(run, own)
		for option, wanted in pairs({ ["-jdump"] = "---- TRACE 1 mcode", ["-jv"] = "[TRACE   1 loop.lua:1 loop]", ["-bl"] = "FORL" }) do
			local printed, ok = run(option, "loop.lua")
			assert(ok and printed:find(wanted, 1, true), option .. " printed " .. printed)
		end
		local printed, ok = run("-jp=vz", "loop.lua")
		assert(ok and printed:find("500500", 1, true) and not printed:find("not installed", 1, true), printed)
		eq(run("-b", "loop.lua", "loop.raw"), "")
		eq(own.read("loop.raw"):sub(1, 3), "\27LJ")
		eq(run("loop.raw"), "500500")
	end)
end

function T.the_names_are_those_of_the_executable()
	with_each(function(run) eq(run("-e", NAMES), "they fit") end)
end

function T.a_script_and_what_it_starts_get_nothing_of_it()
	with_each(function(run, own)
		own.write("asks.lua", 'print(os.getenv("LUA_PATH"), (pcall(require, "jit.dump")))')
		eq(run("asks.lua"), "nil\tfalse")
	end)
end

return T
