-- Reads the files of image.flattened: takes the image out of one, for image.image, and reads what it says about itself. The archive is read by files.formats.zip, in the program and
-- in memory, with the limits of every archive; the image in it is as untrusted as any other, and whoever asked for it has it decoded in a locked process.
--
--   flattened_reading.new(tools) -> a Reading. tools: those of files.formats.zip
--   Reading:
--     begins(first) -> whether a file that begins so is one
--     take(file, fit, done): the image in it, as the bytes of its own file. file: of files.file_system, open; fit: nil for the full one; { width, height }: the small preview is enough if it has
--       3/4 of that width or height. done(bytes, why, taken)
--     read_facts(file, told): told(Found), or told(nil, why) if it isn't such a file or can't be read. file: a files.file File
--     read_facts_of(bytes, told): the same of a file's content
--   Taken: note: what of the file isn't shown, a fragment, or nil. width, height: of the full image, if the bytes are those of the small one instead
--   Found: format: image.flattened's. facts: its Facts
local archives = require("documents.archive")
local files = require("files.file")
local flattened = require("image.flattened")
local krita = require("image.flattened.krita")
local file_system = require("files.file_system")
local pictures = require("image.image")
local results = require("results")
local zip_format = require("files.formats.zip")

local M = {}

--: local Size = pictures.ImageSize
--: local Taken = pictures.ExtractedImageInfo
--: FlattenedImageFacts = { format = flattened.FlattenedImageFormat, facts = krita.LayeredImageFacts }
--: FlattenedImageReader = {
--:   can_extract_from = Function({ String }, { Boolean }),
--:   extract_image = Function({ file_system.File, Optional(Size), Function({ Optional(String), Optional(String), Optional(Taken) }, {}) }, {}),
--:   read_facts = Function({ files.File, Function({ Optional(FlattenedImageFacts), Optional(String) }, {}) }, { results.Operation }),
--:   read_facts_from_bytes = Function({ String, Function({ Optional(FlattenedImageFacts), Optional(String) }, {}) }, { results.Operation }),
--: }
--: extends(FlattenedImageReader, pictures.EmbeddedImageExtractor)

-- Bytes, unpacked: of a small preview, of all entries that say something about the file, and of the entry `mimetype`.
local MAX_PREVIEW_BYTES, MAX_FACTS_BYTES, MAX_MIMETYPE_ENTRY_BYTES = 2 ^ 24, 2 ^ 25, 256
-- A small preview is enough with so much of what is asked for, as a kept thumbnail is (image.thumbnails).
local MIN_PREVIEW_RATIO = 3 / 4
-- A PNG file begins with its signature and the chunk IHDR, whose first two numbers are the width and the height (PNG, third edition, 5.2 and 11.2.1).
local PNG_SIGNATURE, PNG_HEADER_BYTES = "\137PNG\r\n\26\n", 24

local function read_png_dimensions(first_bytes)
	--: is(first_bytes, String)
	--: returns(Optional(Size))
	if #first_bytes < PNG_HEADER_BYTES or first_bytes:sub(1, 8) ~= PNG_SIGNATURE or first_bytes:sub(13, 16) ~= "IHDR" then return nil end
	local function read_number(position)
		--: is(position, Number)
		--: returns(Number)
		local a, b, c, d = first_bytes:byte(position, position + 3)
		return (a or 0) * 2 ^ 24 + (b or 0) * 65536 + (c or 0) * 256 + (d or 0)
	end
	local width, height = read_number(17), read_number(21)
	if width < 1 or height < 1 then return nil end
	local size = { width = width, height = height } --: is(size, Size)
	return size
end

function M.create_flattened_image_reader(dependencies)
	--: is(dependencies, zip_format.ZipFormatDependencies)
	--: returns(FlattenedImageReader)

	-- An open file of the disk as the File that the archive's reader takes. Only what that asks for is read.
	local function file_from_opened_file(file)
		--: is(file, file_system.File)
		--: returns(files.File)
		local function read_part(range, callback)
			--: is(range, files.Range); is(callback, results.ResultCallback(String))
			--: returns(results.Operation)
			local view = file:bytes(range.from_byte, range.count_bytes)
			return results.deliver_later(dependencies, callback, view and results.success(view:text(0, view:size())) or results.failed("the file can't be read"))
		end
		local size = file:size() or 0
		local adapted_file = { is_same_as = function() return true end, size_bytes = size, changed_at_unix_seconds = nil, is_program = nil, data_losses_on_change = {}, read = function(callback)
			if files.problem_of_size(size) then return results.deliver_later(dependencies, callback, results.failed(files.problem_of_size(size) or "")) end
			return read_part({ from_byte = 0, count_bytes = size }, callback)
		end, read_part = read_part } --: is(adapted_file, files.File)
		return adapted_file
	end

	-- told(format, archive), or told(nil, nil, why).
	local function open_archive(operation_sequence, file, callback)
		--: is(operation_sequence, results.OperationSequence); is(file, files.File); is(callback, Function({ Optional(flattened.FlattenedImageFormat), Optional(archives.Archive), Optional(String) }, {}))
		--: returns()
		operation_sequence.set_current_operation(archives.open_file(dependencies, file, function(opened)
			if opened.discriminator ~= "done" then return callback(nil, nil, results.error_message_from_result(opened)) end
			local archive = opened.value
			local mimetype_entry = archive.files.mimetype
			if not mimetype_entry or (mimetype_entry.size_bytes or MAX_MIMETYPE_ENTRY_BYTES + 1) > MAX_MIMETYPE_ENTRY_BYTES then return callback(nil, nil, "it has no entry “mimetype”") end
			operation_sequence.set_current_operation(mimetype_entry.read(function(mimetype_result)
				if mimetype_result.discriminator ~= "done" then return callback(nil, nil, results.error_message_from_result(mimetype_result)) end
				local format = flattened.find_format_by_mimetype(mimetype_result.value)
				if not format then return callback(nil, nil, "its format isn't supported") end
				callback(format, archive, nil)
			end))
		end))
	end

	-- told(content), or told(nil, why). most: bytes, as the archive says them; reading fails if it has more than it says.
	local function read_entry(operation_sequence, entry, max_byte_count, callback)
		--: is(operation_sequence, results.OperationSequence); is(entry, files.File); is(max_byte_count, Number); is(callback, Function({ Optional(String), Optional(String) }, {}))
		--: returns()
		local size = entry.size_bytes
		if not size or size > max_byte_count then return callback(nil, ("the image in it is too large (%.0f MB)"):format((size or 0) / 1e6)) end
		operation_sequence.set_current_operation(entry.read(function(read_result)
			if read_result.discriminator ~= "done" then return callback(nil, results.error_message_from_result(read_result)) end
			callback(read_result.value, nil)
		end))
	end

	local function extract_image(file, requested_size, callback)
		--: is(file, file_system.File); is(requested_size, Optional(Size)); is(callback, Function({ Optional(String), Optional(String), Optional(Taken) }, {}))
		--: returns()
		local operation_sequence = results.create_operation_sequence()
		open_archive(operation_sequence, file_from_opened_file(file), function(format, archive, error_message)
			if not format or not archive then return callback(nil, error_message, nil) end
			local full_image_entry, preview_entry = format.full_image_path and archive.files[format.full_image_path] or nil, format.preview_image_path and archive.files[format.preview_image_path] or nil
			local function extract_full_image()
				--: returns()
				if not full_image_entry then return callback(nil, "it has no flattened image", nil) end
				read_entry(operation_sequence, full_image_entry, files.MOST_AT_ONCE, function(bytes, read_error) callback(bytes, read_error, {}) end)
			end
			if not preview_entry or full_image_entry and not requested_size then return extract_full_image() end
			read_entry(operation_sequence, preview_entry, MAX_PREVIEW_BYTES, function(bytes, read_error)
				if not bytes then
					if full_image_entry then return extract_full_image() end
					return callback(nil, read_error, nil)
				end
				if not full_image_entry then return callback(bytes, nil, { display_warning = "preview only: the file has no full-size image" }) end
				local preview_size = read_png_dimensions(bytes)
				if not preview_size or not requested_size or preview_size.width < requested_size.width * MIN_PREVIEW_RATIO and preview_size.height < requested_size.height * MIN_PREVIEW_RATIO then return extract_full_image() end
				-- What the full image begins with says how large it is, and nothing more of it is unpacked for that.
				operation_sequence.set_current_operation(full_image_entry.read_part({ from_byte = 0, count_bytes = PNG_HEADER_BYTES }, function(header_result)
					local full_size = header_result.discriminator == "done" and read_png_dimensions(header_result.value) or nil
					if not full_size then return extract_full_image() end
					callback(bytes, nil, { width = full_size.width, height = full_size.height })
				end))
			end)
		end)
	end

	local function read_facts(file, callback)
		--: is(file, files.File); is(callback, Function({ Optional(FlattenedImageFacts), Optional(String) }, {}))
		--: returns(results.Operation)
		local operation_sequence = results.create_operation_sequence()
		open_archive(operation_sequence, file, function(format, archive, error_message)
			if not format or not archive then return callback(nil, error_message) end
			local texts, remaining_byte_count = {}, MAX_FACTS_BYTES --: is(texts, Map(String, String))
			local function read_entries_from(path_index)
				--: is(path_index, Number)
				--: returns()
				local path = format.facts_paths[path_index]
				if not path then
					local worked, facts_or_why = pcall(function() return format.read_facts(texts) end)
					if not worked then return callback(nil, facts_or_why) end
					return callback({ format = format, facts = facts_or_why }, nil)
				end
				local entry = archive.files[path]
				if not entry then return read_entries_from(path_index + 1) end
				read_entry(operation_sequence, entry, remaining_byte_count, function(text)
					if text then texts[path], remaining_byte_count = text, remaining_byte_count - #text end
					read_entries_from(path_index + 1)
				end)
			end
			read_entries_from(1)
		end)
		return operation_sequence.operation
	end

	local reader = { can_extract_from = function(first_bytes) return flattened.find_format_by_first_bytes(first_bytes) ~= nil end, extract_image = extract_image, read_facts = read_facts, read_facts_from_bytes = function(bytes, callback)
		local file = { is_same_as = function() return true end, size_bytes = #bytes, changed_at_unix_seconds = nil, is_program = nil, data_losses_on_change = {}, read = function(read_callback) return results.deliver_later(dependencies, read_callback, results.success(bytes)) end,
			read_part = function(range, read_callback) return results.deliver_later(dependencies, read_callback, results.success(bytes:sub(range.from_byte + 1, range.from_byte + range.count_bytes))) end } --: is(file, files.File)
		return read_facts(file, callback)
	end } --: is(reader, FlattenedImageReader)
	return reader
end

return M
