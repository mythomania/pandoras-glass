-- Makes what carries the interfaces to a page (lua/web/codec.lua), next to each: lua/folders/folder_codec.lua from lua/folders/folder.lua.
--
--   bin/luajit lua/web/carried_from_annotations/write_codecs.lua [folders.folder ...]
--
-- And beside it what its types are as data (lua/web/type_descriptions.lua): lua/folders/folder_types.lua.
-- Without a name, all that are there already.
local ROOT = arg[0]:match("^(.*)/lua/web/carried_from_annotations/[^/]*$") or "."
local formatted = loadfile(ROOT .. "/lua/pdog/formatted_text.lua")(ROOT)
local modules = dofile(ROOT .. "/lua/sandbox.lua").modules(ROOT .. "/lua/")
local module = modules.load(ROOT .. "/lua/web/carried_from_annotations/generate_codec.lua")()
local types = modules.load(ROOT .. "/lua/web/carried_from_annotations/generate_type_descriptions.lua")()
local watched = modules.load(ROOT .. "/lua/watching_from_annotations/generate_wrapper.lua")()
local hash = modules.load(ROOT .. "/lua/web/hash.lua")()
local syntax = modules.load(ROOT .. "/lua/annotated_lua/syntax.lua")()

local names = { unpack(arg) }
if #names == 0 then
	for path in io.popen("cd '" .. ROOT .. "/lua' && LC_ALL=C ls */*_codec.lua"):lines() do names[#names + 1] = path:gsub("_codec%.lua$", ""):gsub("/", ".") end
end
local function read(name)
	local file = assert(io.open(ROOT .. "/lua/" .. name:gsub("%.", "/") .. ".lua", "rb"))
	local text = file:read("*a")
	file:close()
	return text
end
local function put(path, text)
	local file = assert(io.open(path, "wb"))
	file:write(formatted(text))
	file:close()
end
for _, name in ipairs(names) do
	local path = ROOT .. "/lua/" .. name:gsub("%.", "/")
	put(path .. "_codec.lua", module.write(watched, syntax.parse, name, read, function(text) return hash.hex(hash.sha256(text)):sub(1, 8) end))
	put(path .. "_types.lua", types.write(watched, syntax.parse, name, read))
end
