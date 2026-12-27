-- Opens pictures for everything.ways.picture by decoding the file. Web pages have their own implementation, which loads tiles.
--
--   opening_pictures({ open, read, png, reading, cropping, memory, home, unreadable }) -> a picture.Opener. open, read: linux.system's open_picture and read_picture. png: draw.png_file's write. reading: picture.metadata.reading's
--     cropping: picture.crop_file's. pixels(shapes, area): drawings.drawn's, with everything else given. unreadable(file): the background picture that the settings name so can't be opened
local changes = require("things.changes")
local boards = require("boards.board")
local memories = require("bind.memory")
local crop_files = require("picture.crop_file")
local croppeds = require("picture.cropped")
local turned = require("picture.turned")
local in_png = require("picture.metadata.in_png")
local larges = require("picture.large")
local pictures = require("picture.picture")
local on_plane = require("everything.on_plane")
local png_file = require("draw.png_file")
local raster = require("draw.raster")
local planes = require("ui.plane")
local filled = require("picture.filled")
local nine_patch = require("picture.nine_patch")
local readings = require("picture.metadata.reading")
local recognized = require("everything.recognized")
local removing = require("picture.metadata.removing")
local results = require("results")
local seens = require("everything.seen")
local shown = require("ui.shown")
local solids = require("picture.solid")
local steps = require("picture.steps")
local sources = require("film.source")
local views = require("everything.ways.picture")
local way = require("everything.way")

--: Shared = { changes = changes.Changes, users = Number, own = Optional(filled.Filled), why = Optional(String), stop = Function({}, {}) }
--: Options = { unreadable = Function({ String }, {}), memory = memories.Memory, home = String, open = Function({ sources.From, pictures.Opened }, { pictures.Request }), read = Function({ sources.From, pictures.Wanted, pictures.Shown }, { pictures.Request }), png = Function({ raster.Image, Optional(Function({}, {})), Optional(List(String)), Optional(png_file.More) }, { String }), reading = readings.Reading, cropping = crop_files.Cropping, pixels = Function({ List(boards.Item), pictures.Part, Number }, { memories.UInt32s }) }
--: extends(turned.Step, planes.Step)
--: extends(pictures.Image, raster.Image)
--: extends(larges.Large, shown.Large)
--: extends(pictures.Picture, filled.Source)
--: extends(croppeds.Cropped, larges.Source)
--: extends(crop_files.Over, filled.Over)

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
	local function over_of(shapes, by)
		--: is(shapes, List(boards.Item)); is(by, Number)
		if #shapes == 0 then return nil end
		return function(area) return o.pixels(shapes, area, by) end
	end
	--: is_function(over_of, { List(boards.Item), Number }, { Optional(crop_files.Over) })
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
			local new = { large = large, why = function() return large.why end, solid = has_solid and { is_known = function() return solid ~= nil and solid.is_known end, rects = function(x, y, scale, leeway, w, h) return solid and solid:rects(x, y, scale, leeway, w, h) end, rects_of = function(across, down, w, h, boxes) return solid and solid:rects_of(o.memory, across, down, w, h, boxes) end } or nil, stop = function()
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
					out.opened, out.why = new, not new and "Can't read the image." or nil
					hear(out)
				end)
			end)
		end
		local jpeg, is_png, is_jpeg, grid = o.cropping.look(bytes), is_still_png(bytes), o.cropping.is_jpeg(bytes), nil --: is(grid, Optional(planes.Grid))
		if jpeg then
			local x, y = o.cropping.grid(picture, jpeg)
			grid = { x = x, y = y }
		end
		local problem = picture.problem
		local new = { width = picture.width, height = picture.height, count = picture.count, has_alpha = picture.has_alpha, finest = picture.finest, content = bytes, is_png = is_png, grid = grid, problem = problem and problem:sub(1, 1):upper() .. problem:sub(2) .. "." or nil, shows_preview = picture.shows_preview, can_save = function() return is_png or is_jpeg end, formats = o.cropping.formats, show = show, fill = function(part, shapes, mode, is_named_nine, timers)
			return filled.new(picture, { memory = o.memory, part = part, over = over_of(shapes, 1), mode = mode, is_named_nine = is_named_nine, timers = timers })
		end, again = again, crop = function(part, as, shapes, by, give)
			local function run(of, its, after)
				--: is(of, pictures.Picture); is(its, pictures.Part); is(after, Function({}, {}))
				o.cropping.crop({ picture = of, bytes = bytes, jpeg = jpeg, part = its, is_png = as ~= nil and as.format == "png", is_jpeg = as ~= nil and as.format == "jpeg", format = as and as.format, quality = as and { step = as.step, most_bytes = as.most_bytes, number = as.number }, is_bare = false, over = over_of(shapes, of.enlarged) }, function(made, why)
					after()
					give(made and { content = made.bytes, is_png = made.is_png, format = made.format, lost = made.lost }, why)
				end)
			end
			--: is_function(run, { pictures.Picture, pictures.Part, Function({}, {}) }, {})
			if by <= 1 then return run(picture, part, function() end) end
			o.open({ bytes = bytes, enlarged = by }, function(new, why)
				if not new then return give(nil, why) end
				local its = steps.enlarged(part, new.enlarged, new.width, new.height)
				run(new, { x = its.x, y = its.y, width = its.width, height = its.height }, function() new:close() end)
			end)
		end, without = function(part, shapes, give) without(bytes, part, over_of(shapes, 1), function(new, is_new_png, said) give(new, is_new_png, said) end) end, close = function() picture:close() end }
		--: is(new, views.Opened)
		return new
	end
	--: is_function(opened_of, { pictures.Picture, String, Function({ String, Function({ Optional(views.Opened) }, {}) }, {}) }, { views.Opened })
	local function of_content(bytes, told)
		--: is(bytes, String); is(told, Function({ Optional(views.Opened), Optional(String) }, {}))
		o.open({ bytes = bytes }, function(picture, why) told(picture and opened_of(picture, bytes, of_content) or nil, why) end)
	end
	local function first(around, told)
		--: is(around, way.Around)
		--: is(told, Function({ Optional(views.Opened) }, {}))
		around.begins(function(begins)
			if begins.is ~= "done" or not recognized.is(begins.value, "picture") then return told(nil) end
			around.read(function(content)
				if content.is ~= "done" or content.value == "" then return told(nil) end
				of_content(content.value, function(opened, why)
					if why then around.refuse("Can't show the image: " .. why .. ".") end
					told(opened)
				end)
			end)
		end)
	end
	local function small(begins, read, side, told)
		--: is(begins, String)
		--: is(read, Function({ results.Told(String) }, {}))
		--: is(side, Number)
		--: is(told, Function({ Optional(way.Small) }, {}))
		-- FFmpeg finds a picture in many files that aren't one, such as a texture in a model.
		if not recognized.is(begins, "picture") then return told(nil) end
		read(function(content)
			if content.is ~= "done" or content.value == "" then return told(nil) end
			o.read({ bytes = content.value }, { fit = { width = side, height = side } }, function(image) told(image and { picture = image, is_shaped = is_shaped(image) } or nil) end)
		end)
	end
	-- One for all windows, as it can be large, and without its animation.
	local behind = {} --: is(behind, Map(String, Shared))
	local function share_behind(key, background)
		--: is(key, String); is(background, seens.Background)
		local file = background.file
		local path, is_over = file:sub(1, 2) == "~/" and o.home .. file:sub(2) or file, false --: is(is_over, Boolean)
		local new = { changes = changes.new(), users = 0, own = nil, why = nil, stop = function() end } --: is(new, Shared)
		local opening = o.open({ path = path }, function(picture)
			if picture and is_over then return picture:close() end
			if picture then
				new.own = filled.new(picture, { memory = o.memory, part = nil, over = nil, mode = background.mode, is_named_nine = nine_patch.is_named(file), timers = nil })
				new.stop = function()
					local own = new.own
					if own then own.stop() end
					picture:close()
				end
			else
				new.why = "Can't read the image."
				if not is_over then o.unreadable(file) end
			end
			new.changes:wrote("")
		end)
		new.stop = function()
			is_over = true
			opening:cancel()
		end
		behind[key] = new
		return new
	end
	--: is_function(share_behind, { String, seens.Background }, { Shared })
	local function fill_behind(background)
		--: is(background, seens.Background)
		local key = (background.mode == "mirrored_tile" and "mirrored " or "") .. background.file
		local shared, is_stopped = behind[key] or share_behind(key, background), false --: is(is_stopped, Boolean)
		shared.users = shared.users + 1
		local new = { changes = shared.changes, width = 1, height = 1, insets = nil, why = nil, image = function() return nil end, stop = function()
			if is_stopped then return end
			is_stopped, shared.users = true, shared.users - 1
			if shared.users > 0 then return end
			behind[key] = nil
			shared.stop()
		end } --: is(new, filled.Filled)
		new.image = function()
			shared.changes:read("")
			local own = shared.own
			if not own then
				new.why = shared.why
				return nil
			end
			local image = own.image()
			new.width, new.height, new.insets, new.why = own.width, own.height, own.insets, own.why
			return image
		end
		return new
	end
	--: is(fill_behind, on_plane.FillBehind)
	local opener = { first = first, of_content = of_content, small = small, keeps_small = function(begins) return recognized.is(begins, "picture") end, fill_behind = fill_behind } --: is(opener, views.Opener)
	return opener
end
