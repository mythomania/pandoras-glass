-- Opens pictures for everything.ways.picture by decoding the content of the file here. A page has its own implementation, as it gets tiles instead.
--
--   opening_pictures({ open, read, png }) -> a picture.Opener. open, read: linux.system's open_picture and read_picture. png: draw.png_file's write
local croppeds = require("picture.cropped")
local larges = require("picture.large")
local pictures = require("picture.picture")
local raster = require("draw.raster")
local recognizing = require("media.recognizing")
local results = require("results")
local shown = require("ui.shown")
local solids = require("picture.solid")
local sources = require("film.source")
local views = require("everything.ways.picture")
local way = require("everything.way")

--: Options = { open = Function({ sources.From, pictures.Opened }, { pictures.Request }), read = Function({ sources.From, pictures.Wanted, pictures.Shown }, { pictures.Request }), png = Function({ raster.Image }, { String }) }
--: extends(pictures.Image, raster.Image)
--: extends(larges.Large, shown.Large)
--: extends(croppeds.Cropped, larges.Source)

-- The chunks (PNG, third edition, 5) that draw.png_file can write again without loss.
local KEPT = { IHDR = true, PLTE = true, tRNS = true, IDAT = true, IEND = true, sRGB = true } --: is(KEPT, Set(String))
local function can_be_exact(bytes)
	--: is(bytes, String)
	if bytes:sub(1, 8) ~= "\137PNG\r\n\26\n" or (bytes:byte(25) or 16) > 8 then return false end
	local at = 9
	while at < #bytes do
		local a, b, c, d = bytes:byte(at, at + 3)
		if not a or not b or not c or not d or not KEPT[bytes:sub(at + 4, at + 7)] then return false end
		at = at + 12 + ((a * 256 + b) * 256 + c) * 256 + d
	end
	return true
end
--: is_function(can_be_exact, { String }, { Boolean })

-- Alpha (of 255) below which a pixel counts as transparent, so that antialiased edges alone don't.
local CLEAR = 128
local function is_shaped(image)
	--: is(image, pictures.Image)
	local px = image.px
	for i = 0, image.w * image.h - 1 do if px:get(i) < CLEAR * 2 ^ 24 then return true end end
	return false
end
--: is_function(is_shaped, { pictures.Image }, { Boolean })

return function(o)
	--: is(o, Options)
	-- open: as of_content.
	local function opened_of(picture, bytes, open)
		--: is(picture, pictures.Picture); is(bytes, String); is(open, Function({ String, Function({ Optional(views.Opened) }, {}) }, {}))
		local function show(part, timers, told)
			--: is(part, Optional(pictures.Part))
			local source = part and croppeds.new(picture, part) or picture --: is(source, larges.Source)
			local large = larges.new(source, timers)
			local solid, own, opening = nil, nil, nil --: is(solid, Optional(solids.Solid)); is(own, Optional(pictures.Picture)); is(opening, Optional(pictures.Request))
			local has_solid = picture.has_alpha and picture.count > 1
			local function close()
				local one = own
				own = nil
				if one then one:close() end
			end
			-- It reads all pictures in a process of its own. A process only decodes forward, so with one for both, each would have the other start again from the first picture.
			if has_solid then
				opening = o.open({ bytes = bytes }, function(new)
					opening, own = nil, new
					if not new then return end
					local its = part and croppeds.new(new, part) or new --: is(its, larges.Source)
					solid = solids.new(its, function()
						close()
						told()
					end)
				end)
			end
			local new = { large = large, solid = has_solid and { is_known = function() return solid ~= nil and solid.is_known end, rects = function(x, y, scale, leeway, w, h) return solid and solid:rects(x, y, scale, leeway, w, h) end } or nil, stop = function()
				if opening then opening:cancel() end
				if solid then solid:stop() end
				close()
				large:stop()
			end } --: is(new, views.Showing)
			return new
		end
		local function again(around, is_anew, hear)
			--: is(around, way.Around); is(is_anew, Boolean); is(hear, Function({ views.Again }, {}))
			local out = {} --: is(out, views.Again)
			around.read_again(function(now)
				--: is(now, results.Result(String))
				if now.is ~= "done" then out.gone = results.why(now) return hear(out) end
				if now.value == bytes and not is_anew then return hear(out) end
				open(now.value, function(new)
					-- A file that is still being written can't be opened yet. Its next change is reported, too.
					out.opened, out.why = new, not new and "Can't read the picture." or nil
					hear(out)
				end)
			end)
		end
		local new = { width = picture.width, height = picture.height, count = picture.count, has_alpha = picture.has_alpha, exact = can_be_exact(bytes) and bytes or nil, show = show, again = again,
			png = function(part, give)
				local wanted = { part = part, size = { width = part.width, height = part.height } } --: is(wanted, pictures.Wanted)
				picture:read(wanted, function(image) give(image and o.png(image) or nil) end)
			end, close = function() picture:close() end }
		--: is(new, views.Opened)
		return new
	end
	--: is_function(opened_of, { pictures.Picture, String, Function({ String, Function({ Optional(views.Opened) }, {}) }, {}) }, { views.Opened })
	local function of_content(bytes, told)
		--: is(bytes, String); is(told, Function({ Optional(views.Opened) }, {}))
		o.open({ bytes = bytes }, function(picture) told(picture and opened_of(picture, bytes, of_content) or nil) end)
	end
	local function first(around, told)
		--: is(around, way.Around)
		--: is(told, Function({ Optional(views.Opened) }, {}))
		around.begins(function(begins)
			if begins.is ~= "done" or not recognizing.picture(begins.value) then return told(nil) end
			around.read(function(content)
				if content.is ~= "done" or content.value == "" then return told(nil) end
				of_content(content.value, told)
			end)
		end)
	end
	local function small(begins, read, side, told)
		--: is(begins, String)
		--: is(read, Function({ results.Told(String) }, {}))
		--: is(side, Number)
		--: is(told, Function({ Optional(way.Small) }, {}))
		-- FFmpeg finds a picture in many files that aren't one, such as a texture in a model. For films (the first frame) and records (the cover), it's reliable.
		if not recognizing.picture(begins) and not recognizing.film(begins) then return told(nil) end
		read(function(content)
			if content.is ~= "done" or content.value == "" then return told(nil) end
			o.read({ bytes = content.value }, { fit = { width = side, height = side } }, function(image) told(image and { picture = image, is_shaped = is_shaped(image) } or nil) end)
		end)
	end
	local opener = { first = first, of_content = of_content, small = small } --: is(opener, views.Opener)
	return opener
end
