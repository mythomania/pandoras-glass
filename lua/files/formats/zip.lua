-- ZIP archives (APPNOTE.TXT 6.3.10 of PKWARE), so also jar, docx, epub and what else is one: a Format of lua/files/container_formats.lua.
--
--   zip(tools) -> the Format. tools: { now_ms, wake, now_unix_seconds(), memory: bind.memory }. An empty file is an archive with nothing in it
--
-- What nothing here can do: read content that is encrypted or compressed with another method than "deflate". Such entries are there, and are renamed and kept as they are.
-- When something was changed is known if the archive says it in UTC, as Info-ZIP does; else it has a time without a time zone.
-- Entries that overlap have no honest reason, and are how a small archive unpacks to a huge one, so such an archive fails.
-- What was signed is only known by the names of the signatures: META-INF of a jar, and those of Office's documents. An APK's is behind the last entry.
local archives = require("files.archive")
local create_deflate = require("deflate")
local files = require("files.file")
local create_inflate = require("inflate")
local memories = require("bind.memory")
local zip_parts = require("files.formats.zip_parts")
local results = require("results")
local decompressed_random_access = require("files.decompressed_random_access")

--: ZipFormatDependencies = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_unix_seconds = Function({}, { Number }), memory = memories.Memory }
--: extends(ZipFormatDependencies, decompressed_random_access.InflateDependencies)
--: extends(ZipFormatDependencies, results.EventLoop)
--: local Running = results.Operation
--: local Entry = zip_parts.Entry
-- first_at: where the first entry begins, as something can be before it, such as the program that unpacks it. comment: with its length
--: Directory = { entries = List(Entry), first_at = Number, comment = String }

local ENTRY, LISTED, END, AFTER = zip_parts.ENTRY, zip_parts.LISTED, zip_parts.END, zip_parts.AFTER
local END_64, PLACE_64 = zip_parts.END_64, zip_parts.PLACE_64
local END_BYTES, LISTED_BYTES, ENTRY_BYTES, END_64_BYTES, PLACE_64_BYTES = 22, 46, 30, zip_parts.END_64_BYTES, 20
local LONGEST_COMMENT, ALL_ONES_16, ALL_ONES = 65535, zip_parts.ALL_ONES_16, zip_parts.ALL_ONES
local STORED, DEFLATED = zip_parts.STORED, zip_parts.DEFLATED
local IS_ENCRYPTED, HAS_SIZES_AFTER, IS_UTF8 = 1, zip_parts.HAS_SIZES_AFTER, zip_parts.IS_UTF8
local UNIX = zip_parts.UNIX
local PLAIN, NEEDS_64 = zip_parts.PLAIN, zip_parts.NEEDS_64
local KINDS, FOLDER, FILE, LINK = 0x10000, zip_parts.FOLDER, zip_parts.FILE, zip_parts.LINK
-- More than that isn't where a link leads.
local LONGEST_LINK = 65536
local ROOM_64 = zip_parts.ROOM_64
local two, four, eight, written_time, utf8_flag = zip_parts.two, zip_parts.four, zip_parts.eight, zip_parts.written_time, zip_parts.utf8_flag

local function number(text, at, count)
	--: is(text, String)
	--: is(at, Number)
	--: is(count, Number)
	--: returns(Number)
	local value = 0
	for i = at + count - 1, at, -1 do value = value * 256 + (text:byte(i) or 0) end
	return value
end
local function mode_of(entry)
	--: is(entry, Entry)
	--: returns(Number)
	return math.floor(entry.version_made_by / 256) == 3 and math.floor(entry.outer / 65536) or 0
end
local function kind_of(entry)
	--: is(entry, Entry)
	--: returns(Number)
	local mode = mode_of(entry)
	return mode - mode % 0x1000
end
-- 4.5 and extrafld.txt of Info-ZIP, "UT": the first bit says that there is a time. 4.5.5, NTFS (0x000a): after 4 reserved bytes, the attribute 1 with 24 bytes begins with the time in
-- steps of 100 ns since 1601. The time of 4.4.6 isn't taken, because it's in the time zone of whoever packed it, which the archive doesn't say.
local function changed_at(extra)
	--: is(extra, String)
	--: returns(Optional(Number))
	local position = 1
	while position + 4 <= #extra do
		local size = number(extra, position + 2, 2)
		if extra:sub(position, position + 1) == "UT" and size >= 5 and number(extra, position + 4, 1) % 2 == 1 then return number(extra, position + 5, 4) end
		if number(extra, position, 2) == 10 and size >= 16 and number(extra, position + 8, 2) == 1 and number(extra, position + 10, 2) >= 8 then return number(extra, position + 12, 8) / 1e7 - 11644473600 end
		position = position + 4 + size
	end
	return nil
end
-- The extra field without the one for ZIP64 (4.5.3), and that one.
local function without_64(extra)
	--: is(extra, String)
	--: returns(String, Optional(String))
	local position, kept, found = 1, {}, nil
	--: is(kept, List(String)); is(found, Optional(String))
	while position + 4 <= #extra + 1 do
		local size = number(extra, position + 2, 2)
		if extra:sub(position, position + 1) == "\1\0" then found = extra:sub(position + 4, position + 3 + size) else kept[#kept + 1] = extra:sub(position, position + 3 + size) end
		position = position + 4 + size
	end
	kept[#kept + 1] = extra:sub(position)
	return table.concat(kept), found
end

local function read_entries(list, count, shift, listed_at)
	--: is(list, String)
	--: is(count, Number)
	--: is(shift, Number)
	--: is(listed_at, Number)
	--: returns(Optional(Directory), Optional(String))
	local entries, own = {}, 1
	--: is(entries, List(Entry))
	for i = 1, count do
		local names, extras, comments = number(list, own + 28, 2), number(list, own + 30, 2), number(list, own + 32, 2)
		local extra_at = own + LISTED_BYTES + names
		local after = extra_at + extras + comments
		if list:sub(own, own + 3) ~= LISTED or after > #list + 1 then return nil, "its central directory is truncated" end
		local extra, long = without_64(list:sub(extra_at, extra_at + extras - 1))
		local packed_bytes, size, at = number(list, own + 20, 4), number(list, own + 24, 4), number(list, own + 42, 4)
		if long then
			local from = 1
			local function take(value)
				--: is(value, Number)
				--: returns(Number)
				if value ~= ALL_ONES then return value end
				from = from + 8
				return number(long, from - 8, 8)
			end
			size = take(size)
			packed_bytes = take(packed_bytes)
			at = take(at)
		end
		entries[i] = { path = list:sub(own + LISTED_BYTES, extra_at - 1), version_made_by = number(list, own + 4, 2), version_needed_to_extract = number(list, own + 6, 2), flags = number(list, own + 8, 2), method = number(list, own + 10, 2),
			last_mod_time_and_date = list:sub(own + 12, own + 15), crc = number(list, own + 16, 4), packed_bytes = packed_bytes, size = size, extra_field = extra, comment = list:sub(extra_at + extras, after - 1), internal_file_attributes = number(list, own + 36, 2),
			outer = number(list, own + 38, 4), local_header_offset = shift + at, next_at = listed_at }
		own = after
	end
	local by_place = {}
	--: is(by_place, List(Entry))
	for i, entry in ipairs(entries) do by_place[i] = entry end
	table.sort(by_place, function(a, b) return a.local_header_offset < b.local_header_offset end)
	for i, entry in ipairs(by_place) do
		local following = by_place[i + 1]
		if following then entry.next_at = following.local_header_offset end
		if entry.local_header_offset < 0 or entry.local_header_offset + ENTRY_BYTES + #entry.path + entry.packed_bytes > entry.next_at then return nil, "entries overlap or are missing" end
	end
	local first = by_place[1]
	return { entries = entries, first_at = first and first.local_header_offset or listed_at, comment = "" }, nil
end

return function(tools)
	--: is(tools, ZipFormatDependencies)
	local deflate, inflate = create_deflate(tools.memory), create_inflate(tools.memory)
	local directories = weak_map() --: is(directories, Map(archives.ArchiveListing, Directory))
	local known = weak_map() --: is(known, Map(archives.ArchiveItem, Entry))

	-- next_ gets how many entries there are, the bytes of the directory, where it begins and by how much all is behind where it says, and the comment.
	local function find_end(steps, file, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(file, files.File)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Number, Number, Number, Number, String }, {}))
		--: returns()
		steps.set_current_operation(files.find_file_size(file, function(sized)
			if sized.discriminator ~= "done" then return fail(sized) end
			local size = sized.value
			if size == 0 then return next_(0, 0, 0, 0, "\0\0") end
			local tail = math.min(size, END_BYTES + LONGEST_COMMENT + PLACE_64_BYTES)
			steps.set_current_operation(file.read_part({ from_byte = size - tail, byte_count = tail }, function(got)
				if got.discriminator ~= "done" then return fail(got) end
				local text, found = got.value, nil
				--: is(found, Optional(Number))
				for i = #text - END_BYTES + 1, 1, -1 do
					if text:sub(i, i + 3) == END and i + END_BYTES - 1 + number(text, i + 20, 2) == #text then
						found = i
						break
					end
				end
				if not found then return fail(results.failed("it isn't a ZIP archive, or it's incomplete")) end
				local position = found
				local count, bytes, from, comment = number(text, position + 10, 2), number(text, position + 12, 4), number(text, position + 16, 4), text:sub(position + 20)
				local ends_at = size - tail + position - 1
				if text:sub(position - PLACE_64_BYTES, position - PLACE_64_BYTES + 3) ~= PLACE_64 then
					local listed_at = ends_at - bytes
					-- What was put before the archive afterwards isn't in its own numbers.
					if listed_at < from then return fail(results.failed("this ZIP archive is incomplete")) end
					return next_(count, bytes, listed_at, listed_at - from, comment)
				end
				-- 4.3.14 and 4.3.15: right before that, but for data that nobody has defined.
				local said = number(text, position - PLACE_64_BYTES + 8, 8)
				local function read_64(place, or_else)
					--: is(place, Number)
					--: is(or_else, Function({}, {}))
					--: returns()
					if place < 0 or place + END_64_BYTES > ends_at then return or_else() end
					steps.set_current_operation(file.read_part({ from_byte = place, byte_count = END_64_BYTES }, function(long)
						if long.discriminator ~= "done" then return fail(long) end
						local own = long.value
						if own:sub(1, 4) ~= END_64 then return or_else() end
						local long_bytes, long_from = number(own, 41, 8), number(own, 49, 8)
						local listed_at = place - long_bytes
						if listed_at < long_from then return fail(results.failed("this ZIP archive is incomplete")) end
						next_(number(own, 33, 8), long_bytes, listed_at, listed_at - long_from, comment)
					end))
				end
				read_64(ends_at - PLACE_64_BYTES - END_64_BYTES, function()
					read_64(said, function() fail(results.failed("this ZIP archive is incomplete")) end)
				end)
			end))
		end))
	end

	-- Where the content of an entry begins: behind a head that has a name and an extra field of its own.
	local function find_content(steps, file, entry, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(file, files.File)
		--: is(entry, Entry)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Number }, {}))
		--: returns()
		steps.set_current_operation(file.read_part({ from_byte = entry.local_header_offset, byte_count = ENTRY_BYTES }, function(head)
			if head.discriminator ~= "done" then return fail(head) end
			local from = entry.local_header_offset + ENTRY_BYTES + number(head.value, 27, 2) + number(head.value, 29, 2)
			if head.value:sub(1, 4) ~= ENTRY or from + entry.packed_bytes > entry.next_at then return fail(results.failed("it's damaged: its local file header doesn't match the central directory")) end
			next_(from)
		end))
	end

	local function content(file, item)
		--: is(file, files.File)
		--: is(item, archives.ArchiveItem)
		--: returns(archives.ArchiveItemContent)
		local entry = assert(known[item])
		local why = entry.flags % 2 == IS_ENCRYPTED and "it's encrypted" or entry.method ~= STORED and entry.method ~= DEFLATED and "its compression method isn't supported" or nil
		if why then return { unpacked_bytes_before_item = nil, read_part = function(_, callback) return results.deliver_later(tools, callback, results.failed(why)) end } end
		if entry.method == STORED then
			local from, crc, checked = nil, 0, 0
			--: is(from, Optional(Number))
			local function read_part(range, callback)
				--: is(range, files.Range)
				--: is(callback, results.ResultCallback(String))
				--: returns(Running)
				local steps, count = results.create_operation_sequence(), math.max(0, math.min(range.byte_count, entry.size - range.from_byte))
				local function go_on(begins_at)
					--: is(begins_at, Number)
					--: returns()
					from = begins_at
					steps.set_current_operation(file.read_part({ from_byte = begins_at + range.from_byte, byte_count = count }, function(got)
						if got.discriminator ~= "done" then return callback(got) end
						if #got.value ~= count then return callback(results.failed("the archive is incomplete")) end
						if checked ~= range.from_byte or entry.packed_bytes ~= entry.size then return callback(got) end
						-- Whoever reads it from the beginning on gets it checked.
						decompressed_random_access.process_in_steps(tools, steps, got.value, function(slice)
							crc, checked = inflate.crc32(crc, slice) % 2 ^ 32, checked + #slice
							return nil
						end, function()
							if steps.is_canceled() then
								checked = -1
								return callback({ discriminator = "stopped" })
							end
							if checked == entry.size and crc ~= entry.crc then callback(results.failed("it's damaged: the checksum doesn't match")) else callback(got) end
						end)
					end))
				end
				if from then go_on(from) else find_content(steps, file, entry, callback, go_on) end
				return steps.operation
			end
			return { read_part = read_part, unpacked_bytes_before_item = file.unpacked_bytes_before_start and file.unpacked_bytes_before_start + entry.local_header_offset }
		end
		local function start()
			--: returns(decompressed_random_access.ChunkStream)
			local stream = nil
			--: is(stream, Optional(decompressed_random_access.ChunkStream))
			return { read_next_chunk = function(callback)
				local steps = results.create_operation_sequence()
				local function go_on(own)
					--: is(own, decompressed_random_access.ChunkStream)
					--: returns()
					steps.set_current_operation(own.read_next_chunk(callback))
				end
				if stream then go_on(stream) else
					find_content(steps, file, entry, callback, function(from)
						-- As gzip data, whose head and end say no more than what is known here (RFC 1952).
						local own = decompressed_random_access.create_inflate_stream(tools, file, from, entry.packed_bytes, "\31\139\8\0\0\0\0\0\0\255", four(entry.crc) .. four(entry.size % 2 ^ 32))
						stream = own
						go_on(own)
					end)
				end
				return steps.operation
			end, close_chunk_stream = function() if stream then stream.close_chunk_stream() end end }
		end
		return { read_part = decompressed_random_access.create_range_reader(tools, start, entry.size), unpacked_bytes_before_item = (file.unpacked_bytes_before_start or 0) + (file.unpacked_bytes_before_start and entry.local_header_offset or 0) }
	end

	local function list(steps, file, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(file, files.File)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ archives.ArchiveListing }, {}))
		--: returns()
		find_end(steps, file, fail, function(count, bytes, listed_at, shift, comment)
			if count > archives.MAX_ITEMS or files.find_size_error(bytes) then return fail(results.failed("it contains too many files to list")) end
			steps.set_current_operation(file.read_part({ from_byte = listed_at, byte_count = math.max(1, bytes) }, function(listed)
				if listed.discriminator ~= "done" then return fail(listed) end
				local directory, error_message = read_entries(listed.value, count, shift, listed_at)
				if not directory then return fail(results.failed("this ZIP archive is damaged: " .. (error_message or ""))) end
				directory.comment = comment
				local items, links, loses, is_signed = {}, {}, {}, false
				--: is(items, List(archives.ArchiveItem)); is(links, List(archives.ArchiveItem)); is(loses, List(results.DataLoss))
				for i, entry in ipairs(directory.entries) do
					local kind = kind_of(entry)
					local item = { path = entry.path, discriminator = "file", size_bytes = entry.size, changed_at_unix_seconds = changed_at(entry.extra_field), is_program = math.floor(mode_of(entry) / 64) % 2 == 1, link_target = nil, file_id = nil } --: is(item, archives.ArchiveItem)
					if entry.path:sub(-1) == "/" or kind == FOLDER then item.discriminator = "folder" elseif kind == LINK then item.discriminator = "link" end
					known[item], items[i] = entry, item
					if item.discriminator == "link" then links[#links + 1] = item end
					local upper = entry.path:upper()
					for _, kind_of_signature in ipairs({ "RSA", "DSA", "EC", "SF" }) do is_signed = is_signed or upper:find("^META%-INF/[^/]*%." .. kind_of_signature .. "$") ~= nil end
					is_signed = is_signed or entry.path:find("^_xmlsignatures/") ~= nil
				end
				local listing = { items = items, problems = {}, data_losses_on_archive_change = loses } --: is(listing, archives.ArchiveListing)
				directories[listing] = directory
				local function finish()
					if is_signed then loses[1] = { lost_item_description = "its signature", reason = "it only applies to the current content" } end
					next_(listing)
				end
				-- An APK can have its signature right before the directory.
				local index = 0
				local function next_link()
					--: returns()
					index = index + 1
					local link = links[index]
					if link then
						if (link.size_bytes or 0) > LONGEST_LINK then
							link.discriminator = "other"
							return next_link()
						end
						return steps.set_current_operation(content(file, link).read_part({ from_byte = 0, byte_count = LONGEST_LINK }, function(got)
							if got.discriminator == "done" then link.link_target = got.value else link.discriminator = "other" end
							next_link()
						end))
					end
					if is_signed or listed_at < 16 or #directory.entries == 0 then return finish() end
					steps.set_current_operation(file.read_part({ from_byte = listed_at - 16, byte_count = 16 }, function(got)
						if got.discriminator ~= "done" then return fail(got) end
						is_signed = got.value == "APK Sig Block 42"
						finish()
					end))
				end
				next_link()
			end))
		end)
	end

	-- next_ gets a new entry with this content, and its bytes.
	local function pack(steps, new, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(new, archives.AddedItem)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Entry, List(String) }, {}))
		--: returns()
		local whole = new.discriminator == "link" and new.link_target or new.content or ""
		local packed, packed_bytes, crc, at = {}, 0, 0, 0
		--: is(packed, List(String))
		decompressed_random_access.process_in_steps(tools, steps, whole, function(piece)
			at = at + #piece
			-- crc32 may give a number below zero.
			crc = inflate.crc32(crc, piece) % 2 ^ 32
			-- Films and pictures are packed already: it's tried only as long as it helps.
			if at == #piece or packed_bytes < (at - #piece) * 0.95 then
				local part = deflate.deflate_chunk(piece, at >= #whole)
				packed[#packed + 1], packed_bytes = part, packed_bytes + #part
			else packed_bytes = math.huge end
			return nil
		end, function()
			if steps.is_canceled() then return fail({ discriminator = "stopped" }) end
			local method = DEFLATED
			if packed_bytes >= #whole then packed, packed_bytes, method = { whole }, #whole, STORED end
			next_({ path = new.path, version_made_by = UNIX, version_needed_to_extract = PLAIN, flags = 0, method = method, last_mod_time_and_date = "", crc = crc, packed_bytes = packed_bytes, size = #whole, extra_field = "", comment = "", internal_file_attributes = 0, outer = 0, local_header_offset = 0, next_at = 0 }, packed)
		end)
	end

	local function write(steps, job, fail, next_)
		--: is(steps, results.OperationSequenceWithProgress)
		--: is(job, archives.ArchiveChange)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ archives.ArchiveChangeWriter }, {}))
		--: returns()
		local directory = assert(directories[job.listing])
		local before, listed, at, new = { archives.create_range_segment(0, directory.first_at) }, {}, directory.first_at, job.added_item
		--: is(before, List(archives.ArchiveSegment)); is(listed, List(String))
		local count = 0
		local function put(segment)
			--: is(segment, archives.ArchiveSegment)
			--: returns()
			before[#before + 1] = segment
			at = at + segment.byte_count
		end
		local function list_entry(entry, path, from)
			--: is(entry, Entry)
			--: is(path, String)
			--: is(from, Number)
			--: returns()
			count = count + 1
			listed[#listed + 1] = zip_parts.encode_central_directory_header(entry, path, from)
		end
		local function ending(from)
			--: is(from, Number)
			--: returns(List(archives.ArchiveSegment))
			return { archives.segment_from_bytes(zip_parts.encode_central_directory_end(count, table.concat(listed), from, directory.comment)) }
		end

		local function add_new()
			if not new then return next_({ segments_before_content = before, encode_content_chunk = function() return "" end, get_segments_after_content = function() return ending(at) end, archive_size_bytes = nil }) end
			local is_folder, own = new.discriminator == "folder", new
			local path = is_folder and own.path .. "/" or own.path
			if #path > ALL_ONES_16 then return fail(results.failed("the name is too long for a ZIP archive")) end
			local now = math.floor(tools.now_unix_seconds())
			local when, extra = written_time(now), "UT" .. two(5) .. "\1" .. four(now)
			local mode = is_folder and FOLDER + 493 or own.discriminator == "link" and LINK + 511 or FILE + (own.is_program and 493 or 420)
			-- 4.4.15: the lower half of the outer attributes is for MS-DOS, where 16 says that it's a folder
			local outer = mode * 65536 + (is_folder and 16 or 0)
			if own.discriminator ~= "file" or own.content then
				return pack(steps, own, fail, function(entry, packed)
					entry.last_mod_time_and_date, entry.extra_field, entry.outer, entry.flags = when, extra, outer, utf8_flag(path)
					local from = at
					put(archives.segment_from_bytes(ENTRY .. two(PLAIN) .. two(entry.flags) .. two(entry.method) .. when .. four(entry.crc) .. four(entry.packed_bytes) .. four(entry.size) .. two(#path) .. two(#extra) .. path .. extra))
					for _, text in ipairs(packed) do put(archives.segment_from_bytes(text)) end
					list_entry(entry, path, from)
					next_({ segments_before_content = before, encode_content_chunk = function() return "" end, get_segments_after_content = function() return ending(at) end, archive_size_bytes = nil })
				end)
			end
			-- Its sizes are only known at the end, and are behind it (4.3.9). They have 8 bytes if the head has the field for them.
			local is_long = (own.size_bytes or ALL_ONES) > ROOM_64
			local long = is_long and "\1\0" .. two(16) .. ("\0"):rep(16) or ""
			local entry = { path = path, version_made_by = UNIX, version_needed_to_extract = is_long and NEEDS_64 or PLAIN, flags = HAS_SIZES_AFTER + utf8_flag(path), method = DEFLATED, last_mod_time_and_date = when, crc = 0, packed_bytes = 0, size = 0, extra_field = extra, comment = "", internal_file_attributes = 0, outer = outer, local_header_offset = 0, next_at = 0 } --: is(entry, Entry)
			local from, ones = at, is_long and four(ALL_ONES) or four(0)
			put(archives.segment_from_bytes(ENTRY .. two(entry.version_needed_to_extract) .. two(entry.flags) .. two(DEFLATED) .. when .. four(0) .. ones .. ones .. two(#path) .. two(#long + #extra) .. path .. long .. extra))
			next_({ segments_before_content = before, archive_size_bytes = nil, encode_content_chunk = function(text)
				local packed = deflate.deflate_chunk(text, false)
				entry.crc, entry.size, entry.packed_bytes = inflate.crc32(entry.crc, text) % 2 ^ 32, entry.size + #text, entry.packed_bytes + #packed
				return packed
			end, get_segments_after_content = function()
				local last = deflate.deflate_chunk("", true)
				entry.packed_bytes = entry.packed_bytes + #last
				local sizes = is_long and eight(entry.packed_bytes) .. eight(entry.size) or four(entry.packed_bytes) .. four(entry.size)
				local text = last .. AFTER .. four(entry.crc) .. sizes
				list_entry(entry, path, from)
				local segments = ending(at + entry.packed_bytes - #last + #text)
				table.insert(segments, 1, archives.segment_from_bytes(text))
				return segments
			end })
		end

		local function go_on(index)
			--: is(index, Number)
			--: returns()
			if steps.is_canceled() then return fail({ discriminator = "stopped" }) end
			for i = index, #job.kept_items do
				local kept = job.kept_items[i]
				if not kept then break end
				local entry, path, is_program = assert(known[kept.item]), kept.new_path, kept.new_is_program
				if is_program ~= nil then
					local mode = mode_of(entry)
					if mode == 0 then mode = FILE + 420 end
					local all = mode - mode % 512
					for _, who in ipairs({ 64, 8, 1 }) do
						local rights = math.floor(mode / who) % 8
						all = all + who * (rights - rights % 2 + (is_program and rights >= 4 and 1 or 0))
					end
					local own = {} --: is(own, Map(String, Number))
					own.outer = all * 65536 + entry.outer % 65536
					entry = { path = entry.path, version_made_by = UNIX, version_needed_to_extract = entry.version_needed_to_extract, flags = entry.flags, method = entry.method, last_mod_time_and_date = entry.last_mod_time_and_date, crc = entry.crc, packed_bytes = entry.packed_bytes, size = entry.size, extra_field = entry.extra_field,
						comment = entry.comment, internal_file_attributes = entry.internal_file_attributes, outer = own.outer, local_header_offset = entry.local_header_offset, next_at = entry.next_at }
				end
				if not path then
					list_entry(entry, entry.path, at)
					put(archives.create_range_segment(entry.local_header_offset, entry.next_at - entry.local_header_offset))
				else
					local written = entry.path:sub(-1) == "/" and path .. "/" or path
					-- The name is also before the content (section 4.3.7).
					return steps.set_current_operation(job.file.read_part({ from_byte = entry.local_header_offset, byte_count = ENTRY_BYTES }, function(got)
						if got.discriminator ~= "done" then return fail(got) end
						local head = got.value
						local rest = entry.local_header_offset + ENTRY_BYTES + number(head, 27, 2)
						if head:sub(1, 4) ~= ENTRY or rest > entry.next_at then return fail(results.failed("the archive is damaged")) end
						-- 4.4.4: the name says itself how it's written. The rest stays, even if this flag is for the comment, too.
						local flags = entry.flags
						if utf8_flag(written) > 0 and math.floor(flags / IS_UTF8) % 2 == 0 then flags = flags + IS_UTF8 end
						list_entry({ path = written, version_made_by = entry.version_made_by, version_needed_to_extract = entry.version_needed_to_extract, flags = flags, method = entry.method, last_mod_time_and_date = entry.last_mod_time_and_date, crc = entry.crc, packed_bytes = entry.packed_bytes, size = entry.size, extra_field = entry.extra_field,
							comment = entry.comment, internal_file_attributes = entry.internal_file_attributes, outer = entry.outer, local_header_offset = 0, next_at = 0 }, written, at)
						put(archives.segment_from_bytes(head:sub(1, 6) .. two(flags) .. head:sub(9, 26) .. two(#written) .. head:sub(29, 30) .. written))
						put(archives.create_range_segment(rest, entry.next_at - rest))
						go_on(i + 1)
					end))
				end
			end
			add_new()
		end
		go_on(1)
	end

	local function recognize(file, callback)
		--: is(file, files.File)
		--: is(callback, results.ResultCallback(Boolean))
		--: returns(Running)
		if file.size_bytes == 0 then return results.deliver_later(tools, callback, results.success(false)) end
		if not file.size_bytes then
			-- Its end can only be found by unpacking all of it.
			return file.read_part({ from_byte = 0, byte_count = 4 }, function(got)
				if got.discriminator == "done" then callback(results.success(got.value == ENTRY or got.value == END)) else callback(got) end
			end)
		end
		local steps = results.create_operation_sequence()
		find_end(steps, file, function(trouble) if trouble.discriminator == "failed" then callback(results.success(false)) else callback(trouble) end end, function() callback(results.success(true)) end)
		return steps.operation
	end

	return archives.create_archive_format({ event_loop = tools, codec = { name = "ZIP", needs_size_in_advance = false, can_write_in_chunks = true, can_store_links = true, can_store_is_program = true, can_store_hard_links = false, is_recognized = recognize, list_items = list, open_item_content = content, encode_change = write } })
end
