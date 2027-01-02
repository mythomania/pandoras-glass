-- tests/all.lua: runs all tests, several at the same time on at most a quarter of the cores, and prints what each printed once it is done.
-- SEED and COUNT choose the random sources for the parser, and how many; PROGRAMS: how many random programs the checker gets. Reads the repository's Lua
-- files. Needs git. If all pass with at least the default COUNT and PROGRAMS, this writes data/tests/annotated_lua/tested_checker_digest.txt, which ../all.lua requires (tested_checker_digest.lua).
-- This doesn't run ../all.lua, which would fail until that file is written.
local outside = ...
local programs = outside.programs()

local function number(name, usual) return tonumber(programs.find_environment_variable(name)) or usual end
local DEFAULT_COUNT, DEFAULT_PROGRAMS = 20000, 400
local seed, count, amount = number("SEED", 1), number("COUNT", DEFAULT_COUNT), number("PROGRAMS", DEFAULT_PROGRAMS)
local function compute_checker_digest() return programs.run_or_fail(programs.create_annotated_lua_command({ "tests/tested_checker_digest.lua", "digest" }), { output = "text" }) end
local checker_digest_before_tests = compute_checker_digest()

local jobs = {}
-- What is printed of it if it fails, and the words that run it
local function add(name, words)
	jobs[#jobs + 1] = { name = name, command = words, options = { working_directory = programs.root, input = "", output = "text", stderr = "output" } }
end
local function test(name, ...)
	local words = { "tests/" .. name .. "_test.lua" }
	for _, one in ipairs({ ... }) do words[#words + 1] = type(one) == "number" and ("%d"):format(one) or one end
	add(table.concat(words, " "), programs.create_annotated_lua_command(words))
end
-- The longest jobs start first, so that none runs alone at the end.
add("places of the grammar", programs.create_annotated_lua_command({ "places.lua" }))
test("readonly_kept", seed, math.floor(amount / 10))
test("kept", seed, math.floor(amount / 10))
-- Ten parts of a test that takes a seed and a number of programs
for _, one in ipairs({ { "random", 1 }, { "order", 1 }, { "alone", 5 }, { "fields", 20 }, { "routes", 20 }, { "instances", 20 }, { "parameters", 20 }, { "functions", 20 }, { "variants", 8 }, { "lines", 100 }, { "library", 10 }, { "filled_random", 20 }, { "readonly_random", 20 }, { "formatting", 0.5 } }) do
	local each = math.floor(amount * one[2] / 10)
	for part = 0, 9 do test(one[1], seed + part * each, each) end
end
for part = 0, 9 do test("moments", part, 10) end
for name in ("runner facts rename change file_moves attack filled known signatures patterns messages document deep hostile growth syntax conventions undeclared_functions interfaces readonly readonly_growth"):gmatch("%S+") do test(name) end
for part = 0, 9 do test("helper", seed + part, 25) end
test("language_server", seed, 30)
test("names", programs.native_path_from_path(programs.root))
test("generated", seed, count)
test("cache", seed)
add("processes", programs.create_annotated_lua_command({ "tests/kept.lua" }))

-- As many files at a time as the arguments of a program can have: Windows takes 32767 characters, and Linux at least 128 KB.
local MOST = programs.os == "Windows" and 30000 or 131072
local head = programs.create_annotated_lua_command({ "tests/corpus_test.lua", ("%d"):format(seed), ("%d"):format(count) })
local length = 0
for _, word in ipairs(head) do length = length + #word + 1 end
local words, size = { unpack(head) }, length
local asked = { programs.find_program("git"), "ls-files", "-z", "*.lua" }
for _, folder in ipairs(require("pdog.conventions").foreign) do asked[#asked + 1] = ":!" .. folder .. "/" end
for path in programs.run_or_fail(asked, { working_directory = programs.root, output = "text" }):gmatch("[^%z]+") do
	path = programs.native_path_from_path(programs.root .. "/" .. path)
	if size + #path + 1 > MOST then
		add("corpus", words)
		words, size = { unpack(head) }, length
	end
	words[#words + 1], size = path, size + #path + 1
end
add("corpus", words)

local most = math.floor((programs.count_available_processors() + 3) / 4)
local all_good = programs.run_all(jobs, most, function(job, code, text)
	if code ~= 0 then outside.print("FAIL " .. job.name) end
	outside.print((text:gsub("\n+$", "")))
end)
-- Not among the others, since it starts as many processes itself.
local were_planted_mistakes_noticed = programs.run(programs.create_annotated_lua_command({ "tests/plant.lua", "24", ("%d"):format(seed) })) == 0
if not were_planted_mistakes_noticed or not all_good then return false end
if count < DEFAULT_COUNT or amount < DEFAULT_PROGRAMS then
	outside.print("All tests passed, but with a smaller COUNT or PROGRAMS than the default, so this isn't recorded for all.lua")
elseif compute_checker_digest() ~= checker_digest_before_tests then
	outside.print("The checker or one of its tests was changed while the tests ran, so the result isn't recorded. Run them again")
	return false
else
	programs.replace_file(programs.root .. "/data/tests/annotated_lua/tested_checker_digest.txt", checker_digest_before_tests)
end
return true
