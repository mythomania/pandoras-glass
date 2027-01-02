-- Has the PictureEdits (pdog.remote_image_edits) for the pictures of this computer.
--
--   editing_pictures.new({ tools, open, cropping, without, made, originals, pixels }) -> a PictureEdits. pixels: as in pdog.opening_images. open: linux.system's open_picture. cropping: image.image_cropper's. without: image.metadata.remove_metadata's
--     made: of M.made(), whose pictures only this one gives out: each device needs its own, and it stays when the page is loaded again
--     Originals: put_over(what, told): replaces what the file has, unless its digest (pdog.text_files) isn't `expects`. trashes: that goes to the trash first, and told gets its path there
--       read_trashed(path, told): what was put there
--
-- Undoing doesn't depend on how much fits into the memory: originals are read from the trash, and an edited picture that isn't in the memory anymore is made again from the original.
local image_orientation = require("image.orientation")
local crop_files = require("image.image_cropper")
local boards = require("boards.board")
local edits = require("pdog.remote_image_edits")
local files = require("files.file")
local memories = require("bind.memory")
local pictures = require("image.image_reader")
local removing = require("image.metadata.remove_metadata")
local results = require("results")
local sources = require("video.media_source")
local steps_of = require("image.mipmap_tiles")
local text_files = require("pdog.text_files")

local floor = math.floor

local M = {}

-- What is kept of made pictures (bytes). The last two always are.
local MOST_BYTES, LEAST_COUNT = 2 ^ 28, 2
-- What a drawing can have, and how far it can reach (pixels).
local MOST_SHAPES, MOST_POINTS, MOST_LETTERS, MOST_FAR = 10000, 200000, 100000, 2 ^ 20

-- How many times as large as its file says a picture without pixels can become: that of `finest` in image.mipmap_tiles.
local MOST_BY = 512

--: local Running = results.Operation
-- bytes: nil if it's to be made again. digest: of them. from: of what the file has to have for them to replace it. wanted: how it was made; nil: it's an original. trashed: where that is
-- other: the id of what replacing it gives back: of an edited picture the original, and of that the edited one
--: Content = { id = String, bytes = Optional(String), digest = String, from = String, wanted = Optional(edits.Wanted), trashed = Optional(String), other = Optional(String) }
--: Made = { count = Number, all = Map(String, Content), order = List(Content) }
--: ToPut = { file = files.File, content = String, expects = String, trashes = Boolean }
local Originals = {} --: is_interface(Originals)
function Originals.put_over(replacement_to_write, on_file_replaced)
	--: is(replacement_to_write, ToPut); is(on_file_replaced, results.ResultCallback(Optional(String)))
	--: returns(Running)
end
function Originals.read_trashed(trashed_file_location, on_content_read)
	--: is(trashed_file_location, String); is(on_content_read, results.ResultCallback(String))
	--: returns(Running)
end
--: Rendered = { bytes = String, is_png = Boolean, format = Optional(String), said = Optional(String), from = String }
--: Options = { tools = results.EventLoop, open = Function({ sources.MediaSource, pictures.ImageOpenedCallback }, { pictures.Request }), cropping = crop_files.ImageCropper, without = removing.RemoveMetadata, made = Made, originals = Originals, pixels = Function({ List(boards.Item), image_orientation.ImageRectangle, Number }, { memories.UInt32s }) }
--: is_data_type(Options)

function M.create_edited_image_cache()
	--: returns(Made)
	return { count = 0, all = {}, order = {} }
end

function M.new(o)
	--: is(o, Options)
	--: returns(edits.PictureEdits)
	local made, cropping, tools = o.made, o.cropping, o.tools
	local function new_id()
		--: returns(String)
		made.count = made.count + 1
		return ("%d"):format(made.count)
	end
	-- Has the bytes in the memory, and lets go of the oldest others.
	local function hold(one, bytes)
		--: is(one, Content); is(bytes, String)
		--: returns()
		one.bytes = bytes
		local order, sum = made.order, 0
		for i = #order, 1, -1 do if order[i] == one then table.remove(order, i) end end
		order[#order + 1] = one
		for _, other in ipairs(order) do sum = sum + #(other.bytes or "") end
		while #order > LEAST_COUNT and sum > MOST_BYTES do
			local oldest = table.remove(order, 1)
			if oldest then
				sum = sum - #(oldest.bytes or "")
				oldest.bytes = nil
			end
		end
	end
	local GONE = results.failed("The app on the computer was restarted: this edit is lost. Originals of saved images are in the trash.")
	local PNG = "\137PNG\r\n\26\n"

	-- Calls run with the open picture and its content, unless it's stopped before. run has to close it.
	local function open(file, enlarged, steps, fail, run)
		--: is(file, files.File); is(enlarged, Optional(Number)); is(steps, results.OperationSequence); is(fail, Function({ results.ErrorResult }, {})); is(run, Function({ pictures.OpenImage, String }, {}))
		--: returns()
		steps.set_current_operation(file.read(function(got)
			if got.discriminator ~= "done" then return fail(got) end
			local bytes = got.value
			local request = o.open({ bytes = bytes, vector_image_scale = enlarged }, function(picture, why)
				if not picture then return fail(results.failed(why or "Can't read the image.")) end
				if steps.is_canceled() then
					picture:close()
					return fail({ discriminator = "stopped" })
				end
				run(picture, bytes)
			end)
			steps.set_current_operation({ cancel = function() request:cancel() end })
		end))
	end

	local function look(file, told)
		--: is(file, files.File); is(told, results.ResultCallback(edits.ImageFormatInfo))
		--: returns(Running)
		local steps = results.create_operation_sequence()
		open(file, nil, steps, function(result) told(result) end, function(picture, bytes)
			local jpeg = cropping.parse_croppable_jpeg(bytes)
			local out = { is_png = bytes:sub(1, #PNG) == PNG and picture.frame_count == 1, is_jpeg = cropping.is_jpeg(bytes), formats = cropping.list_additional_formats(), jpeg = jpeg and { exif_orientation = picture.exif_orientation, width = jpeg.width, height = jpeg.height, step_x = jpeg.mcu_width, step_y = jpeg.mcu_height } or nil } --: is(out, edits.ImageFormatInfo)
			picture:close()
			told(results.success(out))
		end)
		return steps.operation
	end

	-- What is drawn over it, or nil, and why it can't be: it comes from another device.
	local function over_of(shapes, by)
		--: is(shapes, Optional(List(boards.Item))); is(by, Number)
		--: returns(Optional(pictures.RenderOverlay), Optional(String))
		if not shapes or #shapes == 0 then return nil, nil end
		local points, letters = 0, 0
		-- False for what isn't a number, too.
		local function is_near(value)
			--: is(value, Number)
			--: returns(Boolean)
			return value >= -MOST_FAR and value <= MOST_FAR
		end
		for _, one in ipairs(shapes) do
			local what, place, look = one.content, one.rectangle, one.style
			local is_good = is_near(place.x) and is_near(place.y) and is_near(place.width) and is_near(place.height) and place.width >= 0 and place.height >= 0 and is_near(place.turned_radians)
			for _, size in ipairs({ look.line_width or 1, look.text_size or 1 }) do is_good = is_good and size >= 0 and size <= MOST_FAR end
			local opacity = look.opacity or 1
			is_good = is_good and opacity >= 0 and opacity <= 1
			local text = nil --: is(text, Optional(String))
			if what.discriminator == "stroke" or what.discriminator == "line" then
				points = points + #what.relative_points
				for _, at in ipairs(what.relative_points) do is_good = is_good and is_near(at.x) and is_near(at.y) end
				-- Each dash is a line of its own.
				if look.dash then points = points + (place.width + place.height) / 5 end
			else end
			if what.discriminator == "text" or what.discriminator == "shape" or what.discriminator == "line" then text = what.text elseif what.discriminator == "stroke" then else is_good = false end
			letters = letters + #(text or "")
			if not is_good then return nil, "Can't read this drawing." end
		end
		if #shapes > MOST_SHAPES or points > MOST_POINTS or letters > MOST_LETTERS then return nil, "The drawing is too large." end
		return function(area) return o.pixels(shapes, area, by) end, nil
	end

	-- file: what to read; it can be a later version of wanted.file.
	local function render(wanted, file, told)
		--: is(wanted, edits.Wanted); is(file, files.File); is(told, results.ResultCallback(Rendered))
		--: returns(Running)
		local steps, part = results.create_operation_sequence(), wanted.crop_rectangle
		local by = wanted.enlarged_by or 1
		if not (by >= 1 and by <= MOST_BY) then return results.deliver_later(tools, told, results.failed("The image can't have this size.")) end
		local over, wrong = over_of(wanted.shapes, wanted.should_remove_metadata and 1 or by)
		if wrong then return results.deliver_later(tools, told, results.failed(wrong)) end
		if wanted.should_remove_metadata then
			steps.set_current_operation(file.read(function(got)
				if got.discriminator ~= "done" then return told(got) end
				local own_part = part and { x = part.x, y = part.y, width = part.width, height = part.height } --: is(own_part, Optional(image_orientation.ImageRectangle))
				o.without(got.value, own_part, over, function(new, why)
					if not new then return told(results.failed(why or "")) end
					local out = { bytes = new.bytes, is_png = new.is_png, said = new.removal_message, from = text_files.digest(got.value) } --: is(out, Rendered)
					told(results.success(out))
				end)
			end))
			return steps.operation
		end
		open(file, by > 1 and by or nil, steps, function(result) told(result) end, function(picture, bytes)
			local wide, high = floor(picture.width / picture.enlargement_factor + 0.5), floor(picture.height / picture.enlargement_factor + 0.5)
			local x, y, w, h = part and part.x or 0, part and part.y or 0, part and part.width or wide, part and part.height or high
			-- It comes from another device.
			local is_inside = x >= 0 and y >= 0 and w >= 1 and h >= 1 and x + w <= wide and y + h <= high
			if not is_inside or x % 1 + y % 1 + w % 1 + h % 1 > 0 then
				picture:close()
				return told(results.failed("The image has changed."))
			end
			local own_part = steps_of.enlarge_rectangle({ x = x, y = y, width = w, height = h }, picture.enlargement_factor, picture.width, picture.height)
			-- Rounding can add a row and a column.
			if picture.enlargement_factor > 1 and (own_part.width - 1) * (own_part.height - 1) > steps_of.MAX_ENLARGED_PIXELS then
				picture:close()
				return told(results.failed("The image would be too large."))
			end
			cropping.crop_image({ source_image = picture, source_bytes = bytes, crop_rectangle = { x = own_part.x, y = own_part.y, width = own_part.width, height = own_part.height }, output_format = wanted.format or wanted.is_png and "png" or wanted.is_jpeg and "jpeg" or nil, quality = { quality_preset = wanted.quality_preset, max_file_bytes = wanted.most_bytes, format_quality = wanted.number }, should_remove_hidden_data = false, render_overlay = over }, function(new, why)
				picture:close()
				if not new then return told(results.failed("Can't apply the edit" .. (why and ": " .. why or "."))) end
				local out = { bytes = new.bytes, is_png = new.format == "png", format = new.format, said = new.data_loss_message, from = text_files.digest(bytes) } --: is(out, Rendered)
				told(results.success(out))
			end)
		end)
		return steps.operation
	end
	local function make(wanted, told)
		--: is(wanted, edits.Wanted); is(told, results.ResultCallback(edits.Made))
		--: returns(Running)
		return render(wanted, wanted.file, function(result)
			if result.discriminator ~= "done" then return told(result) end
			local new = result.value
			local one = { id = new_id(), bytes = nil, digest = text_files.digest(new.bytes), from = new.from, wanted = wanted, trashed = nil, other = nil } --: is(one, Content)
			made.all[one.id] = one
			hold(one, new.bytes)
			local out = { id = one.id, is_png = new.is_png, format = new.format, message = new.said } --: is(out, edits.Made)
			told(results.success(out))
		end)
	end
	-- file: what it can be made from again.
	local function bytes_of(one, file, told)
		--: is(one, Content); is(file, Optional(files.File)); is(told, results.ResultCallback(String))
		--: returns(Running)
		local bytes, trashed, wanted = one.bytes, one.trashed, one.wanted
		if bytes then return results.deliver_later(tools, told, results.success(bytes)) end
		if trashed then
			return o.originals.read_trashed(trashed, function(result)
				if result.discriminator == "done" and text_files.digest(result.value) ~= one.digest then return told(results.failed("The original isn't in the trash anymore.")) end
				told(result)
			end)
		end
		if not wanted then return results.deliver_later(tools, told, GONE) end
		return render(wanted, file or wanted.file, function(result)
			if result.discriminator ~= "done" then return told(result) end
			if result.value.from ~= one.from then return told(results.failed("The file has changed since.")) end
			one.digest = text_files.digest(result.value.bytes)
			hold(one, result.value.bytes)
			told(results.success(result.value.bytes))
		end)
	end

	local own = { read_format_info = look, create_edited_image = make, read = function(id, told)
		local one = made.all[id]
		if not one then return results.deliver_later(tools, told, GONE) end
		return bytes_of(one, nil, told)
	end, save_as_new_file = function(what, told)
		local one, add_file, steps = made.all[what.id], what.folder.add_file, results.create_operation_sequence()
		if not one then return results.deliver_later(tools, told, GONE) end
		if not add_file then return results.deliver_later(tools, told, results.failed("Files can't be added there.")) end
		steps.set_current_operation(bytes_of(one, nil, function(got)
			if got.discriminator ~= "done" then return told(got) end
			steps.set_current_operation(add_file({ name = what.name, content = got.value }, function(result)
				if result.discriminator == "done" then told(results.success_without_value) else told(result) end
			end))
		end))
		return steps.operation
	end, replace = function(what, told)
		local one, steps = made.all[what.id], results.create_operation_sequence()
		if not one then return results.deliver_later(tools, told, GONE) end
		steps.set_current_operation(bytes_of(one, what.file, function(got)
			if got.discriminator ~= "done" then return told(got) end
			-- Only the first time: after that the original is there already.
			local trashes = one.other == nil
			local put = { file = what.file, content = got.value, expects = one.from, trashes = trashes } --: is(put, ToPut)
			steps.set_current_operation(o.originals.put_over(put, function(result)
				if result.discriminator ~= "done" then return told(result) end
				local other, trashed = one.other, result.value
				if not other then
					local original = { id = new_id(), bytes = nil, digest = one.from, from = one.digest, wanted = nil, trashed = trashed, other = one.id } --: is(original, Content)
					made.all[original.id], one.other, other = original, original.id, original.id
				end
				local before = { id = other, is_in_trash = trashes } --: is(before, edits.Before)
				told(results.success(before))
			end))
		end))
		return steps.operation
	end } --: is(own, edits.PictureEdits)
	return own
end

M.Originals = Originals
return M
