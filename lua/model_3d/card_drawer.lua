-- A Drawer (model_3d.drawing) that draws on the GPU, with the shaders for triangles (gpu.triangle_pipeline): the scene's
-- buffers go to the GPU once, as records (model_3d.gpu_scene), and each frame is one order whose pixels are read back.
--
--   card_drawer({ memory, card, wake, now_ms, most_bytes, longest_ms }) -> a Drawer
--     card: writer() -> where the next order for the GPU process is written (model_3d.card_writer), or nil while there
--       is no such process. A new process has a new one, and knows nothing of what the old one was sent.
--       send(pixels, done): sends what was written. pixels: how many pixels the order reads back, or nil.
--       done(is_done, those pixels)
--     wake(f, at): calls f at this time (ms, as now_ms), after what else is waiting. most_bytes(): of geometry on the GPU. longest_ms(): a frame that isn't done after this is given up
--
-- The bytes that go to the GPU are a copy that nobody else can change, and only what scene.check_primitive found
-- sound in that copy is drawn: the shaders read wherever indices and Views lead.
local cameras = require("model_3d.camera")
local checking = require("model_3d.checking")
local drawing = require("model_3d.drawing")
local folds = require("model_3d.scene_normalization")
local memories = require("bind.memory")
local on_card = require("model_3d.gpu_scene")
local orders = require("gpu.command_protocol")
local pieces = require("model_3d.frame_batches")
local pixel_images = require("draw.pixel_image")
local scenes = require("model_3d.scene")
local smaller = require("model_3d.texture_downscaling")
local solid = require("gpu.triangle_pipeline")
local writers = require("model_3d.card_writer")

--: extends(on_card.Draw, pieces.Drawn)
local Card = {} --: is_interface(Card)
function Card.writer()
	--: returns(Optional(writers.Writer))
end
function Card.submit_commands(read_back_pixel_count, on_commands_finished)
	--: is(read_back_pixel_count, Optional(Number))
	--: is(on_commands_finished, Function({ Boolean, Optional(memories.UInt32s) }, {}))
	--: returns()
end
--: Options = { memory = memories.Memory, card = Card, schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), most_bytes = Function({}, { Number }),
--:     longest_ms = Function({}, { Number }), most_textures = Function({}, { Number }) }
--: is_data_type(Options)

-- How long a picture waits for the card's process to start (ms), and how often it looks.
local STARTS_MS, LOOKS_MS = 15000, 30
-- A picture is drawn in several orders, each of which has as many triangles as can cost as much as
-- the costs' `longest` on this card at worst.
-- The most pixels of a picture that is drawn, and of a texture. Emptying, reading back and filling one aren't counted
-- into what an order may cost (gpu.triangle_pipeline), so their size has a limit here: 8192 x 8192.
local MOST_PIXELS = 2 ^ 26
-- The most pixels of a picture that is drawn larger for smooth edges. A pixel takes 8 bytes with its depth: 256 MiB.
local MOST_ENLARGED = 2 ^ 25
-- Where the costs' `longest` is above gpu.triangle_pipeline.ON_CARD, nothing has to be strict, and what triangles cost at worst is
-- far above what they cost: there an order is filled up to a count that follows how long the last one took, toward
-- PIECE_MS (ms), at most GROWS times as much as before.
local PIECE_MS, GROWS = 50, 4
-- How many boxes of triangles are looked at before others get their turn.
local BOXES = 8192
-- Toward the light, and how strong it and the light from everywhere are (gpu.triangle_pipeline's reals).
local LIGHT, LIGHT_MUCH, ABOVE, BELOW = { -0.371, 0.743, 0.557 }, 0.8, 0.35, 0.15

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

-- As the limits in the settings count: 2^20 bytes.
local function mebibytes(bytes)
	--: is(bytes, Number)
	--: returns(String)
	return ("%.0f MiB"):format(bytes / 2 ^ 20)
end

return function(o)
	--: is(o, Options)
	local function show(scene, source, told)
		--: is(scene, scenes.Scene); is(source, drawing.Source)
		--: is(told, Function({ Optional(drawing.Shown), Optional(String) }, {}))
		--: returns()
		local layout, why = on_card.calculate_layout(scene)
		if not layout then return told(nil, why) end
		local most_bytes = o.most_bytes()
		if layout.words * 4 > most_bytes then
			return told(nil, "its geometry is " .. mebibytes(layout.words * 4) .. ", and the limit is " .. mebibytes(most_bytes))
		end
		local words = o.memory.UInt32s(layout.words)
		local bytes, views = words:bytes(), {}
		--: is(views, Map(Number, memories.View))
		local lacks, is_closed = {}, false
		--: is(lacks, List(scenes.SceneWarning))
		for _, lack in ipairs(scene.lacks) do lacks[#lacks + 1] = lack end
		local function lack(kind, text, details)
			--: is(kind, String); is(text, String); is(details, List(String))
			--: returns()
			if #details > 0 then lacks[#lacks + 1] = { warning_category = kind, text = text, count = #details, is_minor = false, details = details } end
		end
		-- Until they're checked, none is sound.
		local has = function() return false end
		--: is(has, checking.Has)

		-- What the card's process has: its writer, and the numbers there of the records, the picture that is drawn into
		-- and the textures (pictures[...].id), 0 for none. is_sent: it has the records. is_pictured: and every texture that
		-- is here.
		local process, is_sent, is_pictured, records, picture, picture_w, picture_h = nil, false, false, 0, 0, 0, 0
		-- small: the picture that is read where `picture` is drawn larger for smooth edges, 0 for none.
		local small, small_w, small_h = 0, 0, 0
		--: is(process, Optional(writers.Writer))
		local pictures, textures, draws, hears = {}, {}, {}, {}
		--: is(pictures, Map(Number, on_card.Pictured)); is(textures, Map(Number, pixel_images.PixelImage)); is(draws, List(on_card.Draw)); is(hears, List(Function({}, {})))
		local fold = { scale = 1, center = { 0, 0, 0 } } --: is(fold, folds.Fold)
		local function rewrite()
			draws = on_card.write(scene, layout, words, has, fold)
			is_sent = false
		end

		-- Each is an order of its own, as an order has one memory with it.
		local function send_all(own)
			--: is(own, writers.Writer)
			--: returns()
			if records ~= 0 then orders.code.gone(own.steps, records) end
			records = own:new_id()
			orders.code.records(own.steps, records, own:give(words), layout.words)
			o.card.submit_commands(nil, function() end)
		end
		local function send_pictures(own)
			--: is(own, writers.Writer)
			--: returns()
			for image, pixels in pairs(textures) do
				local known = pictures[image]
				if known and known.id == 0 then
					known.id = own:new_id()
					orders.code.picture(own.steps, known.id, "color", pixels.width, pixels.height)
					orders.code.upload(own.steps, known.id, own:give(pixels.pixels), 0, 0, pixels.width, pixels.height)
					o.card.submit_commands(nil, function() end)
				end
			end
		end

		-- following: what an order may count now where nothing is strict.
		local following = solid.ON_CARD
		local function draw_since(projection, w, h, done, since)
			--: is(projection, cameras.Projection); is(w, Number); is(h, Number)
			--: is(done, Function({ Optional(pixel_images.PixelImage), Optional(String) }, {})); is(since, Number)
			--: returns()
			local own = o.card.writer()
			if is_closed then return done(nil, nil) end
			if not own then
				if o.now_ms() - since > STARTS_MS then return done(nil, "no GPU can draw it") end
				return o.schedule(function() draw_since(projection, w, h, done, since) end, o.now_ms() + LOOKS_MS)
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
			local to_screen, eye = on_card.folded(fold, projection.to_screen, projection.eye_position)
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
				--: returns()
				local now = o.card.writer()
				if is_closed then return done(nil, nil) end
				if not now or now ~= process then return done(nil, "the GPU returned no frame") end
				if o.now_ms() - began > o.longest_ms() then return done(nil, "rendering timed out") end
				local longest = own.costs.longest
				local rows = min(h - y, floor(longest / max(1e-9, solid.shrink_cost(own.costs, by, w, 1))))
				while rows >= 1 and solid.shrink_cost(own.costs, by, w, rows) > longest do rows = rows - 1 end
				if rows < 1 then return done(nil, "the GPU is too slow") end
				-- What is written in parts is emptied as a whole first (gpu.vulkan_device).
				if y == 0 then orders.code.draw(now.steps, small, 0, 0, w, h, true, 0, 0, {}, {}) end
				orders.code.shrink(now.steps, picture, small, by, 0, y, w, rows)
				local is_last = y + rows >= h
				if is_last then orders.code.read(now.steps, small, 0, 0, w, h, 0) end
				o.card.submit_commands(is_last and w * h or nil, function(is_done, px)
					if not is_done or is_last and not px then return done(nil, "the GPU returned no frame") end
					if is_last and px then return done({ pixels = px, width = w, height = h }, nil) end
					lessen(y + rows)
				end)
			end
			local function piece()
				--: returns()
				local now = o.card.writer()
				if is_closed then return done(nil, nil) end
				if not now or now ~= process then return done(nil, "the GPU returned no frame") end
				if o.now_ms() - began > o.longest_ms() then return done(nil, "rendering timed out") end
				local longest = own.costs.longest
				local most = longest > solid.ON_CARD and min(longest, following) or longest
				local how = walk.fill(cost, most, BOXES, add)
				if how == "more" then return o.schedule(piece, 0) end
				if how == "stuck" then return done(nil, "the GPU is too slow") end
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
				o.card.submit_commands(reads and w * h or nil, function(is_done, px)
					if not is_done or reads and not px then return done(nil, "the GPU returned no frame") end
					local took = max(1, o.now_ms() - sent)
					-- An order that wasn't filled says nothing about a larger one, unless it was slow already.
					if filled >= most / 2 or took > PIECE_MS then following = max(solid.ON_CARD, most * max(1 / GROWS, min(GROWS, PIECE_MS / took))) end
					if reads and px then return done({ pixels = px, width = w, height = h }, nil) end
					if is_last then return lessen(0) end
					piece()
				end)
			end
			piece()
		end
		local function draw(projection, w, h, done)
			--: is(projection, cameras.Projection); is(w, Number); is(h, Number)
			--: is(done, Function({ Optional(pixel_images.PixelImage), Optional(String) }, {}))
			--: returns()
			if not (w >= 1 and h >= 1 and w * h <= MOST_PIXELS) then return done(nil, "unsupported view size") end
			local how = pieces.check_float32_range(function(index) return draws[index] end, (on_card.folded(fold, projection.to_screen, projection.eye_position)), fold.scale)
			if how == "large" then return done(nil, "its coordinates are too large for the GPU") end
			if how == "small" then return done(nil, "its coordinates are too small for the GPU") end
			if how == "far" then return done(nil, "the camera is too far away") end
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
				o.card.submit_commands(nil, function() end)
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
			-- whole: how wide and high each picture is in the file.
			local missing, whole, held, most = {}, {}, 0, o.most_textures()
			--: is(missing, List(String)); is(whole, Map(Number, List(Number)))
			local function name_of(image)
				--: is(image, Number)
				--: returns(String)
				local of = scene.images[image]
				return of and of.name ~= "" and of.name or "picture " .. image
			end
			awaited = #wanted
			local function ask()
				--: returns()
				local image = wanted[#wanted - awaited + 1]
				if not image then return end
				source.picture(image, function(pixels, wide, high)
					awaited = awaited - 1
					if is_closed then return end
					if pixels and pixels.width * pixels.height <= MOST_PIXELS then
						whole[image] = { wide or pixels.width, high or pixels.height }
						textures[image], pictures[image], is_pictured, held = pixels, { id = 0, w = pixels.width, h = pixels.height }, false, held + 4 * pixels.width * pixels.height
						while held > most do
							local largest, size = 0, 1
							for at, one in pairs(textures) do
								local pixels = one.width * one.height
								if pixels > size or pixels == size and largest ~= 0 and at < largest then largest, size = at, pixels end
							end
							local before = textures[largest]
							if not before then break end
							local half = smaller.halve(o.memory, before)
							textures[largest], held = half, held - 4 * size + 4 * half.width * half.height
							local known, own = pictures[largest], o.card.writer()
							if known and known.id ~= 0 and own and own == process then orders.code.gone(own.steps, known.id) end
							pictures[largest], is_pictured = { id = 0, w = half.width, h = half.height }, false
						end
					else
						missing[#missing + 1] = name_of(image)
					end
					if awaited > 0 then return ask() end
					lack("texture", #missing == 1 and "1 texture can't be loaded." or #missing .. " textures can't be loaded.", missing)
					-- Those that are shown smaller than the file has them: the reader fits each to the longest side that is allowed, and the largest are halved here until all fit the memory.
					-- least, largest: the longer side that they have now.
					local smaller, least, largest = {}, math.huge, 0
					--: is(smaller, List(String))
					for _, at in ipairs(wanted) do
						local was, now = whole[at], textures[at]
						local wide, high = was and was[1] or 0, was and was[2] or 0
						if now and (now.width < wide or now.height < high) then
							smaller[#smaller + 1] = ("%s: %d × %d → %d × %d"):format(name_of(at), wide, high, now.width, now.height)
							least, largest = math.min(least, math.max(now.width, now.height)), math.max(largest, math.max(now.width, now.height))
						end
					end
					if #smaller > 0 then
						-- Minor: the Way says it beside the name, not at every opening.
						lacks[#lacks + 1] = { warning_category = "texture size", text = (#smaller == 1 and "1 texture" or #smaller .. " textures") .. " downscaled to " .. (least == largest and ("%d px"):format(largest) or ("%d–%d px"):format(least, largest)),
							count = #smaller, is_minor = true, details = smaller }
					end
					for _, hear in ipairs(hears) do hear() end
				end)
			end
			ask()
		end

		local function finish()
			if is_closed then return end
			local least, most = on_card.bound(scene, has)
			if least and most then fold = on_card.fold(least, most) end
			rewrite()
			if not least or not most or #draws == 0 then return told(nil, "it has no triangles") end
			ask_pictures()
			told({ bounds_min = least, bounds_max = most, warnings = lacks, draw = draw, subscribe_to_changes = function(hear) hears[#hears + 1] = hear end, is_whole = function() return awaited == 0 end, close = close }, nil)
		end

		local function check()
			checking.run({ wake = o.schedule, now_ms = o.now_ms }, scene, views, function() return is_closed end, function(found, damaged)
				has = found
				lack("damaged", #damaged == 1 and "1 primitive skipped: invalid data." or #damaged .. " primitives skipped: invalid data.", damaged)
				finish()
			end)
		end

		local unread = {}
		--: is(unread, List(String))
		local function fill(index)
			--: is(index, Number)
			local buffer = scene.buffers[index]
			if is_closed then return end
			if not buffer then
				lack("outside", #unread == 1 and "1 buffer file can't be read: part of the model is missing." or #unread .. " buffer files can't be read: parts of the model are missing.", unread)
				return check()
			end
			local place = layout.places[index] or 0
			if buffer.size == 0 then return fill(index + 1) end
			source.fill(index, bytes:subarray(place, buffer.size), function(trouble)
				if trouble then
					unread[#unread + 1] = (buffer.name and table.concat(buffer.name, "/") or "buffer " .. index) .. ": " .. trouble
				else
					views[index] = bytes:view(place, buffer.size)
				end
				-- Not from inside the answer, so that many buffers that answer at once don't nest.
				o.schedule(function() fill(index + 1) end, 0)
			end)
		end
		fill(1)
	end

	local drawer = { show = show }
	--: is(drawer, drawing.Drawer)
	return drawer
end
