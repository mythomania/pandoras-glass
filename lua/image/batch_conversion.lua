-- Copies many image files into another format: first finds the images, then converts several at a time (docs/converting.md,
-- "Converting many images at once"). Only reads the originals.
local file_system = require("files.file_system")
local hash = require("web.hash")
local image_formats = require("pdog.image_formats")
local results = require("results")
--: local worker_pool = require("worker_pool")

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
-- convert_image_content(image_bytes, format_options, callback): Converts the content of an image file, and writes nothing. The data losses are what
-- the new content lacks.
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
function ImageConverter.convert_image_content(image_bytes, image_format_options, on_image_content_converted)
	--: is(image_bytes, results.Content(String))
	--: is(image_format_options, image_formats.ImageFormatOptions)
	--: is(on_image_content_converted, results.ResultCallback(results.WithDataLosses(results.Content(String))))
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
-- create_image_copy_worker_pool(): Called for each call of convert_images. The resource units are pixels.
-- random_bytes(count): Returns bytes that nobody can predict.
--: BatchConverterOptions = { create_converter = Function({}, { Optional(ImageConverter), Optional(String) }), create_image_copy_worker_pool = Function({}, { worker_pool.WorkerPool(ImageConverter, ConvertedCopy) }), conversion_event_loop = results.EventLoop, file_system = file_system.FileSystem, random_bytes = Function({ Number }, { String }) }
--: is_data_type(BatchConverterOptions)
-- find_images(selection, callbacks): Returns a function that stops the search. No callback is called after that.
-- convert_images(images, format_options, callback, on_finished): Returns a function that stops the conversion. Calls callback(outcome) for
-- each image in the order in which they are done. Calls on_finished() once when nothing is being done any more, also after a stop. Copies
-- that were finished before a stop remain.
--: BatchConverter = { find_images = Function({ ImageSelection, ImageSearchCallbacks }, { Function({}, {}) }), convert_images = Function({ List(ImageToConvert), image_formats.ImageFormatOptions, Function({ ConversionOutcome }, {}), Function({}, {}) }, { Function({}, {}) }) }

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
		local unfinished_image_count, partial_file_count, folder_errors = #images, 0, {} --: is(folder_errors, Map(String, String))
		local random_suffix = hash.hex_from_bytes(options.random_bytes(8))
		local converter_pool = options.create_image_copy_worker_pool()
		local function finish_if_done()
			--: returns()
			if unfinished_image_count > 0 then return end
			converter_pool.close_worker_pool()
			on_finished()
		end
		local function create_failed_copy(error_message)
			--: is(error_message, String)
			--: returns(ConvertedCopy)
			return { final_name = nil, copy_byte_count = nil, data_loss_message = nil, error_message = error_message, is_folder_unwritable = false }
		end
		local function convert_image(image)
			--: is(image, ImageToConvert)
			--: returns()
			local partial_file_name = ""
			converter_pool.run_on_pooled_worker({ resource_units = image.max_pixel_count, start_on_worker = function(converter, on_result)
				-- Another image has shown that nothing can be written into the folder.
				local folder_error = folder_errors[image.copy_folder]
				if folder_error then
					on_result(results.success(create_failed_copy(folder_error)))
					return { cancel = function() end }
				end
				partial_file_count = partial_file_count + 1
				-- Such as ".sea.jpg.part-…", the pattern of all partial files. Shortened, because a name can have at most 255 bytes.
				partial_file_name = "." .. image.copy_name:sub(1, 200) .. ".part-" .. random_suffix .. ("-%d"):format(partial_file_count)
				converter.convert_image(image, format_options, partial_file_name, function(converted_copy)
					local error_message = converted_copy.error_message
					if error_message and converted_copy.is_folder_unwritable then folder_errors[image.copy_folder] = error_message end
					on_result(results.success(converted_copy))
				end)
				return { cancel = function() converter.cancel_conversion(function() on_result({ discriminator = "stopped" }) end) end }
			end, clean_up_after_worker_exit = function()
				-- The converter may have been writing. No other program has a file with this name.
				options.file_system.remove_file_or_link(image.copy_folder .. "/" .. partial_file_name)
			end }, function(result)
				unfinished_image_count = unfinished_image_count - 1
				if result.discriminator == "done" then callback({ original_image = image, converted_copy = result.value })
				elseif result.discriminator == "stopped" then return finish_if_done()
				else callback({ original_image = image, converted_copy = create_failed_copy("Can't be converted: " .. result.error_message .. ".") }) end
				finish_if_done()
			end)
		end
		for _, image in ipairs(images) do convert_image(image) end
		if #images == 0 then options.conversion_event_loop.schedule(finish_if_done, options.conversion_event_loop.now_ms()) end
		return converter_pool.close_worker_pool
	end
	return { find_images = find_images, convert_images = convert_images }
end

M.ImageSearchCallbacks, M.ImageConverter = ImageSearchCallbacks, ImageConverter

return M
