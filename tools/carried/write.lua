-- Makes what carries the interfaces to a page (lua/web/carried.lua), next to each: lua/folders/folder_carried.lua from lua/folders/folder.lua.
--
--   bin/luajit tools/carried/write.lua [folders.folder ...]
--
-- Without a name, all that are there already.
local ROOT = arg[0]:match("^(.*)/tools/carried/[^/]*$") or "."
local modules = dofile(ROOT .. "/lua/sandbox.lua").modules(ROOT .. "/lua/")
local module = modules.load(ROOT .. "/tools/carried/module.lua")()
local watched = modules.load(ROOT .. "/tools/watched/module.lua")()
local hash = modules.load(ROOT .. "/lua/web/hash.lua")()
local syntax = modules.load(ROOT .. "/check/syntax.lua")()

local names = { unpack(arg) }
if #names == 0 then
	for path in io.popen("cd '" .. ROOT .. "/lua' && LC_ALL=C ls */*_carried.lua"):lines() do names[#names + 1] = path:gsub("_carried%.lua$", ""):gsub("/", ".") end
end
local function read(name)
	local file = assert(io.open(ROOT .. "/lua/" .. name:gsub("%.", "/") .. ".lua", "rb"))
	local text = file:read("*a")
	file:close()
	return text
end
for _, name in ipairs(names) do
	local path = ROOT .. "/lua/" .. name:gsub("%.", "/")
	local text = module.write(watched, syntax.parse, name, read, function(text) return hash.hex(hash.sha256(text)):sub(1, 8) end)
	local file = assert(io.open(path .. "_carried.lua", "wb"))
	file:write(text)
	file:close()
end
