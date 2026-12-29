-- Ways out of the program, and ways to change what another file sees, tried
-- from inside (lua/sandbox.lua).
local support = ...

local eq = support.eq

-- Runs the file main.lua among files, inside, and returns what it returns.
local function run(source, files, ...)
	files = files or {}
	files["main.lua"] = source
	return support.sandbox(files).load("main.lua")(...)
end

local function fails(why, f, ...)
	local ok, err = pcall(f, ...)
	assert(not ok, why)
	return tostring(err)
end

local T = {}

function T.what_reaches_outside_does_not_exist()
	for name in ([[_G arg collectgarbage debug dofile ffi gcinfo getfenv io jit load loadfile loadstring module newproxy os
		package print setfenv]]):gmatch("%S+") do
		eq(run("return " .. name), nil, name)
	end
	eq(run("return math.random or math.randomseed or string.dump"), nil)
end

function T.string_methods_have_no_dump()
	eq(("").dump, nil)
	eq(run("return (''):rep(1).dump"), nil)
	fails("a function was dumped", run, "return (''):dump(function() end)")
end

function T.require_finds_only_the_files()
	local files = { ["a/b.lua"] = "return 'b'", ["c.lua"] = "return 'c'", ["secret"] = "return 1", ["/etc/x.lua"] = "return 1" }
	eq(run("return require('a.b') .. require('c')", files), "bc")
	for _, name in ipairs({ "ffi", "io", "os", "debug", "jit", "jit.opt", "jit.util", "jit.profile", "package", "_G", "string",
		"math", "table", "coroutine", "string.buffer", "table.new", "table.clear",
		"jit.bc", "jit.bcsave", "jit.dis_x64", "jit.dump", "jit.p", "jit.v", "jit.vmdef", "jit.zone", "nowhere", "", ".", "a/b", "a..b", ".a.b",
		"a.b.", "./c", "../c", "c.lua", "/etc/x", ".etc.x", "secret\0", "c\0" }) do
		assert(fails(name, run, "return require(...)", files, name):find("no module", 1, true), name)
	end
	for _, name in ipairs({ 1, true, {}, setmetatable({}, { __tostring = function() return "c" end }), function() end }) do
		fails(tostring(name), run, "return require(...)", files, name)
	end
	fails("nothing was required", run, "return require()", files)
end

function T.files_outside_get_nothing_when_required()
	fails("lua/linux.lua ran inside", support.library, "linux")
	fails("lua/sandbox.lua ran inside", support.library, "sandbox")
end

function T.bytecode_is_not_loaded()
	local code = support.bytecode("return 1")
	assert(code:sub(1, 3) == "\27LJ")
	for _, before in ipairs({ "", "#!x\n", "\239\187\191", "\239\187\191#!x\n" }) do
		fails("bytecode as a module", run, "return require('code')", { ["code.lua"] = before .. code })
		fails("bytecode as a program", run, before .. code)
	end
end

function T.metatables_of_types_are_out_of_reach()
	eq(run("return getmetatable('')"), false)
	fails("strings got a metatable", run, "setmetatable('', {})")
	fails("the metatable of strings changed", run, "getmetatable('').__index = {}")
	eq(run("return getmetatable(1LL)"), "ffi")
	fails("a number of the FFI has fields", run, "return (1LL).x")
	eq(run("return getmetatable(1) or getmetatable(true) or getmetatable(nil) or getmetatable(pcall)"), nil)
	eq(run("return getmetatable(coroutine.create(pcall))"), nil)
end

function T.errors_and_coroutines_lead_nowhere()
	eq(run("return coroutine.running()"), nil, "the coroutine of whoever loads the file")
	fails("the file suspended its caller", run, "coroutine.yield()")
	eq(run([[
		local seen
		xpcall(function() error("x", 50) end, function(e) seen = e end)
		return type(seen)]]), "string")
	eq(run([[
		local co = coroutine.wrap(function() return io or getfenv or _G end)
		return co()]]), nil)
end

function T.a_file_changes_only_its_own_globals()
	local files = {
		["bad.lua"] = [[
			local bit = require("bit")
			own = 1
			for _, library in ipairs({ bit, coroutine, math, string, table }) do
				for name in pairs(library) do rawset(library, name, error) end
				library.added = true
			end
			setmetatable(string, { __index = function() error("changed") end })
			type, pairs, require, _VERSION, string = nil
			return true]],
		["good.lua"] = [[
			local bit = require("bit")
			assert(own == nil and _VERSION == "Lua 5.1" and type(pairs) == "function")
			for _, library in ipairs({ bit, coroutine, math, string, table }) do
				assert(library.added == nil and getmetatable(library) == nil)
				for name, value in pairs(library) do assert(value ~= error, name) end
			end
			return bit.band(6, 3) + math.floor(1.5) + #string.rep("x", 2) + #table.concat({ "a", "b" }) + #("x"):rep(2)]],
	}
	eq(run("local before = require('good') require('bad') return before", files), 9)
	eq(run("require('bad') return require('good')", files), 9)
	eq(run("require('bad') return math.floor(1.5) + #('x'):rep(2)", files), 3)
	eq(math.floor(1.5), 1) eq(("x"):rep(2), "xx")
end

function T.attempt_says_why_it_failed()
	eq(run("return attempt(function() return 1, 2 end)"), 1)
	eq(run("return select('#', attempt(function() return 1, 2 end))"), 1)
	eq(run("return select(2, attempt(function() error('no song', 0) end))"), "no song")
	eq(run("return (attempt(function() error('no song') end))"), nil)
	eq(run("return select(2, attempt(function() error({}) end))"), "an error without a text")
	eq(run("return select(2, attempt(function() error() end))"), "an error without a text")
	eq(type(run("return select(2, attempt(nil))")), "string")
end

function T.what_runs_in_pieces_stands_still_where_it_can()
	local did, in_pieces = {}, run("return in_pieces")
	local go_on = in_pieces(function(pause)
		for i = 1, 3 do
			did[#did + 1] = i
			pcall(pause)
		end
		("x"):gsub("x", pause)
		coroutine.wrap(pause)()
		did[#did + 1] = 4
	end)
	eq(#did, 0) eq(go_on(), false) eq(#did, 1) eq(go_on(), false) eq(go_on(), false) eq(#did, 3) eq(go_on(), true) eq(#did, 4)
	fails("no more", in_pieces(function() error("no more", 0) end))
end

function T.a_weak_map_loses_what_nothing_else_has()
	local values = run([[
		local map, kept = weak_map(), {}
		map[kept], map[{}] = "kept", "lost"
		return function()
			local list = {}
			for _, value in pairs(map) do list[#list + 1] = value end
			return table.concat(list, " "), kept
		end]])
	support.collectgarbage()
	eq((values()), "kept")
end

function T.a_file_finds_its_own_libraries()
	eq(run("return bit == require('bit')"), true)
	local files = { ["other.lua"] = "return { math, string, table, coroutine, bit, require }" }
	eq(run([[
		for i, value in ipairs(require("other")) do
			if value == ({ math, string, table, coroutine, bit, require })[i] then return i end
		end]], files), nil)
end

function T.a_module_is_loaded_once()
	local files = { ["a.lua"] = "return {}", ["nothing.lua"] = "", ["loop.lua"] = "return require('loop')",
		["hears.lua"] = "return select('#', ...)" }
	eq(run("return require('a') == require('a')", files), true)
	eq(run("return require('nothing')", files), true)
	eq(run("return require('hears')", files, "x"), 0)
	assert(fails("a loop", run, "require('loop')", files):find("requires itself", 1, true))
end

-- As math.random(most), always the same numbers.
local state = 1
local function random(most)
	state = state * 16807 % 2147483647
	return state % most + 1
end

-- Hands the function given to it a list of `count` items, { key = 1 to 5, index = its place }, in random order.
local SORTED = [=[
	local count, random, before, change = ...
	local list, is_item = {}, {}
	for index = 1, count do
		list[index] = { key = random(5), index = index }
		is_item[list[index]] = true
	end
	table.sort(list, function(a, b)
		assert(is_item[a] and is_item[b], "not an item of the list")
		if change then change(list) end
		return before(a, b)
	end)
	return list]=]

function T.sort_sorts_and_keeps_the_order_of_equal_items()
	for count = 0, 70 do
		local list = run(SORTED, nil, count, random, function(a, b) return a.key < b.key end)
		eq(#list, count)
		for index = 2, count do
			local a, b = list[index - 1], list[index]
			assert(a.key < b.key or a.key == b.key and a.index < b.index, "wrong order of " .. count .. " items")
		end
	end
	eq(run("local t = { 3, 1, 2, x = 9, [0] = 8, [1.5] = 7 } table.sort(t) return table.concat(t, ' ') .. t.x .. t[0] .. t[1.5]"),
		"1 2 3987")
	eq(run("local t = { 'b', 'B', 'a' } table.sort(t) return table.concat(t)"), "Bab")
end

function T.sort_only_compares_items()
	local orders = {
		function() return true end, function() return false end, function() return random(2) == 1 end,
		function(a, b) return a.key <= b.key end,
	}
	local changes = {
		function() end, function(list) list[random(#list + 1)] = nil end, function(list) list[#list + 1] = 1 end,
		function(list) list[1] = false end,
	}
	for _, before in ipairs(orders) do
		for _, change in ipairs(changes) do
			for _, count in ipairs({ 2, 3, 8, 9, 17, 100 }) do
				local list, seen = run(SORTED, nil, count, random, before, change), {}
				for index = 1, count do
					assert(type(list[index]) == "table" and not seen[list[index]], "an item is lost")
					seen[list[index]] = true
				end
			end
		end
	end
	-- NaN is neither less nor greater than any number.
	run("local t = {} for i = 1, 100 do t[i] = i % 3 == 0 and 0 / 0 or -i end table.sort(t)")
end

function T.sort_says_where_a_gap_is()
	local message = fails("a gap", run, "local t = { 'a', 'b' }\nt[4], t[9] = 'c', 'd'\ntable.sort(t)")
	eq(message, "main.lua:3: cannot sort a list with a gap: it has an item 4, but no item 3")
	fails("a gap at the start", run, "table.sort({ nil, 1 })")
	fails("a gap before a large key", run, "table.sort({ [1e15] = 1 })")
	fails("not a table", run, "table.sort(nil)")
	fails("not a function", run, "table.sort({ 1, 2 }, 1)")
end

return T
