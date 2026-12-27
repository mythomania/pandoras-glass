-- Opens pictures for everything.ways.picture by decoding the file. Web pages have their own implementation, which loads tiles.
--
--   opening_pictures({ open, read, png, reading, cropping }) -> a picture.Opener. open, read: linux.system's open_picture and read_picture. png: draw.png_file's write. reading: picture.metadata.reading's
--     cropping: picture.crop_file's. pixels(shapes, area): drawings.drawn's, with everything else given
local drawings = require("drawings.drawing")
local memories = require("bind.memory")
local crop_files = require("picture.crop_file")
local croppeds = require("picture.cropped")
local turned = require("picture.turned")
local in_png = require("picture.metadata.in_png")
local larges = require("picture.large")
local pictures = require("picture.picture")
local png_file = require("draw.png_file")
local raster = require("draw.raster")
local planes = require("ui.plane")
local readings = require("picture.metadata.reading")
local recognizing = require("media.recognizing")
local removing = require("picture.metadata.removing")
local results = require("results")
local shown = require("ui.shown")
local solids = require("picture.solid")
local sources = require("film.source")
local views = require("everything.ways.picture")
local way = require("everything.way")

--: Options = { open = Function({ sources.From, pictures.Opened }, { pictures.Request }), read = Function({ sources.From, pictures.Wanted, pictures.Shown }, { pictures.Request }), png = Function({ raster.Image, Optional(Function({}, {})), Optional(List(String)), Optional(png_file.More) }, { String }), reading = readings.Reading, cropping = crop_files.Cropping, pixels = Function({ List(drawings.Shape), pictures.Part }, { memories.UInt32s }) }
--: extends(turned.Step, planes.Step)
--: extends(pictures.Image, raster.Image)
--: extends(larges.Large, shown.Large)
--: extends(croppeds.Cropped, larges.Source)

-- An animation (PNG, third edition, 5.6) would lose all images but the first.
local function is_still_png(bytes)
	--: is(bytes, String)
	return bytes:sub(1, 8) == in_png.BEGINS and not attempt(function()
		for _, one in ipairs((in_png.chunks(bytes, 9, function() end))) do if one.kind == "acTL" then return true end end
		return false
	end)
end
--: is_function(is_still_png, { String }, { Boolean })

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
	local without = removing({ reading = o.reading, open = o.open, png = o.png, cropping = o.cropping })
	local function over_of(shapes)
		--: is(shapes, List(drawings.Shape))
		if #shapes == 0 then return nil end
		return function(area) return o.pixels(shapes, area) end
	end
	--: is_function(over_of, { List(drawings.Shape) }, { Optional(crop_files.Over) })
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
					-- A file that is still being written can't be opened yet. Its next change will be reported too.
					out.opened, out.why = new, not new and "Can't read the picture." or nil
					hear(out)
				end)
			end)
		end
		local jpeg, is_png, is_jpeg, grid = o.cropping.look(bytes), is_still_png(bytes), o.cropping.is_jpeg(bytes), nil --: is(grid, Optional(planes.Grid))
		if jpeg then
			local x, y = o.cropping.grid(picture, jpeg)
			grid = { x = x, y = y }
		end
		local new = { width = picture.width, height = picture.height, count = picture.count, has_alpha = picture.has_alpha, content = bytes, is_png = is_png, grid = grid, can_save = function() return is_png or is_jpeg end, formats = o.cropping.formats, show = show, again = again, crop = function(part, as, shapes, give)
			o.cropping.crop({ picture = picture, bytes = bytes, jpeg = jpeg, part = part, is_png = as ~= nil and as.format == "png", is_jpeg = as ~= nil and as.format == "jpeg", format = as and as.format, quality = as and { step = as.step, most_bytes = as.most_bytes, like_jpeg = as.like_jpeg }, is_bare = false, over = over_of(shapes) }, function(made, why) give(made and { content = made.bytes, is_png = made.is_png, format = made.format, lost = made.lost }, why) end)
		end, without = function(part, shapes, give) without(bytes, part, over_of(shapes), function(new, is_new_png, said) give(new, is_new_png, said) end) end, close = function() picture:close() end }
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
		-- FFmpeg finds a picture in many files that aren't one, such as a texture in a model.
		if not recognizing.picture(begins) then return told(nil) end
		read(function(content)
			if content.is ~= "done" or content.value == "" then return told(nil) end
			o.read({ bytes = content.value }, { fit = { width = side, height = side } }, function(image) told(image and { picture = image, is_shaped = is_shaped(image) } or nil) end)
		end)
	end
	local opener = { first = first, of_content = of_content, small = small } --: is(opener, views.Opener)
	return opener
end
