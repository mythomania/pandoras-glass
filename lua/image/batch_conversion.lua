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
local on_disk = require("files.file_system")
local hash = require("web.hash")
local picture_formats = require("pdog.image_formats")

local M = {}

--: ImageToConvert = { original_path = String, copy_folder = String, copy_name = String, is_copy_numbered = Boolean, image_pixels = Optional(Number), image_width = Optional(Number), image_height = Optional(Number), is_already_so = Boolean }
--: PickedForConverting = { picked_paths = List(String), has_subfolders = Boolean, copy_format = picture_formats.ImageFormatOptions }
--: LookingResults = { to_convert = Function({ ImageToConvert }, {}), not_convertible = Function({ String, String }, {}), not_images = Function({ Number }, {}), all_found = Function({}, {}), in_subfolders = Function({ Number, Number }, {}), look_ended = Function({ Optional(String) }, {}) }
--: ConvertedCopy = { written_name = Optional(String), copy_byte_count = Optional(Number), copy_lacks = Optional(String), failed_why = Optional(String), is_folder_closed = Boolean }
--: ConvertOutcome = { converted_image = ImageToConvert, converted_copy = ConvertedCopy }
--: ImageConverter = { look_through = Function({ PickedForConverting, LookingResults }, {}), convert_image = Function({ ImageToConvert, picture_formats.ImageFormatOptions, String, Function({ ConvertedCopy }, {}) }, {}), stop_image = Function({ Function({}, {}) }, {}), close_converter = Function({}, {}), converter_lost = Optional(Function({ String }, {})) }
--: ManyConvertingOptions = { new_converter = Function({}, { Optional(ImageConverter), Optional(String) }), converting_room = Function({}, { Number, Number }), part_files = on_disk.Files, random_text = Function({ Number }, { String }), log_converting = Function({ String }, {}) }
--: ManyConverting = { look_for_images = Function({ PickedForConverting, LookingResults }, { Function({}, {}) }), convert_images = Function({ List(ImageToConvert), picture_formats.ImageFormatOptions, Function({ ConvertOutcome }, {}), Function({}, {}) }, { Function({}, {}) }) }
--: ConvertJob = { job_image = ImageToConvert, job_tries = Number }
--: BusyConverter = { busy_converter = ImageConverter, current_job = Optional(ConvertJob), held_pixels = Number, partial_file_name = String }

function M.new(o)
	--: is(o, ManyConvertingOptions)
	--: returns(ManyConverting)
	local function look(what, hearing)
		--: is(what, PickedForConverting); is(hearing, LookingResults)
		--: returns(Function({}, {}))
		local hand, error_message = o.new_converter()
		if not hand then
			hearing.look_ended(error_message or "")
			return function() end
		end
		local own, is_over = hand, false
		local function over()
			is_over = true
			own.close_converter()
		end
		own.converter_lost = function(trouble)
			if is_over then return end
			over()
			hearing.look_ended(trouble)
		end
		own.look_through(what, { to_convert = hearing.to_convert, not_convertible = hearing.not_convertible, not_images = hearing.not_images, all_found = hearing.all_found, in_subfolders = hearing.in_subfolders, look_ended = function(trouble)
			if is_over then return end
			over()
			hearing.look_ended(trouble)
		end })
		return function() if not is_over then over() end end
	end

	local function convert(all, how, callback, told)
		--: is(all, List(ImageToConvert)); is(how, picture_formats.ImageFormatOptions); is(callback, Function({ ConvertOutcome }, {})); is(told, Function({}, {}))
		--: returns(Function({}, {}))
		local next_, again, working, pixels, parts = 1, {}, {}, 0, 0 --: is(again, List(ConvertJob)); is(working, List(BusyConverter))
		local closed, is_stopped, is_told = {}, false, false --: is(closed, Map(String, String))
		local count_of_hands, most_pixels = o.converting_room()
		local mark = hash.hex_from_bytes(o.random_text(8))
		local go_on
		local function fail(found, error_message)
			--: is(found, ImageToConvert); is(error_message, String)
			--: returns()
			callback({ converted_image = found, converted_copy = { written_name = nil, copy_byte_count = nil, copy_lacks = nil, failed_why = error_message, is_folder_closed = false } })
		end
		local function leave(one)
			--: is(one, BusyConverter)
			--: returns()
			for i = #working, 1, -1 do if working[i] == one then table.remove(working, i) end end
			pixels = pixels - one.held_pixels
			one.held_pixels = 0
		end
		-- The next one that can be converted, without those whose folder can't be written to.
		local function next_job()
			--: returns(Optional(ConvertJob))
			while true do
				local job = again[1]
				if not job then
					local found = all[next_]
					if not found then return nil end
					job = { job_image = found, job_tries = 0 } --: is(job, ConvertJob)
				end
				local why = closed[job.job_image.copy_folder]
				if not why then return job end
				if again[1] then table.remove(again, 1) else next_ = next_ + 1 end
				fail(job.job_image, why)
			end
		end
		local function start_one(one, job)
			--: is(one, BusyConverter); is(job, ConvertJob)
			--: returns()
			parts = parts + 1
			local found = job.job_image
			-- Such as ".sea.jpg.part-…", as other files that aren't complete are called. Cut, as a name can have at most 255 bytes.
			one.current_job, one.partial_file_name = job, "." .. found.copy_name:sub(1, 200) .. ".part-" .. mark .. ("-%d"):format(parts)
			one.held_pixels = found.image_pixels or most_pixels
			pixels = pixels + one.held_pixels
			one.busy_converter.convert_image(found, how, one.partial_file_name, function(converted_copy)
				one.current_job, pixels, one.held_pixels = nil, pixels - one.held_pixels, 0
				local why = converted_copy.failed_why
				if why then
					if converted_copy.is_folder_closed then closed[found.copy_folder] = why end
					fail(found, why)
				else callback({ converted_image = found, converted_copy = converted_copy }) end
				go_on()
			end)
		end
		local function new_hand()
			--: returns(Optional(BusyConverter), Optional(String))
			local hand, error_message = o.new_converter()
			if not hand then return nil, error_message end
			local one = { busy_converter = hand, current_job = nil, held_pixels = 0, partial_file_name = "" } --: is(one, BusyConverter)
			hand.converter_lost = function(trouble)
				local job = one.current_job
				leave(one)
				hand.close_converter()
				if job then
					-- It can have been in the middle of writing. Nobody else has a file of this name.
					o.part_files.remove(job.job_image.copy_folder .. "/" .. one.partial_file_name)
					job.job_tries = job.job_tries + 1
					if not is_stopped then
						-- Once more, as another program can have ended it, for example to have memory.
						if job.job_tries < 2 then again[#again + 1] = job else fail(job.job_image, "The converter ended: " .. trouble) end
					end
				end
				go_on()
			end
			working[#working + 1] = one
			return one, nil
		end
		local is_going = false
		function go_on()
			--: returns()
			-- What is told at once, as by a hand in this process, would call this within itself.
			if is_going or is_told then return end
			is_going = true
			while not is_stopped do
				local job = next_job()
				if not job then break end
				local count = 0
				for _, one in ipairs(working) do if one.current_job then count = count + 1 end end
				if count > 0 and pixels + (job.job_image.image_pixels or most_pixels) > most_pixels then break end
				local free, why = nil, nil --: is(free, Optional(BusyConverter)); is(why, Optional(String))
				for _, one in ipairs(working) do if not one.current_job then free = one end end
				if not free then
					if #working >= math.max(1, count_of_hands) then break end
					free, why = new_hand()
				end
				if free then
					if again[1] then table.remove(again, 1) else next_ = next_ + 1 end
					start_one(free, job)
				elseif count > 0 then
					-- Those that work go on.
					o.log_converting("cannot start another converter: " .. (why or ""))
					break
				else
					if again[1] then table.remove(again, 1) else next_ = next_ + 1 end
					fail(job.job_image, "The converter can't be started: " .. (why or "unknown error"))
				end
			end
			is_going = false
			local is_busy = false
			for _, one in ipairs(working) do is_busy = is_busy or one.current_job ~= nil end
			if is_busy or not is_stopped and next_job() then return end
			is_told = true
			for _, one in ipairs(working) do one.busy_converter.close_converter() end
			working = {}
			told()
		end
		go_on()
		return function()
			if is_stopped or is_told then return end
			is_stopped = true
			for i = #working, 1, -1 do
				local one = working[i]
				if one and one.current_job then one.busy_converter.stop_image(function()
					one.current_job = nil
					go_on()
				end) end
			end
			go_on()
		end
	end
	return { look_for_images = look, convert_images = convert }
end

return M
