-- Finds and converts pictures on the disk, one after the other: a ImageConverter of image.batch_conversion. Reading and writing files blocks, so on Linux it works in processes of its own (image.conversion_worker).
--
--   converting_files.new(tools, cropping, chunk) -> a Converter. tools: image_files: files.file_system's; open_to_convert: linux.system's open_picture; the rest as in computer.platform_interface. cropping: image.crop_file's. chunk: draw.png_chunk's
--
-- A picture is only written once it's complete in memory, in one go, so between two events there is never an unfinished file.
local bytes_ = require("image.metadata.bytes")
local containers = require("image.metadata.containers")
local converting = require("image.batch_conversion")
local crop_files = require("image.crop_file")
local files = require("files.file")
local founds = require("image.metadata.metadata_blocks")
local kinds = require("files.file_categories")
local memories = require("bind.memory")
local on_disk = require("files.file_system")
local packings = require("files.archive_writer")
local path = require("path")
local picture_formats = require("pdog.image_formats")
local pictures = require("image.image")
local recognizing = require("media.format_detection")
local sources = require("video.video_source")
local tiffs = require("image.metadata.tiff")

local M = {}

-- For how long it looks for pictures until something else can happen (ms), and what it reads of each: enough for the size, which most formats have at the beginning (bytes).
local SLICE, HEAD = 10, 2 ^ 16
-- As other new files (files.disk_worker_tasks): read by everybody, written by the user.
local RIGHTS = 420

--: FileConvertingTools = { image_files = on_disk.Files, memory = memories.Memory, now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_unix_seconds = Function({}, { Number }), open_to_convert = Function({ sources.MediaSource, pictures.ImageOpenedCallback }, { pictures.Request }) }
--: extends(FileConvertingTools, packings.ArchiveWriterDependencies)
-- taken_names: in this folder, with those of the copies that are planned. closed_why: nothing can be written there
--: CopyPlace = { taken_names = Set(String), closed_why = Optional(String) }
-- is_subfolder: it's below a folder that was given
--: FolderToLookIn = { looked_in_path = String, is_subfolder = Boolean }

function M.new(o, cropping, png_chunk)
	--: is(o, FileConvertingTools); is(cropping, crop_files.Cropping); is(png_chunk, Function({ String, String }, { String }))
	--: returns(converting.ImageConverter)
	local disk = o.image_files
	local all_containers = containers(bytes_.inflater(o.memory), png_chunk)

	-- What the system said, without the path before it, which is said beside it: then many with the same reason can be told together.
	local function because(what, error_message)
		--: is(what, String); is(error_message, Optional(String))
		--: returns(String)
		local reason = error_message and error_message:match(": ([^:]+)$") or error_message
		return what .. (reason and ": " .. reason or "") .. "."
	end
	-- How it begins, or nil and why. Never a device or a pipe, which could keep it waiting forever.
	local function begins(at)
		--: is(at, String)
		--: returns(Optional(String), Optional(String), Number)
		local real = disk.realpath(at)
		local status = real and disk.status(real)
		if not status then return nil, "No longer exists or can't be read.", 0 end
		if status.file_type ~= "file" then return nil, "Not a file.", 0 end
		local file, error_message = disk.open(at)
		if not file then return nil, because("Can't be read", error_message), 0 end
		local first, trouble = file:read(HEAD)
		file:close()
		return first, not first and because("Can't be read", trouble) or nil, status.size
	end
	-- How wide and high it's seen, if its format says so at the beginning.
	local function dimensions_of(first)
		--: is(first, String)
		--: returns(Optional(Number), Optional(Number))
		local found = founds.new("")
		for _, one in ipairs(all_containers) do
			if one.is(first:sub(1, 64)) then
				pcall(function() one.read(first, found) end)
				break
			end
		end
		local width, height = found.width, found.height
		if not (width and height and width > 0 and height > 0) then return nil, nil end
		for _, block in ipairs(found.blocks) do
			if block.kind == "exif" then
				local worked, way = pcall(function()
					local tiff = tiffs.open(block.bytes, false)
					local tag = tiffs.find_tag(tiff, "Image", tiffs.ORIENTATION)
					return tag and tiffs.numbers(tiff, tag)[1] or 1
				end)
				if worked and way > 4 and way <= 8 then return height, width end
				break
			end
		end
		return width, height
	end

	local function look(what, hearing)
		--: is(what, converting.PickedForConverting); is(hearing, converting.LookingResults)
		--: returns()
		local how, places = what.copy_format, {} --: is(places, Map(String, CopyPlace))
		local ending = picture_formats.find_file_extension(false, how.format) or how.format
		-- Folders are gone through in the order in which they're found, with what is in the current one.
		local folders, next_folder, directory_entries, next_listed = {}, 1, {}, 1 --: is(folders, List(FolderToLookIn)); is(directory_entries, List(path.DirectoryEntry))
		local current = nil --: is(current, Optional(FolderToLookIn))
		local next_path, has_looked, others = 1, false, 0
		local below_count, below_folders, has_below = 0, 0, false

		local function place_of(folder)
			--: is(folder, String)
			--: returns(CopyPlace)
			local known = places[folder]
			if known then return known end
			local place = { taken_names = {}, closed_why = nil } --: is(place, CopyPlace)
			for _, directory_entry in ipairs(disk.list(folder) or {}) do place.taken_names[directory_entry.name] = true end
			if not disk.can_write(folder) then place.closed_why = "Its folder can't be written to." end
			places[folder] = place
			return place
		end
		-- One file. is_given: it was named, so it's also said if it isn't a picture. is_counted: it's only counted.
		local function look_at(folder, name, is_given, is_counted)
			--: is(folder, String); is(name, String); is(is_given, Boolean); is(is_counted, Boolean)
			--: returns()
			local at, kind = path.join(folder, name), kinds.category_id_from_file_name(name)
			local first, why, size = nil, nil, 0 --: is(first, Optional(String)); is(why, Optional(String)); is(size, Number)
			-- By its name where that says it, as very many files can be there. SVG and others begin like texts.
			if kind == "image" or kind == "other" then first, why, size = begins(at) end
			local format = first and recognizing.picture(first)
			-- One that is broken from its first byte on is still one that somebody wants to have converted.
			if kind ~= "image" and not format then
				if is_given then hearing.not_convertible(at, why or "Not a picture.") elseif not is_counted then others = others + 1 end
				return
			end
			if is_counted then
				below_count = below_count + 1
				if not has_below then has_below, below_folders = true, below_folders + 1 end
				return
			end
			if not first then return hearing.not_convertible(at, why or "Can't be read.") end
			local is_already = format ~= nil and picture_formats.can_leave(how, format, size)
			local place = place_of(folder)
			local trouble = place.closed_why
			if trouble then return hearing.not_convertible(at, trouble) end
			local stem, copy, number = name:match("^(.+)%.[^.]+$") or name, "", 1
			repeat
				copy = stem .. (number > 1 and " " .. number or "") .. "." .. ending
				number = number + 1
			until not place.taken_names[copy]
			-- Whether it's converted is decided later. If it is, it takes the next free name.
			if not is_already then place.taken_names[copy] = true end
			local width, height = dimensions_of(first)
			local found = { original_path = at, copy_folder = folder, copy_name = copy, is_copy_numbered = number > 2, image_pixels = width and height and width * height, image_width = width, image_height = height, is_already_so = is_already } --: is(found, converting.ImageToConvert)
			hearing.to_convert(found)
		end
		local function tell_others()
			--: returns()
			if others > 0 then hearing.not_images(others) end
			others = 0
		end
		-- One thing more. Returns whether there was one.
		local function step()
			--: returns(Boolean)
			local entry, folder = directory_entries[next_listed], current
			if entry and folder then
				next_listed = next_listed + 1
				local at = path.join(folder.looked_in_path, entry.name)
				if entry.name:sub(1, 1) == "." then return true end
				if entry.file_type == "dir" then folders[#folders + 1] = { looked_in_path = at, is_subfolder = true }
				-- What a link leads to can be a folder, which could lead back here.
				elseif entry.file_type ~= "link" or disk.find_file_type(at) == "file" then look_at(folder.looked_in_path, entry.name, false, folder.is_subfolder and not what.has_subfolders) end
				return true
			end
			local given = what.picked_paths[next_path]
			if given then
				next_path = next_path + 1
				if disk.find_file_type(given) == "dir" then folders[#folders + 1] = { looked_in_path = given, is_subfolder = false } else look_at(path.dirname(given), given:match("([^/]*)$") or "", true, false) end
				return true
			end
			current = folders[next_folder]
			-- The given ones come first, as those below them are added behind.
			if not has_looked and not what.has_subfolders and (not current or current.is_subfolder) then
				has_looked = true
				tell_others()
				hearing.all_found()
			end
			local new = current
			if not new then return false end
			next_folder, next_listed, has_below = next_folder + 1, 1, false
			local entries, error_message = disk.list(new.looked_in_path)
			directory_entries = entries or {}
			if not entries and (what.has_subfolders or not new.is_subfolder) then hearing.not_convertible(new.looked_in_path, because("Can't be read", error_message)) end
			return true
		end
		local function go_on()
			local last = o.now_ms() + SLICE
			local was = below_count
			repeat
				if not step() then
					if below_count > was then hearing.in_subfolders(below_count, below_folders) end
					if what.has_subfolders then
						tell_others()
						hearing.all_found()
					end
					return hearing.look_ended(nil)
				end
			until o.now_ms() > last
			if below_count > was then hearing.in_subfolders(below_count, below_folders) end
			o.schedule(go_on, 0)
		end
		o.schedule(go_on, 0)
	end

	-- The conversion that is being done.
	--: CurrentConversion = { is_given_up = Boolean, opening_request = Optional(pictures.Request), opened_picture = Optional(pictures.Picture) }
	local doing = nil --: is(doing, Optional(CurrentConversion))

	-- All of it or nothing.
	local function write(found, part, bytes)
		--: is(found, converting.ImageToConvert); is(part, String); is(bytes, String)
		--: returns(Optional(String), Optional(String), Boolean)
		local at = path.join(found.copy_folder, part)
		local file, error_message = disk.create(at)
		if not file then return nil, because("The copy can't be saved", error_message), true end
		local ok, trouble = file:write(o.memory.view(bytes))
		if ok then ok, trouble = file:sync() end
		file:close()
		if ok then ok, trouble = disk.set_rights(at, RIGHTS) end
		if not ok then
			disk.remove(at)
			return nil, because("The copy can't be saved", trouble), true
		end
		-- The planned name, unless it was taken since. Then the next free number.
		local stem, ending = found.copy_name:match("^(.+)(%.[^.]+)$")
		local name, number = found.copy_name, 1
		while true do
			local is_there, reason = disk.rename_to_free(at, path.join(found.copy_folder, name))
			if is_there then break end
			if disk.status(path.join(found.copy_folder, name)) == nil then
				disk.remove(at)
				return nil, because("The copy can't be saved", reason), false
			end
			number = number + 1
			name = (stem or found.copy_name) .. " " .. number .. (ending or "")
		end
		-- The copy is there. That its name lasts through a power cut can't be had everywhere.
		disk.sync_dir(found.copy_folder)
		return name, nil, false
	end

	local function convert(found, how, part, callback)
		--: is(found, converting.ImageToConvert); is(how, picture_formats.ImageFormatOptions); is(part, String); is(callback, Function({ converting.ConvertedCopy }, {}))
		--: returns()
		local own = { is_given_up = false, opening_request = nil, opened_picture = nil } --: is(own, CurrentConversion)
		doing = own
		local function finish(converted_copy)
			--: is(converted_copy, converting.ConvertedCopy)
			--: returns()
			if own.is_given_up then return end
			own.is_given_up, doing = true, nil
			local picture = own.opened_picture
			if picture then picture:close() end
			callback(converted_copy)
		end
		local function fail(error_message, is_place)
			--: is(error_message, Optional(String)); is(is_place, Boolean)
			--: returns()
			finish({ written_name = nil, copy_byte_count = nil, copy_lacks = nil, failed_why = error_message or "Unknown error.", is_folder_closed = is_place })
		end
		local first, error_message, size = begins(found.original_path)
		if not first then return fail(error_message, false) end
		local too_large = files.problem_of_size(size)
		if too_large then return fail("Can't be converted: " .. too_large .. ".", false) end
		local bytes, trouble = disk.read_file(found.original_path)
		if not bytes then return fail(because("Can't be read", trouble), false) end
		own.opening_request = o.open_to_convert({ bytes = bytes }, function(picture, reason)
			if own.is_given_up then
				if picture then picture:close() end
				return
			end
			if not picture then return fail(because("Can't be read", reason), false) end
			own.opened_picture = picture
			local wanted = { picture = picture, bytes = bytes, jpeg = cropping.parse_jpeg(bytes), crop_rectangle = { x = 0, y = 0, width = picture.width, height = picture.height }, is_png = how.format == "png", is_jpeg = how.format == "jpeg", format = how.format,
				quality = { quality_preset = how.quality_preset, most_bytes = how.most_bytes, number = how.number }, should_remove_hidden_data = false, render_overlay = nil, part_dimensions = how.wanted_dimensions } --: is(wanted, crop_files.Wanted)
			cropping.crop(wanted, function(new, reason_)
				if own.is_given_up then return end
				if not new then return fail(because("Can't be converted", reason_), false) end
				local name, unwritten, is_place = write(found, part, new.bytes)
				if not name then return fail(unwritten, is_place) end
				local lost, problem = new.data_loss_message, picture.display_warning
				if problem then lost = problem:sub(1, 1):upper() .. problem:sub(2) .. "." .. (lost and "\n" .. lost or "") end
				finish({ written_name = name, copy_byte_count = #new.bytes, copy_lacks = lost, failed_why = nil, is_folder_closed = false })
			end)
		end)
	end
	local function stop(callback)
		--: is(callback, Function({}, {}))
		--: returns()
		local own = doing
		if own then
			own.is_given_up, doing = true, nil
			local request, picture = own.opening_request, own.opened_picture
			if picture then picture:close() elseif request then request:cancel() end
		end
		callback()
	end
	local hand = { look_through = look, convert_image = convert, stop_image = stop, close_converter = function() stop(function() end) end, converter_lost = nil } --: is(hand, converting.ImageConverter)
	return hand
end

return M
