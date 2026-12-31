-- Makes copies of many picture files in another format: finds them first, then converts several at a time (docs/converting.md, "Many at once"). Originals are only read.
--
--   converting.new(options) -> ManyConverting. options:
--     new_converter() -> a ImageConverter, or nil and why. converting_room() -> how many of them work at a time, at least 1, and how many pixels all pictures that they convert have together, unless a single one has more. part_files: files.file_system's. random_text(count): so many bytes that nobody can guess
--   ManyConverting:
--     look_for_images(what, hearing) -> stop. Nothing is heard after stop
--     convert_images(all, how, heard, told) -> stop. heard(ConvertOutcome): of each, in the order in which they're done, which is another one than in `all`. told(): once, when nothing is being done any more, also after stop. What was
--       finished until then stays
--   PickedForConverting: picked_paths: of files and folders. Of a folder, the pictures directly in it. has_subfolders: also those in all folders below it. A link to a folder isn't followed
--   LookingResults: called in this order, each any number of times but all_found and look_ended
--     to_convert(ImageToConvert). not_convertible(path, why): it won't be converted, and why, for people. not_images(count): so many more files in the folders aren't pictures
--     all_found(): that was all of what is converted
--     in_subfolders(pictures, folders): there are so many pictures in so many folders below the given ones, as far as they were counted. Only if has_subfolders is false
--     look_ended(why): nothing more comes. why: nil, or why it couldn't be finished
--   ImageToConvert: copy_folder, copy_name: where the copy goes. is_copy_numbered: its name has a number, as the one without is taken. image_pixels: at most of the original and its copy; nil: not known without decoding it. image_width, image_height: as it's seen, nil: likewise.
--     is_already_so: it already has the format and the quality that are wanted, so only other dimensions are a reason to convert it
--   ConvertedCopy: written_name: another one than copy_name if that was taken meanwhile. copy_lacks: what it lacks, one per line, or nil. failed_why: nil, or why there is no copy, and then the others are nil. is_folder_closed: nothing can be written into the folder, so it isn't only this picture's fault
--
--   Converter: does one thing at a time.
--     look_through(what, hearing). convert_image(image, how, part, told): part: what the file is called until it's complete. told(ConvertedCopy)
--     stop_image(told): gives up the conversion that it does. told(): nothing is written any more, and no unfinished file is left. If the copy was finished before that, its ConvertedCopy is still told first
--     close_converter(). converter_lost: set by whoever has it: called with why when it's gone by itself
local file_system = require("files.file_system")
local hash = require("web.hash")
local image_formats = require("pdog.image_formats")

local M = {}

--: ImageToConvert = { original_path = String, copy_folder = String, copy_name = String, is_copy_name_numbered = Boolean, max_pixel_count = Optional(Number), original_width = Optional(Number), original_height = Optional(Number), has_requested_format = Boolean }
--: ImageSelection = { selected_paths = List(String), includes_subfolders = Boolean, format_options = image_formats.ImageFormatOptions }
--: ImageSearchCallbacks = { on_convertible_image = Function({ ImageToConvert }, {}), on_unconvertible_image = Function({ String, String }, {}), on_other_files = Function({ Number }, {}), on_all_images_found = Function({}, {}), on_subfolder_images_counted = Function({ Number, Number }, {}), on_search_ended = Function({ Optional(String) }, {}) }
--: ConvertedCopy = { final_name = Optional(String), copy_byte_count = Optional(Number), data_loss_message = Optional(String), error_message = Optional(String), is_folder_unwritable = Boolean }
--: ConversionOutcome = { original_image = ImageToConvert, converted_copy = ConvertedCopy }
--: ImageConverter = { find_images = Function({ ImageSelection, ImageSearchCallbacks }, {}), convert_image = Function({ ImageToConvert, image_formats.ImageFormatOptions, String, Function({ ConvertedCopy }, {}) }, {}), cancel_conversion = Function({ Function({}, {}) }, {}), close = Function({}, {}), on_converter_exit = Optional(Function({ String }, {})) }
--: BatchConverterOptions = { create_converter = Function({}, { Optional(ImageConverter), Optional(String) }), get_capacity = Function({}, { Number, Number }), file_system = file_system.Files, random_bytes = Function({ Number }, { String }), log = Function({ String }, {}) }
--: BatchConverter = { find_images = Function({ ImageSelection, ImageSearchCallbacks }, { Function({}, {}) }), convert_images = Function({ List(ImageToConvert), image_formats.ImageFormatOptions, Function({ ConversionOutcome }, {}), Function({}, {}) }, { Function({}, {}) }) }
--: ConversionJob = { image = ImageToConvert, attempt_count = Number }
--: BusyConverter = { converter = ImageConverter, current_job = Optional(ConversionJob), reserved_pixels = Number, partial_file_name = String }

function M.create_batch_converter(o)
	--: is(o, BatchConverterOptions)
	--: returns(BatchConverter)
	local function find_images(selection, callbacks)
		--: is(selection, ImageSelection); is(callbacks, ImageSearchCallbacks)
		--: returns(Function({}, {}))
		local converter, error_message = o.create_converter()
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
		local max_converters, max_pixels = o.get_capacity()
		local random_suffix = hash.hex_from_bytes(o.random_bytes(8))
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
		-- The next one that can be converted, without those whose folder can't be written to.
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
			-- Such as ".sea.jpg.part-…", as other files that aren't complete are called. Cut, as a name can have at most 255 bytes.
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
			local converter, error_message = o.create_converter()
			if not converter then return nil, error_message end
			local busy_converter = { converter = converter, current_job = nil, reserved_pixels = 0, partial_file_name = "" } --: is(busy_converter, BusyConverter)
			converter.on_converter_exit = function(exit_error_message)
				local job = busy_converter.current_job
				remove_converter(busy_converter)
				converter.close()
				if job then
					-- It can have been in the middle of writing. Nobody else has a file of this name.
					o.file_system.remove(job.image.copy_folder .. "/" .. busy_converter.partial_file_name)
					job.attempt_count = job.attempt_count + 1
					if not is_stopped then
						-- Once more, as another program can have ended it, for example to have memory.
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
			-- What is told at once, as by a hand in this process, would call this within itself.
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
					-- Those that work go on.
					o.log("cannot start another converter: " .. (start_error or ""))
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

return M
