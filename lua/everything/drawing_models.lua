-- Has the ModelViews (everything.model_views) for the models of this computer: what a browser draws them from, and previews.
--
--   drawing_models.new({ tools, memory, opening, on_disk, written, path_of, is_alone, kept, most_bytes, set_of, opens }) -> a ModelViews. opening: model.opening's. on_disk: everything.model_files'. written: picture.written's
--     path_of(file): where one of the files that the device got is, or nil. is_alone: only that file is shared with it, and not those that it names
--     kept: of M.kept(), what this device's models are sent from: it stays when the page is loaded again
--     most_bytes(): of the buffers of one model, which are in memory while it's sent
--     page_limits(): what the settings say a web page loads and holds of one model
--     set_of(path), opens(set): the settings of a model, and how it opens with them (everything.ways.model), for previews
local cameras = require("model.camera")
local memories = require("bind.memory")
local model_opening = require("model.opening")
local declared_settings = require("everything.declared_settings")
local raster = require("draw.raster")
local results = require("results")
local scenes = require("model.scene")
local sent = require("model.sent")
local smaller = require("model.smaller")
local views = require("everything.model_views")
local written_of = require("picture.written")
local files = require("files.file")

local M = {}

-- From how many models a device is sent at once, and for how long one stays that nobody has asked for (ms): each has all its buffers in memory.
local MOST, IDLE_MS = 3, 5 * 60 * 1000
-- Of the side of a picture on a model (pixels), and of a preview.
local LARGEST, MOST_SIDE = 8192, 1024
local UNREAD = "Can't read this model."

-- One that a browser draws itself: what it is sent from. waits: who asked while it was read. key: its path, size and time.
--: Held = { key = String, opened = Optional(model_opening.Opened), sent = Optional(sent.Sent), waits = List(Function({ Optional(Held), Optional(String) }, {})), used_ms = Number }
--: All = { held = List(Held), is_watching = Boolean }
--: Options = { tools = results.Tools, memory = memories.Memory, opening = model_opening.Opening, on_disk = Function({ String }, { model_opening.File }), written = written_of.Written, path_of = Function({ files.File }, { Optional(String) }), is_alone = Boolean, kept = All,
--:     most_bytes = Function({}, { Number }), page_limits = Function({}, { views.Limits }),
--:     set_of = Function({ String }, { declared_settings.Model }), opens = Function({ declared_settings.Model }, { cameras.How }) }

function M.kept() return { held = {}, is_watching = false } end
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

local function lacks_of(all)
	--: is(all, List(scenes.Lack))
	local out = {} --: is(out, List(views.Lack))
	for i, one in ipairs(all) do out[i] = { text = one.text, is_minor = one.is_minor } end
	return out
end
--: is_function(lacks_of, { List(scenes.Lack) }, { List(views.Lack) })

function M.new(o)
	--: is(o, Options)
	local kept, tools = o.kept, o.tools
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
		o.opening.open(o.on_disk(path), o.is_alone, function(opened, why)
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
			parts = parts, draws = draws, images = from.images, lacks = lacks_of(from.lacks), cameras = all, front = opened.scene.front }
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

	local own = { limits = function(told)
		return results.later(tools, told, results.done(o.page_limits()))
	end, describe = function(file, told)
		hold(file, function(one, why)
			local out = one and described(one)
			told(out and results.done(out) or results.failed(why or UNREAD))
		end)
		return { stop = function() end }
	end, geometry = function(wanted, told)
		hold(wanted.file, function(one, why)
			local now = one and one.sent
			if not now then return told(results.failed(why or UNREAD)) end
			told(results.done(now.read(wanted.is_indices, wanted.at)))
		end)
		return { stop = function() end }
	end, small_textures = function(file, told)
		hold(file, function(one, why)
			local now = one and one.sent
			if not one or not now then return told(results.failed(why or UNREAD)) end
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
		if not (size >= 1 and size <= LARGEST and size % 1 == 0) then return results.later(tools, told, results.failed("No such texture.")) end
		hold(wanted.file, function(one, why)
			if not one then return told(results.failed(why or UNREAD)) end
			if not names(one, image) then return told(results.failed("No such texture.")) end
			write_texture(wanted.file, one, image, size, function(bytes)
				told(bytes ~= "" and results.done(bytes) or results.failed("Can't read this texture."))
			end)
		end)
		return { stop = function() end }
	end, small = function(wanted, told)
		local path, side, steps = o.path_of(wanted.file), wanted.side, results.steps()
		if not path or not (side >= 1 and side <= MOST_SIDE) then return results.later(tools, told, results.failed("No preview.")) end
		-- With this computer's settings: what a browser changed for itself isn't known here.
		o.opening.small(o.on_disk(path), side, o.is_alone, o.opens(o.set_of(path)), function(image)
			if steps.is_stopped() then return told({ is = "stopped" }) end
			if not image then return told(results.failed("No preview.")) end
			steps.now(o.written.write(image, told, true))
		end)
		return steps.running
	end } --: is(own, views.ModelViews)
	return own
end
--: is_function(M.new, { Options }, { views.ModelViews })

return M
