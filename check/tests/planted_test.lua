-- planted_test.lua: whether check.lua notices a mistake in any folder. In what it reads, one file of each folder that repository.lua lists for it begins with a mistake; no file
-- is changed. The other guards give the checker programs of their own, so they don't see that it leaves out some of the repository's files, or drops what it finds in them.
-- The standard input is that of check.lua --all. Only runs again when the checker, this file or the folders are others, as it takes some seconds.
local outside = ...
local repository = require("repository")
local MISTAKE = "local planted_mistake = 1 + {} "

local input = outside.input()
local folders, planted, count = {}, {}, 0
for path in input:gmatch("[^%z]+") do
	local is_typed = false
	for _, directory in ipairs(repository.typed) do is_typed = is_typed or path:sub(1, #directory) == directory end
	local folder = path:match("^(.*)/")
	if is_typed and path:find("%.lua$") and not repository.untyped[path] and not folders[folder] then
		folders[folder], planted[path], count = true, true, count + 1
		folders[#folders + 1] = folder
	end
end

local program, own_source = outside.load(outside.directory .. "check.lua"), outside.read(outside.directory .. "tests/planted_test.lua")
local said, store, key = {}, nil, nil
local PASSED = {}
local own = setmetatable({
	arguments = { "--all" },
	input = function() return input end,
	read = function(path) return (planted[path] and MISTAKE or "") .. outside.read(path) end,
	print = function() end,
	print_error = function(text) said[#said + 1] = text end,
	-- check.lua asks for it once all of it is loaded, so what it kept for the other files is found here, too.
	cache = function()
		store = outside.cache({ ["tests/planted_test.lua"] = true })
		key = store and store.key("planted", own_source, table.concat(folders, "\n"))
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
if failures == 0 and count > 0 and key then store.put(key, true) end
return failures == 0 and count > 0
