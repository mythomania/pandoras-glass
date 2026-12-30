-- What the shaders for triangles with depth take (data/shaders/solid.vert, solid.frag, solid_shrink.frag), as gpu.interface says it for
-- the quads: said once, here. lua/gpu/from_khronos/shaders.lua makes the start of their GLSL from it and compares the compiled
-- ones with it; model_3d.gpu_scene writes what they read.
--
-- A draw is `count` vertices, three for each triangle. The vertex shader finds each by its number in the records:
-- which index it has, and then its attributes, read the way a View says (model_3d.scene). So the records hold the bytes
-- of a file as they are, and nothing is converted for the card.
--
-- A draw's table is DRAW words in the records, at the word that the constant `at` names. Places in it are bytes from
-- the start of the records, and a place of floats is a multiple of 4.
local M = {}

-- matrix: where 16 floats are, column by column: from the mesh's coordinates to the scene's
-- mode: one of `modes`. turned: 1 if the matrix mirrors, so that front and back change places
-- indices: a View without `parts`; kind 0: the vertices in their order
-- position, normal, uv, color: a View each (VIEW words); kind 0: there is none
-- base: four floats, the color that all is multiplied with, not premultiplied
-- alpha: one of `alphas`; cutoff: a float, below which a pixel is left out if alpha is "mask"
-- sides: 2 if both sides are seen. unlit: 1 if the color is shown without light
-- texture: 1 if a picture is its color, while the draw has one (the constant `textured`); then how it goes on beyond
--   its edges across and down (one of `wraps`), and six floats a to f that are applied to the uv first
M.draw = { "matrix", "mode", "turned", "indices", "indices_stride", "indices_kind", "indices_parts", "indices_normalized", "position", "position_stride", "position_kind",
	"position_parts", "position_normalized", "normal", "normal_stride", "normal_kind", "normal_parts", "normal_normalized", "uv", "uv_stride", "uv_kind", "uv_parts",
	"uv_normalized", "color", "color_stride", "color_kind", "color_parts", "color_normalized", "base", "base_g", "base_b", "base_a", "alpha", "cutoff", "sides", "unlit",
	"texture", "wrap_across", "wrap_down", "uv_a", "uv_b", "uv_c", "uv_d", "uv_e", "uv_f" }
M.DRAW = #M.draw
-- place, stride, kind, parts, normalized
M.VIEW = 5

-- The numbers of glTF's component types, which a View's `kind` is one of, and 0 for none.
M.kinds = { none = 0, i8 = 5120, u8 = 5121, i16 = 5122, u16 = 5123, u32 = 5125, float = 5126 }
M.SIZES = { [5120] = 1, [5121] = 1, [5122] = 2, [5123] = 2, [5125] = 4, [5126] = 4 }
M.modes = { triangles = 0, strip = 1, fan = 2 }
M.alphas = { opaque = 0, mask = 1, blend = 2 }
M.wraps = { ["repeat"] = 0, mirror = 1, clamp = 2 }

-- The bindings are gpu.interface's, of which only the records and `picture` are read.
M.bindings = { "records", "masks", "picture", "behind" }
--: is(M.bindings, List(String))
-- 32 bits each, whole numbers. at: the word of the draw's table. clears: 1 if the draw only empties the picture and
-- its depth, and reads nothing; for solid_shrink.frag, how many pixels in each direction it takes the mean of. first: the number of the draw's first vertex, a multiple of 3, so that a draw can be
-- made in pieces. textured: 1 if the draw has a picture, which the card says itself, so that the records needn't
-- change when a picture arrives. indexed: 1 if the card has read the vertex's index already (index_size in gpu.vulkan_device), which the
-- card says itself, too. `first` counts for nothing then
M.constants = { "at", "clears", "first", "textured", "indexed" }
--: is(M.constants, List(String))
-- Floats. to_screen: from the scene's coordinates to Vulkan's clip space, 16 floats column by column. eye: where the
-- viewer is. light: the direction to the light, of length 1; light_much: how strong it is; around: how strong the light
-- from everywhere is, above and below
M.reals = { "to_screen_0", "to_screen_1", "to_screen_2", "to_screen_3", "to_screen_4", "to_screen_5", "to_screen_6", "to_screen_7", "to_screen_8", "to_screen_9",
	"to_screen_10", "to_screen_11", "to_screen_12", "to_screen_13", "to_screen_14", "to_screen_15", "eye_x", "eye_y", "eye_z", "light_x", "light_y", "light_z",
	"light_much", "around_above", "around_below" }
--: is(M.reals, List(String))
M.CONSTANTS = #M.constants + #M.reals
-- How long the draws of one order can take at most. A card can't be interrupted: the kernel resets it after some
-- seconds, for all programs. So nothing is submitted that could take long, whatever is in a file. A triangle covers
-- no more than the scissor rectangle, once, and whoever knows its size can give a lower limit. Costs: of one fragment, one vertex and one
-- draw (ms), as this card was measured to have them (gpu.triangle_cost_benchmark).
-- longest: the most that the draws of an order may cost together (ms).
--: Costs = { fragment = Number, vertex = Number, draw = Number, longest = Number }
-- `longest` on a card, with much room to what a kernel allows, as a measurement can be off; and on a driver that calculates
-- on the processor, which nothing resets: none, and whoever fills orders there follows how long they take (model_3d.card_drawer).
M.ON_CARD, M.ON_PROCESSOR = 50, 1e12
-- count: of vertices. pixels: at most so many fragments are calculated for all triangles together.
function M.cost(costs, count, pixels)
	--: is(costs, Costs); is(count, Number); is(pixels, Number)
	--: returns(Number)
	return pixels * costs.fragment + count * costs.vertex + costs.draw
end
-- The most fragments of `count` vertices in a scissor rectangle of w x h. At the edges of a triangle, whole blocks of 2x2 are calculated.
function M.most_pixels(count, w, h)
	--: is(count, Number); is(w, Number); is(h, Number)
	--: returns(Number)
	return count / 3 * (w + 2) * (h + 2)
end
-- The same for `count` vertices whose triangles have these areas and perimeters on the screen, in sum (pixels). The blocks that a triangle
-- touches lie within 2 sqrt(2) of it, the diagonal of a block, so they cover at most area + 2 sqrt(2) perimeter + 8 pi. Twice the perimeter is for the edges that clipping adds.
function M.pixels_of(count, area, perimeter)
	--: is(count, Number); is(area, Number); is(perimeter, Number)
	--: returns(Number)
	return area + 4 * math.sqrt(2) * perimeter + count / 3 * 8 * math.pi
end
-- At most so many pixels in each direction become one in a "shrink" step.
M.MOST_SHRINK = 3
-- What a "shrink" step that writes w x h pixels costs at most, each the mean of `by` x `by`. The measured fragment reads four texels outside of
-- the cache, and is lit and blended besides.
function M.shrink_cost(costs, by, w, h)
	--: is(costs, Costs); is(by, Number); is(w, Number); is(h, Number)
	--: returns(Number)
	return M.cost(costs, 3, M.most_pixels(3, w, h) * math.max(1, by * by / 4))
end
-- What the vertex stage hands on: place in the scene, normal, uv, color, and the word of the draw's table.
M.vertex_output_component_counts = { 3, 3, 2, 4, 0 }
--: is(M.vertex_output_component_counts, List(Number))
-- gl_FrontFacing
M.built_ins = { [17] = true }
--: is(M.built_ins, Set(Number))

-- The same as GLSL.
function M.glsl()
	local lines = {}
	local function number(name, value)
		--: is(name, String); is(value, Number)
		--: returns(String)
		return ("const uint %s = %du;"):format(name:upper(), value)
	end
	for index, name in ipairs(M.draw) do lines[#lines + 1] = number("draw_" .. name, index - 1) end
	lines[#lines + 1] = number("most_shrink", M.MOST_SHRINK)
	local named = {}
	for group, values in pairs({ kind = M.kinds, mode = M.modes, alpha = M.alphas, wrap = M.wraps }) do
		for name, value in pairs(values) do named[#named + 1] = number(group .. "_" .. name, value) end
	end
	table.sort(named)
	for _, line in ipairs(named) do lines[#lines + 1] = line end
	lines[#lines + 1] = "layout(std430, set = 0, binding = 0) readonly buffer Records { uint records[]; };"
	lines[#lines + 1] = "layout(set = 0, binding = 2) uniform texture2D picture;"
	lines[#lines + 1] = "layout(push_constant) uniform Constants { int " .. table.concat(M.constants, "; int ") .. "; float " .. table.concat(M.reals, "; float ") .. "; };"
	return table.concat(lines, "\n") .. "\n"
end

return M
