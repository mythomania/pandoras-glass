-- Finds and converts image files, one after the other, as an ImageConverter of image.batch_conversion. Reading and writing files blocks, so
-- on Linux this runs in processes of its own (image.conversion_worker).
--
-- A copy is complete in memory before it's written, and written without a break, so there is never a partial file while other code runs.
local byte_functions = require("image.metadata.bytes")
local containers = require("image.metadata.containers")
--: local batch_conversion = require("image.batch_conversion")
local image_cropping = require("image.image_cropper")
local files = require("files.file")
local image_dimensions = require("image.image_dimensions")
local file_categories = require("files.file_categories")
local memories = require("bind.memory")
local file_system = require("files.file_system")
local archive_writer = require("files.archive_writer")
local path = require("path")
local image_formats = require("pdog.image_formats")
local image_reader = require("image.image_reader")
local format_detection = require("media.format_detection")
local video_source = require("video.media_source")
local results = require("results")

local M = {}

-- MAX_SLICE_MS: How long the search runs before other code can run.
local MAX_SLICE_MS = 10
-- The same as for other new files (files.disk_worker_tasks): readable by everyone, writable by the user.
local NEW_FILE_PERMISSIONS = 420

--: FileConverterDependencies = { image_files = file_system.FileSystem, memory = memories.Memory, now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_unix_seconds = Function({}, { Number }), open_image = Function({ video_source.MediaSource, image_reader.ImageOpenedCallback }, { image_reader.Request }) }
--: is_data_type(FileConverterDependencies)
--: extends(FileConverterDependencies, archive_writer.ArchiveWriterDependencies)
-- taken_names: The names in this folder, including those of the planned copies. write_error: Why nothing can be written there, or nil.
--: CopyFolder = { taken_names = Set(String), write_error = Optional(String) }
-- is_subfolder: The folder is below a selected one.
--: FolderToSearch = { folder_path = String, is_subfolder = Boolean }

function M.create_file_converter(dependencies, image_cropper, create_png_chunk)
	--: is(dependencies, FileConverterDependencies); is(image_cropper, image_cropping.ImageCropper); is(create_png_chunk, Function({ String, String }, { String }))
	--: returns(batch_conversion.ImageConverter)
	local disk = dependencies.image_files
	local find_displayed_dimensions = image_dimensions.create_displayed_dimensions_finder(containers.create_containers(byte_functions.create_inflate_function(dependencies.memory), create_png_chunk))

	-- Returns the error of the system without the path in front, which is shown separately. Then files with the same error can be grouped.
	local function describe_failure(summary, error_message)
		--: is(summary, String); is(error_message, Optional(String))
		--: returns(String)
		local reason = error_message and error_message:match(": ([^:]+)$") or error_message
		return summary .. (reason and ": " .. reason or "") .. "."
	end
	-- Returns the first bytes, or nil and the error message. Never opens a device or a pipe, which could block forever.
	local function read_first_bytes(path_to_read)
		--: is(path_to_read, String)
		--: returns(Optional(String), Optional(String), Number)
		local real_path = disk.realpath(path_to_read)
		local status = real_path and disk.status(real_path)
		if not status then return nil, "No longer exists or can't be read.", 0 end
		if status.file_type ~= "file" then return nil, "Not a file.", 0 end
		local file, error_message = disk.open_file_for_reading(path_to_read)
		if not file then return nil, describe_failure("Can't be read", error_message), 0 end
		local first_bytes, read_error = file:read(image_dimensions.DIMENSION_READ_BYTES)
		file:close()
		return first_bytes, not first_bytes and describe_failure("Can't be read", read_error) or nil, status.size
	end

	local function find_images(selection, callbacks)
		--: is(selection, batch_conversion.ImageSelection); is(callbacks, batch_conversion.ImageSearchCallbacks)
		--: returns()
		local format_options, copy_folders = selection.format_options, {} --: is(copy_folders, Map(String, CopyFolder))
		local extension = image_formats.find_file_extension(false, format_options.format) or format_options.format
		-- Folders are searched in the order in which they're found. current_folder is the one being searched.
		local folders_to_search, next_folder_index, directory_entries, next_entry_index = {}, 1, {}, 1 --: is(folders_to_search, List(FolderToSearch)); is(directory_entries, List(path.DirectoryEntry))
		local current_folder = nil --: is(current_folder, Optional(FolderToSearch))
		local next_path_index, has_reported_all_found, other_file_count = 1, false, 0
		local subfolder_image_count, image_subfolder_count, has_counted_folder = 0, 0, false

		local function get_copy_folder(folder)
			--: is(folder, String)
			--: returns(CopyFolder)
			local known_folder = copy_folders[folder]
			if known_folder then return known_folder end
			local copy_folder = { taken_names = {}, write_error = nil } --: is(copy_folder, CopyFolder)
			for _, directory_entry in ipairs(disk.list_directory(folder) or {}) do copy_folder.taken_names[directory_entry.name] = true end
			if not disk.can_write(folder) then copy_folder.write_error = "Its folder can't be written to." end
			copy_folders[folder] = copy_folder
			return copy_folder
		end
		-- is_given: The file itself was selected, so it's reported even if it isn't an image. is_counted: Only count the file.
		local function check_file(folder, name, is_given, is_counted)
			--: is(folder, String); is(name, String); is(is_given, Boolean); is(is_counted, Boolean)
			--: returns()
			local file_path, category_id = path.join(folder, name), file_categories.category_id_from_file_name(name)
			local first_bytes, read_error, byte_count = nil, nil, 0 --: is(first_bytes, Optional(String)); is(read_error, Optional(String)); is(byte_count, Number)
			-- Go by the name if possible, because there can be very many files. SVG and other formats start like text files.
			if category_id == "image" or category_id == "other" then first_bytes, read_error, byte_count = read_first_bytes(file_path) end
			local format = first_bytes and format_detection.detect_image_format(first_bytes)
			-- A selected file with a damaged start is still one that the user wants to convert.
			if category_id ~= "image" and not format then
				if is_given then callbacks.on_unconvertible_image(file_path, read_error or "Not a picture.") elseif not is_counted then other_file_count = other_file_count + 1 end
				return
			end
			if is_counted then
				subfolder_image_count = subfolder_image_count + 1
				if not has_counted_folder then has_counted_folder, image_subfolder_count = true, image_subfolder_count + 1 end
				return
			end
			if not first_bytes then return callbacks.on_unconvertible_image(file_path, read_error or "Can't be read.") end
			local is_already = format ~= nil and image_formats.can_leave(format_options, format, byte_count)
			local copy_folder = get_copy_folder(folder)
			local write_error = copy_folder.write_error
			if write_error then return callbacks.on_unconvertible_image(file_path, write_error) end
			local stem, copy_name, number = name:match("^(.+)%.[^.]+$") or name, "", 1
			repeat
				copy_name = stem .. (number > 1 and " " .. number or "") .. "." .. extension
				number = number + 1
			until not copy_folder.taken_names[copy_name]
			-- Whether it's converted is decided later. If so, it gets the next free name.
			if not is_already then copy_folder.taken_names[copy_name] = true end
			local width, height = find_displayed_dimensions(first_bytes)
			local image = { original_path = file_path, copy_folder = folder, copy_name = copy_name, is_copy_name_numbered = number > 2, max_pixel_count = width and height and width * height, original_width = width, original_height = height, has_requested_format = is_already } --: is(image, batch_conversion.ImageToConvert)
			callbacks.on_convertible_image(image)
		end
		local function report_other_files()
			--: returns()
			if other_file_count > 0 then callbacks.on_other_files(other_file_count) end
			other_file_count = 0
		end
		-- Handles one more file or folder. Returns whether there was one.
		local function search_next()
			--: returns(Boolean)
			local entry, folder = directory_entries[next_entry_index], current_folder
			if entry and folder then
				next_entry_index = next_entry_index + 1
				local entry_path = path.join(folder.folder_path, entry.name)
				if entry.name:sub(1, 1) == "." then return true end
				if entry.file_type == "dir" then folders_to_search[#folders_to_search + 1] = { folder_path = entry_path, is_subfolder = true }
				-- A link can lead to a folder that contains this one.
				elseif entry.file_type ~= "link" or disk.find_file_type(entry_path) == "file" then check_file(folder.folder_path, entry.name, false, folder.is_subfolder and not selection.includes_subfolders) end
				return true
			end
			local picked_path = selection.selected_paths[next_path_index]
			if picked_path then
				next_path_index = next_path_index + 1
				if disk.find_file_type(picked_path) == "dir" then folders_to_search[#folders_to_search + 1] = { folder_path = picked_path, is_subfolder = false } else check_file(path.dirname(picked_path), picked_path:match("([^/]*)$") or "", true, false) end
				return true
			end
			current_folder = folders_to_search[next_folder_index]
			-- The selected folders come first, because subfolders are added at the end.
			if not has_reported_all_found and not selection.includes_subfolders and (not current_folder or current_folder.is_subfolder) then
				has_reported_all_found = true
				report_other_files()
				callbacks.on_all_images_found()
			end
			local folder_to_list = current_folder
			if not folder_to_list then return false end
			next_folder_index, next_entry_index, has_counted_folder = next_folder_index + 1, 1, false
			local entries, error_message = disk.list_directory(folder_to_list.folder_path)
			directory_entries = entries or {}
			if not entries and (selection.includes_subfolders or not folder_to_list.is_subfolder) then callbacks.on_unconvertible_image(folder_to_list.folder_path, describe_failure("Can't be read", error_message)) end
			return true
		end
		local function search_slice()
			local slice_end_ms = dependencies.now_ms() + MAX_SLICE_MS
			local old_subfolder_image_count = subfolder_image_count
			repeat
				if not search_next() then
					if subfolder_image_count > old_subfolder_image_count then callbacks.on_subfolder_images_counted(subfolder_image_count, image_subfolder_count) end
					if selection.includes_subfolders then
						report_other_files()
						callbacks.on_all_images_found()
					end
					return callbacks.on_search_ended(nil)
				end
			until dependencies.now_ms() > slice_end_ms
			if subfolder_image_count > old_subfolder_image_count then callbacks.on_subfolder_images_counted(subfolder_image_count, image_subfolder_count) end
			dependencies.schedule(search_slice, 0)
		end
		dependencies.schedule(search_slice, 0)
	end

	--: CurrentConversion = { is_canceled = Boolean, opening_request = Optional(image_reader.Request), opened_picture = Optional(image_reader.OpenImage) }
	local current_conversion = nil --: is(current_conversion, Optional(CurrentConversion))

	-- Writes the complete file or nothing.
	local function write_copy(image, partial_file_name, bytes)
		--: is(image, batch_conversion.ImageToConvert); is(partial_file_name, String); is(bytes, String)
		--: returns(Optional(String), Optional(String), Boolean)
		local part_path = path.join(image.copy_folder, partial_file_name)
		local file, error_message = disk.create_private_file(part_path)
		if not file then return nil, describe_failure("The copy can't be saved", error_message), true end
		local ok, write_error = file:write(dependencies.memory.view(bytes))
		if ok then ok, write_error = file:sync() end
		file:close()
		if ok then ok, write_error = disk.set_permissions(part_path, NEW_FILE_PERMISSIONS) end
		if not ok then
			disk.remove_file_or_link(part_path)
			return nil, describe_failure("The copy can't be saved", write_error), true
		end
		-- Use the planned name unless it was taken in the meantime. Then use the next free number.
		local stem, extension = image.copy_name:match("^(.+)(%.[^.]+)$")
		local name, number = image.copy_name, 1
		while true do
			local is_renamed, rename_error = disk.rename_without_replacing(part_path, path.join(image.copy_folder, name))
			if is_renamed then break end
			if disk.status(path.join(image.copy_folder, name)) == nil then
				disk.remove_file_or_link(part_path)
				return nil, describe_failure("The copy can't be saved", rename_error), false
			end
			number = number + 1
			name = (stem or image.copy_name) .. " " .. number .. (extension or "")
		end
		-- The copy exists. Not every file system can guarantee that its name survives a power failure.
		disk.sync_directory(image.copy_folder)
		return name, nil, false
	end

	-- Calls callback(bytes, data_loss_messages) or callback(nil, nil, error_message), or doesn't call it if it's canceled.
	local function convert_bytes(bytes, format_options, callback)
		--: is(bytes, String); is(format_options, image_formats.ImageFormatOptions); is(callback, Function({ Optional(String), Optional(List(String)), Optional(String) }, {}))
		--: returns()
		local conversion = { is_canceled = false, opening_request = nil, opened_picture = nil } --: is(conversion, CurrentConversion)
		current_conversion = conversion
		local function finish(new_bytes, data_loss_messages, error_message)
			--: is(new_bytes, Optional(String)); is(data_loss_messages, Optional(List(String))); is(error_message, Optional(String))
			--: returns()
			if conversion.is_canceled then return end
			conversion.is_canceled, current_conversion = true, nil
			local picture = conversion.opened_picture
			if picture then picture:close() end
			callback(new_bytes, data_loss_messages, error_message)
		end
		conversion.opening_request = dependencies.open_image({ bytes = bytes }, function(picture, open_error)
			if conversion.is_canceled then
				if picture then picture:close() end
				return
			end
			if not picture then return finish(nil, nil, describe_failure("Can't be read", open_error)) end
			conversion.opened_picture = picture
			local crop_request = { source_image = picture, source_bytes = bytes, crop_rectangle = { x = 0, y = 0, width = picture.width, height = picture.height }, output_format = format_options.format,
				quality = { quality_preset = format_options.quality_preset, max_file_bytes = format_options.most_bytes, format_quality = format_options.number }, should_remove_hidden_data = false, render_overlay = nil, part_dimensions = format_options.wanted_dimensions } --: is(crop_request, image_cropping.CropRequest)
			image_cropper.crop_image(crop_request, function(new_file, crop_error)
				if conversion.is_canceled then return end
				if not new_file then return finish(nil, nil, describe_failure("Can't be converted", crop_error)) end
				local data_loss_messages, display_warning = {}, picture.display_warning --: is(data_loss_messages, List(String))
				if display_warning then data_loss_messages[1] = display_warning:sub(1, 1):upper() .. display_warning:sub(2) .. "." end
				for message in (new_file.data_loss_message or ""):gmatch("[^\n]+") do data_loss_messages[#data_loss_messages + 1] = message end
				finish(new_file.bytes, data_loss_messages, nil)
			end)
		end)
	end
	local function convert_image(image, format_options, partial_file_name, callback)
		--: is(image, batch_conversion.ImageToConvert); is(format_options, image_formats.ImageFormatOptions); is(partial_file_name, String); is(callback, Function({ batch_conversion.ConvertedCopy }, {}))
		--: returns()
		local function fail(error_message, is_folder_closed)
			--: is(error_message, Optional(String)); is(is_folder_closed, Boolean)
			--: returns()
			callback({ final_name = nil, copy_byte_count = nil, data_loss_message = nil, error_message = error_message or "Unknown error.", is_folder_unwritable = is_folder_closed })
		end
		local first_bytes, error_message, byte_count = read_first_bytes(image.original_path)
		if not first_bytes then return fail(error_message, false) end
		local size_problem = files.find_size_error(byte_count)
		if size_problem then return fail("Can't be converted: " .. size_problem .. ".", false) end
		local bytes, read_error = disk.read_file(image.original_path)
		if not bytes then return fail(describe_failure("Can't be read", read_error), false) end
		convert_bytes(bytes, format_options, function(new_bytes, data_loss_messages, conversion_error)
			if not new_bytes then return fail(conversion_error, false) end
			local name, write_error, is_folder_closed = write_copy(image, partial_file_name, new_bytes)
			if not name then return fail(write_error, is_folder_closed) end
			callback({ final_name = name, copy_byte_count = #new_bytes, data_loss_message = data_loss_messages and data_loss_messages[1] and table.concat(data_loss_messages, "\n") or nil, error_message = nil, is_folder_unwritable = false })
		end)
	end
	local function convert_image_content(bytes, format_options, callback)
		--: is(bytes, String); is(format_options, image_formats.ImageFormatOptions); is(callback, results.ResultCallback(results.WithDataLosses(String)))
		--: returns()
		convert_bytes(bytes, format_options, function(new_bytes, data_loss_messages, error_message)
			if not new_bytes then return callback(results.failed(error_message or "Unknown error.")) end
			local data_losses = {} --: is(data_losses, List(results.DataLoss))
			for _, message in ipairs(data_loss_messages or {}) do data_losses[#data_losses + 1] = { lost_item_description = "image data", reason = message } end
			callback(results.success_with_data_losses(new_bytes, data_losses))
		end)
	end
	local function cancel_conversion(callback)
		--: is(callback, Function({}, {}))
		--: returns()
		local conversion = current_conversion
		if conversion then
			conversion.is_canceled, current_conversion = true, nil
			local request, picture = conversion.opening_request, conversion.opened_picture
			if picture then picture:close() elseif request then request:cancel() end
		end
		callback()
	end
	local converter = { find_images = find_images, convert_image = convert_image, convert_image_content = convert_image_content, cancel_conversion = cancel_conversion, close = function() cancel_conversion(function() end) end, on_converter_exit = nil } --: is(converter, batch_conversion.ImageConverter)
	return converter
end

return M
