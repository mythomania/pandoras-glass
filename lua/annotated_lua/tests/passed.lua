-- tests/passed.lua: fails unless all of tests/all.lua has passed with the current type checker. ../all.lua runs this instead of those tests, as they take minutes.
-- tests/passed.lua digest: prints the digest of the current checker and its tests. tests/all.lua writes it into the repository when everything passed.
--
-- It is a single digest, not one for each file: Git would merge the lines of two changes that each passed, and the merged checker would
-- count as tested.
--
-- The digest covers the files that check.lua has loaded when it opens its cache (starting.lua allows no loading after that), the code of its worker
-- processes, the bundled LuaJITs, and the tests.
local outside = ...
local programs = outside.programs()
local RECORD = "data/tests/annotated_lua/passed.txt"
local DATA = "data/tests/annotated_lua/"

-- The settings for this repository, such as which files are checked. They change with the repository's files. The tests that ../all.lua always runs use them.
local IS_ABOUT_REPOSITORY = { ["lua/pdog/conventions.lua"] = true }
-- Tests of programs other than the checker. tests/all.lua runs them too, but a change to one of these files alone doesn't require another run. Every file that isn't
-- listed here counts, including new ones.
local IS_OF_ANOTHER_PROGRAM = { ["change_test.lua"] = true, ["file_moves_test.lua"] = true, ["formatting_test.lua"] = true, ["helper_test.lua"] = true, ["language_server_test.lua"] = true, ["rename_test.lua"] = true, ["signatures_test.lua"] = true }

local paths, is_listed = {}, {}
local function add(path)
	if not is_listed[path] and not IS_ABOUT_REPOSITORY[path] then paths[#paths + 1], is_listed[path] = path, true end
end

local STOP, files = {}, nil
local check = outside.load(outside.directory .. "check.lua")
local ran, why = pcall(check, setmetatable({ arguments = { "--all" }, input = function() return "" end, cache = function()
	files = outside.program_files()
	error(STOP, 0)
end }, { __index = outside }))
if ran or why ~= STOP then error(ran and "check.lua has no cache" or why, 0) end
local lua = outside.directory:sub(1, -#"annotated_lua/" - 1)
for _, path in ipairs(files) do
	if path:sub(1, #lua) == lua then add("lua/" .. path:sub(#lua + 1)) end
end
add("lua/annotated_lua/worker.lua")
add("lua/annotated_lua/workers_apart.lua")
-- All of them, so that the digest is the same on each platform.
for _, name in ipairs(programs.list_names(programs.root .. "/bin", "^luajit")) do add("bin/" .. name) end
for _, name in ipairs(programs.list_names(programs.root .. "/lua/annotated_lua/tests", "%.lua$")) do
	if not IS_OF_ANOTHER_PROGRAM[name] then add("lua/annotated_lua/tests/" .. name) end
end
for _, name in ipairs(programs.list_names(programs.root .. "/" .. DATA, "%.txt$")) do
	if DATA .. name ~= RECORD then add(DATA .. name) end
end
table.sort(paths)

local parts = {}
for _, path in ipairs(paths) do
	local text = outside.read(programs.root .. "/" .. path)
	parts[#parts + 1] = path .. " " .. #text .. " " .. text
end
local digest = outside.sha256(table.concat(parts, "\n")):gsub(".", function(byte) return ("%02x"):format(byte:byte()) end)
if outside.arguments[1] == "digest" then
	outside.print(digest)
	return true
end
local kept = programs.files.read_file(programs.root .. "/" .. RECORD)
if kept == digest .. "\n" then return true end
outside.print("FAIL The type checker or one of its tests has changed since all of its tests last passed. Run them, which takes several minutes, and commit "
	.. RECORD .. ", which they write if they pass:\n  bin/pdog start=annotated_lua.run tests/all.lua")
return false
