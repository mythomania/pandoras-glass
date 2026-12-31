-- Generates the wrapper modules of interfaces (lua/call_observer.lua), next to each: lua/folders/folder_observer.lua from lua/folders/folder.lua.
--
--   bin/luajit lua/watching_from_annotations/write_wrappers.lua [folders.folder ...]
--
-- Without names, regenerates all that exist.
local ROOT = arg[0]:match("^(.*)/lua/watching_from_annotations/[^/]*$") or "."
local formatted = loadfile(ROOT .. "/lua/pdog/formatted_text.lua")(ROOT)
local modules = dofile(ROOT .. "/lua/sandbox.lua").modules(ROOT .. "/lua/")
local module = modules.load_file(ROOT .. "/lua/watching_from_annotations/generate_wrapper.lua")()
local syntax = modules.load_file(ROOT .. "/lua/annotated_lua/syntax.lua")()

local names = { unpack(arg) }
if #names == 0 then
	for path in io.popen("cd '" .. ROOT .. "/lua' && LC_ALL=C ls */*_observer.lua"):lines() do names[#names + 1] = path:gsub("_observer%.lua$", ""):gsub("/", ".") end
end
local function read(name)
	local file = assert(io.open(ROOT .. "/lua/" .. name:gsub("%.", "/") .. ".lua", "rb"))
	local text = file:read("*a")
	file:close()
	return text
end
for _, name in ipairs(names) do
	local path = ROOT .. "/lua/" .. name:gsub("%.", "/")
	local text = formatted(module.write(syntax.parse, name, read))
	local file = assert(io.open(path .. "_observer.lua", "wb"))
	file:write(text)
	file:close()
end
