-- What triangles cost on a card at worst, measured with the card itself (gpu.solid's Costs).
--
--   measure(card, memory, now_ms, is_software) -> card.costs from then on, or nil and why; card: a gpu.card that draws "solid" steps.
--     is_software: its driver calculates on the processor
--
-- Everything that a file can choose is as expensive as it can be: each fragment is lit, blended and reads four texels
-- that aren't in a cache, each vertex reads all its attributes from elsewhere in
-- memory, and each triangle covers a pixel or two. Each measurement starts
-- small and grows until it takes long enough to be exact, so that it can't take long on any card.
local gpu = require("gpu.card")
local memories = require("bind.memory")
local solid = require("gpu.solid")

-- An order that takes so long is long enough (ms), and how much larger the next one is otherwise.
local ENOUGH_MS, GROWS = 5, 4
-- How long an order may take to be waited for (ms).
local LONGEST_MS = 4000
-- The picture that is drawn into, and the texture, larger than the caches of most cards.
local SIZE, TEXTURE = 256, 2048
-- Triangles over the whole picture in one order: at first, and at most.
local FEW, MANY = 4, 4096
-- For vertices: how many a draw has, how many different ones, and how many bytes are between two of them. At most so many draws.
-- What a draw reads doesn't fit into a card's cache, of which the largest have 96 MB. Every driver takes buffers of 128 MiB.
local COUNT, VERTICES, STRIDE, DRAWS = 249999, 250000, 128, 128
-- Draws of one triangle, at most.
local SINGLE = 4096

local PLACE = {} --: is(PLACE, Map(String, Number))
for index, name in ipairs(solid.draw) do PLACE[name] = index - 1 end
local function place(name) return PLACE[name] or error("a draw has no " .. name) end
--: is_function(place, { String }, { Number })

return function(card, memory, now_ms, is_software)
	--: is(card, gpu.Card); is(memory, memories.Memory); is(now_ms, Function({}, { Number })); is(is_software, Boolean)
	-- Where in the records what is, in words: two tables, a matrix, three corners of nine numbers, their indices, the
	-- scattered indices, and four attributes for each vertex.
	local stride = STRIDE / 4
	local matrix = 2 * solid.DRAW
	local corners = matrix + 16
	local near = corners + 3 * 9
	local far = near + 3 * MANY
	local vertices = far + COUNT
	local words = memory.UInt32s(vertices + 4 * VERTICES * stride)
	local floats = words:floats()
	local function view(at, name, from, kind, parts, step)
		--: is(at, Number); is(name, String); is(from, Number); is(kind, Number); is(parts, Number); is(step, Number)
		local first = at + place(name)
		words:set(first, 4 * from)
		words:set(first + 1, 4 * step)
		words:set(first + 2, kind)
		words:set(first + 3, parts)
		words:set(first + 4, 0)
	end
	local function set(at, name, value) words:set(at + place(name), value) end
	--: is_function(set, { Number, String, Number }, {})
	for at = 0, solid.DRAW, solid.DRAW do
		set(at, "matrix", 4 * matrix)
		set(at, "alpha", solid.alphas.blend)
		set(at, "sides", 2)
		set(at, "texture", 1)
		for i = 0, 3 do floats:set(at + place("base") + i, 0.5) end
		-- More than a third of the texture between two pixels.
		floats:set(at + place("uv_a"), 0.37 * SIZE)
		floats:set(at + place("uv_d"), 0.37 * SIZE)
	end
	for i = 0, 3 do floats:set(matrix + 5 * i, 1) end
	-- Position, normal and uv of a triangle that covers the whole picture.
	for corner, all in ipairs({ { -1, -1, 0.5, 0, 0, 1, 0, 0 }, { 3, -1, 0.5, 0, 0, 1, 2, 0 }, { -1, 3, 0.5, 0, 0, 1, 0, 2 } }) do
		for i, value in ipairs(all) do floats:set(corners + 9 * (corner - 1) + i - 1, value) end
	end
	for i = 0, 3 * MANY - 1 do words:set(near + i, i % 3) end
	view(0, "indices", near, solid.kinds.u32, 1, 1)
	view(0, "position", corners, solid.kinds.float, 3, 9)
	view(0, "normal", corners + 3, solid.kinds.float, 3, 9)
	view(0, "uv", corners + 6, solid.kinds.float, 2, 9)
	-- They all lie around one point, so that a triangle covers a pixel or two.
	for i = 0, VERTICES - 1 do
		floats:set(vertices + i * stride, (i % 3 == 1 and 4 or 0) / SIZE)
		floats:set(vertices + i * stride + 1, (i % 3 == 2 and 4 or 0) / SIZE)
		floats:set(vertices + i * stride + 2, 0.5)
		for one = 1, 3 do
			for part = 0, 3 do floats:set(vertices + (one * VERTICES + i) * stride + part, 1) end
		end
	end
	-- 12347 has no factor in common with VERTICES.
	for i = 0, COUNT - 1 do words:set(far + i, i * 12347 % VERTICES) end
	view(solid.DRAW, "indices", far, solid.kinds.u32, 1, 1)
	for index, name in ipairs({ "position", "normal", "uv", "color" }) do
		view(solid.DRAW, name, vertices + (index - 1) * VERTICES * stride, solid.kinds.float, name == "color" and 4 or name == "uv" and 2 or 3, stride)
	end

	local records, why = card:buffer(words:bytes())
	local texels, why_no_texels = card:buffer(memory.Bytes(4 * TEXTURE * TEXTURE))
	local texture, why_no_texture = card:picture("color", TEXTURE, TEXTURE)
	local into, why_no_picture = card:picture("solid", SIZE, SIZE)
	if not records or not texels or not texture or not into then return nil, why or why_no_texels or why_no_texture or why_no_picture end

	-- How long these steps take, or nil and why it isn't known.
	local function timed(steps)
		--: is(steps, List(gpu.Step))
		local since = now_ms()
		local ticket, trouble = card:run(steps)
		if not ticket then return nil, trouble end
		if ticket:wait(LONGEST_MS) ~= "done" then return nil, "the card is gone, or hangs" end
		return now_ms() - since, nil
	end
	--: is_function(timed, { List(gpu.Step) }, { Optional(Number), Optional(String) })
	local uploaded, trouble = timed({ { kind = "upload", from = texels, into = texture, parts = { { at = 0, x = 0, y = 0, w = TEXTURE, h = TEXTURE } } } })
	if not uploaded then return nil, trouble end

	local bits = memory.UInt32s(solid.CONSTANTS)
	-- to_screen changes nothing.
	for i = 0, 3 do bits:floats():set(#solid.constants + 5 * i, 1) end
	local function draws(at, count, how_many)
		--: is(at, Number); is(count, Number); is(how_many, Number)
		local constants = { at }
		--: is(constants, List(Number))
		for i = 1, solid.CONSTANTS - 1 do constants[i + 1] = bits:get(i) end
		local list = {}
		--: is(list, List(gpu.SolidDraw))
		-- Every other one reads the texture, so that each needs other pictures than the one before.
		for i = 1, how_many do list[i] = { records = records, count = count, picture = i % 2 == 1 and texture or nil, blends = true, x = 0, y = 0, w = SIZE, h = SIZE, pixels = math.huge, index_at = 0, index_size = 0, constants = constants } end
		return { { kind = "solid", into = into, clear = true, draws = list } }
	end
	--: is_function(draws, { Number, Number, Number }, { List(gpu.Step) })
	-- For one of what steps_of(n) has n of.
	local function cost(few, many, steps_of)
		--: is(few, Number); is(many, Number); is(steps_of, Function({ Number }, { List(gpu.Step) }))
		local n = few
		while true do
			local took, why_not = timed(steps_of(n))
			if not took then return nil, why_not end
			if took >= ENOUGH_MS or n >= many then return took / n, nil end
			n = math.min(many, n * GROWS)
		end
	end
	--: is_function(cost, { Number, Number, Function({ Number }, { List(gpu.Step) }) }, { Optional(Number), Optional(String) })
	-- Nothing is refused while it's measured.
	card:measured({ fragment = 0, vertex = 0, draw = 0, longest = 0 })
	local triangle, no_triangle = cost(FEW, MANY, function(n) return draws(0, 3 * n, 1) end)
	local scattered, no_vertices = cost(1, DRAWS, function(n) return draws(solid.DRAW, COUNT, n) end)
	local single, no_draw = cost(16, SINGLE, function(n) return draws(solid.DRAW, 3, n) end)
	card:give_back(records)
	card:give_back(texels)
	card:let_go(texture)
	card:let_go(into)
	if not triangle or not scattered or not single then
		card:measured(nil)
		return nil, no_triangle or no_vertices or no_draw
	end
	local costs = { fragment = triangle / (SIZE * SIZE), vertex = scattered / COUNT, draw = single, longest = is_software and solid.ON_PROCESSOR or solid.ON_CARD }
	--: is(costs, solid.Costs)
	card:measured(costs)
	return costs, nil
end
