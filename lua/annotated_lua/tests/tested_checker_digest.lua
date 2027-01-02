-- tests/tested_checker_digest.lua: fails unless all of tests/all.lua has passed with the current type checker. ../all.lua runs this instead of those tests, as they take minutes.
-- tests/tested_checker_digest.lua digest: prints the digest of the current checker and its tests. tests/all.lua writes it into the repository when everything passed.
--
-- It is a single digest, not one for each file: Git would merge the lines of two changes that each passed, and the merged checker would
-- count as tested.
--
-- The digest covers the files that check.lua has loaded when it opens its cache (starting.lua allows no loading after that), the code of its worker
-- processes, the bundled LuaJITs, and the tests.
local outside = ...
local programs = outside.programs()
local TESTED_CHECKER_DIGEST_PATH = "data/tests/annotated_lua/tested_checker_digest.txt"
local TEST_DATA_FOLDER = "data/tests/annotated_lua/"

-- The settings for this repository, such as which files are checked. They change with the repository's files. The tests that ../all.lua always runs use them.
local IS_REPOSITORY_SETTINGS = { ["lua/pdog/conventions.lua"] = true }
-- Tests of programs other than the checker. tests/all.lua runs them too, but a change to one of these files alone doesn't require another run. Every file that isn't
-- listed here counts, including new ones.
local IS_TEST_OF_ANOTHER_PROGRAM = { ["change_test.lua"] = true, ["file_moves_test.lua"] = true, ["formatting_test.lua"] = true, ["helper_test.lua"] = true, ["language_server_test.lua"] = true, ["rename_test.lua"] = true, ["signatures_test.lua"] = true }

local covered_paths, is_covered_path = {}, {}
local function add_covered_path(path)
	if not is_covered_path[path] and not IS_REPOSITORY_SETTINGS[path] then covered_paths[#covered_paths + 1], is_covered_path[path] = path, true end
end

local CACHE_WAS_REQUESTED, checker_program_paths = {}, nil
local run_check = outside.load(outside.directory .. "check.lua")
local has_finished, stop_reason = pcall(run_check, setmetatable({ arguments = { "--all" }, input = function() return "" end, cache = function()
	checker_program_paths = outside.program_files()
	error(CACHE_WAS_REQUESTED, 0)
end }, { __index = outside }))
if has_finished or stop_reason ~= CACHE_WAS_REQUESTED then error(has_finished and "check.lua has no cache" or stop_reason, 0) end
local lua_folder = outside.directory:sub(1, -#"annotated_lua/" - 1)
for _, path in ipairs(checker_program_paths) do
	if path:sub(1, #lua_folder) == lua_folder then add_covered_path("lua/" .. path:sub(#lua_folder + 1)) end
end
add_covered_path("lua/annotated_lua/worker.lua")
add_covered_path("lua/annotated_lua/workers_apart.lua")
-- All of them, so that the digest is the same on each platform.
for _, name in ipairs(programs.list_names(programs.root .. "/bin", "^luajit")) do add_covered_path("bin/" .. name) end
for _, name in ipairs(programs.list_names(programs.root .. "/lua/annotated_lua/tests", "%.lua$")) do
	if not IS_TEST_OF_ANOTHER_PROGRAM[name] then add_covered_path("lua/annotated_lua/tests/" .. name) end
end
for _, name in ipairs(programs.list_names(programs.root .. "/" .. TEST_DATA_FOLDER, "%.txt$")) do
	if TEST_DATA_FOLDER .. name ~= TESTED_CHECKER_DIGEST_PATH then add_covered_path(TEST_DATA_FOLDER .. name) end
end
table.sort(covered_paths)

local digest_input_parts = {}
for _, path in ipairs(covered_paths) do
	local text = outside.read(programs.root .. "/" .. path)
	digest_input_parts[#digest_input_parts + 1] = path .. " " .. #text .. " " .. text
end
local current_checker_digest = outside.sha256(table.concat(digest_input_parts, "\n")):gsub(".", function(byte) return ("%02x"):format(byte:byte()) end)
if outside.arguments[1] == "digest" then
	outside.print(current_checker_digest)
	return true
end
local tested_checker_digest = programs.files.read_file(programs.root .. "/" .. TESTED_CHECKER_DIGEST_PATH)
if tested_checker_digest == current_checker_digest .. "\n" then return true end
outside.print("FAIL The type checker or one of its tests has changed since all of its tests last passed. Run them, which takes several minutes, and commit "
	.. TESTED_CHECKER_DIGEST_PATH .. ", which they write if they pass:\n  bin/pdog start=annotated_lua.run tests/all.lua")
return false
