-- Opens pictures for pdog.viewers.image by decoding the file. Web pages have their own implementation, which loads tiles.
--
--   opening_pictures({ open, read, png, reading, cropping, memory, home, unreadable }) -> a picture.Opener. open, read: linux.system's open_picture and read_picture. png: a draw.png_encoder. reading: image.metadata.image_metadata's
--     cropping: image.image_cropper's. pixels(shapes, area): drawings.drawing_pixels's, with everything else given. unreadable(file): the background picture that the settings name so can't be opened
local changes = require("object_store.change_tracking")
local boards = require("boards.board")
local memories = require("bind.memory")
local crop_files = require("image.image_cropper")
local croppeds = require("image.cropped_reader")
local pixel_images = require("draw.pixel_image")
local turned = require("image.orientation")
local in_png = require("image.metadata.in_png")
local larges = require("image.large_image")
local pictures = require("image.image_reader")
local on_plane = require("pdog.zoomable_viewer")
local png_encoders = require("draw.png_encoder")
local planes = require("ui.zoomable_plane")
local filled = require("image.background_pixels")
local nine_patch = require("image.nine_patch")
local readings = require("image.metadata.image_metadata")
local recognized = require("pdog.content_detection")
local removing = require("image.metadata.remove_metadata")
local results = require("results")
local seens = require("pdog.theme")
local shown = require("ui.window_renderer")
local solids = require("image.opaque_region")
local steps = require("image.mipmap_tiles")
local sources = require("video.media_source")
local views = require("pdog.viewers.image")
local way = require("pdog.viewer")

--: Shared = { changes = changes.ChangeLog, users = Number, own = Optional(filled.BackgroundImage), why = Optional(String), stop = Function({}, {}) }
--: Options = { unreadable = Function({ String }, {}), memory = memories.Memory, home = String, open = Function({ sources.MediaSource, pictures.ImageOpenedCallback }, { pictures.Request }), read = Function({ sources.MediaSource, pictures.ImageReadOptions, pictures.ImageReadCallback }, { pictures.Request }), png = png_encoders.PngEncoder, reading = readings.MetadataReader, cropping = crop_files.ImageCropper, pixels = Function({ List(boards.Item), turned.ImageRectangle, Number }, { memories.UInt32s }) }
--: is_data_type(Options)
--: extends(turned.BlockGridAxis, planes.GridLines)
--: extends(larges.LargeImageView, shown.LargeImage)
--: extends(pictures.OpenImage, filled.BackgroundImageSource)
--: extends(croppeds.CroppedImageSource, larges.ImageSource)

-- An animation (PNG, third edition, 5.6) would lose all images but the first.
local function is_still_png(bytes)
	--: is(bytes, String)
	--: returns(Boolean)
	if bytes:sub(1, 8) ~= in_png.SIGNATURE then return false end
	local worked, is_animated = pcall(function()
		for _, one in ipairs((in_png.list_chunks(bytes, 9, function() end))) do if one.chunk_type == "acTL" then return true end end
		return false
	end)
	return not (worked and is_animated)
end

-- Alpha (of 255) below which a pixel counts as transparent, so that antialiased edges alone don't.
local CLEAR = 128
local function is_shaped(image)
	--: is(image, pictures.Image)
	--: returns(Boolean)
	local px = image.pixels
	for i = 0, image.width * image.height - 1 do if px:get(i) < CLEAR * 2 ^ 24 then return true end end
	return false
end

return function(o)
	--: is(o, Options)
	local without = removing.create_metadata_remover({ metadata_reader = o.reading, open = o.open, png_encoder = o.png, image_cropper = o.cropping })
	local function over_of(shapes, by)
		--: is(shapes, List(boards.Item)); is(by, Number)
		--: returns(Optional(pictures.RenderOverlay))
		if #shapes == 0 then return nil end
		return function(area) return o.pixels(shapes, area, by) end
	end
	-- open: as of_content.
	local function opened_of(picture, bytes, open)
		--: is(picture, pictures.OpenImage); is(bytes, String); is(open, Function({ String, Function({ Optional(views.OpenedImage) }, {}) }, {}))
		--: returns(views.OpenedImage)
		local function show(part, timers, told)
			--: is(part, Optional(turned.ImageRectangle))
			--: returns(views.Showing)
			local source = part and croppeds.create_cropped_source(picture, part) or picture --: is(source, larges.ImageSource)
			local large = larges.create_view(source, timers)
			local solid, own, opening = nil, nil, nil --: is(solid, Optional(solids.OpaqueRegion)); is(own, Optional(pictures.OpenImage)); is(opening, Optional(pictures.Request))
			local has_solid = picture.has_alpha and picture.frame_count > 1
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
					local its = part and croppeds.create_cropped_source(new, part) or new --: is(its, larges.ImageSource)
					solid = solids.create_opaque_region(its, function()
						close()
						told()
					end)
				end)
			end
			local new = { large_image = large, get_error_message = function() return large.error_message end, solid = has_solid and { is_known = function() return solid ~= nil and solid.is_loaded end, rects = function(x, y, scale, leeway, w, h) return solid and solid:list_opaque_rectangles(x, y, scale, leeway, w, h) end, rects_of = function(across, down, w, h, boxes) return solid and solid:list_mapped_opaque_rectangles(o.memory, across, down, w, h, boxes) end } or nil, stop = function()
				if opening then opening:cancel() end
				if solid then solid:cancel() end
				close()
				large:release()
			end } --: is(new, views.Showing)
			return new
		end
		local function again(around, is_anew, hear)
			--: is(around, way.ViewerContext); is(is_anew, Boolean); is(hear, Function({ views.Again }, {}))
			--: returns()
			local out = {} --: is(out, views.Again)
			around.read_again(function(now)
				--: is(now, results.Result(String))
				if now.discriminator ~= "done" then out.read_error_message = results.error_message_from_result(now) return hear(out) end
				if now.value == bytes and not is_anew then return hear(out) end
				open(now.value, function(new)
					-- A file that is still being written can't be opened yet. Its next change will be reported too.
					out.opened, out.display_error_message = new, not new and "Can't read the image." or nil
					hear(out)
				end)
			end)
		end
		local jpeg, is_png, is_jpeg, grid = o.cropping.parse_croppable_jpeg(bytes), is_still_png(bytes), o.cropping.is_jpeg(bytes), nil --: is(grid, Optional(planes.PlaneGrid))
		if jpeg then
			local x, y = o.cropping.get_lossless_crop_grid(picture, jpeg)
			grid = { x = x, y = y }
		end
		local problem = picture.display_warning
		local new = { width = picture.width, height = picture.height, count = picture.frame_count, has_alpha = picture.has_alpha, finest = picture.finest_mipmap_level, content = bytes, is_png = is_png, grid = grid, problem = problem and problem:sub(1, 1):upper() .. problem:sub(2) .. "." or nil, shows_preview = picture.shows_preview, can_save = function() return is_png or is_jpeg end, formats = o.cropping.list_additional_formats, start_display = show, fill = function(part, shapes, mode, is_named_nine, timers)
			return filled.create_background_image(picture, { memory = o.memory, crop_rectangle = part, render_overlay = over_of(shapes, 1), object_fit = mode, is_nine_patch_file = is_named_nine, animation_timers = timers })
		end, reload = again, crop = function(part, as, shapes, by, give)
			local function run(of, its, after)
				--: is(of, pictures.OpenImage); is(its, turned.ImageRectangle); is(after, Function({}, {}))
				--: returns()
				o.cropping.crop_image({ source_image = of, source_bytes = bytes, crop_rectangle = its, output_format = as and as.format, quality = as and { quality_preset = as.quality_preset, max_file_bytes = as.most_bytes, format_quality = as.number }, should_remove_hidden_data = false, uses_fast_png_compression = as and as.prefers_fast_png_compression, render_overlay = over_of(shapes, of.enlargement_factor) }, function(made, why)
					after()
					give(made and { content = made.bytes, is_png = made.format == "png", format = made.format, data_loss_message = made.data_loss_message }, why)
				end)
			end
			if by <= 1 then return run(picture, part, function() end) end
			o.open({ bytes = bytes, vector_image_scale = by }, function(new, why)
				if not new then return give(nil, why) end
				local its = steps.enlarge_rectangle(part, new.enlargement_factor, new.width, new.height)
				run(new, { x = its.x, y = its.y, width = its.width, height = its.height }, function() new:close() end)
			end)
		end, create_copy_without_metadata = function(part, shapes, give) without(bytes, part, over_of(shapes, 1), function(new, why) give(new and new.bytes, new ~= nil and new.is_png, new and new.removal_message or why or "") end) end, close = function() picture:close() end }
		--: is(new, views.OpenedImage)
		return new
	end
	local function of_content(bytes, told)
		--: is(bytes, String); is(told, Function({ Optional(views.OpenedImage), Optional(String) }, {}))
		--: returns()
		o.open({ bytes = bytes }, function(picture, why) told(picture and opened_of(picture, bytes, of_content) or nil, why) end)
	end
	local function first(around, told)
		--: is(around, way.ViewerContext)
		--: is(told, Function({ Optional(views.OpenedImage) }, {}))
		--: returns()
		around.begins(function(begins)
			if begins.discriminator ~= "done" or not recognized.is(begins.value, "picture") then return told(nil) end
			around.read(function(content)
				if content.discriminator ~= "done" or content.value == "" then return told(nil) end
				of_content(content.value, function(opened, why)
					if why then around.refuse("Can't show the image: " .. why .. ".") end
					told(opened)
				end)
			end)
		end)
	end
	local function small(begins, read, side, told)
		--: is(begins, String)
		--: is(read, Function({ results.ResultCallback(String) }, {}))
		--: is(side, Number)
		--: is(told, Function({ Optional(way.Thumbnail) }, {}))
		--: returns()
		-- FFmpeg finds a picture in many files that aren't one, such as a texture in a model.
		if not recognized.is(begins, "picture") then return told(nil) end
		read(function(content)
			if content.discriminator ~= "done" or content.value == "" then return told(nil) end
			o.read({ bytes = content.value }, { max_output_size = { width = side, height = side } }, function(image) told(image and { picture = image, is_shaped = is_shaped(image) } or nil) end)
		end)
	end
	-- One for all windows, as it can be large, and without its animation.
	local behind = {} --: is(behind, Map(String, Shared))
	local function share_behind(key, background)
		--: is(key, String); is(background, seens.Background)
		--: returns(Shared)
		local file = background.file
		local path, is_over = file:sub(1, 2) == "~/" and o.home .. file:sub(2) or file, false --: is(is_over, Boolean)
		local new = { changes = changes.create_change_log(), users = 0, own = nil, why = nil, stop = function() end } --: is(new, Shared)
		local opening = o.open({ path = path }, function(picture)
			if picture and is_over then return picture:close() end
			if picture then
				new.own = filled.create_background_image(picture, { memory = o.memory, crop_rectangle = nil, render_overlay = nil, object_fit = background.mode, is_nine_patch_file = nine_patch.is_nine_patch_file_name(file), animation_timers = nil })
				new.stop = function()
					local own = new.own
					if own then own.release() end
					picture:close()
				end
			else
				new.why = "Can't read the image."
				if not is_over then o.unreadable(file) end
			end
			new.changes:record_change("")
		end)
		new.stop = function()
			is_over = true
			opening:cancel()
		end
		behind[key] = new
		return new
	end
	local function fill_behind(background)
		--: is(background, seens.Background)
		local key = (background.mode == "mirrored_tile" and "mirrored " or "") .. background.file
		local shared, is_stopped = behind[key] or share_behind(key, background), false --: is(is_stopped, Boolean)
		shared.users = shared.users + 1
		local new = { changes = shared.changes, width = 1, height = 1, nine_patch_insets = nil, error_message = nil, get_image = function() return nil end, release = function()
			if is_stopped then return end
			is_stopped, shared.users = true, shared.users - 1
			if shared.users > 0 then return end
			behind[key] = nil
			shared.stop()
		end } --: is(new, filled.BackgroundImage)
		new.get_image = function()
			shared.changes:record_read("")
			local own = shared.own
			if not own then
				new.error_message = shared.why
				return nil
			end
			local image = own.get_image()
			new.width, new.height, new.nine_patch_insets, new.error_message = own.width, own.height, own.nine_patch_insets, own.error_message
			return image
		end
		return new
	end
	--: is(fill_behind, on_plane.FillBehind)
	local opener = { open_viewed_image = first, of_content = of_content, create_thumbnail = small, keeps_small = function(begins) return recognized.is(begins, "picture") end, fill_behind = fill_behind } --: is(opener, views.Opener)
	return opener
end
