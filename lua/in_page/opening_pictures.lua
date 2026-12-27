-- Opens pictures for everything.ways.picture in a page: the computer sends what is seen of one, in steps and tiles or as the file itself, and changes it (everything.picture_edits). everything.opening_pictures is the one for windows.
--
--   opening_pictures(options) -> an Opener. all: of in_page.pictures. bytes: of in_page.asking. picture_at: of in_page.parts. file_of(part) -> the File that a Thing is
--     edits(told): told(the PictureEdits), or nil if this device can't change anything. folder_at(at, told): told(the Folder at that address), or told(nil, why)
--     side: where backgrounds are asked for (everything.backgrounds)
local asking = require("in_page.asking")
local backgrounds = require("everything.backgrounds")
local browsers = require("web.browser")
local carried = require("web.carried")
local decoded = require("picture.picture")
local changes = require("things.changes")
local drawings = require("drawings.drawing")
local files = require("files.file")
local filled = require("in_page.filled")
local folders = require("folders.folder")
local nine_patch = require("picture.nine_patch")
local paints = require("draw.paint")
local picture = require("everything.ways.picture")
local picture_edits = require("everything.picture_edits")
local pictures = require("in_page.pictures")
local planes = require("ui.plane")
local results = require("results")
local shown = require("ui.shown")
local text_files = require("everything.text_files")
local thing = require("everything.thing")
local tiled = require("in_page.tiles")
local turned = require("picture.turned")
local way = require("everything.way")

--: local Around = way.Around
--: local File = files.File
--: local PictureEdits = picture_edits.PictureEdits
--: local Thing = thing.Thing
--: extends(decoded.Part, filled.Part)
--: extends(decoded.Part, tiled.Part)
--: extends(decoded.Part, picture_edits.Area)
--: extends(turned.Step, planes.Step)
--: Options = { browser = browsers.Window, all = pictures.Pictures, bytes = asking.Bytes, picture_at = Function({ String, Number, Number }, { paints.Image }), file_of = Function({ Thing }, { File }), edits = Optional(Function({ Function({ PictureEdits }, {}) }, {})), folder_at = Function({ String, Function({ Optional(folders.Folder), String }, {}) }, {}), side = carried.Side }

-- Enough to see whether something is transparent in a thumbnail (pixels).
local SIDE = 32

local function nothing() end

-- As the computer takes them.
local function carried_of(shapes)
	--: is(shapes, List(drawings.Shape))
	local all = {} --: is(all, List(picture_edits.Shape))
	for i, one in ipairs(shapes) do
		local points = {} --: is(points, List(picture_edits.Point))
		for number, point in ipairs(one.points) do points[number] = { x = point.x, y = point.y } end
		all[i] = { id = one.id, is = one.is, points = points, stroke = one.stroke, fill = one.fill, size = one.size, text = one.text }
	end
	return all
end
--: is_function(carried_of, { List(drawings.Shape) }, { List(picture_edits.Shape) })

-- What is at the place of `around` now: the same part of it, or nil.
local function now_of(around, part, told)
	--: is(around, Around); is(part, Thing); is(told, Function({ Optional(Thing), Optional(String) }, {}))
	around.reach.find(around.thing.at, function(found)
		if found.is ~= "done" then return told(nil, results.why(found)) end
		local one = thing.read(around.types, found.value.type, found.value.value)
		told(one and thing.part(around.types, one, part.type) or nil, nil)
	end)
end

return function(o)
	--: is(o, Options)
	local browser, all, file_of, edits, picture_at = o.browser, o.all, o.file_of, o.edits, o.picture_at

	-- Whether one sees through parts of it, so that it isn't a rectangle.
	local function is_shaped(image)
		--: is(image, browsers.HTMLImageElement)
		local pen = browser.OffscreenCanvas.new(SIDE, SIDE).getContext("2d", { willReadFrequently = true })
		if not pen then return false end
		pen.drawImage(image, 0, 0, SIDE, SIDE)
		local data = pen.getImageData(0, 0, SIDE, SIDE).data
		for i = 3, data.length - 1, 4 do if (data.at(i) or 255) < 128 then return true end end
		return false
	end
	--: is_function(is_shaped, { browsers.HTMLImageElement }, { Boolean })

	-- Puts a made picture into a folder.
	local function adds(own, id)
		--: is(own, PictureEdits); is(id, String)
		return function(at, name, told)
			o.folder_at(at, function(into, why)
				if not into then return told(why) end
				own.add({ id = id, folder = into, name = name }, function(added) if added.is == "done" then told(nil) else told(results.why(added)) end end)
			end)
		end
	end
	--: is_function(adds, { PictureEdits, String }, { way.Content })
	-- Puts a made picture where the file is.
	local replaces = function(_, _, _) return function(_) end end --: is(replaces, Function({ PictureEdits, String, Around }, { picture.Replace }))
	replaces = function(own, id, around)
		return function(told)
			-- As it is by now, as each save makes another version of it.
			now_of(around, around.part, function(now, _)
				if not now then return told(nil, "The file isn't there anymore.") end
				own.replace({ id = id, file = file_of(now) }, function(done)
					if done.is ~= "done" then return told(nil, results.why(done)) end
					told(replaces(own, done.value.id, around), done.value.is_in_trash and "The original is in the trash." or "")
				end)
			end)
		end
	end

	local open = function(_, _, _) end --: is(open, Function({ Around, Thing, Function({ Optional(picture.Opened), Optional(String) }, {}) }, {}))
	open = function(around, part, told)
		all.open(file_of(part), function(whole, why)
			if not whole then return told(nil, why) end
			local width, height, address, tiles = whole.width, whole.height, whole.address, whole.tiles
			-- What the computer can do with it, once that is known.
			local look = nil --: is(look, Optional(picture_edits.Look))
			local function shown_of(area)
				--: is(area, Optional(tiled.Part))
				local own_picture = address and not area and picture_at(address, width, height) or nil
				local large = { width = width, height = height, part = area, changes = tiles and tiles.changes or changes.new(), tiles = tiles, address = address } --: is(large, tiled.Large)
				return pictures.give({ picture = own_picture, large = not own_picture and large or nil })
			end
			--: is_function(shown_of, { Optional(tiled.Part) }, { shown.Large })
			-- The same one for all of it, so that the elements that show it stay.
			local all_of_it = shown_of(nil)
			local opened = { width = width, height = height, count = whole.count, has_alpha = whole.has_alpha, content = "", is_png = false, grid = nil, close = whole.close, can_save = function() return false end, formats = function() return look and look.formats or {} end,
				show = function(_, _, _) return { large = all_of_it, solid = nil, stop = nothing } end,
				fill = function(area, shapes, mode, is_named_nine)
					local is_mirrored = mode == "mirrored_tile"
					if #shapes == 0 or not edits then
						return filled.new(browser, picture_at, function(hear)
							-- Who opened it closes it.
							hear({ width = width, height = height, count = whole.count, has_alpha = whole.has_alpha, address = address, tiles = tiles, close = nothing }, nil)
							return nothing
						end, { part = area, is_mirrored = is_mirrored, is_named_nine = is_named_nine })
					end
					-- What is drawn on it is drawn by the computer, as for a copy.
					return filled.new(browser, picture_at, function(hear)
						local is_over, seen = false, area or { x = 0, y = 0, width = width, height = height } --: is(seen, picture_edits.Area)
						edits(function(own)
							own.make({ file = file_of(part), part = seen, is_bare = false, is_png = true, shapes = carried_of(shapes) }, function(made)
								if is_over then return end
								if made.is ~= "done" then return hear(nil, results.why(made)) end
								own.read(made.value.id, function(read)
									if is_over then return end
									if read.is ~= "done" then return hear(nil, results.why(read)) end
									local drawn = browser.URL.createObjectURL(browser.Blob.new({ o.bytes.bytes_of(read.value) }))
									hear({ width = seen.width, height = seen.height, count = 1, has_alpha = whole.has_alpha, address = drawn, tiles = nil, close = function() browser.URL.revokeObjectURL(drawn) end }, nil)
								end)
							end)
						end)
						return function() is_over = true end
					end, { part = nil, is_mirrored = is_mirrored, is_named_nine = is_named_nine })
				end, again = function(now_around, is_anew, hear)
					now_of(now_around, part, function(now, trouble)
						if not now then return hear({ opened = nil, gone = trouble or "The file was replaced by something else.", why = nil }) end
						if now.seen == part.seen and not is_anew then return hear({ opened = nil, gone = nil, why = nil }) end
						open(around, now, function(again, wrong) hear({ opened = again, gone = nil, why = wrong }) end)
					end)
				end, crop = function(area, as, shapes, give)
					if not edits then return give(nil, nil) end
					local format = as and as.format
					edits(function(own)
						own.make({ file = file_of(part), part = area, is_bare = false, is_png = format == "png", is_jpeg = format == "jpeg", format = format, step = as and as.step, most_bytes = as and as.most_bytes, number = as and as.number, shapes = carried_of(shapes) }, function(made)
							if made.is ~= "done" then return give(nil, made.is == "failed" and made.why or nil) end
							local one = made.value
							give({ content = adds(own, one.id), read = function(hear) own.read(one.id, function(read) hear(read.is == "done" and read.value or nil) end) end, is_png = one.is_png, format = one.format, lost = one.said, replace = replaces(own, one.id, around) }, nil)
						end)
					end)
				end, without = edits and function(area, shapes, give)
					edits(function(own)
						own.make({ file = file_of(part), part = area, is_bare = true, is_png = false, shapes = carried_of(shapes) }, function(made)
							if made.is == "done" then give(adds(own, made.value.id), made.value.is_png, made.value.said or "") else give(nil, false, results.why(made)) end
						end)
					end)
				end or nil } --: is(opened, picture.Opened)
			opened.can_save = function() return opened.is_png or look ~= nil and look.is_jpeg end
			opened.show = function(area, _, known)
				if edits and not look then
					edits(function(own)
						own.look(file_of(part), function(result)
							if result.is ~= "done" or look then return end
							look = result.value
							opened.is_png = result.value.is_png
							local jpeg = result.value.jpeg
							if jpeg then
								local x, y = turned.grid(jpeg.way, jpeg.width, jpeg.height, jpeg.step_x, jpeg.step_y)
								opened.grid = { x = x, y = y }
							end
							known()
						end)
					end)
				end
				return { large = area and shown_of(area) or all_of_it, solid = nil, stop = nothing }
			end
			told(opened, nil)
		end)
	end

	local opener = { first = function(around, told) open(around, around.part, function(opened, _) told(opened) end) end, of_content = function(_, told) told(nil) end, fill_behind = function(wanted)
		return filled.new(browser, picture_at, function(hear)
			local stop, is_over = nothing, false --: is(stop, Function({}, {}))
			backgrounds.file(o.side, wanted.file, function(file, why)
				if is_over then return end
				if file then stop = all.open(file, hear) else hear(nil, why) end
			end)
			return function()
				is_over = true
				stop()
			end
		end, { part = nil, is_mirrored = wanted.mode == "mirrored_tile", is_named_nine = nine_patch.is_named(wanted.file) })
	end, small = function(begins, _, _, told, of)
		-- The computer would open each text to find out that it's no picture.
		if text_files.is_text(text_files.whole_letters(begins, way.BEGINS)) and not begins:find("<svg", 1, true) then return told(nil) end
		all.small(file_of(of.part), function(address, _)
			if not address then return told(nil) end
			pictures.load(browser, address, function(image, _)
				if image then return told({ picture = picture_at(address, image.naturalWidth, image.naturalHeight), is_shaped = is_shaped(image) }) end
				browser.URL.revokeObjectURL(address)
				told(nil)
			end)
		end)
	end } --: is(opener, picture.Opener)
	return opener
end
