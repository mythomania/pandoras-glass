-- Compiles data/shaders with Khronos' compiler:
--
--   bin/luajit lua/gpu/from_khronos/shaders.lua <glslang> <spirv-val> <directory>            writes data/shaders/*.spv
--   bin/luajit lua/gpu/from_khronos/shaders.lua <glslang> <spirv-val> <directory> compare    only says whether they would be the same
--
-- directory: for files that are only there meanwhile
--
-- Each begins with what gpu.interface says, and what comes out is compared with that and with Vulkan's rules for shaders.
local ROOT = arg[0]:match("^(.*)/lua/gpu/from_khronos/[^/]*$") or "."
package.path = ROOT .. "/lua/?.lua"
local interface = require("gpu.interface")
local shading = require("model_3d.shading")
local solid = require("gpu.triangle_pipeline")
local spirv = require("gpu.spirv")
local compiler, validator, directory, compare = assert(arg[1]), assert(arg[2]), assert(arg[3]), arg[4] == "compare"

local function read(path)
	local file = assert(io.open(path, "rb"))
	local text = file:read("*a")
	file:close()
	return text
end
local function write(path, text)
	local file = assert(io.open(path, "wb"))
	file:write(text)
	file:close()
end
local function run(...)
	local words = { ... }
	for index, word in ipairs(words) do words[index] = "'" .. word:gsub("'", "'\\''") .. "'" end
	assert(os.execute(table.concat(words, " ")) == 0, words[1] .. " failed")
end

-- Those that are compiled from another one's source, with a macro
local VARIANTS = { ["plain.frag"] = { "item.frag", "PLAIN" } }
for name, stage in pairs({ ["quad.vert"] = "vertex", ["item.frag"] = "fragment", ["plain.frag"] = "fragment", ["planes.frag"] = "fragment", ["solid.vert"] = "vertex", ["solid.frag"] = "fragment", ["solid_shrink.frag"] = "fragment" }) do
	local variant = VARIANTS[name] or { name }
	local like = name:find("^solid") and solid or nil
	local source, result = directory .. "/" .. name, directory .. "/" .. name .. ".spv"
	write(source, "#version 450\n#extension GL_EXT_samplerless_texture_functions : require\n" .. (variant[2] and "#define " .. variant[2] .. "\n" or "") .. (like or interface).glsl() .. (name == "solid.frag" and "#line 1 1\n" .. shading.glsl or "") .. "#line 1 0\n" .. read(ROOT .. "/data/shaders/" .. variant[1]))
	run(compiler, "-V", "--target-env", "vulkan1.1", "-g0", "-S", name:match("%.(%a+)$"), "-o", result, source)
	run(validator, "--target-env", "vulkan1.1", result)
	local code, target = read(result), ROOT .. "/data/shaders/" .. name .. ".spv"
	os.remove(source)
	os.remove(result)
	local wrong = spirv.wrong(code, stage, like and { bindings = like.bindings, constants = like.constants, reals = like.reals, between = like.vertex_output_component_counts, built_ins = like.built_ins } or nil)
	assert(not wrong, name .. ": " .. (wrong or ""))
	if compare then assert(read(target) == code, target .. " would be another") else write(target, code) end
	print(target, #code)
end
