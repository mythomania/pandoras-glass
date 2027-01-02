-- Writes new archives of files and folders in one pass, without holding a whole archive in memory (docs/archives.md).
local create_deflate = require("deflate")
local files = require("files.file")
local folders = require("folders.folder")
local gzip_packer = require("files.formats.gzip_packer")
local tar_headers = require("files.formats.tar_headers")
local create_inflate = require("inflate")
local libarchives = require("files.libarchive")
local memories = require("bind.memory")
local single_file_compression = require("files.single_file_compression")
local zip_parts = require("files.formats.zip_parts")
local results = require("results")
local decompressed_random_access = require("files.decompressed_random_access")

--: local Operation = results.Operation
--: ArchiveWriterDependencies = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_unix_seconds = Function({}, { Number }), memory = memories.Memory }
--: is_data_type(ArchiveWriterDependencies)
--: extends(ArchiveWriterDependencies, results.EventLoop)
--: extends(ArchiveWriterDependencies, gzip_packer.GzipCompressorDependencies)
--: ArchiveWriterOptions = { dependencies = ArchiveWriterDependencies, libarchive = Optional(libarchives.Libarchive) }
-- archive_extension: With the dot.
--: ArchiveFormat = { format_id = String, archive_extension = String, format_label = String }
-- changed_at_unix_seconds: nil for now.
-- size_bytes: Required for a file in a tar archive.
--: PackedItemHeader = { discriminator = OneOf("file", "folder", "link"), path = String, changed_at_unix_seconds = Optional(Number), size_bytes = Optional(Number), is_program = Optional(Boolean), link_target = Optional(String) }
-- Each function returns the bytes to append to the archive, which can be "". Only one call at a time.
-- start_item(header, callback): The content of a file follows in calls of write_content_chunk(), and then finish_file_item().
-- cancel_archive(): Releases what the writer uses.
--: ArchiveWriter = { start_item = Function({ PackedItemHeader, results.ResultCallback(String) }, { Operation }), write_content_chunk = Function({ String, results.ResultCallback(String) }, { Operation }), finish_file_item = Function({ results.ResultCallback(String) }, { Operation }), finish_archive = Function({ results.ResultCallback(String) }, { Operation }), cancel_archive = Function({}, {}) }
-- Encodes the archive before it is compressed as a whole.
-- encode_item_start(header): Returns nil and an error message if the format cannot store the item.
--: ArchiveEncoder = { encode_item_start = Function({ PackedItemHeader }, { Optional(String), Optional(String) }), encode_file_chunk = Function({ String }, { String }), encode_file_end = Function({}, { String }), encode_archive_end = Function({}, { String }) }
--: PackedItem = { path = String, entry = folders.Entry }
-- list_writable_formats(): Formats that need libarchive are missing until a trial has shown that it works. The first call starts the trial.
-- create_archive_writer(format_id): Returns nil for a format that is not in this list.
-- pack_items(archive_writer, items, total_byte_count, write_chunk, callback): Packs folders with everything in them, and links as links.
--   Returns what could not be stored. The writer cannot be used again.
--: ArchivePacker = { list_writable_formats = Function({}, { List(ArchiveFormat) }), create_archive_writer = Function({ String }, { Optional(ArchiveWriter) }), pack_items = Function({ ArchiveWriter, List(PackedItem), Optional(Number), Function({ String, results.ResultCallback(results.NoValue) }, { Operation }), results.ResultCallback(List(results.DataLoss)) }, { Operation }) }

return function(options)
	--: is(options, ArchiveWriterOptions)
	--: returns(ArchivePacker)
	local event_loop, libarchive = options.dependencies, options.libarchive
	local deflate, crc32 = create_deflate(event_loop.memory), create_inflate(event_loop.memory).crc32

	local function create_tar_encoder()
		--: returns(ArchiveEncoder)
		local content_byte_count = 0
		local encoder = { encode_item_start = function(header)
			local changed_at_unix_seconds = math.floor(header.changed_at_unix_seconds or event_loop.now_unix_seconds())
			if header.discriminator == "folder" then return tar_headers.encode_header(tar_headers.create_header(tar_headers.FOLDER_TYPE, 493, 0, changed_at_unix_seconds), {}, header.path .. "/", nil), nil end
			if header.discriminator == "link" then return tar_headers.encode_header(tar_headers.create_header(tar_headers.LINK_TYPE, 511, 0, changed_at_unix_seconds), {}, header.path, header.link_target or ""), nil end
			local size_bytes = header.size_bytes
			if not size_bytes then return nil, "the size of “" .. header.path .. "” isn't known" end
			content_byte_count = size_bytes
			local pax_records = {} --: is(pax_records, Map(String, String))
			if size_bytes > tar_headers.MAX_USTAR_SIZE then pax_records.size = ("%.0f"):format(size_bytes) end
			return tar_headers.encode_header(tar_headers.create_header(tar_headers.FILE_TYPE, header.is_program and 493 or 420, size_bytes, changed_at_unix_seconds), pax_records, header.path, nil), nil
		end, encode_file_chunk = function(chunk) return chunk end, encode_file_end = function() return tar_headers.create_padding(content_byte_count) end,
			encode_archive_end = function() return ("\0"):rep(2 * tar_headers.BLOCK_BYTES) end } --: is(encoder, ArchiveEncoder)
		return encoder
	end

	local function create_zip_encoder()
		--: returns(ArchiveEncoder)
		local archive_byte_count, entry_count, central_directory_headers = 0, 0, {} --: is(central_directory_headers, List(String))
		local entry, local_header_offset, is_zip64 = nil, 0, false --: is(entry, Optional(zip_parts.ZipEntry))
		local uint16_bytes_from_number, uint32_bytes_from_number, uint64_bytes_from_number = zip_parts.uint16_bytes_from_number, zip_parts.uint32_bytes_from_number, zip_parts.uint64_bytes_from_number
		local function add_bytes(bytes)
			--: is(bytes, String)
			--: returns(String)
			archive_byte_count = archive_byte_count + #bytes
			return bytes
		end
		local encoder = { encode_item_start = function(header)
			local is_folder = header.discriminator == "folder"
			local path = is_folder and header.path .. "/" or header.path
			if #path > zip_parts.MAX_UINT16 then return nil, "the name “" .. header.path .. "” is too long for a ZIP archive" end
			local changed_at_unix_seconds = math.floor(header.changed_at_unix_seconds or event_loop.now_unix_seconds())
			local dos_time, extra_field = zip_parts.dos_time_from_unix_seconds(changed_at_unix_seconds), "UT" .. uint16_bytes_from_number(5) .. "\1" .. uint32_bytes_from_number(changed_at_unix_seconds % 2 ^ 32)
			local unix_mode = is_folder and zip_parts.S_IFDIR + 493 or header.discriminator == "link" and zip_parts.S_IFLNK + 511 or zip_parts.S_IFREG + (header.is_program and 493 or 420)
			-- APPNOTE.TXT, 4.4.15: The lower 16 bits are MS-DOS attributes, where 16 is a folder.
			local external_file_attributes = unix_mode * 65536 + (is_folder and 16 or 0)
			local general_purpose_flags = zip_parts.utf8_flag_from_path(path)
			local_header_offset = archive_byte_count
			if header.discriminator ~= "file" then
				-- The content of a link is its target.
				local content = header.discriminator == "link" and header.link_target or ""
				local stored_entry = { path = path, version_made_by = zip_parts.VERSION_MADE_BY_UNIX, version_needed_to_extract = zip_parts.VERSION_NEEDED, general_purpose_flags = general_purpose_flags, compression_method = zip_parts.STORED, last_mod_time_and_date = dos_time, crc = crc32(0, content) % 2 ^ 32, compressed_size = #content, uncompressed_size = #content, extra_field = extra_field, comment = "", internal_file_attributes = 0, external_file_attributes = external_file_attributes, local_header_offset = 0, next_entry_offset = 0 } --: is(stored_entry, zip_parts.ZipEntry)
				entry_count = entry_count + 1
				central_directory_headers[#central_directory_headers + 1] = zip_parts.encode_central_directory_header(stored_entry, path, local_header_offset)
				return add_bytes(zip_parts.LOCAL_FILE_HEADER_SIGNATURE .. uint16_bytes_from_number(zip_parts.VERSION_NEEDED) .. uint16_bytes_from_number(general_purpose_flags) .. uint16_bytes_from_number(zip_parts.STORED) .. dos_time .. uint32_bytes_from_number(stored_entry.crc) .. uint32_bytes_from_number(#content) .. uint32_bytes_from_number(#content) .. uint16_bytes_from_number(#path) .. uint16_bytes_from_number(#extra_field) .. path .. extra_field .. content), nil
			end
			-- The sizes follow the content in a data descriptor (4.3.9). They have 8 bytes if the header has a ZIP64 field.
			is_zip64 = (header.size_bytes or zip_parts.MAX_UINT32) > zip_parts.ZIP64_SIZE_THRESHOLD
			local zip64_field = is_zip64 and "\1\0" .. uint16_bytes_from_number(16) .. ("\0"):rep(16) or ""
			local size_placeholder = is_zip64 and uint32_bytes_from_number(zip_parts.MAX_UINT32) or uint32_bytes_from_number(0)
			local new_entry = { path = path, version_made_by = zip_parts.VERSION_MADE_BY_UNIX, version_needed_to_extract = is_zip64 and zip_parts.VERSION_NEEDED_FOR_ZIP64 or zip_parts.VERSION_NEEDED, general_purpose_flags = zip_parts.HAS_DATA_DESCRIPTOR + general_purpose_flags, compression_method = zip_parts.DEFLATED, last_mod_time_and_date = dos_time, crc = 0, compressed_size = 0, uncompressed_size = 0, extra_field = extra_field, comment = "", internal_file_attributes = 0, external_file_attributes = external_file_attributes, local_header_offset = 0, next_entry_offset = 0 } --: is(new_entry, zip_parts.ZipEntry)
			entry = new_entry
			return add_bytes(zip_parts.LOCAL_FILE_HEADER_SIGNATURE .. uint16_bytes_from_number(new_entry.version_needed_to_extract) .. uint16_bytes_from_number(new_entry.general_purpose_flags) .. uint16_bytes_from_number(zip_parts.DEFLATED) .. dos_time .. uint32_bytes_from_number(0) .. size_placeholder .. size_placeholder .. uint16_bytes_from_number(#path) .. uint16_bytes_from_number(#zip64_field + #extra_field) .. path .. zip64_field .. extra_field), nil
		end, encode_file_chunk = function(chunk)
			local current_entry = assert(entry)
			local compressed_chunk = deflate.deflate_chunk(chunk, false)
			current_entry.crc, current_entry.uncompressed_size, current_entry.compressed_size = crc32(current_entry.crc, chunk) % 2 ^ 32, current_entry.uncompressed_size + #chunk, current_entry.compressed_size + #compressed_chunk
			return add_bytes(compressed_chunk)
		end, encode_file_end = function()
			local current_entry = assert(entry)
			local last_chunk = deflate.deflate_chunk("", true)
			current_entry.compressed_size = current_entry.compressed_size + #last_chunk
			entry_count = entry_count + 1
			central_directory_headers[#central_directory_headers + 1] = zip_parts.encode_central_directory_header(current_entry, current_entry.path, local_header_offset)
			return add_bytes(last_chunk .. zip_parts.DATA_DESCRIPTOR_SIGNATURE .. uint32_bytes_from_number(current_entry.crc) .. (is_zip64 and uint64_bytes_from_number(current_entry.compressed_size) .. uint64_bytes_from_number(current_entry.uncompressed_size) or uint32_bytes_from_number(current_entry.compressed_size) .. uint32_bytes_from_number(current_entry.uncompressed_size)))
		end, encode_archive_end = function() return zip_parts.encode_central_directory_end(entry_count, table.concat(central_directory_headers), archive_byte_count, uint16_bytes_from_number(0)) end } --: is(encoder, ArchiveEncoder)
		return encoder
	end

	-- is_encoding_slow: Whether other tasks have to run while content is encoded. compressor: Compresses the whole archive. nil if the
	--   format does not need it.
	local function create_writer_from_encoder(encoder, is_encoding_slow, compressor)
		--: is(encoder, ArchiveEncoder); is(is_encoding_slow, Boolean); is(compressor, Optional(single_file_compression.Compressor))
		--: returns(ArchiveWriter)
		local function compress_bytes(bytes, callback)
			--: is(bytes, Optional(String)); is(callback, results.ResultCallback(String))
			--: returns(Operation)
			if not bytes or not compressor or bytes == "" then return results.deliver_later(event_loop, callback, results.success(bytes or "")) end
			return compressor.compress_chunk(bytes, callback)
		end
		local archive_writer = { start_item = function(header, callback)
			local bytes, error_message = encoder.encode_item_start(header)
			if not bytes then return results.deliver_later(event_loop, callback, results.failed(error_message or "")) end
			return compress_bytes(bytes, callback)
		end, write_content_chunk = function(chunk, callback)
			if not is_encoding_slow then return compress_bytes(encoder.encode_file_chunk(chunk), callback) end
			local operation_sequence, encoded_chunks = results.create_operation_sequence(), {} --: is(encoded_chunks, List(String))
			event_loop.schedule(function()
				decompressed_random_access.process_in_steps(event_loop, operation_sequence, chunk, function(slice)
					encoded_chunks[#encoded_chunks + 1] = encoder.encode_file_chunk(slice)
					return nil
				end, function()
					if operation_sequence.is_canceled() then return callback({ discriminator = "stopped" }) end
					operation_sequence.set_current_operation(compress_bytes(table.concat(encoded_chunks), callback))
				end)
			end, event_loop.now_ms())
			return operation_sequence.operation
		end, finish_file_item = function(callback) return compress_bytes(encoder.encode_file_end(), callback) end, finish_archive = function(callback)
			if not compressor then return results.deliver_later(event_loop, callback, results.success(encoder.encode_archive_end())) end
			local operation_sequence = results.create_operation_sequence()
			operation_sequence.set_current_operation(compressor.compress_chunk(encoder.encode_archive_end(), function(last_result)
				if last_result.discriminator ~= "done" then return callback(last_result) end
				operation_sequence.set_current_operation(compressor.finish_compression(function(finish_result)
					if finish_result.discriminator ~= "done" then return callback(finish_result) end
					callback(results.success(last_result.value .. finish_result.value))
				end))
			end))
			return operation_sequence.operation
		end, cancel_archive = function() if compressor then compressor.cancel_compression() end end } --: is(archive_writer, ArchiveWriter)
		return archive_writer
	end

	local writable_formats = { { format_id = "zip", archive_extension = ".zip", format_label = "ZIP" }, { format_id = "tar.gz", archive_extension = ".tar.gz", format_label = "tar.gz" } } --: is(writable_formats, List(ArchiveFormat))
	-- The library can be found and still fail to load, so only a trial shows whether it works.
	local is_trial_started, is_libarchive_usable = false, false
	local function list_writable_formats()
		--: returns(List(ArchiveFormat))
		if libarchive and not is_trial_started then
			is_trial_started = true
			local trial_compressor = libarchive.create_filter_compressor("zstd")
			trial_compressor.compress_chunk("trial", function(compression_result)
				trial_compressor.cancel_compression()
				if compression_result.discriminator ~= "done" or is_libarchive_usable then return end
				is_libarchive_usable = true
				writable_formats[#writable_formats + 1] = { format_id = "tar.zst", archive_extension = ".tar.zst", format_label = "tar.zst" }
			end)
		end
		return writable_formats
	end

	local function create_archive_writer(format_id)
		--: is(format_id, String)
		--: returns(Optional(ArchiveWriter))
		if format_id == "zip" then return create_writer_from_encoder(create_zip_encoder(), true, nil) end
		if format_id == "tar.gz" then return create_writer_from_encoder(create_tar_encoder(), false, gzip_packer(event_loop, deflate.deflate_chunk, crc32, nil, nil)) end
		if format_id == "tar.zst" and libarchive and is_libarchive_usable then return create_writer_from_encoder(create_tar_encoder(), false, libarchive.create_filter_compressor("zstd")) end
		return nil
	end

	local function pack_items(archive_writer, items, total_byte_count, write_chunk, callback)
		--: is(archive_writer, ArchiveWriter); is(items, List(PackedItem)); is(total_byte_count, Optional(Number))
		--: is(write_chunk, Function({ String, results.ResultCallback(results.NoValue) }, { Operation })); is(callback, results.ResultCallback(List(results.DataLoss)))
		--: returns(Operation)
		local packing_sequence, data_losses, finished_byte_count = results.create_operation_sequence_with_progress(), {}, 0 --: is(data_losses, List(results.DataLoss))
		-- In reverse order.
		local remaining_items = {} --: is(remaining_items, List(PackedItem))
		for i = #items, 1, -1 do remaining_items[#remaining_items + 1] = items[i] end
		local function finish_with_error(error_result)
			--: is(error_result, results.ErrorResult)
			--: returns()
			archive_writer.cancel_archive()
			callback(error_result)
		end
		local function write_encoded(encode, continuation)
			--: is(encode, Function({ results.ResultCallback(String) }, { Operation })); is(continuation, Function({}, {}))
			--: returns()
			packing_sequence.set_current_operation(encode(function(encoded_result)
				if encoded_result.discriminator ~= "done" then return finish_with_error(encoded_result) end
				if encoded_result.value == "" then return continuation() end
				packing_sequence.set_current_operation(write_chunk(encoded_result.value, function(write_result)
					if write_result.discriminator ~= "done" then return finish_with_error(write_result) end
					continuation()
				end))
			end))
		end
		local function pack_next_item()
			--: returns()
			if packing_sequence.is_canceled() then return finish_with_error({ discriminator = "stopped" }) end
			local item = table.remove(remaining_items)
			if not item then return write_encoded(archive_writer.finish_archive, function() callback(results.success(data_losses)) end) end
			local entry, path = item.entry, item.path
			if entry.discriminator == "folder" then
				return packing_sequence.set_current_operation(results.list_all_ignoring_data_losses(entry.list, function(result)
					--: is(result, results.Result(List(folders.Entry)))
					if result.discriminator ~= "done" then return finish_with_error(result) end
					local entries = result.value
					table.sort(entries, function(a, b) return a.name > b.name end)
					for _, child_entry in ipairs(entries) do remaining_items[#remaining_items + 1] = { path = path .. "/" .. child_entry.name, entry = child_entry } end
					write_encoded(function(encode_callback) return archive_writer.start_item({ discriminator = "folder", path = path, changed_at_unix_seconds = entry.changed_at_unix_seconds }, encode_callback) end, pack_next_item)
				end))
			end
			if entry.discriminator == "link" then return write_encoded(function(encode_callback) return archive_writer.start_item({ discriminator = "link", path = path, link_target = entry.link_target }, encode_callback) end, pack_next_item) end
			if entry.discriminator ~= "file" then
				data_losses[#data_losses + 1] = { lost_item_description = "a special file", identifying_content = path, reason = "only files, folders and links can be in an archive" }
				return event_loop.schedule(pack_next_item, event_loop.now_ms())
			end
			local file = entry.file
			write_encoded(function(encode_callback) return archive_writer.start_item({ discriminator = "file", path = path, changed_at_unix_seconds = file.changed_at_unix_seconds, size_bytes = file.size_bytes, is_program = file.is_program }, encode_callback) end, function()
				local read_byte_count = 0
				local read_operation = files.read_in_chunks(file, files.COPY_CHUNK_BYTES, function(chunk, chunk_callback)
					local operation_sequence = results.create_operation_sequence()
					operation_sequence.set_current_operation(archive_writer.write_content_chunk(chunk, function(encoded_result)
						if encoded_result.discriminator ~= "done" then return chunk_callback(encoded_result) end
						if encoded_result.value == "" then return chunk_callback(results.success_without_value) end
						operation_sequence.set_current_operation(write_chunk(encoded_result.value, chunk_callback))
					end))
					return operation_sequence.operation
				end, function(result)
					if result.discriminator ~= "done" then return finish_with_error(result) end
					finished_byte_count = finished_byte_count + read_byte_count
					write_encoded(archive_writer.finish_file_item, pack_next_item)
				end)
				local subscribe_to_progress = read_operation.subscribe_to_progress
				if subscribe_to_progress then subscribe_to_progress(function(progress)
					read_byte_count = progress.completed_count
					packing_sequence.report_progress({ completed_count = finished_byte_count + read_byte_count, total_count = total_byte_count, unit = "bytes" })
				end) end
				packing_sequence.set_current_operation(read_operation)
			end)
		end
		event_loop.schedule(pack_next_item, event_loop.now_ms())
		return packing_sequence.operation
	end

	local archive_packer = { list_writable_formats = list_writable_formats, create_archive_writer = create_archive_writer, pack_items = pack_items } --: is(archive_packer, ArchivePacker)
	return archive_packer
end
