-- New archives of files and folders, written once from the first byte to the last, so that nothing has to hold all of one (docs/archives.md, "Compress…").
--
--   packing({ tools, libarchive }) -> Packing. tools: { now_ms, wake, now_unix_seconds(), memory: bind.memory }. libarchive: files.libarchive's, or nil where the system has none
--     formats(): what can be written here, in the order in which it's offered. What needs libarchive is only in it once the library has packed something, which is tried when this
--       is first asked, so the first answer is without it. id: such as "tar.gz"; ending: of the archive's name, with the dot; label: what people call it
--     writer(id) -> a Writer, or nil for a format that isn't in `formats`
--     write(writer, items, total_bytes, take, told) -> a Running with progress in bytes of content: everything in `items`, folders with all that is in them, then the end of the
--       archive. take(bytes, told): appends them to the archive. told: what couldn't be in it. After any result the writer is used up. Links are stored as links
--   Writer: each tells the bytes that follow in the archive, which can be "". One call at a time.
--     add(head, told): the next item. A file is followed by its content in calls of piece(text, told), as many bytes as the head says, and then end_file(told)
--     finish(told): what ends the archive. close(): abandons it
--
-- ZIP is as files.formats.zip writes it: "deflate", sizes behind the content, ZIP64 where it's needed. tar is POSIX ustar with pax headers (files.formats.tar_headers),
-- inside gzip of our own or what libarchive packs.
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

--: local Running = results.Operation
--: ArchiveWriterDependencies = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_unix_seconds = Function({}, { Number }), memory = memories.Memory }
--: extends(ArchiveWriterDependencies, results.EventLoop)
--: extends(ArchiveWriterDependencies, gzip_packer.GzipCompressorDependencies)
--: Options = { dependencies = ArchiveWriterDependencies, libarchive = Optional(libarchives.Libarchive) }
--: Format = { id = String, archive_extension = String, label = String }
-- size_bytes: of a file. leads_to: of a link. seconds: when it was last changed, or nil for now.
--: Head = { discriminator = OneOf("file", "folder", "link"), path = String, seconds = Optional(Number), size_bytes = Optional(Number), is_program = Optional(Boolean), leads_to = Optional(String) }
--: Writer = { add = Function({ Head, results.ResultCallback(String) }, { Running }), piece = Function({ String, results.ResultCallback(String) }, { Running }), end_file = Function({ results.ResultCallback(String) }, { Running }), finish = Function({ results.ResultCallback(String) }, { Running }), close = Function({}, {}) }
-- What a format makes of the items, before anything packs all of it. Each returns the bytes, or nil and why not.
--: Raw = { add = Function({ Head }, { Optional(String), Optional(String) }), piece = Function({ String }, { String }), end_file = Function({}, { String }), finish = Function({}, { String }) }
--: Item = { path = String, entry = folders.Entry }
--: Packing = { formats = Function({}, { List(Format) }), writer = Function({ String }, { Optional(Writer) }), write = Function({ Writer, List(Item), Optional(Number), Function({ String, results.ResultCallback(results.NoValue) }, { Running }), results.ResultCallback(List(results.DataLoss)) }, { Running }) }

return function(o)
	--: is(o, Options)
	local tools, libarchive = o.dependencies, o.libarchive
	local deflate, crc32 = create_deflate(tools.memory), create_inflate(tools.memory).crc32

	local function tar()
		--: returns(Raw)
		local size = 0
		local out = { add = function(head)
			local seconds = math.floor(head.seconds or tools.now_unix_seconds())
			if head.discriminator == "folder" then return tar_headers.write_head(tar_headers.new_header(tar_headers.FOLDER, 493, 0, seconds), {}, head.path .. "/", nil), nil end
			if head.discriminator == "link" then return tar_headers.write_head(tar_headers.new_header(tar_headers.LINK, 511, 0, seconds), {}, head.path, head.leads_to or ""), nil end
			local bytes = head.size_bytes
			if not bytes then return nil, "the size of “" .. head.path .. "” isn't known" end
			size = bytes
			local records = {} --: is(records, Map(String, String))
			if bytes > tar_headers.LARGEST then records.size = ("%.0f"):format(bytes) end
			return tar_headers.write_head(tar_headers.new_header(tar_headers.FILE, head.is_program and 493 or 420, bytes, seconds), records, head.path, nil), nil
		end, piece = function(text) return text end, end_file = function() return tar_headers.padding(size) end,
			-- Two empty blocks end it.
			finish = function() return ("\0"):rep(2 * tar_headers.BLOCK) end } --: is(out, Raw)
		return out
	end

	local function zip()
		--: returns(Raw)
		-- at: how many bytes of the archive there are; all of them come from here.
		local at, count, listed = 0, 0, {} --: is(listed, List(String))
		local entry, from, is_long = nil, 0, false --: is(entry, Optional(zip_parts.Entry))
		local two, four, eight = zip_parts.two, zip_parts.four, zip_parts.eight
		local function put(text)
			--: is(text, String)
			--: returns(String)
			at = at + #text
			return text
		end
		local out = { add = function(head)
			local is_folder = head.discriminator == "folder"
			local path = is_folder and head.path .. "/" or head.path
			if #path > zip_parts.ALL_ONES_16 then return nil, "the name “" .. head.path .. "” is too long for a ZIP archive" end
			local seconds = math.floor(head.seconds or tools.now_unix_seconds())
			local when, extra = zip_parts.written_time(seconds), "UT" .. two(5) .. "\1" .. four(seconds % 2 ^ 32)
			local mode = is_folder and zip_parts.FOLDER + 493 or head.discriminator == "link" and zip_parts.LINK + 511 or zip_parts.FILE + (head.is_program and 493 or 420)
			-- 4.4.15: the lower half of the outer attributes is for MS-DOS, where 16 says that it's a folder
			local outer = mode * 65536 + (is_folder and 16 or 0)
			local flags = zip_parts.utf8_flag(path)
			from = at
			if head.discriminator ~= "file" then
				-- As it is: a folder has nothing, and a link has where it leads.
				local content = head.discriminator == "link" and head.leads_to or ""
				local stored = { path = path, version_made_by = zip_parts.UNIX, version_needed_to_extract = zip_parts.PLAIN, flags = flags, method = zip_parts.STORED, last_mod_time_and_date = when, crc = crc32(0, content) % 2 ^ 32, packed_bytes = #content, size = #content, extra_field = extra, comment = "", internal_file_attributes = 0, outer = outer, local_header_offset = 0, next_at = 0 } --: is(stored, zip_parts.Entry)
				count = count + 1
				listed[#listed + 1] = zip_parts.encode_central_directory_header(stored, path, from)
				return put(zip_parts.ENTRY .. two(zip_parts.PLAIN) .. two(flags) .. two(zip_parts.STORED) .. when .. four(stored.crc) .. four(#content) .. four(#content) .. two(#path) .. two(#extra) .. path .. extra .. content), nil
			end
			-- Its sizes are only known at the end, and are behind it (4.3.9). They have 8 bytes if the head has the field for them.
			is_long = (head.size_bytes or zip_parts.ALL_ONES) > zip_parts.ROOM_64
			local long = is_long and "\1\0" .. two(16) .. ("\0"):rep(16) or ""
			local ones = is_long and four(zip_parts.ALL_ONES) or four(0)
			local new = { path = path, version_made_by = zip_parts.UNIX, version_needed_to_extract = is_long and zip_parts.NEEDS_64 or zip_parts.PLAIN, flags = zip_parts.HAS_SIZES_AFTER + flags, method = zip_parts.DEFLATED, last_mod_time_and_date = when, crc = 0, packed_bytes = 0, size = 0, extra_field = extra, comment = "", internal_file_attributes = 0, outer = outer, local_header_offset = 0, next_at = 0 } --: is(new, zip_parts.Entry)
			entry = new
			return put(zip_parts.ENTRY .. two(new.version_needed_to_extract) .. two(new.flags) .. two(zip_parts.DEFLATED) .. when .. four(0) .. ones .. ones .. two(#path) .. two(#long + #extra) .. path .. long .. extra), nil
		end, piece = function(text)
			local now = assert(entry)
			local packed = deflate.deflate_chunk(text, false)
			now.crc, now.size, now.packed_bytes = crc32(now.crc, text) % 2 ^ 32, now.size + #text, now.packed_bytes + #packed
			return put(packed)
		end, end_file = function()
			local now = assert(entry)
			local last = deflate.deflate_chunk("", true)
			now.packed_bytes = now.packed_bytes + #last
			count = count + 1
			listed[#listed + 1] = zip_parts.encode_central_directory_header(now, now.path, from)
			return put(last .. zip_parts.AFTER .. four(now.crc) .. (is_long and eight(now.packed_bytes) .. eight(now.size) or four(now.packed_bytes) .. four(now.size)))
		end, finish = function() return zip_parts.encode_central_directory_end(count, table.concat(listed), at, two(0)) end } --: is(out, Raw)
		return out
	end

	-- is_slow: what the format does with content takes long enough that other tasks run in between. packer: what all of it goes through, or nil.
	local function writer_of(raw, is_slow, packer)
		--: is(raw, Raw); is(is_slow, Boolean); is(packer, Optional(single_file_compression.Compressor))
		--: returns(Writer)
		local function through(text, callback)
			--: is(text, Optional(String)); is(callback, results.ResultCallback(String))
			--: returns(Running)
			if not text or not packer or text == "" then return results.deliver_later(tools, callback, results.success(text or "")) end
			return packer.compress_chunk(text, callback)
		end
		local writer = { add = function(head, callback)
			local text, error_message = raw.add(head)
			if not text then return results.deliver_later(tools, callback, results.failed(error_message or "")) end
			return through(text, callback)
		end, piece = function(text, callback)
			if not is_slow then return through(raw.piece(text), callback) end
			local operation_sequence, made = results.create_operation_sequence(), {} --: is(made, List(String))
			tools.schedule(function()
				decompressed_random_access.process_in_steps(tools, operation_sequence, text, function(slice)
					made[#made + 1] = raw.piece(slice)
					return nil
				end, function()
					if operation_sequence.is_canceled() then return callback({ discriminator = "stopped" }) end
					operation_sequence.set_current_operation(through(table.concat(made), callback))
				end)
			end, tools.now_ms())
			return operation_sequence.operation
		end, end_file = function(callback) return through(raw.end_file(), callback) end, finish = function(callback)
			if not packer then return results.deliver_later(tools, callback, results.success(raw.finish())) end
			local operation_sequence = results.create_operation_sequence()
			operation_sequence.set_current_operation(packer.compress_chunk(raw.finish(), function(last)
				if last.discriminator ~= "done" then return callback(last) end
				operation_sequence.set_current_operation(packer.finish_compression(function(ended)
					if ended.discriminator ~= "done" then return callback(ended) end
					callback(results.success(last.value .. ended.value))
				end))
			end))
			return operation_sequence.operation
		end, close = function() if packer then packer.cancel_compression() end end } --: is(writer, Writer)
		return writer
	end

	local own_formats = { { id = "zip", archive_extension = ".zip", label = "ZIP" }, { id = "tar.gz", archive_extension = ".tar.gz", label = "tar.gz" } } --: is(own_formats, List(Format))
	-- Whether libarchive was asked, and whether it packed: the system can have the library's name without anything that loads.
	local is_asked, is_loaded = false, false
	local function formats()
		--: returns(List(Format))
		if libarchive and not is_asked then
			is_asked = true
			local trial = libarchive.create_filter_compressor("zstd")
			trial.compress_chunk("trial", function(packed)
				trial.cancel_compression()
				if packed.discriminator ~= "done" or is_loaded then return end
				is_loaded = true
				own_formats[#own_formats + 1] = { id = "tar.zst", archive_extension = ".tar.zst", label = "tar.zst" }
			end)
		end
		return own_formats
	end

	local function writer(id)
		--: is(id, String)
		--: returns(Optional(Writer))
		if id == "zip" then return writer_of(zip(), true, nil) end
		if id == "tar.gz" then return writer_of(tar(), false, gzip_packer(tools, deflate.deflate_chunk, crc32, nil, nil)) end
		if id == "tar.zst" and libarchive and is_loaded then return writer_of(tar(), false, libarchive.create_filter_compressor("zstd")) end
		return nil
	end

	local function write(to, items, total, take, callback)
		--: is(to, Writer); is(items, List(Item)); is(total, Optional(Number))
		--: is(take, Function({ String, results.ResultCallback(results.NoValue) }, { Running })); is(callback, results.ResultCallback(List(results.DataLoss)))
		--: returns(Running)
		local steps, losses, before = results.create_operation_sequence_with_progress(), {}, 0 --: is(losses, List(results.DataLoss))
		-- The next one is the last.
		local waiting = {} --: is(waiting, List(Item))
		for i = #items, 1, -1 do waiting[#waiting + 1] = items[i] end
		local function fail(trouble)
			--: is(trouble, results.ErrorResult)
			--: returns()
			to.close()
			callback(trouble)
		end
		local function put(get, next_)
			--: is(get, Function({ results.ResultCallback(String) }, { Running })); is(next_, Function({}, {}))
			--: returns()
			steps.set_current_operation(get(function(got)
				if got.discriminator ~= "done" then return fail(got) end
				if got.value == "" then return next_() end
				steps.set_current_operation(take(got.value, function(taken)
					if taken.discriminator ~= "done" then return fail(taken) end
					next_()
				end))
			end))
		end
		local function go_on()
			--: returns()
			if steps.is_canceled() then return fail({ discriminator = "stopped" }) end
			local item = table.remove(waiting)
			if not item then return put(to.finish, function() callback(results.success(losses)) end) end
			local entry, path = item.entry, item.path
			if entry.discriminator == "folder" then
				return steps.set_current_operation(results.list_all_ignoring_data_losses(entry.list, function(result)
					--: is(result, results.Result(List(folders.Entry)))
					if result.discriminator ~= "done" then return fail(result) end
					local all = result.value
					table.sort(all, function(a, b) return a.name > b.name end)
					for _, one in ipairs(all) do waiting[#waiting + 1] = { path = path .. "/" .. one.name, entry = one } end
					put(function(got) return to.add({ discriminator = "folder", path = path, seconds = entry.changed_at_unix_seconds }, got) end, go_on)
				end))
			end
			if entry.discriminator == "link" then return put(function(got) return to.add({ discriminator = "link", path = path, leads_to = entry.link_target }, got) end, go_on) end
			if entry.discriminator ~= "file" then
				losses[#losses + 1] = { lost_item_description = "a special file", identifying_content = path, reason = "only files, folders and links can be in an archive" }
				return tools.schedule(go_on, tools.now_ms())
			end
			local file = entry.file
			put(function(got) return to.add({ discriminator = "file", path = path, seconds = file.changed_at_unix_seconds, size_bytes = file.size_bytes, is_program = file.is_program }, got) end, function()
				local read = 0
				local reading = files.read_in_chunks(file, files.COPY_CHUNK_BYTES, function(piece, taken)
					local operation_sequence = results.create_operation_sequence()
					operation_sequence.set_current_operation(to.piece(piece, function(got)
						if got.discriminator ~= "done" then return taken(got) end
						if got.value == "" then return taken(results.success_without_value) end
						operation_sequence.set_current_operation(take(got.value, taken))
					end))
					return operation_sequence.operation
				end, function(result)
					if result.discriminator ~= "done" then return fail(result) end
					before = before + read
					put(to.end_file, go_on)
				end)
				local follow = reading.subscribe_to_progress
				if follow then follow(function(progress)
					read = progress.completed_count
					steps.report_progress({ completed_count = before + read, total_count = total, unit = "bytes" })
				end) end
				steps.set_current_operation(reading)
			end)
		end
		tools.schedule(go_on, tools.now_ms())
		return steps.operation
	end

	local out = { formats = formats, writer = writer, write = write } --: is(out, Packing)
	return out
end
