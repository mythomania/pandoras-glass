-- 7z and RAR archives as container formats, also in self-extracting programs. libarchive reads them. They can't be changed.
--
-- Files that libarchive can't unpack are listed, but reading them fails: encrypted files, RAR archives in several parts, and some rare
-- compression methods.
local archives = require("files.archive")
local libarchive_entry_streams = require("files.libarchive_entry_streams")
local container_formats = require("files.container_formats")
local files = require("files.file")
local libarchives = require("files.libarchive")
local results = require("results")
local decompressed_random_access = require("files.decompressed_random_access")

--: LibarchiveFormatName = OneOf("7z", "RAR")
--: LibarchiveFormatOptions = { event_loop = results.EventLoop, libarchive = libarchives.Libarchive }
-- entry_index: The position in the archive.
-- unpacked_bytes_before_item: The size of all files before it. These archives compress many files as one, and don't say how many, so this
--   is the most that has to be unpacked first.
-- content_item: For a hard link, the item with its content.
--: ListedEntry = { entry_index = Number, unpacked_bytes_before_item = Number, content_item = Optional(archives.ArchiveItem), is_encrypted = Boolean }

-- From 7zFormat.txt of the LZMA SDK, and the specification of RAR. RAR 4 and 5 differ in the byte that follows.
local SIGNATURE_BY_FORMAT, LIBARCHIVE_FORMATS = { ["7z"] = "7z\188\175\39\28", RAR = "Rar!\26\7" }, { ["7z"] = { "7zip" }, RAR = { "rar", "rar5" } }
--: is(SIGNATURE_BY_FORMAT, Map(String, String)); is(LIBARCHIVE_FORMATS, Map(String, List(String)))
-- How far an archive is searched for in a program. The unpacking code in front of it has some hundred kilobytes.
local MAX_PROGRAM_BYTES = 2 ^ 21

-- Returns the part of the file that begins at from_byte, as a file.
local function create_file_tail(file, from_byte, size_bytes)
	--: is(file, files.File)
	--: is(from_byte, Number)
	--: is(size_bytes, Number)
	--: returns(files.File)
	local tail = { is_same_as = function() return false end, size_bytes = size_bytes - from_byte, unpacked_bytes_before_start = file.unpacked_bytes_before_start and file.unpacked_bytes_before_start + from_byte, data_losses_on_change = {}, read = function() error("it's set below") end, read_part = function(range, callback)
		return file.read_part({ from_byte = from_byte + range.from_byte, byte_count = math.max(0, math.min(range.byte_count, size_bytes - from_byte - range.from_byte)) }, callback)
	end } --: is(tail, files.File)
	tail.read = function(callback) return files.read_whole_file(tail, callback) end
	return tail
end

return function(options, format_name)
	--: is(options, LibarchiveFormatOptions)
	--: is(format_name, LibarchiveFormatName)
	--: returns(container_formats.ContainerFormat)
	local event_loop, signature = options.event_loop, SIGNATURE_BY_FORMAT[format_name] or ""
	local open_stream_by_item = weak_map() --: is(open_stream_by_item, Map(archives.ArchiveItem, Function({ Number }, { decompressed_random_access.ChunkStream })))
	local listed_entry_by_item = weak_map() --: is(listed_entry_by_item, Map(archives.ArchiveItem, ListedEntry))

	-- Passes the offset of the archive to continuation, or nil if there is none.
	local function find_archive_start(operation_sequence, file, fail, continuation)
		--: is(operation_sequence, results.OperationSequence)
		--: is(file, files.File)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(continuation, Function({ Optional(Number) }, {}))
		--: returns()
		operation_sequence.set_current_operation(file.read_part({ from_byte = 0, byte_count = 8 }, function(header_result)
			if header_result.discriminator ~= "done" then return fail(header_result) end
			if header_result.value:sub(1, #signature) == signature then return continuation(0) end
			if header_result.value:sub(1, 2) ~= "MZ" and header_result.value:sub(1, 4) ~= "\127ELF" then return continuation(nil) end
			operation_sequence.set_current_operation(file.read_part({ from_byte = 0, byte_count = MAX_PROGRAM_BYTES }, function(program_result)
				if program_result.discriminator ~= "done" then return fail(program_result) end
				local signature_position = program_result.value:find(signature, 1, true)
				continuation(signature_position and signature_position - 1)
			end))
		end))
	end

	local function list_items(operation_sequence, file, fail, continuation)
		--: is(operation_sequence, results.OperationSequence)
		--: is(file, files.File)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(continuation, Function({ archives.ArchiveListing }, {}))
		--: returns()
		find_archive_start(operation_sequence, file, fail, function(from_byte)
			if not from_byte then return fail(results.failed("it isn't a " .. format_name .. " archive")) end
			operation_sequence.set_current_operation(files.find_file_size(file, function(size_result)
				if size_result.discriminator ~= "done" then return fail(size_result) end
				local tail = create_file_tail(file, from_byte, size_result.value)
				local function open_archive()
					--: returns(libarchives.SequentialArchive)
					return options.libarchive.open_sequential_archive(tail, tail.size_bytes, LIBARCHIVE_FORMATS[format_name] or {}, {})
				end
				local archive, open_stream, unpacked_byte_count, item_by_path = open_archive(), libarchive_entry_streams(event_loop, open_archive), 0, {}
				--: is(item_by_path, Map(String, archives.ArchiveItem))
				local listing = { items = {}, problems = {}, data_losses_on_archive_change = {} } --: is(listing, archives.ArchiveListing)
				local items = listing.items
				local function read_next_entry()
					--: returns()
					operation_sequence.set_current_operation(archive.read_next_entry(function(result)
						if result.discriminator ~= "done" then
							archive.close_archive()
							return fail(result)
						end
						local entry = result.value.entry
						if not entry then
							archive.close_archive()
							return continuation(listing)
						end
						local item = { path = entry.path, discriminator = entry.discriminator, size_bytes = entry.size_bytes, changed_at_unix_seconds = entry.changed_at_unix_seconds, is_program = nil, link_target = entry.link_target, file_id = nil } --: is(item, archives.ArchiveItem)
						local listed_entry = { entry_index = #items + 1, unpacked_bytes_before_item = unpacked_byte_count, content_item = nil, is_encrypted = entry.is_encrypted } --: is(listed_entry, ListedEntry)
						if item.discriminator == "file" then
							item.is_program, item.file_id = math.floor(entry.mode / 64) % 2 == 1, tostring(listed_entry.entry_index)
							unpacked_byte_count = unpacked_byte_count + (entry.size_bytes or 0)
							local other_item = entry.hard_link_path and item_by_path[entry.hard_link_path]
							if other_item then listed_entry.content_item, item.file_id, item.size_bytes = listed_entry_by_item[other_item] and listed_entry_by_item[other_item].content_item or other_item, other_item.file_id, other_item.size_bytes end
						elseif item.discriminator == "link" and not item.link_target then item.discriminator = "other" end
						items[#items + 1], listed_entry_by_item[item], open_stream_by_item[item] = item, listed_entry, open_stream
						item_by_path[entry.path] = item
						if #items > archives.MAX_ITEMS then
							archive.close_archive()
							return fail(results.failed("it contains too many files to list"))
						end
						read_next_entry()
					end))
				end
				read_next_entry()
			end))
		end)
	end

	local function open_item_content(file, item)
		--: is(file, files.File)
		--: is(item, archives.ArchiveItem)
		--: returns(archives.ArchiveItemContent)
		local entry = assert(listed_entry_by_item[item])
		local content_item = entry.content_item or item
		local content_entry, open_stream = listed_entry_by_item[content_item] or entry, assert(open_stream_by_item[content_item])
		if content_entry.is_encrypted then return { unpacked_bytes_before_item = content_entry.unpacked_bytes_before_item, read_part = function(_, callback) return results.deliver_later(event_loop, callback, results.failed("it's encrypted")) end } end
		return { unpacked_bytes_before_item = content_entry.unpacked_bytes_before_item + (file.unpacked_bytes_before_start or 0), read_part = decompressed_random_access.create_range_reader(event_loop, function() return open_stream(content_entry.entry_index) end, content_item.size_bytes) }
	end

	return archives.create_archive_format({ event_loop = event_loop, codec = { name = format_name, needs_size_in_advance = true, can_write_in_chunks = false, can_store_links = false, can_store_is_program = false, can_store_hard_links = false, encode_change = nil, list_items = list_items, open_item_content = open_item_content, is_recognized = function(file, callback)
		local operation_sequence = results.create_operation_sequence()
		find_archive_start(operation_sequence, file, callback, function(archive_offset) callback(results.success(archive_offset ~= nil)) end)
		return operation_sequence.operation
	end } })
end
