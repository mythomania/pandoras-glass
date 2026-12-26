-- Makes the wrappers of the interfaces (lua/watching.lua), next to each: lua/folders/folder_watched.lua from lua/folders/folder.lua.
--
--   bin/luajit tools/watched/write.lua [folders.folder ...]
--
-- Without a name, all that are there already. tests/watching_test.lua finds those that aren't what this makes.
local ROOT = arg[0]:match("^(.*)/tools/watched/[^/]*$") or "."
local modules = dofile(ROOT .. "/lua/sandbox.lua").modules(ROOT .. "/lua/")
local module = modules.load(ROOT .. "/tools/watched/module.lua")()
local syntax = modules.load(ROOT .. "/check/syntax.lua")()

local names = { unpack(arg) }
if #names == 0 then
	for path in io.popen("cd '" .. ROOT .. "/lua' && LC_ALL=C ls */*_watched.lua"):lines() do names[#names + 1] = path:gsub("_watched%.lua$", ""):gsub("/", ".") end
end
local function find(name)
	local file = assert(io.open(ROOT .. "/lua/" .. name:gsub("%.", "/") .. ".lua", "rb"))
	local text = file:read("*a")
	file:close()
	return text
end
for _, name in ipairs(names) do
	local path = ROOT .. "/lua/" .. name:gsub("%.", "/")
	local text = module.write(syntax.parse, name, find(name), find)
	local file = assert(io.open(path .. "_watched.lua", "wb"))
	file:write(text)
	file:close()
end
