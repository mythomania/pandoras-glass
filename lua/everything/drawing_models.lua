-- Has the ModelViews (everything.model_views) for the models of this computer.
--
--   drawing_models.new({ tools, memory, opening, written, path_of, is_alone, kept }) -> a ModelViews. opening: model.opening's. written: picture.written's
--     path_of(file): where one of the files that the device got is, or nil. is_alone: only that file is shared with it, and not those that it names
--     kept: of M.kept(), the models that this device has open: each needs its own, and it stays when the page is loaded again
--     most_bytes(): of the buffers of one model that a browser draws, which are in memory while it's sent
local cameras = require("model.camera")
local memories = require("bind.memory")
local model_drawing = require("model.drawing")
local model_opening = require("model.opening")
local raster = require("draw.raster")
local results = require("results")
local scenes = require("model.scene")
local sent = require("model.sent")
local smaller = require("model.smaller")
local views = require("everything.model_views")
local written_of = require("picture.written")
local files = require("files.file")

local M = {}

-- How many a device can have open, and for how long one stays that nobody has looked at (ms): each has a copy of all its bytes in the memory and on the graphics card.
local MOST, IDLE_MS = 3, 5 * 60 * 1000
-- Of a picture (pixels), and of the side of a preview.
local LARGEST, MOST_PIXELS, MOST_SIDE = 8192, 2 ^ 24, 1024

--: local Running = results.Running
-- next: what waits for the picture that is being drawn. hears: those who wait for the textures.
--: Kept = { id = String, path = String, opened = model_opening.Opened, shown = Optional(model_drawing.Shown), used_ms = Number, is_drawing = Boolean, next = Optional({ run = Function({}, {}), stop = Function({}, {}) }), hears = List(results.Told(views.Whole)) }
-- One that a browser draws itself: what it is sent from. waits: who asked while it was read. key: its path, size and time.
--: Held = { key = String, opened = Optional(model_opening.Opened), sent = Optional(sent.Sent), waits = List(Function({ Optional(Held), Optional(String) }, {})), used_ms = Number }
--: All = { count = Number, list = List(Kept), is_waiting = Boolean, held = List(Held), is_watching = Boolean }
--: Options = { tools = results.Tools, memory = memories.Memory, opening = model_opening.Opening, written = written_of.Written, path_of = Function({ files.File }, { Optional(String) }), is_alone = Boolean, kept = All,
--:     most_bytes = Function({}, { Number }),
--:     set_of = Function({ String }, { Map(String, Number) }), opens = Function({ Map(String, Number) }, { cameras.How }) }

function M.kept() return { count = 0, list = {}, is_waiting = false, held = {}, is_watching = false } end
--: is_function(M.kept, {}, { All })

-- A number as 32 bits, little-endian.
local function u32(value)
	--: is(value, Number)
	local v = math.floor(value) % 2 ^ 32
	return string.char(v % 256, math.floor(v / 256) % 256, math.floor(v / 65536) % 256, math.floor(v / 2 ^ 24))
end
--: is_function(u32, { Number }, { String })

-- A picture's colors multiplied with alpha, as the writers of files take them, in a memory of its own.
local function multiplied(memory, image)
	--: is(memory, memories.Memory); is(image, raster.Image)
	local count = image.w * image.h
	local out = memory.UInt32s(count)
	local bytes = out:bytes()
	out:copy(0, image.px, 0, count)
	for at = 0, 4 * count - 4, 4 do
		local alpha = bytes:get(at + 3)
		if alpha ~= 255 then
			for part = at, at + 2 do bytes:set(part, math.floor(bytes:get(part) * alpha / 255 + 0.5)) end
		end
	end
	return { px = out, w = image.w, h = image.h }
end
--: is_function(multiplied, { memories.Memory, raster.Image }, { raster.Image })

-- The colors above, and the alpha as gray below.
local function packed(memory, image)
	--: is(memory, memories.Memory); is(image, raster.Image)
	local w, h, count = image.w, image.h, image.w * image.h
	local px, from = memory.UInt32s(2 * count), image.px
	for at = 0, count - 1 do
		local v = from:get(at) % 2 ^ 32
		local alpha = math.floor(v / 2 ^ 24)
		px:set(at, 0xFF000000 + v % 2 ^ 24)
		px:set(count + at, 0xFF000000 + alpha * 0x10101)
	end
	return { px = px, w = w, h = 2 * h }
end
--: is_function(packed, { memories.Memory, raster.Image }, { raster.Image })

local function lacks_of(all)
	--: is(all, List(scenes.Lack))
	local out = {} --: is(out, List(views.Lack))
	for i, one in ipairs(all) do out[i] = { text = one.text, is_minor = one.is_minor } end
	return out
end
--: is_function(lacks_of, { List(scenes.Lack) }, { List(views.Lack) })
local function whole_of(now)
	--: is(now, model_drawing.Shown)
	local whole = { lacks = lacks_of(now.lacks) } --: is(whole, views.Whole)
	return results.done(whole)
end
--: is_function(whole_of, { model_drawing.Shown }, { results.Result(views.Whole) })

function M.new(o)
	--: is(o, Options)
	local kept, tools = o.kept, o.tools
	local GONE = results.failed(views.GONE)

	local function let_go(one)
		--: is(one, Kept)
		for i = #kept.list, 1, -1 do if kept.list[i] == one then table.remove(kept.list, i) end end
		local waits, hears = one.next, one.hears
		one.next, one.hears = nil, {}
		one.opened.close()
		if waits then waits.stop() end
		for _, hear in ipairs(hears) do hear(GONE) end
	end
	--: is_function(let_go, { Kept }, {})
	local function watch()
		if kept.is_waiting then return end
		kept.is_waiting = true
		tools.wake(function()
			kept.is_waiting = false
			for i = #kept.list, 1, -1 do
				local one = kept.list[i]
				if one and tools.now_ms() - one.used_ms >= IDLE_MS then let_go(one) end
			end
			if #kept.list > 0 then watch() end
		end, tools.now_ms() + IDLE_MS / 5)
	end
	--: is_function(watch, {}, {})
	local function find(id)
		--: is(id, String)
		for _, one in ipairs(kept.list) do
			if one.id == id then
				one.used_ms = tools.now_ms()
				return one
			end
		end
		return nil
	end
	--: is_function(find, { String }, { Optional(Kept) })

	local sending = sent.new({ memory = o.memory, wake = tools.wake, now_ms = tools.now_ms, most_bytes = o.most_bytes })
	local function drop(one)
		--: is(one, Held)
		for i = #kept.held, 1, -1 do if kept.held[i] == one then table.remove(kept.held, i) end end
		local now, opened = one.sent, one.opened
		one.sent, one.opened = nil, nil
		if now then now.close() end
		if opened then opened.close() end
	end
	--: is_function(drop, { Held }, {})
	local function watch_held()
		if kept.is_watching then return end
		kept.is_watching = true
		tools.wake(function()
			kept.is_watching = false
			for i = #kept.held, 1, -1 do
				local one = kept.held[i]
				if one and #one.waits == 0 and tools.now_ms() - one.used_ms >= IDLE_MS then drop(one) end
			end
			if #kept.held > 0 then watch_held() end
		end, tools.now_ms() + IDLE_MS / 5)
	end
	--: is_function(watch_held, {}, {})
	-- What a file is sent from: read and checked once, and kept for a while, as a browser asks for it piece by piece.
	local function hold(file, then_)
		--: is(file, files.File); is(then_, Function({ Optional(Held), Optional(String) }, {}))
		local path = o.path_of(file)
		if not path then return tools.wake(function() then_(nil, "This model can't be read here.") end, 0) end
		local key = ("%s %d %.17g"):format(path, file.size_bytes or -1, file.changed_at_unix_seconds or -1)
		for _, one in ipairs(kept.held) do
			if one.key == key then
				one.used_ms = tools.now_ms()
				if one.sent then return tools.wake(function() then_(one, nil) end, 0) end
				one.waits[#one.waits + 1] = then_
				return
			end
		end
		local one = { key = key, opened = nil, sent = nil, waits = { then_ }, used_ms = tools.now_ms() } --: is(one, Held)
		while #kept.held >= MOST do
			local oldest = nil --: is(oldest, Optional(Held))
			for _, other in ipairs(kept.held) do if #other.waits == 0 and (not oldest or other.used_ms < oldest.used_ms) then oldest = other end end
			if not oldest then break end
			drop(oldest)
		end
		kept.held[#kept.held + 1] = one
		watch_held()
		local function answer(why)
			--: is(why, Optional(String))
			local waits = one.waits
			one.waits = {}
			if why then drop(one) end
			for _, wait in ipairs(waits) do wait(not why and one or nil, why) end
		end
		--: is_function(answer, { Optional(String) }, {})
		o.opening.open(path, o.is_alone, function(opened, why)
			if not opened then return answer(why or "Can't read this model.") end
			one.opened = opened
			sending.send(opened.scene, opened.source, function(now, trouble)
				one.sent = now
				answer(not now and "Can't show this model: " .. (trouble or "it can't be read") .. "." or nil)
			end)
		end)
	end
	--: is_function(hold, { files.File, Function({ Optional(Held), Optional(String) }, {}) }, {})
	local function run_of(view)
		--: is(view, Optional(sent.Run))
		if not view then return nil end
		local out = { at = view.at, stride = view.stride, kind = view.kind, parts = view.parts, is_normalized = view.is_normalized } --: is(out, views.Run)
		return out
	end
	--: is_function(run_of, { Optional(sent.Run) }, { Optional(views.Run) })
	local function described(one)
		--: is(one, Held)
		local now, opened = one.sent, one.opened
		if not now or not opened then return nil end
		local from, parts, draws, all = now.description, {}, {}, {}
		--: is(parts, List(views.Part)); is(draws, List(views.Draw)); is(all, List(views.Camera))
		for i, part in ipairs(from.parts) do
			local position = part.position
			parts[i] = { mode = part.mode, count = part.count, indices = run_of(part.indices), normal = run_of(part.normal), color = run_of(part.color), uv = run_of(part.uv),
				position = { at = position.at, stride = position.stride, kind = position.kind, parts = position.parts, is_normalized = position.is_normalized },
				vertex_end = part.vertex_end, index_end = part.index_end, base_color = part.base_color, alpha_mode = part.alpha_mode, alpha_cutoff = part.alpha_cutoff,
				is_double_sided = part.is_double_sided, is_unlit = part.is_unlit, image = part.image, wrap_u = part.wrap_u, wrap_v = part.wrap_v, uv_transform = part.uv_transform,
				magnify = part.magnify, minify = part.minify, between_levels = part.between_levels }
		end
		for i, draw in ipairs(from.draws) do draws[i] = { part = draw.part, matrix = draw.matrix, is_mirrored = draw.is_mirrored } end
		for i, camera in ipairs(opened.cameras) do all[i] = { name = camera.name, field = camera.field, pose = camera.pose, half = camera.half } end
		local out = { least = from.least, most = from.most, scale = from.scale, center = from.center, vertex_bytes = from.vertex_bytes, index_bytes = from.index_bytes,
			parts = parts, draws = draws, images = from.images, lacks = lacks_of(from.lacks), cameras = all }
		--: is(out, views.Described)
		return out
	end
	--: is_function(described, { Held }, { Optional(views.Described) })
	-- One of its pictures as a file, at most `size` wide and high, and how large it is in the model. "" if it can't be read.
	local function write_texture(file, one, image, size, then_)
		--: is(file, files.File); is(one, Held); is(image, Number); is(size, Number); is(then_, Function({ String, Number, Number }, {}))
		local what = ("model texture %d %d"):format(image, size)
		local known, measured = o.written.find(file, what), o.written.find(file, ("model texture %d size"):format(image))
		local w, h = (measured or ""):match("^(%d+) (%d+)$")
		if known and w and h then return tools.wake(function() then_(known, tonumber(w) or 0, tonumber(h) or 0) end, 0) end
		local opened = one.opened
		if not opened then return tools.wake(function() then_("", 0, 0) end, 0) end
		opened.source.picture(image, function(full)
			if not full then return then_("", 0, 0) end
			local fitted = multiplied(o.memory, smaller.fit(o.memory, full, size))
			o.written.write(fitted, function(there)
				if there.is ~= "done" then return then_("", 0, 0) end
				o.written.keep(file, what, there.value)
				o.written.keep(file, ("model texture %d size"):format(image), ("%d %d"):format(full.w, full.h))
				then_(there.value, full.w, full.h)
			end)
		end)
	end
	--: is_function(write_texture, { files.File, Held, Number, Number, Function({ String, Number, Number }, {}) }, {})
	local function names(one, image)
		--: is(one, Held); is(image, Number)
		local now = one.sent
		for _, named in ipairs(now and now.description.images or {}) do if named == image then return true end end
		return false
	end
	--: is_function(names, { Held, Number }, { Boolean })

	local own = { describe = function(file, told)
		hold(file, function(one, why)
			local out = one and described(one)
			told(out and results.done(out) or results.failed(why or views.GONE))
		end)
		return { stop = function() end }
	end, geometry = function(wanted, told)
		hold(wanted.file, function(one, why)
			local now = one and one.sent
			if not now then return told(results.failed(why or views.GONE)) end
			told(results.done(now.read(wanted.is_indices, wanted.at)))
		end)
		return { stop = function() end }
	end, small_textures = function(file, told)
		hold(file, function(one, why)
			local now = one and one.sent
			if not one or not now then return told(results.failed(why or views.GONE)) end
			local images, head, bodies = now.description.images, {}, {}
			--: is(head, List(String)); is(bodies, List(String))
			head[1] = u32(#images)
			local function next_one(at)
				--: is(at, Number)
				local image = images[at]
				if not image then return told(results.done(table.concat(head) .. table.concat(bodies))) end
				one.used_ms = tools.now_ms()
				write_texture(file, one, image, views.SMALL, function(bytes, w, h)
					head[#head + 1], bodies[#bodies + 1] = u32(image) .. u32(w) .. u32(h) .. u32(#bytes), bytes
					next_one(at + 1)
				end)
			end
			--: is_function(next_one, { Number }, {})
			next_one(1)
		end)
		return { stop = function() end }
	end, texture = function(wanted, told)
		local image, size = wanted.image, wanted.size
		if not (size >= 1 and size <= LARGEST and size % 1 == 0) then return results.later(tools, told, results.failed("There is no such picture.")) end
		hold(wanted.file, function(one, why)
			if not one then return told(results.failed(why or views.GONE)) end
			if not names(one, image) then return told(results.failed("There is no such picture.")) end
			write_texture(wanted.file, one, image, size, function(bytes)
				told(bytes ~= "" and results.done(bytes) or results.failed("This picture can't be read."))
			end)
		end)
		return { stop = function() end }
	end, open = function(file, told)
		local path, is_stopped = o.path_of(file), false
		if not path then return results.later(tools, told, results.failed("This model can't be read here.")) end
		o.opening.open(path, o.is_alone, function(opened, why)
			if not opened then return told(results.failed(why or "Can't read this model.")) end
			if is_stopped then
				opened.close()
				return told({ is = "stopped" })
			end
			kept.count = kept.count + 1
			-- With the time, so that it isn't one of before the program was started again.
			local id = ("%d-%d"):format(kept.count, tools.now_ms())
			local one = { id = id, path = path, opened = opened, shown = nil, used_ms = tools.now_ms(), is_drawing = false, next = nil, hears = {} } --: is(one, Kept)
			while #kept.list >= MOST do
				local oldest = kept.list[1]
				for _, other in ipairs(kept.list) do if oldest and other.used_ms < oldest.used_ms then oldest = other end end
				if oldest then let_go(oldest) end
			end
			kept.list[#kept.list + 1] = one
			watch()
			local all = {} --: is(all, List(views.Camera))
			for i, camera in ipairs(opened.cameras) do all[i] = { name = camera.name, field = camera.field, pose = camera.pose, half = camera.half } end
			local read = { id = id, cameras = all, lacks = lacks_of(opened.lacks) } --: is(read, views.Read)
			told(results.done(read))
		end)
		return { stop = function() is_stopped = true end }
	end, show = function(id, told)
		local one = find(id)
		if not one then return results.later(tools, told, GONE) end
		one.opened.show(function(now, why)
			if not now then return told(results.failed(why or "It can't be drawn.")) end
			one.shown = now
			now.changed(function()
				if not now.is_whole() then return end
				local hears = one.hears
				one.hears = {}
				for _, hear in ipairs(hears) do hear(whole_of(now)) end
			end)
			local shown = { least = now.least, most = now.most, lacks = lacks_of(now.lacks) } --: is(shown, views.Shown)
			told(results.done(shown))
		end)
		return { stop = function() end }
	end, await_textures = function(id, told)
		local one = find(id)
		local now = one and one.shown
		if not one or not now then return results.later(tools, told, GONE) end
		if now.is_whole() then return results.later(tools, told, whole_of(now)) end
		one.hears[#one.hears + 1] = told
		return { stop = function() end }
	end, draw = function(wanted, told)
		local one = find(wanted.id)
		local now = one and one.shown
		if not one or not now then return results.later(tools, told, GONE) end
		-- It comes from another device.
		local w, h, screen, eye, light = wanted.width, wanted.height, wanted.to_screen, wanted.eye, wanted.light
		local is_good = w >= 1 and h >= 1 and w <= LARGEST and h <= LARGEST and w % 1 == 0 and h % 1 == 0 and w * h <= MOST_PIXELS and #screen == 16 and #eye == 3 and scenes.is_finite(screen, 16) and scenes.is_finite(eye, 3) and (#light == 0 or scenes.is_finite(light, 6))
		if not is_good then return results.later(tools, told, results.failed("This view can't be drawn.")) end
		-- How smooth is the computer's setting: it's what the computer can afford.
		local projection = { to_screen = screen, eye = eye, light = #light == 6 and light or nil, smooth = o.opens(o.set_of(one.path)).smooth } --: is(projection, cameras.Projection)
		local steps = results.steps()
		local function run()
			one.is_drawing = true
			now.draw(projection, w, h, function(image, why)
				one.is_drawing = false
				local waits = one.next
				one.next = nil
				if waits then waits.run() end
				if steps.is_stopped() then return told({ is = "stopped" }) end
				if not image then return told(why and results.failed(why) or GONE) end
				steps.now(o.written.write(wanted.is_exact and image or packed(o.memory, image), told, wanted.is_exact))
			end)
		end
		if not one.is_drawing then
			run()
			return steps.running
		end
		-- One after the other, and only the newest waits.
		local waits = one.next
		one.next = { run = run, stop = function() told({ is = "stopped" }) end }
		if waits then waits.stop() end
		return steps.running
	end, close = function(id, told)
		local one = find(id)
		if one then let_go(one) end
		return results.later(tools, told, results.nothing)
	end, small = function(wanted, told)
		local path, side, steps = o.path_of(wanted.file), wanted.side, results.steps()
		if not path or not (side >= 1 and side <= MOST_SIDE) then return results.later(tools, told, results.failed("There is no preview.")) end
		-- With this computer's settings: what a browser changed for itself isn't known here.
		o.opening.small(path, side, o.is_alone, o.opens(o.set_of(path)), function(image)
			if steps.is_stopped() then return told({ is = "stopped" }) end
			if not image then return told(results.failed("There is no preview.")) end
			steps.now(o.written.write(image, told, true))
		end)
		return steps.running
	end } --: is(own, views.ModelViews)
	return own
end
--: is_function(M.new, { Options }, { views.ModelViews })

return M
