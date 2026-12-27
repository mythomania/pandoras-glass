-- A scene (model.scene) as the records that the card's shaders for triangles read (gpu.solid): the buffers' bytes as
-- they are in the file, and after them a table for each thing to draw and a matrix for each node that has a mesh.
--
--   on_card.lay(scene) -> a Layout, or nil and why: where everything goes, before memory is taken for it
--   on_card.write(scene, layout, words, has) -> the Draws. words: the layout's records, in which the
--     buffers' bytes already are. has(mesh, primitive) -> whether the bytes of this primitive were found sound
--     (scene.check_primitive); the others are left out
--   on_card.bound(scene, has) -> the corners of the box around all that is drawn, or nil if nothing is
--   on_card.each_shown(scene, f): f(index, node, mesh) for each node below the roots that has a mesh, once, parents first
--   on_card.mirrors(matrix) -> whether it turns triangles around
--
-- A buffer's bytes begin at a multiple of 4, so floats that the file aligned to their buffer are aligned in the records.
local checking = require("model.checking")
local scenes = require("model.scene")
local solid = require("gpu.solid")
local memories = require("bind.memory")

local M = {}

local floor, huge, max = math.floor, math.huge, math.max

-- places: for each buffer, the byte of the records where it begins. tables: the word where the draws' tables begin.
-- matrices: the word where the matrices begin. words: all of the records. draws, nodes: how many tables and matrices.
--: Layout = { places = List(Number), tables = Number, matrices = Number, words = Number, draws = Number, nodes = Number }
-- at: the word of its table. count: vertices. image: whose picture is its color, if it has one. blends: it's translucent,
-- and drawn after all others. matrix: from the mesh's coordinates to the scene's. least, most, boxes, sizes: the primitive's.
-- index_size: 2 or 4 if the card can read its indices itself, which are then that many bytes each from byte index_at
-- of the records; otherwise 0.
--: Fold = { scale = Number, center = List(Number) }
--: Draw = { at = Number, count = Number, image = Optional(Number), blends = Boolean, matrix = List(Number), least = Optional(List(Number)),
--:     index_at = Number, index_size = Number,
--:     most = Optional(List(Number)), boxes = Optional(List(Number)), sizes = Optional(List(Number)) }
--: local Has = checking.Has
--: Pictured = { id = Number, w = Number, h = Number }

local MODES = { triangles = solid.modes.triangles, triangle_strip = solid.modes.strip, triangle_fan = solid.modes.fan }
--: is(MODES, Map(String, Number))
local KINDS = { int8 = solid.kinds.i8, uint8 = solid.kinds.u8, int16 = solid.kinds.i16, uint16 = solid.kinds.u16, uint32 = solid.kinds.u32, float32 = solid.kinds.float }
--: is(KINDS, Map(String, Number))
local ALPHAS = { opaque = solid.alphas.opaque, mask = solid.alphas.mask, blend = solid.alphas.blend }
--: is(ALPHAS, Map(String, Number))
local WRAPS = { ["repeat"] = solid.wraps["repeat"], mirror = solid.wraps.mirror, clamp = solid.wraps.clamp }
--: is(WRAPS, Map(String, Number))
-- The records' places are 32 bits.
local MOST = 2 ^ 32 - 4

local NAMES = {}
--: is(NAMES, Map(String, Number))
for index, name in ipairs(solid.draw) do NAMES[name] = index - 1 end
local function named(name)
	--: is(name, String)
	return NAMES[name] or error("the draws have no " .. name)
end
--: is_function(named, { String }, { Number })

-- Calls f for each node below the roots that has a mesh, once, parents first.
local function each_shown(scene, f)
	--: is(scene, scenes.Scene)
	--: is(f, Function({ Number, scenes.Node, scenes.Mesh }, {}))
	local waiting, seen = {}, {}
	--: is(waiting, List(Number)); is(seen, Set(Number))
	for index = #scene.roots, 1, -1 do waiting[#waiting + 1] = scene.roots[index] end
	while #waiting > 0 do
		local index = table.remove(waiting) or 0
		local node = scene.nodes[index]
		if node and not seen[index] then
			seen[index] = true
			local mesh = node.mesh and scene.meshes[node.mesh]
			if mesh then f(index, node, mesh) end
			for at = #node.children, 1, -1 do waiting[#waiting + 1] = node.children[at] end
		end
	end
end
--: is_function(each_shown, { scenes.Scene, Function({ Number, scenes.Node, scenes.Mesh }, {}) }, {})
M.each_shown = each_shown

function M.lay(scene)
	--: is(scene, scenes.Scene)
	local places, at = {}, 0
	--: is(places, List(Number))
	for index, buffer in ipairs(scene.buffers) do
		places[index] = at
		at = at + buffer.size + (-buffer.size) % 4
	end
	local draws, nodes = 0, 0
	each_shown(scene, function(_, _, mesh)
		nodes = nodes + 1
		for _, primitive in ipairs(mesh.primitives) do
			if MODES[primitive.mode] then draws = draws + 1 end
		end
	end)
	local tables = at / 4
	local matrices = tables + draws * solid.DRAW
	local words = matrices + nodes * 16
	if words * 4 > MOST then return nil, "it is too large for the graphics card" end
	return { places = places, tables = tables, matrices = matrices, words = words, draws = draws, nodes = nodes }
end
--: is_function(M.lay, { scenes.Scene }, { Optional(Layout), Optional(String) })

-- The sign of what the upper left 3 x 3 of a matrix does to volumes.
local function mirrors(m)
	--: is(m, List(Number))
	local function at(i)
		--: is(i, Number)
		return m[i] or 0
	end
	--: is_function(at, { Number }, { Number })
	return at(1) * (at(6) * at(11) - at(7) * at(10)) - at(5) * (at(2) * at(11) - at(3) * at(10)) + at(9) * (at(2) * at(7) - at(3) * at(6)) < 0
end
--: is_function(mirrors, { List(Number) }, { Boolean })
M.mirrors = mirrors

-- How a scene is moved and scaled before its numbers get 32 bits: its middle to the origin, and its size to between
-- 1 and 2, by a power of two so that the scale rounds nothing. A node that is far from the origin then leaves its
-- corners their digits, which a card would spend on the distance.
function M.fold(least, most)
	--: is(least, List(Number)); is(most, List(Number))
	local size, center = 0, {}
	--: is(center, List(Number))
	for axis = 1, 3 do
		local low, high = least[axis] or 0, most[axis] or 0
		size, center[axis] = max(size, high - low), low + (high - low) / 2
	end
	local scale = 1
	if size > 0 and size < huge then
		while size * scale >= 2 do scale = scale / 2 end
		while size * scale < 1 do scale = scale * 2 end
	end
	return { scale = scale, center = center }
end
--: is_function(M.fold, { List(Number), List(Number) }, { Fold })

-- A projection of the scene as one of the folded scene: to_screen and where the eye is.
function M.folded(fold, to_screen, eye)
	--: is(fold, Fold); is(to_screen, List(Number)); is(eye, List(Number))
	local out, at, c, s = {}, {}, fold.center, fold.scale
	--: is(out, List(Number)); is(at, List(Number))
	for row = 1, 4 do
		local x, y, z = to_screen[row] or 0, to_screen[row + 4] or 0, to_screen[row + 8] or 0
		out[row], out[row + 4], out[row + 8] = x / s, y / s, z / s
		out[row + 12] = (to_screen[row + 12] or 0) + x * (c[1] or 0) + y * (c[2] or 0) + z * (c[3] or 0)
	end
	for axis = 1, 3 do at[axis] = s * ((eye[axis] or 0) - (c[axis] or 0)) end
	return out, at
end
--: is_function(M.folded, { Fold, List(Number), List(Number) }, { List(Number), List(Number) })

function M.write(scene, layout, words, has, fold)
	--: is(scene, scenes.Scene); is(layout, Layout)
	--: is(words, memories.UInt32s)
	--: is(has, Has); is(fold, Fold)
	local floats, world = words:floats(), scenes.calculate_world_matrices(scene)
	local places = layout.places
	local opaque, blended = {}, {}
	--: is(opaque, List(Draw)); is(blended, List(Draw))
	local table_at, matrix_at = layout.tables, layout.matrices
	-- A View that the shader can't read is left out: floats have to lie at a multiple of 4 from the buffer's start.
	local function put(at, name, view, parts)
		--: is(at, Number); is(name, String)
		--: is(view, Optional(scenes.View)); is(parts, Optional(Number))
		local first = at + named(name)
		for word = first, first + solid.VIEW - 1 do words:set(word, 0) end
		local kind = view and KINDS[view.kind]
		if not view or not kind then return false end
		local place = places[view.buffer]
		if not place or (kind == solid.kinds.float or kind == solid.kinds.u32) and view.at % 4 ~= 0 then return false end
		words:set(first, place + view.at)
		words:set(first + 1, view.stride)
		words:set(first + 2, kind)
		words:set(first + 3, parts or view.parts)
		words:set(first + 4, view.is_normalized and 1 or 0)
		return true
	end
	--: is_function(put, { Number, String, Optional(scenes.View), Optional(Number) }, { Boolean })
	each_shown(scene, function(index, node, mesh)
		local given, matrix = world[index] or node.matrix, {}
		--: is(matrix, List(Number))
		for i = 1, 16 do
			local axis = (i - 1) % 4 + 1
			local value = given[i] or 0
			if axis <= 3 then value = fold.scale * (i > 12 and value - (fold.center[axis] or 0) or value) end
			matrix[i] = value
			floats:set(matrix_at + i - 1, value)
		end
		for number, primitive in ipairs(mesh.primitives) do
			local mode = MODES[primitive.mode]
			if mode then
				local at, count = table_at, scenes.count_drawn(primitive)
				table_at = table_at + solid.DRAW
				for word = at, at + solid.DRAW - 1 do words:set(word, 0) end
				local attributes = primitive.attributes
				local indices = primitive.indices
				local is_whole = has(node.mesh or 0, number) and count > 0 and put(at, "position", attributes.position)
					and (not indices or put(at, "indices", indices, 1))
				if is_whole then
					words:set(at + named("matrix"), 4 * matrix_at)
					words:set(at + named("mode"), mode)
					words:set(at + named("turned"), mirrors(matrix) and 1 or 0)
					put(at, "normal", attributes.normal)
					put(at, "color", attributes.color_0)
					local material = primitive.material and scene.materials[primitive.material]
					local base = material and material.base_color or { 1, 1, 1, 1 }
					for i = 1, 4 do floats:set(at + named("base") + i - 1, base[i] or 1) end
					local alpha = material and ALPHAS[material.alpha_mode] or solid.alphas.opaque
					words:set(at + named("alpha"), alpha)
					floats:set(at + named("cutoff"), material and material.alpha_cutoff or 0.5)
					words:set(at + named("sides"), material and material.is_double_sided and 2 or 1)
					words:set(at + named("unlit"), material and material.is_unlit and 1 or 0)
					local texture = material and material.base_color_texture
					local image = nil --: is(image, Optional(Number))
					if texture and put(at, "uv", attributes["texcoord_" .. texture.set]) then
						image = texture.image
						words:set(at + named("texture"), 1)
						words:set(at + named("wrap_across"), WRAPS[texture.wrap_u] or solid.wraps["repeat"])
						words:set(at + named("wrap_down"), WRAPS[texture.wrap_v] or solid.wraps["repeat"])
						-- KHR_texture_transform: scaled, turned counter-clockwise, moved.
						local s, c = math.sin(texture.rotation), math.cos(texture.rotation)
						local sx, sy = texture.scale[1] or 1, texture.scale[2] or 1
						local uv = { c * sx, s * sx, -s * sy, c * sy, texture.offset[1] or 0, texture.offset[2] or 0 }
						for i = 1, 6 do floats:set(at + named("uv_a") + i - 1, uv[i] or 0) end
					end
					-- A card reads the indices of a triangle list itself if they lie one after the other at a multiple of their size.
					-- Vulkan only promises indices below 2^24 (maxDrawIndexedIndexValue without fullDrawIndexUint32).
					local index_at, index_size = 0, 0
					if indices and primitive.mode == "triangles" then
						local size = indices.kind == "uint16" and 2 or indices.kind == "uint32" and 4 or 0
						local first = (places[indices.buffer] or 0) + indices.at
						local position = attributes.position
						if size > 0 and indices.stride == size and first % size == 0 and position and position.count <= 2 ^ 24 then index_at, index_size = first, size end
					end
					local draw = { at = at, count = count, image = image, blends = alpha == solid.alphas.blend, matrix = matrix, least = primitive.least,
						most = primitive.most, boxes = primitive.boxes, sizes = primitive.sizes, index_at = index_at, index_size = index_size }
					--: is(draw, Draw)
					if draw.blends then blended[#blended + 1] = draw else opaque[#opaque + 1] = draw end
				end
			end
		end
		matrix_at = matrix_at + 16
	end)
	for _, draw in ipairs(blended) do opaque[#opaque + 1] = draw end
	return opaque
end
--: is_function(M.write, { scenes.Scene, Layout, memories.UInt32s, Has, Fold }, { List(Draw) })

function M.bound(scene, has)
	--: is(scene, scenes.Scene)
	--: is(has, Has)
	local world = scenes.calculate_world_matrices(scene)
	local least, most = { huge, huge, huge }, { -huge, -huge, -huge }
	--: is(least, List(Number)); is(most, List(Number))
	each_shown(scene, function(index, node, mesh)
		local m = world[index] or node.matrix
		for number, primitive in ipairs(mesh.primitives) do
			local low, high = primitive.least, primitive.most
			if low and high and MODES[primitive.mode] and has(node.mesh or 0, number) then
				for corner = 0, 7 do
					local x = (corner % 2 == 0 and low[1] or high[1]) or 0
					local y = (floor(corner / 2) % 2 == 0 and low[2] or high[2]) or 0
					local z = (corner >= 4 and high[3] or low[3]) or 0
					for axis = 1, 3 do
						local value = (m[axis] or 0) * x + (m[axis + 4] or 0) * y + (m[axis + 8] or 0) * z + (m[axis + 12] or 0)
						if value < (least[axis] or huge) then least[axis] = value end
						if value > (most[axis] or -huge) then most[axis] = value end
					end
				end
			end
		end
	end)
	for axis = 1, 3 do
		-- NaN and infinity fail this, too.
		local low, high = least[axis] or huge, most[axis] or -huge
		if not (low <= high and high - low < huge) then return nil, nil end
	end
	return least, most
end
--: is_function(M.bound, { scenes.Scene, Has }, { Optional(List(Number)), Optional(List(Number)) })

return M
