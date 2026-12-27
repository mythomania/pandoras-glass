-- Has the ModelViews (everything.model_views) for the models of this computer.
--
--   drawing_models.new({ tools, memory, opening, written, path_of, is_alone, kept }) -> a ModelViews. opening: model.opening's. written: picture.written's
--     path_of(file): where one of the files that the device got is, or nil. is_alone: only that file is shared with it, and not those that it names
--     kept: of M.kept(), the models that this device has open: each needs its own, and it stays when the page is loaded again
local cameras = require("model.camera")
local memories = require("bind.memory")
local model_drawing = require("model.drawing")
local model_opening = require("model.opening")
local raster = require("draw.raster")
local results = require("results")
local scenes = require("model.scene")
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
--: All = { count = Number, list = List(Kept), is_waiting = Boolean }
--: Options = { tools = results.Tools, memory = memories.Memory, opening = model_opening.Opening, written = written_of.Written, path_of = Function({ files.File }, { Optional(String) }), is_alone = Boolean, kept = All,
--:     set_of = Function({ String }, { Map(String, Number) }), opens = Function({ Map(String, Number) }, { cameras.How }) }

function M.kept() return { count = 0, list = {}, is_waiting = false } end
--: is_function(M.kept, {}, { All })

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

	local own = { open = function(file, told)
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
