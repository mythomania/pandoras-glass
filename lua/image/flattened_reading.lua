-- Extracts the flattened image from files of drawing programs (image.flattened) for image.image_reader, and reads what they say about
-- themselves. files.formats.zip reads the archive in memory in this process, with the usual limits for archives. The image is as untrusted
-- as any other, so callers decode it in a sandboxed process.
local archives = require("documents.archive")
local files = require("files.file")
local flattened = require("image.flattened")
local krita = require("image.flattened.krita")
local file_system = require("files.file_system")
local image_reader = require("image.image_reader")
local results = require("results")
local zip_format = require("files.formats.zip")

local M = {}

--: local Size = image_reader.ImageSize
--: local Taken = image_reader.ExtractedImageInfo
--: FlattenedImageFacts = { format = flattened.FlattenedImageFormat, facts = krita.LayeredImageFacts }
-- extract_image(file, requested_size, callback): Calls callback(bytes, error_message, extracted_info) with the content of the image file.
-- If requested_size is nil, extracts the full image. Otherwise the small preview is enough if its width or height is at least 3/4 of the
-- requested one.
-- read_facts(file, callback), read_facts_from_bytes(bytes, callback): Call callback(facts), or callback(nil, error_message) if the file has
-- another format or can't be read.
--: FlattenedImageReader = {
--:   can_extract_from = Function({ String }, { Boolean }),
--:   extract_image = Function({ file_system.OpenFile, Optional(Size), Function({ Optional(String), Optional(String), Optional(Taken) }, {}) }, {}),
--:   read_facts = Function({ files.File, Function({ Optional(FlattenedImageFacts), Optional(String) }, {}) }, { results.Operation }),
--:   read_facts_from_bytes = Function({ String, Function({ Optional(FlattenedImageFacts), Optional(String) }, {}) }, { results.Operation }),
--: }
--: extends(FlattenedImageReader, image_reader.EmbeddedImageExtractor)

-- Limits for the decompressed size of the preview, of all entries in facts_paths together, and of the entry `mimetype`.
local MAX_PREVIEW_BYTES, MAX_FACTS_BYTES, MAX_MIMETYPE_ENTRY_BYTES = 2 ^ 24, 2 ^ 25, 256
-- A preview is large enough with this part of the requested width or height. The same as for cached thumbnails (image.thumbnails).
local MIN_PREVIEW_RATIO = 3 / 4
-- A PNG file starts with its signature and the chunk IHDR, whose first two numbers are the width and the height (PNG third edition, 5.2 and
-- 11.2.1).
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

	-- Adapts an open file to the File interface that the archive reader needs. Reads only the parts that are requested.
	local function file_from_opened_file(file)
		--: is(file, file_system.OpenFile)
		--: returns(files.File)
		local function read_part(range, callback)
			--: is(range, files.Range); is(callback, results.ResultCallback(String))
			--: returns(results.Operation)
			local view = file:read_at(range.from_byte, range.byte_count)
			return results.deliver_later(dependencies, callback, view and results.success(view:text(0, view:size())) or results.failed("the file can't be read"))
		end
		local size = file:size() or 0
		local adapted_file = { is_same_as = function() return true end, size_bytes = size, changed_at_unix_seconds = nil, is_program = nil, data_losses_on_change = {}, read = function(callback)
			if files.find_size_error(size) then return results.deliver_later(dependencies, callback, results.failed(files.find_size_error(size) or "")) end
			return read_part({ from_byte = 0, byte_count = size }, callback)
		end, read_part = read_part } --: is(adapted_file, files.File)
		return adapted_file
	end

	-- Calls callback(format, archive), or callback(nil, nil, error_message).
	local function open_archive(operation_sequence, file, callback)
		--: is(operation_sequence, results.OperationSequence); is(file, files.File); is(callback, Function({ Optional(flattened.FlattenedImageFormat), Optional(archives.ZipArchive), Optional(String) }, {}))
		--: returns()
		operation_sequence.set_current_operation(archives.open_zip_file(dependencies, file, function(opened)
			if opened.discriminator ~= "done" then return callback(nil, nil, results.error_message_from_result(opened)) end
			local archive = opened.value
			local mimetype_entry = archive.file_by_path.mimetype
			if not mimetype_entry or (mimetype_entry.size_bytes or MAX_MIMETYPE_ENTRY_BYTES + 1) > MAX_MIMETYPE_ENTRY_BYTES then return callback(nil, nil, "it has no entry “mimetype”") end
			operation_sequence.set_current_operation(mimetype_entry.read(function(mimetype_result)
				if mimetype_result.discriminator ~= "done" then return callback(nil, nil, results.error_message_from_result(mimetype_result)) end
				local format = flattened.find_format_by_mimetype(mimetype_result.value)
				if not format then return callback(nil, nil, "its format isn't supported") end
				callback(format, archive, nil)
			end))
		end))
	end

	-- Calls callback(content), or callback(nil, error_message). max_byte_count: Limit for the size that the archive declares. Reading fails
	-- if the entry is larger than declared.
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
		--: is(file, file_system.OpenFile); is(requested_size, Optional(Size)); is(callback, Function({ Optional(String), Optional(String), Optional(Taken) }, {}))
		--: returns()
		local operation_sequence = results.create_operation_sequence()
		open_archive(operation_sequence, file_from_opened_file(file), function(format, archive, error_message)
			if not format or not archive then return callback(nil, error_message, nil) end
			local full_image_entry, preview_entry = format.full_image_path and archive.file_by_path[format.full_image_path] or nil, format.preview_image_path and archive.file_by_path[format.preview_image_path] or nil
			local function extract_full_image()
				--: returns()
				if not full_image_entry then return callback(nil, "it has no flattened image", nil) end
				read_entry(operation_sequence, full_image_entry, files.MAX_BYTES_AT_ONCE, function(bytes, read_error) callback(bytes, read_error, {}) end)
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
				-- The first bytes of the full image have its size. Nothing else of it is decompressed.
				operation_sequence.set_current_operation(full_image_entry.read_part({ from_byte = 0, byte_count = PNG_HEADER_BYTES }, function(header_result)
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
				local entry = archive.file_by_path[path]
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
			read_part = function(range, read_callback) return results.deliver_later(dependencies, read_callback, results.success(bytes:sub(range.from_byte + 1, range.from_byte + range.byte_count))) end } --: is(file, files.File)
		return read_facts(file, callback)
	end } --: is(reader, FlattenedImageReader)
	return reader
end

return M
