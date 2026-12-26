-- A Drawer (model.drawing) that draws on a graphics card, with the shaders for triangles (gpu.solid): the scene's
-- buffers go to the card once, as records (model.on_card), and each picture is one order whose pixels are read back.
--
--   card_drawer({ memory, card, wake, now_ms, most_bytes }) -> a Drawer
--     card: writer() -> where the next order for the card's process is written (model.card_writer), or nil while there
--       is no such process. A new process has a new one, and knows nothing of what the old one was sent.
--       send(pixels, done): sends what was written. pixels: how many pixels the order reads back, or nil.
--       done(is_done, those pixels)
--     wake(f, at): calls f at this time (ms, as now_ms), after what else is waiting. most_bytes: of geometry on the card
--
-- The bytes that go to the card are a copy that nobody else can change, and only what scene.check_primitive found
-- sound in that copy is drawn: the shaders read wherever indices and Views lead.
local cameras = require("model.camera")
local drawing = require("model.drawing")
local memories = require("bind.memory")
local on_card = require("model.on_card")
local orders = require("gpu.orders")
local raster = require("draw.raster")
local scenes = require("model.scene")
local solid = require("gpu.solid")
local writers = require("model.card_writer")

--: Card = { writer = Function({}, { Optional(writers.Writer) }), send = Function({ Optional(Number), Function({ Boolean, Optional(memories.UInt32s) }, {}) }, {}) }
--: Options = { memory = memories.Memory, card = Card, wake = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), most_bytes = Number }

-- How long checking goes on before others get their turn (ms), and how many indices and vertices are checked between
-- two looks at the clock.
local SLICE_MS, ELEMENTS = 4, 20000
-- How long a picture waits for the card's process to start (ms), and how often it looks.
local STARTS_MS, LOOKS_MS = 15000, 30
-- A picture is drawn in several orders, each of about PIECE_MS (ms) on the card: an order has so many vertices, at
-- first FIRST, and after each order the number follows how long it took, at most doubled and between LEAST and MOST.
-- A draw counts as DRAW vertices more, for what it costs besides. This keeps an order short on the cards and
-- models that were tried, and isn't a strict limit: what a triangle costs depends on how many pixels it covers, and the
-- next order's can cover more than the last one's. A picture that isn't done after LONGEST_MS is given up.
local PIECE_MS, FIRST, LEAST, MOST, DRAW, LONGEST_MS = 50, 3000, 300, 2 ^ 24, 300, 10000
-- Toward the light, and how strong it and the light from everywhere are (gpu.solid's reals).
local LIGHT, LIGHT_MUCH, ABOVE, BELOW = { -0.371, 0.743, 0.557 }, 0.8, 0.35, 0.15

local floor, max, min = math.floor, math.max, math.min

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
		if layout.words * 4 > o.most_bytes then
			return told(nil, "its geometry has " .. megabytes(layout.words * 4) .. ", and up to " .. megabytes(o.most_bytes) .. " are shown")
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
		--: is(process, Optional(writers.Writer))
		local pictures, textures, draws, hears = {}, {}, {}, {}
		--: is(pictures, Map(Number, on_card.Pictured)); is(textures, Map(Number, raster.Image)); is(draws, List(on_card.Draw)); is(hears, List(Function({}, {})))
		local function rewrite()
			draws = on_card.write(scene, layout, words, has)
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

		-- vertices: how many an order has now, for pictures of at most vertices_for pixels.
		local vertices, vertices_for = FIRST, 0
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
				process, is_sent, is_pictured, records, picture = own, false, false, 0, 0
			end
			if not is_sent then
				send_all(own)
				is_sent = true
			end
			if not is_pictured then
				send_pictures(own)
				is_pictured = true
			end
			if picture == 0 or w ~= picture_w or h ~= picture_h then
				if picture ~= 0 then orders.code.gone(own.steps, picture) end
				picture, picture_w, picture_h = own:new_id(), w, h
				orders.code.picture(own.steps, picture, "solid", w, h)
			end
			-- A picture with more pixels makes each triangle cost more.
			if vertices_for > 0 and w * h > vertices_for then vertices = max(LEAST, floor(vertices * vertices_for / (w * h) / 3) * 3) end
			vertices_for = w * h
			local constants = o.memory.UInt32s(solid.CONSTANTS)
			local reals = constants:floats()
			local start = #solid.constants - 1
			for i = 1, 16 do reals:set(start + i, projection.to_screen[i] or 0) end
			for i = 1, 3 do
				reals:set(start + 16 + i, projection.eye[i] or 0)
				reals:set(start + 19 + i, LIGHT[i] or 0)
			end
			reals:set(start + 23, LIGHT_MUCH)
			reals:set(start + 24, ABOVE)
			reals:set(start + 25, BELOW)
			-- next: which draw goes on, from which of its vertices.
			local next, from, is_first, began = 1, 0, true, o.now_ms()
			local function piece()
				local now = o.card.writer()
				if is_closed then return done(nil, nil) end
				if not now or now ~= process then return done(nil, "the graphics card gave no picture") end
				local list, at, left = {}, 0, vertices
				--: is(list, List(Number))
				while left > 0 do
					local one = draws[next]
					if not one then break end
					local known = one.image and pictures[one.image]
					local count = min(one.count - from, left)
					list[at + 1], list[at + 2], list[at + 3], list[at + 4] = records, known and known.id or 0, one.blends and 1 or 0, count
					-- at, clears, first, textured.
					list[at + 5], list[at + 6], list[at + 7], list[at + 8] = one.at, 0, from, 0
					for i = #solid.constants, solid.CONSTANTS - 1 do list[at + 5 + i] = constants:get(i) end
					at, left, from = at + 4 + solid.CONSTANTS, left - count - DRAW, from + count
					if from >= one.count then next, from = next + 1, 0 end
				end
				local is_last = draws[next] == nil
				orders.code.solid(now.steps, picture, is_first, list)
				if is_last then orders.code.read(now.steps, picture, 0, 0, w, h, 0) end
				is_first = false
				local sent = o.now_ms()
				o.card.send(is_last and w * h or nil, function(is_done, px)
					if not is_done or is_last and not px then return done(nil, "the graphics card gave no picture") end
					local took = max(1, o.now_ms() - sent)
					vertices = max(LEAST, min(MOST, floor(vertices * max(0.25, min(2, PIECE_MS / took)) / 3) * 3))
					if is_last and px then return done({ px = px, w = w, h = h }, nil) end
					if o.now_ms() - began > LONGEST_MS then return done(nil, "it takes too long to draw") end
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
			draw_since(projection, w, h, done, o.now_ms())
		end

		local function close()
			is_closed = true
			local own = o.card.writer()
			if own and own == process then
				if records ~= 0 then orders.code.gone(own.steps, records) end
				if picture ~= 0 then orders.code.gone(own.steps, picture) end
				for _, known in pairs(pictures) do
					if known.id ~= 0 then orders.code.gone(own.steps, known.id) end
				end
				o.card.send(nil, function() end)
			end
		end

		local awaited = 0
		local function ask_pictures()
			local wanted, count = {}, 0
			--: is(wanted, Set(Number))
			for at, mesh in ipairs(scene.meshes) do
				for number, primitive in ipairs(mesh.primitives) do
					local material = has(at, number) and primitive.material and scene.materials[primitive.material]
					local texture = material and material.base_color_texture
					if texture and not wanted[texture.image] then wanted[texture.image], count = true, count + 1 end
				end
			end
			local missing = {}
			--: is(missing, List(String))
			awaited = count
			for image in pairs(wanted) do
				source.picture(image, function(pixels)
					awaited = awaited - 1
					if is_closed then return end
					if pixels then
						textures[image], pictures[image], is_pictured = pixels, { id = 0, w = pixels.w, h = pixels.h }, false
					else
						local of = scene.images[image]
						missing[#missing + 1] = of and of.name ~= "" and of.name or "picture " .. image
					end
					if awaited > 0 then return end
					lack("texture", #missing == 1 and "One picture on it can't be read, so its plain color is shown." or #missing .. " pictures on it can't be read, so their plain colors are shown.", missing)
					for _, hear in ipairs(hears) do hear() end
				end)
			end
		end

		local function finish()
			if is_closed then return end
			rewrite()
			local least, most = on_card.bound(scene, has)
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
							primitive.least, primitive.most, primitive.boxes = result.least, result.most, result.boxes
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
