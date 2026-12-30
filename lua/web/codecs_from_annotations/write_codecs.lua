-- Makes what carries the interfaces to a page (lua/web/codec.lua), next to each: lua/folders/folder_codec.lua from lua/folders/folder.lua.
--
--   bin/luajit lua/web/codecs_from_annotations/write_codecs.lua [folders.folder ...]
--
-- And beside it what its types are as data (lua/web/type_descriptions.lua): lua/folders/folder_types.lua.
-- Without a name, all that are there already.
local REPOSITORY_ROOT = arg[0]:match("^(.*)/lua/web/codecs_from_annotations/[^/]*$") or "."
local format_source = loadfile(REPOSITORY_ROOT .. "/lua/pdog/formatted_text.lua")(REPOSITORY_ROOT)
local modules = dofile(REPOSITORY_ROOT .. "/lua/sandbox.lua").modules(REPOSITORY_ROOT .. "/lua/")
local codec_generator = modules.load(REPOSITORY_ROOT .. "/lua/web/codecs_from_annotations/generate_codec.lua")()
local type_description_generator = modules.load(REPOSITORY_ROOT .. "/lua/web/codecs_from_annotations/generate_type_descriptions.lua")()
local wrapper_generator = modules.load(REPOSITORY_ROOT .. "/lua/watching_from_annotations/generate_wrapper.lua")()
local hash = modules.load(REPOSITORY_ROOT .. "/lua/web/hash.lua")()
local syntax = modules.load(REPOSITORY_ROOT .. "/lua/annotated_lua/syntax.lua")()

local module_names = { unpack(arg) }
if #module_names == 0 then
	for path in io.popen("cd '" .. REPOSITORY_ROOT .. "/lua' && LC_ALL=C ls */*_codec.lua"):lines() do module_names[#module_names + 1] = path:gsub("_codec%.lua$", ""):gsub("/", ".") end
end
local function read_module(module_name)
	local file = assert(io.open(REPOSITORY_ROOT .. "/lua/" .. module_name:gsub("%.", "/") .. ".lua", "rb"))
	local text = file:read("*a")
	file:close()
	return text
end
local function write_formatted_file(path, text)
	local file = assert(io.open(path, "wb"))
	file:write(format_source(text))
	file:close()
end
for _, module_name in ipairs(module_names) do
	local path_without_extension = REPOSITORY_ROOT .. "/lua/" .. module_name:gsub("%.", "/")
	write_formatted_file(path_without_extension .. "_codec.lua", codec_generator.write(wrapper_generator, syntax.parse, module_name, read_module, function(text) return hash.hex_from_bytes(hash.sha256(text)):sub(1, 8) end))
	write_formatted_file(path_without_extension .. "_types.lua", type_description_generator.write(wrapper_generator, syntax.parse, module_name, read_module))
end
