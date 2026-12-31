-- What draw.gpu_painter writes for the shaders, and what those take: said once,
-- here. lua/gpu/from_khronos/shaders.lua makes the start of their GLSL from it, and
-- compares what the compiled ones say of themselves with it.
--
-- One quad is drawn for each item. An item is ITEM words of 32 bits in the
-- records; what its cover and its paint need besides lies elsewhere in the
-- records, at the word that the item names. Numbers with a point are floats.
-- Places are pixels of the records. Those of the target come from them by a map,
-- which is another for each draw (constants).
local M = {}

-- The words of an item. quad: x0, y0, x1, y1, whole pixels. cover, hole,
-- paint: a kind and where the rest of it is. nested: whether the hole lies
-- in the cover and both are sharp. solid: how much of it is seen
M.item = { "quad", "quad_y0", "quad_x1", "quad_y1", "cover", "cover_at", "hole", "hole_at", "nested", "paint", "paint_at", "color", "solid", "unused",
	"unused_too", "unused_as_well" }
M.ITEM = #M.item

-- none: all of the quad, and as a hole, no hole
--   box: x0, y0, x1, y1, then the eight radii of draw.shape_coverage's CornerRadii in its order
--   soft: how many slices, deviation, then top, bottom, x0, x1 of each
--   mask: x, y; then x, y in the picture of masks, w, h, whole numbers
--   stroke: how many points, width, then x, y of each
M.covers = { none = 0, box = 1, soft = 2, mask = 3, stroke = 4 }

-- color: the item's, 0xAARRGGBB, not premultiplied
--   linear: table, from, dx, dy, repeats. radial: table, a to f, repeats
--   conic: table, a to f, angle
--     table: where the colors are, how many, how many a unit, lo, first, last
--     of draw.paint's GradientColorTable; colors are premultiplied 0xAARRGGBB
--   picture: a to f, again; x, y, w in the picture; then for across and down
--     how many pieces, and p0, p1, u0, u1, times of 3 of them
--   scaled: one ImagePart of draw.resampled_image's ScaledImagePlan: a to f; x0, y0, x1, y1; x, y, size; x, y, w, h in
--     the picture; then for across and down where the weights are, how many for each phase, first
--   frame: x, y, w, h, r, border's width, fill, border: draw.raster's draw_rounded_rectangle
--   layer: x, y of where the picture lies
--   blended: the same, x, y of where the picture of what is behind lies,
--     and the number of the mode. mixed: it was drawn over a copy of what is
--     behind, and takes its place as far as the item covers it
--   bent: one level of a distorted group (draw.distortion's Distortion), drawn on a picture of its own: x, y, cell, across, down, the index of the level;
--     by; its x, y; where the points are, u and v for each corner; where the index of each cell's level is
--   filtered: one pass of draw.filter, from a picture of its own: x, y of its first pixel; by; which pixels may be sampled: left, top, right, bottom; how many samples there are, and where dx, dy, weight of
--     each are; then what changes the color: 0: nothing, 1: brightness, contrast, saturation, 2: noise: its amount, and x, y of where it begins
M.paints = { color = 0, linear = 1, radial = 2, conic = 3, picture = 4, frame = 5, layer = 6, blended = 7, scaled = 8, bent = 9, filtered = 10 }
M.PIECES = 3
-- The kinds that the small shader for plain items knows (plain.frag).
M.plain_covers = { [M.covers.none] = true, [M.covers.box] = true, [M.covers.mask] = true }
--: is(M.plain_covers, Set(Number))
M.plain_paints = { [M.paints.color] = true, [M.paints.frame] = true, [M.paints.layer] = true }
--: is(M.plain_paints, Set(Number))

M.modes = { "multiply", "screen", "overlay", "darken", "lighten", "color_dodge", "color_burn", "hard_light", "soft_light", "difference",
	"exclusion", "hue", "saturation", "color", "luminosity", "mixed" }

-- No loop goes on for longer, whatever the records say.
M.MOST_SLICES, M.MOST_POINTS = 96, 17
-- As draw.resampling has them.
M.PHASES, M.MOST_TAPS = 256, 24
-- As draw.filter has it.
M.MOST_SAMPLES = 64
-- As draw.video_frame_planes has it.
M.MOST_REDUCTION = 32

-- The paint of an item for planes.frag, which converts a picture of a film (draw.video_frame_planes) and knows no other paint.
-- at: the byte in the records where the samples begin; to_w, to_h: the size of the converted picture before it's turned; matrix: its 12 coefficients, floats;
-- the others as in its VideoFramePlanes and PlaneLayout
M.planes = { "at", "pitch", "at_u", "at_v", "pitch_color", "bytes", "step", "w", "h", "color_w", "color_h", "shift_x", "shift_y", "siting_x", "siting_y",
	"to_w", "to_h", "turned", "matrix" }

-- What each binding is, in the order of their numbers from 0.
M.bindings = { "records", "masks", "picture", "behind" }
-- 32 bits each, as whole numbers. width, height: of the picture that is drawn
-- into; x, y: which pixel of the target its first one is; items: the word at
-- which they begin
M.constants = { "width", "height", "x", "y", "items" }
-- And then floats. forth: from the records' pixels to the target's, as a map a
-- to f; back: the other way. unit: how many of the records' pixels one of the
-- target's is wide, or 0 if both are the same but for whole pixels
M.reals = { "forth_a", "forth_b", "forth_c", "forth_d", "forth_e", "forth_f", "back_a", "back_b", "back_c", "back_d", "back_e", "back_f", "unit" }

-- The same as GLSL.
function M.glsl()
	local lines, kinds = {}, {}
	local function number(name, value)
		--: is(name, String); is(value, Number)
		--: returns(String)
		return ("const uint %s = %du;"):format(name:upper(), value)
	end
	for index, name in ipairs(M.item) do lines[#lines + 1] = number("item_" .. name, index - 1) end
	lines[#lines + 1] = number("item", M.ITEM)
	for name, value in pairs(M.covers) do kinds[#kinds + 1] = number("cover_" .. name, value) end
	for name, value in pairs(M.paints) do kinds[#kinds + 1] = number("paint_" .. name, value) end
	table.sort(kinds)
	for _, line in ipairs(kinds) do lines[#lines + 1] = line end
	for index, name in ipairs(M.modes) do lines[#lines + 1] = number("mode_" .. name, index) end
	lines[#lines + 1] = number("pieces", M.PIECES)
	lines[#lines + 1] = number("most_slices", M.MOST_SLICES)
	lines[#lines + 1] = number("most_points", M.MOST_POINTS)
	lines[#lines + 1] = number("phases", M.PHASES)
	lines[#lines + 1] = number("most_taps", M.MOST_TAPS)
	lines[#lines + 1] = number("most_samples", M.MOST_SAMPLES)
	lines[#lines + 1] = number("most_reduction", M.MOST_REDUCTION)
	for index, name in ipairs(M.planes) do lines[#lines + 1] = number("planes_" .. name, index - 1) end
	for index, name in ipairs(M.bindings) do
		lines[#lines + 1] = index == 1 and ("layout(std430, set = 0, binding = 0) readonly buffer Records { uint %s[]; };"):format(name)
			or ("layout(set = 0, binding = %d) uniform texture2D %s;"):format(index - 1, name)
	end
	lines[#lines + 1] = "layout(push_constant) uniform Constants { int " .. table.concat(M.constants, "; int ") .. "; float " .. table.concat(M.reals, "; float ") .. "; };"
	return table.concat(lines, "\n") .. "\n"
end

return M
