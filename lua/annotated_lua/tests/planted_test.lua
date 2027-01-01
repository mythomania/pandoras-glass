-- planted_test.lua: whether check.lua notices a mistake in any folder. In what it reads, one file of each folder that repository.lua lists for it begins with a mistake, and one of each folder with files
-- without types whose names are checked with a name that no type has; no file is changed. The other guards give the checker programs of their own, so they don't see that it leaves out some of the repository's files, or drops what it finds in them.
-- The standard input is that of check.lua --all. Only runs again when the checker, this file or the folders are others, as it takes some seconds.
local outside = ...
local repository = require("pdog.conventions")
local typed = require("annotated_lua.typed")
local MISTAKE = "local planted_mistake = 1 + {} "
local WRONG_NAME = "local planted_mistake = require(\"results\").no_such_name "

local input = outside.input()
local folders, planted, count = {}, {}, 0
for path in input:gmatch("[^%z]+") do
	local folder = path:match("^(.*)/")
	if path:find("%.lua$") then
		local is_typed, reason, _, unchecked_because = typed(repository, path)
		local mistake = is_typed and MISTAKE or reason and not unchecked_because and WRONG_NAME or nil
		local place = mistake and mistake .. folder
		if place and not folders[place] then
			folders[place], planted[path], count = true, mistake, count + 1
			folders[#folders + 1] = place
		end
	end
end

local program, own_source = outside.load(outside.directory .. "check.lua"), outside.read(outside.directory .. "tests/planted_test.lua")
local said, store, key = {}, nil, nil
local PASSED = {}
local own = setmetatable({
	arguments = { "--all" },
	input = function() return input end,
	read = function(path) return (planted[path] or "") .. outside.read(path) end,
	print = function() end,
	print_error = function(text) said[#said + 1] = text end,
	-- check.lua asks for it once all of it is loaded, so what it kept for the other files is found here, too.
	cache = function()
		store = outside.cache({ ["tests/planted_test.lua"] = true }, "check.lua")
		key = store and store.entry_key("planted", own_source, table.concat(folders, "\n"))
		if key and store.has(key) then error(PASSED, 0) end
		return store
	end,
}, { __index = outside })
local ran, result = pcall(program, own)
if not ran and result == PASSED then
	outside.print(("planted: %d folders, passed before"):format(count))
	return true
elseif not ran then
	error(result, 0)
end

local text, failures = table.concat(said, "\n"), 0
for path in pairs(planted) do
	if not text:find(path .. ":1:", 1, true) then
		failures = failures + 1
		outside.print("FAIL no mistake was found in " .. path)
	end
end
if failures == 0 and result then
	failures = 1
	outside.print("FAIL check.lua says that all is well")
end
outside.print(("planted: %d folders, %d failures"):format(count, failures))
if failures == 0 and count > 0 and key then
	store.put(key, true)
	store.finish()
end
return failures == 0 and count > 0
