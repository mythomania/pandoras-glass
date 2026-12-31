-- Opens pictures for pdog.viewers.image in a page: the computer sends what is seen of one, in steps and tiles or as the file itself, and changes it (pdog.remote_image_edits). pdog.opening_images is the one for windows.
--
--   opening_pictures(options) -> an Opener. all: of browser_client.remote_images. bytes: of browser_client.resource_requests. picture_at: of browser_client.javascript_modules. file_of(part) -> the File that a Thing is
--     edits(told): told(the PictureEdits), or nil if this device can't change anything. folder_at(at, told): told(the Folder at that address), or told(nil, why)
--     side: where backgrounds are asked for (pdog.backgrounds)
local asking = require("browser_client.resource_requests")
local backgrounds = require("pdog.backgrounds")
local browsers = require("web.browser")
local carried = require("web.codec")
local decoded = require("image.image_reader")
local changes = require("object_store.change_tracking")
local files = require("files.file")
local filled = require("browser_client.background_image")
local folders = require("folders.folder")
local nine_patch = require("image.nine_patch")
local picture = require("pdog.viewers.image")
local picture_edits = require("pdog.remote_image_edits")
local pictures = require("browser_client.remote_images")
local pixel_images = require("draw.pixel_image")
local planes = require("ui.zoomable_plane")
local results = require("results")
local shown = require("ui.window_renderer")
local text_files = require("pdog.text_files")
local thing = require("pdog.resource")
local tiled = require("browser_client.image_tiles")
local turned = require("image.orientation")
local way = require("pdog.viewer")

--: local Around = way.ViewerContext
--: local File = files.File
--: local PictureEdits = picture_edits.PictureEdits
--: local Thing = thing.Resource
--: extends(turned.ImageRectangle, filled.Part)
--: extends(turned.ImageRectangle, tiled.Part)
--: extends(turned.ImageRectangle, picture_edits.Area)
--: extends(turned.BlockGridAxis, planes.Step)
--: Options = { browser = browsers.Window, all = pictures.Pictures, bytes = asking.Bytes, picture_at = Function({ String, Number, Number }, { pixel_images.PixelImage }), file_of = Function({ Thing }, { File }), edits = Optional(Function({ Function({ PictureEdits }, {}) }, {})), folder_at = Function({ String, Function({ Optional(folders.Folder), String }, {}) }, {}), side = carried.Endpoint }

-- Enough to see whether something is transparent in a thumbnail (pixels).
local SIDE = 32

local function nothing() end

-- What is at the place of `around` now: the same part of it, or nil.
local function now_of(around, part, told)
	--: is(around, Around); is(part, Thing); is(told, Function({ Optional(Thing), Optional(String) }, {}))
	--: returns()
	around.resource_client.find_resource(around.resource.address, function(found)
		if found.discriminator ~= "done" then return told(nil, results.error_message_from_result(found)) end
		local one = thing.read(around.types, found.value.type_name, found.value.value)
		told(one and thing.find_part_of_type(around.types, one, part.type_name) or nil, nil)
	end)
end

return function(o)
	--: is(o, Options)
	local browser, all, file_of, edits, picture_at = o.browser, o.all, o.file_of, o.edits, o.picture_at

	-- Whether one sees through parts of it, so that it isn't a rectangle.
	local function is_shaped(image)
		--: is(image, browsers.HTMLImageElement)
		--: returns(Boolean)
		local pen = browser.OffscreenCanvas.new(SIDE, SIDE).getContext("2d", { willReadFrequently = true })
		if not pen then return false end
		pen.drawImage(image, 0, 0, SIDE, SIDE)
		local data = pen.getImageData(0, 0, SIDE, SIDE).data
		for i = 3, data.length - 1, 4 do if (data.at(i) or 255) < 128 then return true end end
		return false
	end

	-- Puts a made picture into a folder.
	local function adds(own, id)
		--: is(own, PictureEdits); is(id, String)
		--: returns(way.Content)
		return function(at, name, told)
			o.folder_at(at, function(into, why)
				if not into then return told(why) end
				own.save_as_new_file({ id = id, folder = into, name = name }, function(added) if added.discriminator == "done" then told(nil) else told(results.error_message_from_result(added)) end end)
			end)
		end
	end
	-- Puts a made picture where the file is.
	local replaces = function(_, _, _) return function(_) end end --: is(replaces, Function({ PictureEdits, String, Around }, { picture.Replace }))
	replaces = function(own, id, around)
		return function(told)
			-- As it is by now, as each save makes another version of it.
			now_of(around, around.viewed_part, function(now, _)
				if not now then return told(nil, "The file no longer exists.") end
				own.replace({ id = id, file = file_of(now) }, function(done)
					if done.discriminator ~= "done" then return told(nil, results.error_message_from_result(done)) end
					told(replaces(own, done.value.id, around), done.value.is_in_trash and "The original is in the trash." or "")
				end)
			end)
		end
	end

	local open = function(_, _, _) end --: is(open, Function({ Around, Thing, Function({ Optional(picture.OpenedImage), Optional(String) }, {}) }, {}))
	open = function(around, part, told)
		all.open(file_of(part), function(whole, why)
			if not whole then return told(nil, why) end
			local width, height, address, tiles = whole.width, whole.height, whole.address, whole.tiles
			-- What the computer can do with it, once that is known.
			local look = nil --: is(look, Optional(picture_edits.ImageFormatInfo))
			local function shown_of(area)
				--: is(area, Optional(tiled.Part))
				--: returns(shown.LargeImage)
				local own_picture = address and not area and picture_at(address, width, height) or nil
				local large = { width = width, height = height, part = area, changes = tiles and tiles.changes or changes.new(), tiles = tiles, address = address } --: is(large, tiled.Large)
				return pictures.give({ picture = own_picture, large = not own_picture and large or nil })
			end
			-- The same one for all of it, so that the elements that show it stay.
			local all_of_it = shown_of(nil)
			local opened = { problem = whole.problem, shows_preview = whole.shows_preview, width = width, height = height, count = whole.count, has_alpha = whole.has_alpha, finest = whole.finest, content = "", is_png = false, grid = nil, close = whole.close, can_save = function() return false end, formats = function() return look and look.formats or {} end,
				start_display = function(_, _, _) return { large_image = all_of_it, solid = nil, get_error_message = nil, stop = nothing } end,
				fill = function(area, shapes, mode, is_named_nine)
					local is_mirrored = mode == "mirrored_tile"
					if #shapes == 0 or not edits then
						return filled.new(browser, picture_at, function(hear)
							-- Who opened it closes it.
							hear({ width = width, height = height, count = whole.count, has_alpha = whole.has_alpha, finest = whole.finest, address = address, tiles = tiles, close = nothing }, nil)
							return nothing
						end, { part = area, is_mirrored = is_mirrored, is_named_nine = is_named_nine })
					end
					-- What is drawn on it is drawn by the computer, as for a copy.
					return filled.new(browser, picture_at, function(hear)
						local is_over, seen = false, area or { x = 0, y = 0, width = width, height = height } --: is(seen, picture_edits.Area)
						edits(function(own)
							own.create_edited_image({ file = file_of(part), crop_rectangle = seen, should_remove_metadata = false, is_png = true, shapes = shapes }, function(made)
								if is_over then return end
								if made.discriminator ~= "done" then return hear(nil, results.error_message_from_result(made)) end
								own.read(made.value.id, function(read)
									if is_over then return end
									if read.discriminator ~= "done" then return hear(nil, results.error_message_from_result(read)) end
									local drawn = browser.URL.createObjectURL(browser.Blob.new({ o.bytes.bytes_of(read.value) }))
									hear({ width = seen.width, height = seen.height, count = 1, has_alpha = whole.has_alpha, finest = 0, address = drawn, tiles = nil, close = function() browser.URL.revokeObjectURL(drawn) end }, nil)
								end)
							end)
						end)
						return function() is_over = true end
					end, { part = nil, is_mirrored = is_mirrored, is_named_nine = is_named_nine })
				end, reload = function(now_around, is_anew, hear)
					now_of(now_around, part, function(now, trouble)
						if not now then return hear({ opened = nil, read_error_message = trouble or "The path no longer points to a file.", display_error_message = nil }) end
						if now.versioned_address == part.versioned_address and not is_anew then return hear({ opened = nil, read_error_message = nil, display_error_message = nil }) end
						open(around, now, function(again, wrong) hear({ opened = again, read_error_message = nil, display_error_message = wrong }) end)
					end)
				end, crop = function(area, as, shapes, by, give)
					if not edits then return give(nil, nil) end
					local format = as and as.format
					edits(function(own)
						own.create_edited_image({ file = file_of(part), crop_rectangle = area, should_remove_metadata = false, is_png = format == "png", is_jpeg = format == "jpeg", format = format, quality_preset = as and as.quality_preset, most_bytes = as and as.most_bytes, number = as and as.number, enlarged_by = by > 1 and by or nil, shapes = shapes }, function(made)
							if made.discriminator ~= "done" then return give(nil, made.discriminator == "failed" and made.error_message or nil) end
							local one = made.value
							give({ content = adds(own, one.id), read = function(hear) own.read(one.id, function(read) hear(read.discriminator == "done" and read.value or nil) end) end, is_png = one.is_png, format = one.format, data_loss_message = one.message, replace = replaces(own, one.id, around) }, nil)
						end)
					end)
				end, create_copy_without_metadata = edits and function(area, shapes, give)
					edits(function(own)
						own.create_edited_image({ file = file_of(part), crop_rectangle = area, should_remove_metadata = true, is_png = false, shapes = shapes }, function(made)
							if made.discriminator == "done" then give(adds(own, made.value.id), made.value.is_png, made.value.message or "") else give(nil, false, results.error_message_from_result(made)) end
						end)
					end)
				end or nil } --: is(opened, picture.OpenedImage)
			opened.can_save = function() return opened.is_png or look ~= nil and look.is_jpeg end
			opened.start_display = function(area, _, known)
				if edits and not look then
					edits(function(own)
						own.read_format_info(file_of(part), function(result)
							if result.discriminator ~= "done" or look then return end
							look = result.value
							opened.is_png = result.value.is_png
							local jpeg = result.value.jpeg
							if jpeg then
								local x, y = turned.get_displayed_block_grid(jpeg.exif_orientation, jpeg.width, jpeg.height, jpeg.step_x, jpeg.step_y)
								opened.grid = { x = x, y = y }
							end
							known()
						end)
					end)
				end
				return { large_image = area and shown_of(area) or all_of_it, solid = nil, get_error_message = nil, stop = nothing }
			end
			told(opened, nil)
		end)
	end

	local opener = { open_viewed_image = function(around, told) open(around, around.viewed_part, function(opened, _) told(opened) end) end, of_content = function(_, told) told(nil) end, fill_behind = function(wanted)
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
		end, { part = nil, is_mirrored = wanted.mode == "mirrored_tile", is_named_nine = nine_patch.is_nine_patch_file_name(wanted.file) })
	end, create_thumbnail = function(begins, _, _, told, of)
		-- The computer would open each text to find out that it's no picture.
		if text_files.is_text(text_files.whole_letters(begins, way.BEGINS)) and not begins:find("<svg", 1, true) then return told(nil) end
		all.small(file_of(of.viewed_part), function(address, _)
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
