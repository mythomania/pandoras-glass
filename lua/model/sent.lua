-- A scene (model.scene) as what a browser draws it from with WebGL: a description, and two runs of bytes that it puts into
-- two buffers of its graphics card, one for vertices and one for indices. The runs are the ranges of the file's
-- buffers that the shown primitives use, as they are stored, one after the other: a View of the file is what
-- vertexAttribPointer and drawElements take, so no number is converted. The ranges of the largest parts come first.
--
--   sent.new({ memory, wake, now_ms, most_bytes }) -> Sending
--     most_bytes(): of all the buffers of one model, which are held in memory while it is sent
--   Sending.send(scene, source, told): told(a Sent), or told(nil, why). source: a model.drawing's Source
--   Sent: description; read(is_indices, at) -> at most PIECE bytes of that run from byte `at`, "" beyond its end;
--     close()
--
-- Only what scene.check_primitive found sound is described, as on the card. What a browser can't take as it is stored
-- is left out and said: a stride above 255, indices that don't lie one after the other, and indices that can have the
-- value that restarts a strip in WebGL 2 (the largest of their kind).
local checking = require("model.checking")
local drawing = require("model.drawing")
local memories = require("bind.memory")
local on_card = require("model.on_card")
local scenes = require("model.scene")

local M = {}

local floor, max, min, sqrt = math.floor, math.max, math.min, math.sqrt

M.PIECE = 4 * 1024 * 1024

-- at: the byte of its run where element 0 begins. The others are a scene.View's.
--: Run = { at = Number, stride = Number, kind = String, parts = Number, is_normalized = Boolean }
-- One primitive with its material. count: how many indices are drawn, or vertices without indices.
-- vertex_end, index_end: it can be drawn when its runs are there up to these bytes.
-- uv_transform: a, b, c, d, e, f of u' = a u + c v + e and v' = b u + d v + f. image: of the scene's images.
--: Part = { mode = String, count = Number, indices = Optional(Run), position = Run, normal = Optional(Run), color = Optional(Run), uv = Optional(Run),
--:     vertex_end = Number, index_end = Number, base_color = List(Number), alpha_mode = String, alpha_cutoff = Number,
--:     is_double_sided = Boolean, is_unlit = Boolean, image = Optional(Number), wrap_u = String, wrap_v = String, uv_transform = List(Number),
--:     magnify = Optional(String), minify = Optional(String), between_levels = Optional(String) }
-- matrix: from the part's coordinates to the folded scene's (on_card.fold). is_mirrored: it turns triangles around.
--: Draw = { part = Number, matrix = List(Number), is_mirrored = Boolean }
-- least, most: the corners of the box around all that is drawn, not folded. draws: those that blend come last.
-- images: those that a part names.
--: Description = { least = List(Number), most = List(Number), scale = Number, center = List(Number), vertex_bytes = Number, index_bytes = Number,
--:     parts = List(Part), draws = List(Draw), images = List(Number), lacks = List(scenes.Lack) }
--: Sent = { description = Description, read = Function({ Boolean, Number }, { String }), close = Function({}, {}) }
--: Options = { memory = memories.Memory, wake = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), most_bytes = Function({}, { Number }) }
--: Sending = { send = Function({ scenes.Scene, drawing.Source, Function({ Optional(Sent), Optional(String) }, {}) }, {}) }
-- A range of a buffer that is sent. importance: of the largest part that uses it. at: where it begins in its run.
--: Range = { buffer = Number, first = Number, last = Number, importance = Number, at = Number }

local MODES = { triangles = true, triangle_strip = true, triangle_fan = true }
--: is(MODES, Set(String))
local SIZES = { int8 = 1, uint8 = 1, int16 = 2, uint16 = 2, uint32 = 4, float32 = 4 }
--: is(SIZES, Map(String, Number))
-- The largest index that doesn't restart a strip.
local LARGEST = { uint8 = 254, uint16 = 65534, uint32 = 2 ^ 32 - 2 }
--: is(LARGEST, Map(String, Number))
local MOST_STRIDE = 255

-- The ranges without overlap, by buffer and place.
local function join(ranges)
	--: is(ranges, List(Range))
	table.sort(ranges, function(a, b)
		if a.buffer ~= b.buffer then return a.buffer < b.buffer end
		return a.first < b.first
	end)
	local out = {} --: is(out, List(Range))
	for _, range in ipairs(ranges) do
		local before = out[#out]
		if before and before.buffer == range.buffer and range.first <= before.last then
			before.last, before.importance = max(before.last, range.last), max(before.importance, range.importance)
		else
			out[#out + 1] = range
		end
	end
	return out
end
--: is_function(join, { List(Range) }, { List(Range) })

-- Puts them one after the other, the most important first, and says how long the run is. Then by where they begin in the run.
local function place(ranges)
	--: is(ranges, List(Range))
	table.sort(ranges, function(a, b)
		if a.importance ~= b.importance then return a.importance > b.importance end
		if a.buffer ~= b.buffer then return a.buffer < b.buffer end
		return a.first < b.first
	end)
	local at = 0
	for _, range in ipairs(ranges) do
		range.at = at
		at = at + range.last - range.first
	end
	return at
end
--: is_function(place, { List(Range) }, { Number })

-- Those of one buffer, by where they begin in it, to find the one that a View lies in.
local function index(ranges)
	--: is(ranges, List(Range))
	local by_buffer = {} --: is(by_buffer, Map(Number, List(Range)))
	for _, range in ipairs(ranges) do
		local list = by_buffer[range.buffer] or {}
		--: is(list, List(Range))
		list[#list + 1], by_buffer[range.buffer] = range, list
	end
	for _, list in pairs(by_buffer) do table.sort(list, function(a, b) return a.first < b.first end) end
	return function(buffer, at)
		local list = by_buffer[buffer]
		if not list then return nil end
		local low, high = 1, #list
		while low < high do
			local middle = floor((low + high + 1) / 2)
			local one = list[middle]
			if one and one.first <= at then low = middle else high = middle - 1 end
		end
		local found = list[low]
		if found and found.first <= at and at < found.last then return found.at + at - found.first end
		return nil
	end
end
--: is_function(index, { List(Range) }, { Function({ Number, Number }, { Optional(Number) }) })

-- How long the diagonal of a primitive's box can get under a matrix.
local function measure(matrix, least, most)
	--: is(matrix, List(Number)); is(least, List(Number)); is(most, List(Number))
	local diagonal, grows = 0, 0
	for axis = 1, 3 do
		local side = (most[axis] or 0) - (least[axis] or 0)
		diagonal = diagonal + side * side
		local x, y, z = matrix[4 * axis - 3] or 0, matrix[4 * axis - 2] or 0, matrix[4 * axis - 1] or 0
		grows = max(grows, x * x + y * y + z * z)
	end
	local size = sqrt(diagonal) * sqrt(grows)
	-- NaN and infinity count as nothing.
	return size >= 0 and size < math.huge and size or 0
end
--: is_function(measure, { List(Number), List(Number), List(Number) }, { Number })

function M.new(o)
	--: is(o, Options)
	local function send(scene, source, told)
		--: is(scene, scenes.Scene); is(source, drawing.Source)
		--: is(told, Function({ Optional(Sent), Optional(String) }, {}))
		local bytes, most_bytes = 0, o.most_bytes()
		for _, buffer in ipairs(scene.buffers) do bytes = bytes + buffer.size end
		if bytes > most_bytes then
			return told(nil, ("its geometry has %.0f MB, and up to %.0f MB are shown"):format(bytes / 1e6, most_bytes / 1e6))
		end
		local views, lacks, is_closed = {}, {}, false
		--: is(views, Map(Number, memories.View)); is(lacks, List(scenes.Lack))
		for _, lack in ipairs(scene.lacks) do lacks[#lacks + 1] = lack end
		local function lack(kind, text, details)
			--: is(kind, String); is(text, String); is(details, List(String))
			if #details > 0 then lacks[#lacks + 1] = { kind = kind, text = text, count = #details, is_minor = false, details = details } end
		end
		--: is_function(lack, { String, String, List(String) }, {})

		local function describe(has)
			--: is(has, checking.Has)
			local least, most = on_card.bound(scene, has)
			if not least or not most then return told(nil, "it has no triangles that can be shown") end
			local fold, world = on_card.fold(least, most), scenes.calculate_world_matrices(scene)
			-- What is drawn: each primitive once, by "mesh/number", with the largest that a node makes it.
			local importance, order, refused = {}, {}, {}
			--: is(importance, Map(String, Number)); is(order, List(String)); is(refused, List(String))
			local function is_taken(view, is_index)
				--: is(view, scenes.View); is(is_index, Boolean)
				local size = SIZES[view.kind]
				if not size or view.at % size ~= 0 then return false end
				if is_index then return LARGEST[view.kind] ~= nil and view.stride == size end
				return view.stride <= MOST_STRIDE and view.stride % size == 0
			end
			--: is_function(is_taken, { scenes.View, Boolean }, { Boolean })
			on_card.each_shown(scene, function(at, node, mesh)
				local matrix = world[at] or node.matrix
				for number, primitive in ipairs(mesh.primitives) do
					local low, high, key = primitive.least, primitive.most, (node.mesh or 0) .. "/" .. number
					local position, indices = primitive.attributes.position, primitive.indices
					if low and high and position and MODES[primitive.mode] and has(node.mesh or 0, number) and scenes.count_drawn(primitive) > 0 and importance[key] ~= -1 then
						local is_good = is_taken(position, false) and (not indices or is_taken(indices, true) and position.count - 1 <= (LARGEST[indices.kind] or 0))
						if not is_good then
							importance[key] = -1
							refused[#refused + 1] = (mesh.name ~= "" and mesh.name or "mesh " .. (node.mesh or 0)) .. ", part " .. number
						else
							if not importance[key] then order[#order + 1] = key end
							importance[key] = max(importance[key] or 0, measure(matrix, low, high))
						end
					end
				end
			end)
			lack("browser", #refused == 1 and "One part isn't shown in a web page: a browser can't draw it as it is stored." or #refused .. " parts aren't shown in a web page: a browser can't draw them as they are stored.", refused)

			local vertices, indices_of = {}, {}
			--: is(vertices, List(Range)); is(indices_of, List(Range))
			local function want(list, view, much)
				--: is(list, List(Range)); is(view, scenes.View); is(much, Number)
				if view.count < 1 then return end
				local first, last = view.at, view.at + (view.count - 1) * view.stride + (SIZES[view.kind] or 1) * view.parts
				list[#list + 1] = { buffer = view.buffer, first = first - first % 4, last = last + (-last) % 4, importance = much, at = 0 }
			end
			--: is_function(want, { List(Range), scenes.View, Number }, {})
			-- The attributes that a part is drawn with: what the card's shaders read, too.
			local function uses(primitive)
				--: is(primitive, scenes.Primitive)
				local material = primitive.material and scene.materials[primitive.material]
				local texture = material and material.base_color_texture
				local attributes = primitive.attributes
				local normal, color, uv = attributes.normal, attributes.color_0, texture and attributes["texcoord_" .. texture.set]
				return normal and is_taken(normal, false) and normal or nil, color and is_taken(color, false) and color or nil, uv and is_taken(uv, false) and uv or nil, material, uv and is_taken(uv, false) and texture or nil
			end
			--: is_function(uses, { scenes.Primitive }, { Optional(scenes.View), Optional(scenes.View), Optional(scenes.View), Optional(scenes.Material), Optional(scenes.Texture) })
			local function primitive_of(key)
				--: is(key, String)
				local mesh, number = key:match("^(%d+)/(%d+)$")
				local of = scene.meshes[tonumber(mesh) or 0]
				return of and of.primitives[tonumber(number) or 0]
			end
			--: is_function(primitive_of, { String }, { Optional(scenes.Primitive) })
			for _, key in ipairs(order) do
				local primitive, much = primitive_of(key), importance[key] or 0
				local position = primitive and primitive.attributes.position
				if primitive and position and much >= 0 then
					local normal, color, uv = uses(primitive)
					want(vertices, position, much)
					if normal then want(vertices, normal, much) end
					if color then want(vertices, color, much) end
					if uv then want(vertices, uv, much) end
					local indices = primitive.indices
					if indices then want(indices_of, indices, much) end
				end
			end
			vertices, indices_of = join(vertices), join(indices_of)
			local vertex_bytes, index_bytes = place(vertices), place(indices_of)
			local vertex_at, index_at = index(vertices), index(indices_of)

			local parts, part_of, images, is_named = {}, {}, {}, {}
			--: is(parts, List(Part)); is(part_of, Map(String, Number)); is(images, List(Number)); is(is_named, Set(Number))
			local function run(view, find)
				--: is(view, scenes.View); is(find, Function({ Number, Number }, { Optional(Number) }))
				local at = find(view.buffer, view.at)
				local out = { at = at or 0, stride = view.stride, kind = view.kind, parts = view.parts, is_normalized = view.is_normalized } --: is(out, Run)
				return out, (at or 0) + (view.count - 1) * view.stride + (SIZES[view.kind] or 1) * view.parts
			end
			--: is_function(run, { scenes.View, Function({ Number, Number }, { Optional(Number) }) }, { Run, Number })
			for _, key in ipairs(order) do
				local primitive = primitive_of(key)
				local position = primitive and primitive.attributes.position
				if primitive and position and (importance[key] or 0) >= 0 then
					local normal, color, uv, material, texture = uses(primitive)
					local vertex_end, index_end = 0, 0
					local function vertex(view)
						--: is(view, Optional(scenes.View))
						if not view then return nil end
						local out, ends = run(view, vertex_at)
						vertex_end = max(vertex_end, ends)
						return out
					end
					--: is_function(vertex, { Optional(scenes.View) }, { Optional(Run) })
					local placed, indices, indexed = run(position, vertex_at), primitive.indices, nil
					--: is(indexed, Optional(Run))
					local _, position_end = run(position, vertex_at)
					vertex_end = position_end
					if indices then indexed, index_end = run(indices, index_at) end
					local rotation = texture and texture.rotation or 0
					local s, c = math.sin(rotation), math.cos(rotation)
					local sx, sy = texture and texture.scale[1] or 1, texture and texture.scale[2] or 1
					local part = { mode = primitive.mode, count = scenes.count_drawn(primitive), indices = indexed, position = placed, normal = vertex(normal), color = vertex(color), uv = vertex(uv),
						vertex_end = 0, index_end = index_end, base_color = material and material.base_color or { 1, 1, 1, 1 }, alpha_mode = material and material.alpha_mode or "opaque",
						alpha_cutoff = material and material.alpha_cutoff or 0.5, is_double_sided = material ~= nil and material.is_double_sided, is_unlit = material ~= nil and material.is_unlit,
						image = texture and texture.image, wrap_u = texture and texture.wrap_u or "repeat", wrap_v = texture and texture.wrap_v or "repeat",
						uv_transform = { c * sx, s * sx, -s * sy, c * sy, texture and texture.offset[1] or 0, texture and texture.offset[2] or 0 },
						magnify = texture and texture.magnify, minify = texture and texture.minify, between_levels = texture and texture.between_levels }
					--: is(part, Part)
					part.vertex_end = vertex_end
					parts[#parts + 1], part_of[key] = part, #parts + 1
					local image = texture and texture.image
					if image and not is_named[image] then is_named[image], images[#images + 1] = true, image end
				end
			end

			local opaque, blended = {}, {}
			--: is(opaque, List(Draw)); is(blended, List(Draw))
			on_card.each_shown(scene, function(at, node, mesh)
				local given, matrix = world[at] or node.matrix, {}
				--: is(matrix, List(Number))
				for i = 1, 16 do
					local axis, value = (i - 1) % 4 + 1, given[i] or 0
					if axis <= 3 then value = fold.scale * (i > 12 and value - (fold.center[axis] or 0) or value) end
					matrix[i] = value
				end
				for number in ipairs(mesh.primitives) do
					local number_of = part_of[(node.mesh or 0) .. "/" .. number]
					local part = number_of and parts[number_of]
					if number_of and part then
						local draw = { part = number_of, matrix = matrix, is_mirrored = on_card.mirrors(matrix) } --: is(draw, Draw)
						if part.alpha_mode == "blend" then blended[#blended + 1] = draw else opaque[#opaque + 1] = draw end
					end
				end
			end)
			for _, draw in ipairs(blended) do opaque[#opaque + 1] = draw end
			if #opaque == 0 then return told(nil, "it has no triangles that a browser can show") end

			local description = { least = least, most = most, scale = fold.scale, center = fold.center, vertex_bytes = vertex_bytes, index_bytes = index_bytes,
				parts = parts, draws = opaque, images = images, lacks = lacks }
			--: is(description, Description)
			local function read(is_indices, at)
				--: is(is_indices, Boolean); is(at, Number)
				local ranges, size = is_indices and indices_of or vertices, is_indices and index_bytes or vertex_bytes
				if is_closed or not (at >= 0 and at < size and at % 1 == 0) then return "" end
				local low, high = 1, #ranges
				while low < high do
					local middle = floor((low + high + 1) / 2)
					local one = ranges[middle]
					if one and one.at <= at then low = middle else high = middle - 1 end
				end
				local out, left = {}, min(M.PIECE, size - at)
				--: is(out, List(String))
				while left > 0 do
					local range = ranges[low]
					local view = range and views[range.buffer]
					if not range or not view then break end
					local from = range.first + at - range.at
					-- A range ends at a multiple of 4, which can be beyond its buffer's end.
					local count = min(left, range.last - from)
					local there = max(0, min(count, view:size() - from))
					out[#out + 1] = view:text(from, there)
					if there < count then out[#out + 1] = ("\0"):rep(count - there) end
					at, left, low = at + count, left - count, low + 1
				end
				return table.concat(out)
			end
			--: is_function(read, { Boolean, Number }, { String })
			told({ description = description, read = read, close = function()
				is_closed = true
				views = {}
			end }, nil)
		end
		--: is_function(describe, { checking.Has }, {})

		local unread = {}
		--: is(unread, List(String))
		local function fill(at)
			--: is(at, Number)
			local buffer = scene.buffers[at]
			if is_closed then return end
			if not buffer then
				lack("outside", #unread == 1 and "One file that belongs to it can't be read, so a part is left out." or #unread .. " files that belong to it can't be read, so parts are left out.", unread)
				return checking.run({ wake = o.wake, now_ms = o.now_ms }, scene, views, function() return is_closed end, function(has, damaged)
					lack("damaged", #damaged == 1 and "One part is damaged and left out." or #damaged .. " parts are damaged and left out.", damaged)
					describe(has)
				end)
			end
			if buffer.size == 0 then return fill(at + 1) end
			local into = o.memory.Bytes(buffer.size)
			source.fill(at, into, function(trouble)
				if trouble then
					unread[#unread + 1] = (buffer.name and table.concat(buffer.name, "/") or "buffer " .. at) .. ": " .. trouble
				else
					views[at] = into:view(0, buffer.size)
				end
				-- Not from inside the answer, so that many buffers that answer at once don't nest.
				o.wake(function() fill(at + 1) end, 0)
			end)
		end
		--: is_function(fill, { Number }, {})
		fill(1)
	end
	--: is_function(send, { scenes.Scene, drawing.Source, Function({ Optional(Sent), Optional(String) }, {}) }, {})
	local own = { send = send } --: is(own, Sending)
	return own
end
--: is_function(M.new, { Options }, { Sending })

return M
