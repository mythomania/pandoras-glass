-- mistakes_test.lua list                  prints the mistakes that there are to plant, each with its number
-- mistakes_test.lua <number> [<seed>]     plants one, and prints it if no test notices. 0: none, and no test may fail
-- mistakes_test.lua choose <count> <seed>  prints the numbers of so many, in the order of a hash of the seed and the mistake. So a change to the
--                                         checker only changes the choice if it adds or removes a chosen mistake; see tests/plant.lua
-- mistakes_test.lua <number> <seed> find [files]  looks for a program that has other errors with it, and prints the
--                                         smallest. files: programs of several files, which use one module
-- Do the tests notice when the checker is wrong? A mistake is planted in the checker as it is loaded, the files stay as
-- they are. tests/plant.lua runs many of them.
local outside = ...
local mistakes = require("annotated_lua.tests.mistakes")

local FILES = { "annotations", "assigned", "check", "checker", "closing", "declared_interfaces", "definitions", "filled", "generics", "interface", "kept", "library", "lua_library", "names", "object_creations", "parameters", "paths",
	"patterns", "reasons", "scan", "types", "uses", "walk", "workers" }

-- The quick tests first, as the first that fails ends it.
local TESTS = {
	{ "known" }, { "attack" }, { "filled" }, { "undeclared_functions" }, { "interfaces" }, { "readonly" }, { "kept", 6 }, { "facts" }, { "messages" }, { "document", "docs/types.md" }, { "library", 40 }, { "patterns" }, { "variants", 200 },
	{ "fields", 80 }, { "routes", 80 }, { "instances", 80 }, { "parameters", 80 }, { "functions", 80 }, { "order", 12 }, { "alone", 60 }, { "filled_random", 400 }, { "random", 2 }, { "growth" }, { "hostile" },
	{ "readonly_kept", 6 }, { "readonly_random", 80 },
}
local NAMES = { "names", outside.directory .. "../.." }

local all = {}
for _, file in ipairs(FILES) do
	local source = outside.read(outside.directory .. file .. ".lua")
	for _, one in ipairs(mistakes(source, file .. ".lua")) do
		one.file, one.source = file, source
		all[#all + 1] = one
	end
end
-- What it is, without the line, as that changes with every edit above it.
local function name_of(one)
	return "lua/annotated_lua/" .. one.file .. ".lua: " .. one.what:gsub("%s+", " ")
end
local function describe(one)
	return (name_of(one):gsub(":", ":" .. one.line .. ":", 1))
end
if outside.arguments[1] == "list" then
	for number, one in ipairs(all) do
		outside.print(number .. " " .. describe(one))
	end
	return true
end

if outside.arguments[1] == "choose" then
	local unnoticed = {}
	for line in outside.read(outside.directory .. "../../data/tests/annotated_lua/unnoticed.txt"):gmatch("[^\n]+") do
		unnoticed[line] = true
	end
	local wanted = outside.arguments[2]
	local selectable_mistakes, occurrences_by_name = {}, {}
	for number, one in ipairs(all) do
		local name = name_of(one)
		-- Several places can have the same name. In unnoticed.txt, a name stands for all of them, and with " [2]" after it only for the second in the file.
		occurrences_by_name[name] = (occurrences_by_name[name] or 0) + 1
		if (wanted == "unnoticed") == (unnoticed[name] or unnoticed[("%s [%d]"):format(name, occurrences_by_name[name])] or false) then
			selectable_mistakes[#selectable_mistakes + 1] = { mistake_number = number, selection_hash = outside.sha256(("%s %d %s"):format(outside.arguments[3], occurrences_by_name[name], name)) }
		end
	end
	table.sort(selectable_mistakes, function(a, b) return a.selection_hash < b.selection_hash end)
	for index = 1, math.min(tonumber(wanted) or #selectable_mistakes, #selectable_mistakes) do outside.print(tostring(selectable_mistakes[index].mistake_number)) end
	return true
end

local planted, seed = all[tonumber(outside.arguments[1])], outside.arguments[2] or "1"
local NOTICED = {}
-- Modules of their own for a test, with the mistake or without -> require, and what loads a file
local function modules(planted)
	local loaded = {}
	local globals = outside.globals()
	local function load(name)
		local own = name:match("^annotated_lua%.(.*)$")
		local path = (own and "" or "../") .. (own or name):gsub("%.", "/")
		local source = planted and planted.file == path and planted.source:sub(1, planted.from - 1) .. planted.text
			.. planted.source:sub(planted.to + 1) or outside.read(outside.directory .. path .. ".lua")
		return outside.load_text(source, name, setmetatable({}, { __index = globals }))
	end
	function globals.require(name)
		if name == "bit" then
			return require("bit")
		elseif loaded[name] == nil then
			local result = load(name)()
			loaded[name] = result == nil or result
		end
		return loaded[name]
	end
	return globals.require, load
end

local function planted_source(planted)
	return planted.source:sub(1, planted.from - 1) .. planted.text .. planted.source:sub(planted.to + 1)
end
-- What a test or the runner gets, with the mistake or without. The checker gets lua_library.lua from there.
local function given_with(planted)
	local given = {}
	for name, value in pairs(outside) do
		given[name] = value
	end
	if planted and planted.file == "lua_library" then
		given.names = {}
		for name, value in pairs(outside.names) do
			given.names[name] = value
		end
		given.names.library = { path = outside.names.library.path, source = planted_source(planted) }
	end
	return given
end

local function run(test)
	local _, load = modules(planted)
	local given = given_with(planted)
	given.arguments = type(test[2]) == "number" and { seed, tostring(test[2]) } or { test[2] }
	-- These load the checker from what they read, as they run check.lua, which no file can require.
	if planted and (test[1] == "kept" or test[1] == "readonly_kept") then
		function given.read(path)
			return path == outside.directory .. planted.file .. ".lua" and planted_source(planted) or outside.read(path)
		end
	end
	local printed, has_printed_failure = {}, false
	function given.print(text)
		printed[#printed + 1] = text
		-- Any line but these counts as a failure. The first two are the last line of a test that found nothing.
		if not (text:find(" 0 failures") or text:find(" 0 holes$") or text:find("^%s*%d+ missed: ") or text:find("^%s*%d+ refused without ")) then
			has_printed_failure = true
			if planted then error(NOTICED, 0) end
		end
	end
	local ran, result = pcall(load("annotated_lua.tests." .. test[1] .. "_test"), given)
	-- Also without a mistake: a test that always prints such a line would seem to notice every mistake.
	return ran and result == true and not has_printed_failure, table.concat(printed, "\n") .. (ran and "" or tostring(result))
end

-- The errors of a program's sources as text, with the mistake or without.
local function errors_of(planted)
	local ran, check = pcall(function()
		return (modules(planted))("annotated_lua.tests.runner")(given_with(planted))
	end)
	return function(sources)
		if not ran then
			return check
		end
		local worked, outcome = pcall(check, sources, true)
		if not worked then
			return "fails: " .. tostring(outcome)
		end
		local list = {}
		for index, one in ipairs(outcome.errors) do
			list[index] = one.file .. " " .. one.from .. ": " .. one.message .. (one.help and "\n   help: " .. one.help or "")
		end
		return (outcome.broken or "") .. table.concat(list, "\n")
	end
end

if outside.arguments[3] == "find" then
	local right, wrong = errors_of(nil), errors_of(planted)
	local random = outside.random(tonumber(seed))
	local next_variant = require("annotated_lua.tests.variants")(random)
	if outside.arguments[4] == "files" then
		next_variant = function()
			local sources = require("annotated_lua.tests.modules")(random)
			sources.main = 'require("a")\nrequire("b")\nrequire("c")\nreturn 1'
			return sources
		end
	end
	for _ = 1, 4000 do
		local sources = next_variant()
		sources = type(sources) == "string" and { main = sources } or sources
		if sources and right(sources) ~= wrong(sources) then
			sources = require("annotated_lua.tests.shrink")(sources, function(tried)
				for _, source in pairs(tried) do
					if not require("annotated_lua.syntax").parse(source) then
						return false
					end
				end
				return right(tried) ~= wrong(tried)
			end)
			outside.print("==== " .. describe(planted))
			for name, source in require("annotated_lua.in_order")(sources) do
				outside.print("-- " .. name .. "\n" .. source)
			end
			outside.print("---- right\n" .. right(sources) .. "\n---- wrong\n" .. wrong(sources))
			return true
		end
	end
	outside.print("none " .. describe(planted))
	return true
end

-- That one tests nothing else.
if not planted or planted.file == "names" then
	table.insert(TESTS, 1, NAMES)
end
for _, test in ipairs(TESTS) do
	local passes, printed = run(test)
	if not passes and planted then
		if outside.arguments[3] then
			outside.print("noticed by " .. test[1] .. "\n" .. printed)
		end
		return true
	elseif not passes then
		outside.print("FAIL without a mistake: " .. test[1] .. "\n" .. printed)
		return false
	end
end
if planted then
	outside.print(outside.arguments[1] .. " " .. describe(planted))
end
return true
