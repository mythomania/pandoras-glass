-- A Drawer (model.drawing) that draws on a graphics card, with the shaders for triangles (gpu.solid): the scene's
-- buffers go to the card once, as records (model.on_card), and each picture is one order whose pixels are read back.
--
--   card_drawer({ memory, card, wake, now_ms, most_bytes, longest_ms }) -> a Drawer
--     card: writer() -> where the next order for the card's process is written (model.card_writer), or nil while there
--       is no such process. A new process has a new one, and knows nothing of what the old one was sent.
--       send(pixels, done): sends what was written. pixels: how many pixels the order reads back, or nil.
--       done(is_done, those pixels)
--     wake(f, at): calls f at this time (ms, as now_ms), after what else is waiting. most_bytes(): of geometry on the card. longest_ms(): one picture that isn't done after this is given up
--
-- The bytes that go to the card are a copy that nobody else can change, and only what scene.check_primitive found
-- sound in that copy is drawn: the shaders read wherever indices and Views lead.
local cameras = require("model.camera")
local drawing = require("model.drawing")
local memories = require("bind.memory")
local on_card = require("model.on_card")
local orders = require("gpu.orders")
local pieces = require("model.pieces")
local raster = require("draw.raster")
local scenes = require("model.scene")
local solid = require("gpu.solid")
local writers = require("model.card_writer")

--: extends(on_card.Draw, pieces.Drawn)
--: Card = { writer = Function({}, { Optional(writers.Writer) }), send = Function({ Optional(Number), Function({ Boolean, Optional(memories.UInt32s) }, {}) }, {}) }
--: Options = { memory = memories.Memory, card = Card, wake = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), most_bytes = Function({}, { Number }),
--:     longest_ms = Function({}, { Number }), most_textures = Function({}, { Number }) }

-- How long checking goes on before others get their turn (ms), and how many indices and vertices are checked between
-- two looks at the clock.
local SLICE_MS, ELEMENTS = 4, 20000
-- How long a picture waits for the card's process to start (ms), and how often it looks.
local STARTS_MS, LOOKS_MS = 15000, 30
-- A picture is drawn in several orders, each of which has as many triangles as can cost as much as
-- the costs' `longest` on this card at worst.
-- The most pixels of a picture that is drawn, and of a texture. Emptying, reading back and filling one aren't counted
-- into what an order may cost (gpu.solid), so their size has a limit here: 8192 x 8192.
local MOST_PIXELS = 2 ^ 26
-- The most pixels of a picture that is drawn larger for smooth edges. A pixel takes 8 bytes with its depth: 256 MiB.
local MOST_ENLARGED = 2 ^ 25
-- Where the costs' `longest` is above gpu.solid.ON_CARD, nothing has to be strict, and what triangles cost at worst is
-- far above what they cost: there an order is filled up to a count that follows how long the last one took, toward
-- PIECE_MS (ms), at most GROWS times as much as before.
local PIECE_MS, GROWS = 50, 4
-- How many boxes of triangles are looked at before others get their turn.
local BOXES = 8192
-- Toward the light, and how strong it and the light from everywhere are (gpu.solid's reals).
local LIGHT, LIGHT_MUCH, ABOVE, BELOW = { -0.371, 0.743, 0.557 }, 0.8, 0.35, 0.15

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

-- A picture at half the width and height: each pixel the mean of four, colors weighted by their alpha as they aren't
-- multiplied with it.
local function halve(memory, image)
	--: is(memory, memories.Memory); is(image, raster.Image)
	local w, h = max(1, floor(image.w / 2)), max(1, floor(image.h / 2))
	local out = memory.UInt32s(w * h)
	local from, to = image.px:bytes(), out:bytes()
	local right, below = image.w > 1 and 4 or 0, image.h > 1 and 4 * image.w or 0
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local at, into = 4 * (2 * y * image.w + 2 * x), 4 * (y * w + x)
			local a1, a2, a3, a4 = from:get(at + 3), from:get(at + right + 3), from:get(at + below + 3), from:get(at + below + right + 3)
			local alpha = a1 + a2 + a3 + a4
			for part = 0, 2 do
				local sum = alpha == 0 and from:get(at + part) + from:get(at + right + part) + from:get(at + below + part) + from:get(at + below + right + part)
					or (from:get(at + part) * a1 + from:get(at + right + part) * a2 + from:get(at + below + part) * a3 + from:get(at + below + right + part) * a4) * 4 / alpha
				to:set(into + part, floor(sum / 4 + 0.5))
			end
			to:set(into + 3, floor(alpha / 4 + 0.5))
		end
	end
	return { px = out, w = w, h = h }
end
--: is_function(halve, { memories.Memory, raster.Image }, { raster.Image })

local function megabytes(bytes)
	--: is(bytes, Number)
	return ("%.0f MB"):format(bytes / 1e6)
end
--: is_function(megabytes, { Number }, { String })

return function(o)
	--: is(o, Options)
	local function show(scene, source, told)
		--: is(scene, scenes.Scene); is(source, drawing.Source)
		--: is(told, Function({ Optional(drawing.Shown), Optional(String) }, {}))
		local layout, why = on_card.lay(scene)
		if not layout then return told(nil, why) end
		local most_bytes = o.most_bytes()
		if layout.words * 4 > most_bytes then
			return told(nil, "its geometry has " .. megabytes(layout.words * 4) .. ", and up to " .. megabytes(most_bytes) .. " are shown")
		end
		local words = o.memory.UInt32s(layout.words)
		local bytes, views = words:bytes(), {}
		--: is(views, Map(Number, memories.View))
		local lacks, sound, is_closed = {}, {}, false
		--: is(lacks, List(scenes.Lack)); is(sound, Map(Number, Set(Number)))
		for _, lack in ipairs(scene.lacks) do lacks[#lacks + 1] = lack end
		local function lack(kind, text, details)
			--: is(kind, String); is(text, String); is(details, List(String))
			if #details > 0 then lacks[#lacks + 1] = { kind = kind, text = text, count = #details, is_minor = false, details = details } end
		end
		--: is_function(lack, { String, String, List(String) }, {})
		local has = function(mesh, primitive)
			local of = sound[mesh]
			return of ~= nil and of[primitive] == true
		end
		--: is(has, on_card.Has)

		-- What the card's process has: its writer, and the numbers there of the records, the picture that is drawn into
		-- and the textures (pictures[...].id), 0 for none. is_sent: it has the records. is_pictured: and every texture that
		-- is here.
		local process, is_sent, is_pictured, records, picture, picture_w, picture_h = nil, false, false, 0, 0, 0, 0
		-- small: the picture that is read where `picture` is drawn larger for smooth edges, 0 for none.
		local small, small_w, small_h = 0, 0, 0
		--: is(process, Optional(writers.Writer))
		local pictures, textures, draws, hears = {}, {}, {}, {}
		--: is(pictures, Map(Number, on_card.Pictured)); is(textures, Map(Number, raster.Image)); is(draws, List(on_card.Draw)); is(hears, List(Function({}, {})))
		local fold = { scale = 1, center = { 0, 0, 0 } } --: is(fold, on_card.Fold)
		local function rewrite()
			draws = on_card.write(scene, layout, words, has, fold)
			is_sent = false
		end

		-- Each is an order of its own, as an order has one memory with it.
		local function send_all(own)
			--: is(own, writers.Writer)
			if records ~= 0 then orders.code.gone(own.steps, records) end
			records = own:new_id()
			orders.code.records(own.steps, records, own:give(words), layout.words)
			o.card.send(nil, function() end)
		end
		--: is_function(send_all, { writers.Writer }, {})
		local function send_pictures(own)
			--: is(own, writers.Writer)
			for image, pixels in pairs(textures) do
				local known = pictures[image]
				if known and known.id == 0 then
					known.id = own:new_id()
					orders.code.picture(own.steps, known.id, "color", pixels.w, pixels.h)
					orders.code.upload(own.steps, known.id, own:give(pixels.px), 0, 0, pixels.w, pixels.h)
					o.card.send(nil, function() end)
				end
			end
		end
		--: is_function(send_pictures, { writers.Writer }, {})

		-- following: what an order may count now where nothing is strict.
		local following = solid.ON_CARD
		local function draw_since(projection, w, h, done, since)
			--: is(projection, cameras.Projection); is(w, Number); is(h, Number)
			--: is(done, Function({ Optional(raster.Image), Optional(String) }, {})); is(since, Number)
			local own = o.card.writer()
			if is_closed then return done(nil, nil) end
			if not own then
				if o.now_ms() - since > STARTS_MS then return done(nil, "there is no graphics card that can draw it") end
				return o.wake(function() draw_since(projection, w, h, done, since) end, o.now_ms() + LOOKS_MS)
			end
			if own ~= process then
				for _, known in pairs(pictures) do known.id = 0 end
				process, is_sent, is_pictured, records, picture, small = own, false, false, 0, 0, 0
			end
			if not is_sent then
				send_all(own)
				is_sent = true
			end
			if not is_pictured then
				send_pictures(own)
				is_pictured = true
			end
			-- Edges are smooth as it's drawn `by` times as large and each pixel is the mean of by x by.
			local by = min(3, max(1, floor((projection.smooth or 2) + 0.5)))
			while by > 1 and by * by * w * h > MOST_ENLARGED do by = by - 1 end
			local wide, high = by * w, by * h
			if picture == 0 or wide ~= picture_w or high ~= picture_h then
				if picture ~= 0 then orders.code.gone(own.steps, picture) end
				picture, picture_w, picture_h = own:new_id(), wide, high
				orders.code.picture(own.steps, picture, "solid", wide, high)
			end
			if small ~= 0 and (by == 1 or w ~= small_w or h ~= small_h) then
				orders.code.gone(own.steps, small)
				small = 0
			end
			if by > 1 and small == 0 then
				small, small_w, small_h = own:new_id(), w, h
				orders.code.picture(own.steps, small, "color", w, h)
			end
			local constants = o.memory.UInt32s(solid.CONSTANTS)
			local reals = constants:floats()
			local start = #solid.constants - 1
			local to_screen, eye = on_card.folded(fold, projection.to_screen, projection.eye)
			for i = 1, 16 do reals:set(start + i, to_screen[i] or 0) end
			local light = projection.light or { LIGHT[1] or 0, LIGHT[2] or 0, LIGHT[3] or 0, LIGHT_MUCH, ABOVE, BELOW }
			for i = 1, 3 do reals:set(start + 16 + i, eye[i] or 0) end
			for i = 1, 6 do reals:set(start + 19 + i, light[i] or 0) end
			local walk, is_first, began = pieces.new(function(index) return draws[index] end, to_screen, wide, high), true, o.now_ms()
			local function cost(count, pixels) return solid.cost(own.costs, count, pixels) end
			--: is(cost, pieces.Cost)
			-- The draws of the next order, and how many numbers they are.
			local list, at, counted = {}, 0, 0
			--: is(list, List(Number))
			local function add(draw, first, count, x, y, wide, high, pixels)
				local one = draws[draw]
				if not one then return end
				counted = counted + cost(count, pixels)
				local known = one.image and pictures[one.image]
				list[at + 1], list[at + 2], list[at + 3], list[at + 4] = records, known and known.id or 0, one.blends and 1 or 0, count
				list[at + 5], list[at + 6], list[at + 7], list[at + 8] = x, y, wide, high
				-- 32 bits. So many never fit into an order with a limit.
				list[at + 9] = min(2 ^ 32 - 1, ceil(pixels))
				list[at + 10], list[at + 11] = one.index_at, one.index_size
				list[at + 12], list[at + 13], list[at + 14], list[at + 15], list[at + 16] = one.at, 0, first, 0, 0
				for i = #solid.constants, solid.CONSTANTS - 1 do list[at + 12 + i] = constants:get(i) end
				at = at + 11 + solid.CONSTANTS
			end
			--: is(add, pieces.Add)
			-- The rows of the small picture from `y` on, as many in an order as its time allows.
			local function lessen(y)
				--: is(y, Number)
				local now = o.card.writer()
				if is_closed then return done(nil, nil) end
				if not now or now ~= process then return done(nil, "the graphics card gave no picture") end
				if o.now_ms() - began > o.longest_ms() then return done(nil, "it takes too long to draw") end
				local longest = own.costs.longest
				local rows = min(h - y, floor(longest / max(1e-9, solid.shrink_cost(own.costs, by, w, 1))))
				while rows >= 1 and solid.shrink_cost(own.costs, by, w, rows) > longest do rows = rows - 1 end
				if rows < 1 then return done(nil, "the graphics card is too slow for it") end
				-- What is written in parts is emptied as a whole first (gpu.card).
				if y == 0 then orders.code.draw(now.steps, small, 0, 0, w, h, true, 0, 0, {}, {}) end
				orders.code.shrink(now.steps, picture, small, by, 0, y, w, rows)
				local is_last = y + rows >= h
				if is_last then orders.code.read(now.steps, small, 0, 0, w, h, 0) end
				o.card.send(is_last and w * h or nil, function(is_done, px)
					if not is_done or is_last and not px then return done(nil, "the graphics card gave no picture") end
					if is_last and px then return done({ px = px, w = w, h = h }, nil) end
					lessen(y + rows)
				end)
			end
			--: is_function(lessen, { Number }, {})
			local function piece()
				local now = o.card.writer()
				if is_closed then return done(nil, nil) end
				if not now or now ~= process then return done(nil, "the graphics card gave no picture") end
				if o.now_ms() - began > o.longest_ms() then return done(nil, "it takes too long to draw") end
				local longest = own.costs.longest
				local most = longest > solid.ON_CARD and min(longest, following) or longest
				local how = walk.fill(cost, most, BOXES, add)
				if how == "more" then return o.wake(piece, 0) end
				if how == "stuck" then return done(nil, "the graphics card is too slow for it") end
				local is_last = how == "done"
				orders.code.solid(now.steps, picture, is_first, list)
				local filled, sent = counted, o.now_ms()
				list, at, counted = {}, 0, 0
				-- reads: this order ends the picture. Otherwise the small one has orders of its own.
				local reads = is_last
				if is_last and by > 1 then
					reads = filled + solid.shrink_cost(own.costs, by, w, h) <= longest
					if reads then orders.code.shrink(now.steps, picture, small, by, 0, 0, w, h) end
				end
				if reads then orders.code.read(now.steps, by > 1 and small or picture, 0, 0, w, h, 0) end
				is_first = false
				o.card.send(reads and w * h or nil, function(is_done, px)
					if not is_done or reads and not px then return done(nil, "the graphics card gave no picture") end
					local took = max(1, o.now_ms() - sent)
					-- An order that wasn't filled says nothing about a larger one, unless it was slow already.
					if filled >= most / 2 or took > PIECE_MS then following = max(solid.ON_CARD, most * max(1 / GROWS, min(GROWS, PIECE_MS / took))) end
					if reads and px then return done({ px = px, w = w, h = h }, nil) end
					if is_last then return lessen(0) end
					piece()
				end)
			end
			--: is_function(piece, {}, {})
			piece()
		end
		--: is_function(draw_since, { cameras.Projection, Number, Number, Function({ Optional(raster.Image), Optional(String) }, {}), Number }, {})
		local function draw(projection, w, h, done)
			--: is(projection, cameras.Projection); is(w, Number); is(h, Number)
			--: is(done, Function({ Optional(raster.Image), Optional(String) }, {}))
			if not (w >= 1 and h >= 1 and w * h <= MOST_PIXELS) then return done(nil, "the picture is too large") end
			local how = pieces.check(function(index) return draws[index] end, (on_card.folded(fold, projection.to_screen, projection.eye)), fold.scale)
			if how == "large" then return done(nil, "it's too large for a graphics card to draw") end
			if how == "small" then return done(nil, "it's too small for a graphics card to draw") end
			if how == "far" then return done(nil, "this view is too far away to draw") end
			draw_since(projection, w, h, done, o.now_ms())
		end

		local function close()
			is_closed = true
			local own = o.card.writer()
			if own and own == process then
				if records ~= 0 then orders.code.gone(own.steps, records) end
				if picture ~= 0 then orders.code.gone(own.steps, picture) end
				if small ~= 0 then orders.code.gone(own.steps, small) end
				for _, known in pairs(pictures) do
					if known.id ~= 0 then orders.code.gone(own.steps, known.id) end
				end
				o.card.send(nil, function() end)
			end
		end

		local awaited = 0
		-- One after the other, so that those that are held and the one that arrives are all the memory they take.
		local function ask_pictures()
			local wanted, is_wanted = {}, {}
			--: is(wanted, List(Number)); is(is_wanted, Set(Number))
			for at, mesh in ipairs(scene.meshes) do
				for number, primitive in ipairs(mesh.primitives) do
					local material = has(at, number) and primitive.material and scene.materials[primitive.material]
					local texture = material and material.base_color_texture
					if texture and not is_wanted[texture.image] then wanted[#wanted + 1], is_wanted[texture.image] = texture.image, true end
				end
			end
			table.sort(wanted)
			local missing, lessened, held, most = {}, {}, 0, o.most_textures()
			--: is(missing, List(String)); is(lessened, Set(Number))
			local function name_of(image)
				local of = scene.images[image]
				return of and of.name ~= "" and of.name or "picture " .. image
			end
			--: is_function(name_of, { Number }, { String })
			awaited = #wanted
			local function ask()
				local image = wanted[#wanted - awaited + 1]
				if not image then return end
				source.picture(image, function(pixels)
					awaited = awaited - 1
					if is_closed then return end
					if pixels and pixels.w * pixels.h <= MOST_PIXELS then
						textures[image], pictures[image], is_pictured, held = pixels, { id = 0, w = pixels.w, h = pixels.h }, false, held + 4 * pixels.w * pixels.h
						while held > most do
							local largest, size = 0, 1
							for at, one in pairs(textures) do
								local pixels = one.w * one.h
								if pixels > size or pixels == size and largest ~= 0 and at < largest then largest, size = at, pixels end
							end
							local before = textures[largest]
							if not before then break end
							local half = halve(o.memory, before)
							textures[largest], lessened[largest], held = half, true, held - 4 * size + 4 * half.w * half.h
							local known, own = pictures[largest], o.card.writer()
							if known and known.id ~= 0 and own and own == process then orders.code.gone(own.steps, known.id) end
							pictures[largest], is_pictured = { id = 0, w = half.w, h = half.h }, false
						end
					else
						missing[#missing + 1] = name_of(image)
					end
					if awaited > 0 then return ask() end
					lack("texture", #missing == 1 and "One picture on it can't be read or is too large, so its plain color is shown." or #missing .. " pictures on it can't be read or are too large, so their plain colors are shown.", missing)
					local smaller = {}
					--: is(smaller, List(String))
					for _, at in ipairs(wanted) do if lessened[at] then smaller[#smaller + 1] = name_of(at) end end
					if #smaller > 0 then
						lacks[#lacks + 1] = { kind = "texture size", text = (#smaller == 1 and "One picture on it is shown less sharp" or #smaller .. " pictures on it are shown less sharp") .. (", as the pictures of a model may take %d MB together."):format(floor(most / 2 ^ 20)), count = #smaller, is_minor = false, details = smaller }
					end
					for _, hear in ipairs(hears) do hear() end
				end)
			end
			--: is_function(ask, {}, {})
			ask()
		end

		local function finish()
			if is_closed then return end
			local least, most = on_card.bound(scene, has)
			if least and most then fold = on_card.fold(least, most) end
			rewrite()
			if not least or not most or #draws == 0 then return told(nil, "it has no triangles that can be shown") end
			ask_pictures()
			told({ least = least, most = most, lacks = lacks, draw = draw, changed = function(hear) hears[#hears + 1] = hear end, is_whole = function() return awaited == 0 end, close = close }, nil)
		end

		-- Each primitive of each mesh is checked once, however many nodes show it.
		local function check()
			local mesh, number, checking, damaged = 1, 1, nil, {}
			--: is(checking, Optional(scenes.Checking)); is(damaged, List(String))
			local function go_on()
				if is_closed then return end
				local until_ms = o.now_ms() + SLICE_MS
				repeat
					local of = scene.meshes[mesh]
					if not of then
						lack("damaged", #damaged == 1 and "One part is damaged and left out." or #damaged .. " parts are damaged and left out.", damaged)
						return finish()
					end
					local primitive = of.primitives[number]
					if not primitive then
						mesh, number = mesh + 1, 1
					else
						local now = checking or scenes.check_primitive(primitive, views)
						checking = now
						local result = now.check_more(ELEMENTS)
						local is_over = true
						if result.is == "sound" then
							primitive.least, primitive.most, primitive.boxes, primitive.sizes = result.least, result.most, result.boxes, result.sizes
							local set = sound[mesh] or {}
							--: is(set, Set(Number))
							set[number], sound[mesh] = true, set
						elseif result.is == "damaged" then
							damaged[#damaged + 1] = (of.name ~= "" and of.name or "mesh " .. mesh) .. ", part " .. number .. ": " .. result.why
						else
							is_over = false
						end
						if is_over then number, checking = number + 1, nil end
					end
				until o.now_ms() >= until_ms
				o.wake(go_on, 0)
			end
			go_on()
		end

		local unread = {}
		--: is(unread, List(String))
		local function fill(index)
			--: is(index, Number)
			local buffer = scene.buffers[index]
			if is_closed then return end
			if not buffer then
				lack("outside", #unread == 1 and "One file that belongs to it can't be read, so a part is left out." or #unread .. " files that belong to it can't be read, so parts are left out.", unread)
				return check()
			end
			local place = layout.places[index] or 0
			if buffer.size == 0 then return fill(index + 1) end
			source.fill(index, bytes:part(place, buffer.size), function(trouble)
				if trouble then
					unread[#unread + 1] = (buffer.name and table.concat(buffer.name, "/") or "buffer " .. index) .. ": " .. trouble
				else
					views[index] = bytes:view(place, buffer.size)
				end
				-- Not from inside the answer, so that many buffers that answer at once don't nest.
				o.wake(function() fill(index + 1) end, 0)
			end)
		end
		fill(1)
	end
	--: is_function(show, { scenes.Scene, drawing.Source, Function({ Optional(drawing.Shown), Optional(String) }, {}) }, {})

	local drawer = { show = show }
	--: is(drawer, drawing.Drawer)
	return drawer
end
