-- picture.filled for a page: all of a picture as one that CSS can repeat or cut into nine parts. A file that the browser has whole is that one itself, so its animation goes on; anything else is drawn from tiles, without its animation.
--
--   filled.new(browser, picture_at, open, wanted) -> a Filled of picture.filled. picture_at: of in_page.parts. open(told) -> stop(): told(an Opened of in_page.pictures), which is closed here, or told(nil, why)
local browsers = require("web.browser")
local changes = require("things.changes")
local fillings = require("picture.filled")
local nine_patch = require("picture.nine_patch")
local paints = require("draw.paint")
local pictures = require("in_page.pictures")
local steps = require("picture.steps")
local stepped = require("picture.stepped")

local M = {}

--: Part = { x = Number, y = Number, width = Number, height = Number }
--: Wanted = { part = Optional(Part), is_mirrored = Boolean, is_named_nine = Boolean }
--: local Stop = Function({}, {})
--: local PictureAt = Function({ String, Number, Number }, { paints.Image })
--: local Open = Function({ Function({ Optional(pictures.Opened), Optional(String) }, {}) }, { Stop })
--: Placed = { image = browsers.HTMLImageElement, at = steps.Place }

-- The most pixels that it has; a larger picture is drawn smaller. Phones give a canvas about 16 million.
local MOST = 2 ^ 23

local floor, max, min, sqrt = math.floor, math.max, math.min, math.sqrt

-- Calls f now, and again when something that it read there has changed, until it returns true or it's stopped.
local function until_done(browser, f)
	--: is(browser, browsers.Window); is(f, Function({}, { Boolean }))
	local is_over, go = false, function() end --: is(go, Function({}, {}))
	local reader = changes.reader(function() browser.queueMicrotask(function() go() end) end)
	local function stop()
		is_over = true
		changes.forget(reader)
	end
	go = function()
		if is_over then return end
		local is_done, why = changes.reading(reader, f)
		if is_done or why then stop() end
		if why then error(why, 0) end
	end
	go()
	return stop
end
--: is_function(until_done, { browsers.Window, Function({}, { Boolean }) }, { Stop })

function M.new(browser, picture_at, open, wanted)
	--: is(browser, browsers.Window); is(picture_at, PictureAt); is(open, Open); is(wanted, Wanted)
	local is_mirrored, is_named_nine, own_changes = wanted.is_mirrored, wanted.is_named_nine, changes.new()
	local image, is_over, made = nil, false, nil --: is(image, Optional(paints.Image)); is(made, Optional(String))
	local stops = {} --: is(stops, List(Stop))
	local own = { changes = own_changes, width = 1, height = 1, insets = nil, why = nil, image = function()
		own_changes:read("")
		return image
	end, stop = function()
		if is_over then return end
		is_over = true
		for _, stop in ipairs(stops) do stop() end
		if made then browser.URL.revokeObjectURL(made) end
	end } --: is(own, fillings.Filled)
	local function failed(why)
		--: is(why, String)
		own.why = why
		own_changes:wrote("")
	end
	local function scale_of(seen)
		--: is(seen, Part)
		return is_named_nine and 1 or min(1, sqrt(MOST / (is_mirrored and 4 or 1) / (seen.width * seen.height)))
	end
	--: is_function(scale_of, { Part }, { Number })

	-- draw(pen): in the picture's own pixels.
	local function compose(seen, draw)
		--: is(seen, Part); is(draw, Function({ browsers.CanvasContext }, {}))
		if is_over then return end
		local by = scale_of(seen)
		local w, h = max(1, floor(seen.width * by + 0.5)), max(1, floor(seen.height * by + 0.5))
		local canvas = browser.OffscreenCanvas.new(w, h)
		local pen = canvas.getContext("2d", { willReadFrequently = is_named_nine })
		if not pen then return failed("The browser can't draw the picture.") end
		pen.scale(w / seen.width, h / seen.height)
		pen.translate(-seen.x, -seen.y)
		draw(pen)
		own.width, own.height = seen.width, seen.height
		if is_named_nine then
			local data = pen.getImageData(0, 0, w, h).data
			local insets = nine_patch.insets(function(x, y)
				local at = (y * w + x) * 4
				return data.at(at + 3) == 255 and data.at(at) == 0 and data.at(at + 1) == 0 and data.at(at + 2) == 0
			end, w, h)
			if insets then
				local inner = browser.OffscreenCanvas.new(w - 2, h - 2)
				local on = inner.getContext("2d")
				if on then on.drawImage(canvas, -1, -1) end
				canvas, w, h = inner, w - 2, h - 2
				own.insets, own.width, own.height = insets, w, h
			end
		end
		if is_mirrored then
			local four = browser.OffscreenCanvas.new(2 * w, 2 * h)
			local on = four.getContext("2d")
			if on then
				for i = 0, 3 do
					local is_right, is_below = i % 2 == 1, i >= 2
					on.setTransform(is_right and -1 or 1, 0, 0, is_below and -1 or 1, is_right and 2 * w or 0, is_below and 2 * h or 0)
					on.drawImage(canvas, 0, 0)
				end
			end
			canvas = four
		end
		canvas.convertToBlob()["then"](function(blob)
			if is_over then return end
			local address = browser.URL.createObjectURL(blob)
			made, image = address, picture_at(address, canvas.width, canvas.height)
			own_changes:wrote("")
		end, function(trouble) failed(trouble.message) end)
	end

	local function from_tiles(of, seen)
		--: is(of, stepped.Stepped(String)); is(seen, Part)
		local eye, by = stepped.viewer({ of = of, share = function() return 1 end, is_far = true }), scale_of(seen) --: is(eye, stepped.Viewer(String))
		stops[#stops + 1] = function() eye.stop() end
		stops[#stops + 1] = until_done(browser, function()
			of.changes:read("")
			local pieces, is_all = eye.look({ x = seen.x, y = seen.y, w = seen.width, h = seen.height }, by, 0, false)
			if not is_all then
				local trouble = of.why()
				if trouble then failed(trouble) end
				return trouble ~= nil
			end
			local left, placed = #pieces, {} --: is(placed, Map(Number, Placed))
			for i, piece in ipairs(pieces) do
				pictures.load(browser, piece.image, function(one, why)
					if is_over then return end
					if not one then return failed(why or "") end
					placed[i] = { image = one, at = steps.place(of.width, of.height, piece.tile) }
					left = left - 1
					if left > 0 then return end
					eye.stop()
					compose(seen, function(pen)
						for number = 1, #pieces do
							local own_one = placed[number]
							if own_one then
								local at = own_one.at
								pen.drawImage(own_one.image, at.x, at.y, at.w, at.h)
							end
						end
					end)
				end)
			end
			return true
		end)
	end

	stops[1] = open(function(opened, why)
		if not opened then
			if not is_over then failed(why or "Can't read the picture.") end
			return
		end
		if is_over then return opened.close() end
		stops[#stops + 1] = opened.close
		local width, height, address, tiles, part = opened.width, opened.height, opened.address, opened.tiles, wanted.part
		local seen = part or { x = 0, y = 0, width = width, height = height } --: is(seen, Part)
		if tiles then return from_tiles(tiles, seen) end
		if not address then return failed("Can't read the picture.") end
		if not part and not is_mirrored and not is_named_nine then
			image = picture_at(address, width, height)
			own.width, own.height = width, height
			return own_changes:wrote("")
		end
		pictures.load(browser, address, function(one, trouble)
			if one then compose(seen, function(pen) pen.drawImage(one, 0, 0, width, height) end) else failed(trouble or "") end
		end)
	end)
	return own
end
--: is_function(M.new, { browsers.Window, PictureAt, Open, Wanted }, { fillings.Filled })

return M
