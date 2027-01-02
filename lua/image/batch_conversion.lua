-- Copies many image files into another format: first finds the images, then converts several at a time (docs/converting.md,
-- "Converting many images at once"). Only reads the originals.
local file_system = require("files.file_system")
local hash = require("web.hash")
local image_formats = require("pdog.image_formats")

local M = {}

-- copy_folder, copy_name: Where the copy goes.
-- is_copy_name_numbered: The name has a number because the one without a number is taken.
-- max_pixel_count: Upper limit for the pixels of the original and the copy. nil if it isn't known without decoding the image.
-- original_width, original_height: Displayed size. nil if it isn't known without decoding the image.
-- has_requested_format: The original already has the requested format and quality, so only other dimensions are a reason to convert it.
--: ImageToConvert = { original_path = String, copy_folder = String, copy_name = String, is_copy_name_numbered = Boolean, max_pixel_count = Optional(Number), original_width = Optional(Number), original_height = Optional(Number), has_requested_format = Boolean }
-- selected_paths: Files and folders. For a folder, the images directly in it. Links to folders aren't followed.
-- includes_subfolders: Include the images in all folders below the selected ones.
--: ImageSelection = { selected_paths = List(String), includes_subfolders = Boolean, format_options = image_formats.ImageFormatOptions }
-- on_convertible_image(image): Called for each image that can be converted.
-- on_unconvertible_image(path, error_message): Called for each file that is skipped.
-- on_other_files(count): So many more files in the folders aren't images.
-- on_all_images_found(): Called once, after the last on_convertible_image.
-- on_subfolder_images_counted(image_count, folder_count): The images below the selected folders that were counted so far. Only called if
-- includes_subfolders is false.
-- on_search_ended(error_message): Called last. error_message: Why the search couldn't finish, or nil.
local ImageSearchCallbacks = {} --: is_interface(ImageSearchCallbacks)
function ImageSearchCallbacks.on_convertible_image(image_to_convert)
	--: is(image_to_convert, ImageToConvert)
	--: returns()
end
function ImageSearchCallbacks.on_unconvertible_image(image_path, error_message)
	--: is(image_path, String)
	--: is(error_message, String)
	--: returns()
end
function ImageSearchCallbacks.on_other_files(other_file_count)
	--: is(other_file_count, Number)
	--: returns()
end
function ImageSearchCallbacks.on_all_images_found()
	--: returns()
end
function ImageSearchCallbacks.on_subfolder_images_counted(image_count, folder_count)
	--: is(image_count, Number)
	--: is(folder_count, Number)
	--: returns()
end
function ImageSearchCallbacks.on_search_ended(search_error_message)
	--: is(search_error_message, Optional(String))
	--: returns()
end
-- final_name: Differs from copy_name if that name was taken in the meantime.
-- data_loss_message: What the copy lacks, one item per line, or nil.
-- error_message: Why there is no copy, or nil. If set, the fields above are nil.
-- is_folder_unwritable: Nothing can be written into the folder, so other images for it will fail, too.
--: ConvertedCopy = { final_name = Optional(String), copy_byte_count = Optional(Number), data_loss_message = Optional(String), error_message = Optional(String), is_folder_unwritable = Boolean }
--: ConversionOutcome = { original_image = ImageToConvert, converted_copy = ConvertedCopy }
-- Does one thing at a time.
-- convert_image(image, format_options, partial_file_name, callback): The copy has the name partial_file_name until it's complete.
-- cancel_conversion(callback): Cancels the current conversion. Calls callback() when nothing is being written any more and no partial file
-- is left. If the copy was completed before that, its ConvertedCopy is still reported first.
-- on_converter_exit: Set by the owner. Called with the error message if the converter ends by itself.
local ImageConverter = {} --: is_interface(ImageConverter)
function ImageConverter.find_images(image_selection, image_search_callbacks)
	--: is(image_selection, ImageSelection)
	--: is(image_search_callbacks, ImageSearchCallbacks)
	--: returns()
end
function ImageConverter.convert_image(image_to_convert, image_format_options, partial_file_name, on_image_converted)
	--: is(image_to_convert, ImageToConvert)
	--: is(image_format_options, image_formats.ImageFormatOptions)
	--: is(partial_file_name, String)
	--: is(on_image_converted, Function({ ConvertedCopy }, {}))
	--: returns()
end
function ImageConverter.cancel_conversion(on_conversion_canceled)
	--: is(on_conversion_canceled, Function({}, {}))
	--: returns()
end
function ImageConverter.close()
	--: returns()
end
ImageConverter.on_converter_exit = {} --: is_interface_field(ImageConverter.on_converter_exit, Optional(Function({ String }, {})))
-- get_capacity(): Returns how many converters may work at a time (at least 1), and how many pixels the images that they are converting may
-- have in total. A single image can have more.
-- random_bytes(count): Returns bytes that nobody can predict.
--: BatchConverterOptions = { create_converter = Function({}, { Optional(ImageConverter), Optional(String) }), get_capacity = Function({}, { Number, Number }), file_system = file_system.FileSystem, random_bytes = Function({ Number }, { String }), log = Function({ String }, {}) }
--: is_data_type(BatchConverterOptions)
-- find_images(selection, callbacks): Returns a function that stops the search. No callback is called after that.
-- convert_images(images, format_options, callback, on_finished): Returns a function that stops the conversion. Calls callback(outcome) for
-- each image in the order in which they are done. Calls on_finished() once when nothing is being done any more, also after a stop. Copies
-- that were finished before a stop remain.
--: BatchConverter = { find_images = Function({ ImageSelection, ImageSearchCallbacks }, { Function({}, {}) }), convert_images = Function({ List(ImageToConvert), image_formats.ImageFormatOptions, Function({ ConversionOutcome }, {}), Function({}, {}) }, { Function({}, {}) }) }
--: ConversionJob = { image = ImageToConvert, attempt_count = Number }
--: BusyConverter = { converter = ImageConverter, current_job = Optional(ConversionJob), reserved_pixels = Number, partial_file_name = String }

function M.create_batch_converter(options)
	--: is(options, BatchConverterOptions)
	--: returns(BatchConverter)
	local function find_images(selection, callbacks)
		--: is(selection, ImageSelection); is(callbacks, ImageSearchCallbacks)
		--: returns(Function({}, {}))
		local converter, error_message = options.create_converter()
		if not converter then
			callbacks.on_search_ended(error_message or "")
			return function() end
		end
		local image_converter, is_over = converter, false
		local function finish()
			is_over = true
			image_converter.close()
		end
		image_converter.on_converter_exit = function(exit_error_message)
			if is_over then return end
			finish()
			callbacks.on_search_ended(exit_error_message)
		end
		image_converter.find_images(selection, { on_convertible_image = callbacks.on_convertible_image, on_unconvertible_image = callbacks.on_unconvertible_image, on_other_files = callbacks.on_other_files, on_all_images_found = callbacks.on_all_images_found, on_subfolder_images_counted = callbacks.on_subfolder_images_counted, on_search_ended = function(exit_error_message)
			if is_over then return end
			finish()
			callbacks.on_search_ended(exit_error_message)
		end })
		return function() if not is_over then finish() end end
	end

	local function convert_images(images, format_options, callback, on_finished)
		--: is(images, List(ImageToConvert)); is(format_options, image_formats.ImageFormatOptions); is(callback, Function({ ConversionOutcome }, {})); is(on_finished, Function({}, {}))
		--: returns(Function({}, {}))
		local next_image_index, jobs_to_retry, converters, held_pixels, part_count = 1, {}, {}, 0, 0 --: is(jobs_to_retry, List(ConversionJob)); is(converters, List(BusyConverter))
		local folder_errors, is_stopped, is_finished = {}, false, false --: is(folder_errors, Map(String, String))
		local max_converters, max_pixels = options.get_capacity()
		local random_suffix = hash.hex_from_bytes(options.random_bytes(8))
		local start_next_jobs
		local function fail(image, error_message)
			--: is(image, ImageToConvert); is(error_message, String)
			--: returns()
			callback({ original_image = image, converted_copy = { final_name = nil, copy_byte_count = nil, data_loss_message = nil, error_message = error_message, is_folder_unwritable = false } })
		end
		local function remove_converter(busy_converter)
			--: is(busy_converter, BusyConverter)
			--: returns()
			for i = #converters, 1, -1 do if converters[i] == busy_converter then table.remove(converters, i) end end
			held_pixels = held_pixels - busy_converter.reserved_pixels
			busy_converter.reserved_pixels = 0
		end
		-- Returns the next image, and reports those whose folder is known to be unwritable as failed.
		local function find_next_job()
			--: returns(Optional(ConversionJob))
			while true do
				local job = jobs_to_retry[1]
				if not job then
					local image = images[next_image_index]
					if not image then return nil end
					job = { image = image, attempt_count = 0 } --: is(job, ConversionJob)
				end
				local folder_error = folder_errors[job.image.copy_folder]
				if not folder_error then return job end
				if jobs_to_retry[1] then table.remove(jobs_to_retry, 1) else next_image_index = next_image_index + 1 end
				fail(job.image, folder_error)
			end
		end
		local function start_job(busy_converter, job)
			--: is(busy_converter, BusyConverter); is(job, ConversionJob)
			--: returns()
			part_count = part_count + 1
			local image = job.image
			-- Such as ".sea.jpg.part-…", the pattern of all partial files. Shortened, because a name can have at most 255 bytes.
			busy_converter.current_job, busy_converter.partial_file_name = job, "." .. image.copy_name:sub(1, 200) .. ".part-" .. random_suffix .. ("-%d"):format(part_count)
			busy_converter.reserved_pixels = image.max_pixel_count or max_pixels
			held_pixels = held_pixels + busy_converter.reserved_pixels
			busy_converter.converter.convert_image(image, format_options, busy_converter.partial_file_name, function(converted_copy)
				busy_converter.current_job, held_pixels, busy_converter.reserved_pixels = nil, held_pixels - busy_converter.reserved_pixels, 0
				local error_message = converted_copy.error_message
				if error_message then
					if converted_copy.is_folder_unwritable then folder_errors[image.copy_folder] = error_message end
					fail(image, error_message)
				else callback({ original_image = image, converted_copy = converted_copy }) end
				start_next_jobs()
			end)
		end
		local function start_converter()
			--: returns(Optional(BusyConverter), Optional(String))
			local converter, error_message = options.create_converter()
			if not converter then return nil, error_message end
			local busy_converter = { converter = converter, current_job = nil, reserved_pixels = 0, partial_file_name = "" } --: is(busy_converter, BusyConverter)
			converter.on_converter_exit = function(exit_error_message)
				local job = busy_converter.current_job
				remove_converter(busy_converter)
				converter.close()
				if job then
					-- The converter may have been writing. No other program has a file with this name.
					options.file_system.remove_file_or_link(job.image.copy_folder .. "/" .. busy_converter.partial_file_name)
					job.attempt_count = job.attempt_count + 1
					if not is_stopped then
						-- Try once more, because the converter may have been killed from outside, for example to free memory.
						if job.attempt_count < 2 then jobs_to_retry[#jobs_to_retry + 1] = job else fail(job.image, "The converter ended: " .. exit_error_message) end
					end
				end
				start_next_jobs()
			end
			converters[#converters + 1] = busy_converter
			return busy_converter, nil
		end
		local is_starting_jobs = false
		function start_next_jobs()
			--: returns()
			-- A converter in this process reports some results immediately, which would call this function recursively.
			if is_starting_jobs or is_finished then return end
			is_starting_jobs = true
			while not is_stopped do
				local job = find_next_job()
				if not job then break end
				local count = 0
				for _, busy_converter in ipairs(converters) do if busy_converter.current_job then count = count + 1 end end
				if count > 0 and held_pixels + (job.image.max_pixel_count or max_pixels) > max_pixels then break end
				local idle_converter, start_error = nil, nil --: is(idle_converter, Optional(BusyConverter)); is(start_error, Optional(String))
				for _, busy_converter in ipairs(converters) do if not busy_converter.current_job then idle_converter = busy_converter end end
				if not idle_converter then
					if #converters >= math.max(1, max_converters) then break end
					idle_converter, start_error = start_converter()
				end
				if idle_converter then
					if jobs_to_retry[1] then table.remove(jobs_to_retry, 1) else next_image_index = next_image_index + 1 end
					start_job(idle_converter, job)
				elseif count > 0 then
					-- The converters that are running continue.
					options.log("cannot start another converter: " .. (start_error or ""))
					break
				else
					if jobs_to_retry[1] then table.remove(jobs_to_retry, 1) else next_image_index = next_image_index + 1 end
					fail(job.image, "The converter can't be started: " .. (start_error or "unknown error"))
				end
			end
			is_starting_jobs = false
			local is_busy = false
			for _, busy_converter in ipairs(converters) do is_busy = is_busy or busy_converter.current_job ~= nil end
			if is_busy or not is_stopped and find_next_job() then return end
			is_finished = true
			for _, busy_converter in ipairs(converters) do busy_converter.converter.close() end
			converters = {}
			on_finished()
		end
		start_next_jobs()
		return function()
			if is_stopped or is_finished then return end
			is_stopped = true
			for i = #converters, 1, -1 do
				local busy_converter = converters[i]
				if busy_converter and busy_converter.current_job then busy_converter.converter.cancel_conversion(function()
					busy_converter.current_job = nil
					start_next_jobs()
				end) end
			end
			start_next_jobs()
		end
	end
	return { find_images = find_images, convert_images = convert_images }
end

M.ImageSearchCallbacks, M.ImageConverter = ImageSearchCallbacks, ImageConverter

return M
