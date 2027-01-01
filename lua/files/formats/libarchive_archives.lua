-- 7z and RAR archives, also those that a program is before, which unpacks them: Formats of lua/files/container_formats.lua. libarchive reads them, and nothing here writes them.
--
--   solid({ tools, libarchive }, "7z"), solid({ tools, libarchive }, "RAR") -> the Format. libarchive: files.libarchive
--
-- To get at one file, those before it can have to be unpacked, as such archives pack many files as one. How many isn't told by the archive, so unpacks_before_bytes is
-- as much as it can be. What libarchive can't unpack is there, but fails when it's read: encrypted files, RAR archives in several parts, and some rare ways to pack.
-- A name that isn't valid is told as it's there, and one file under several names in RAR5 has them all.
local archives = require("files.archive")
local libarchive_entry_streams = require("files.libarchive_entry_streams")
local files = require("files.file")
local libarchives = require("files.libarchive")
local results = require("results")
local decompressed_random_access = require("files.decompressed_random_access")

--: Kind = OneOf("7z", "RAR")
--: Options = { event_loop = results.EventLoop, libarchive = libarchives.Libarchive }
-- index: which one it is. first: whose content it has, if it has none of its own
--: Entry = { index = Number, before_bytes = Number, first = Optional(archives.ArchiveItem), is_encrypted = Boolean }

-- 7zFormat.txt of the LZMA SDK; RAR 5.0 and RAR 4.x, whose last byte tells them apart
local BEGINNINGS, FORMATS = { ["7z"] = "7z\188\175\39\28", RAR = "Rar!\26\7" }, { ["7z"] = { "7zip" }, RAR = { "rar", "rar5" } }
--: is(BEGINNINGS, Map(String, String)); is(FORMATS, Map(String, List(String)))
-- How far into a program its archive is looked for. What unpacks them has some hundred kilobytes.
local PROGRAM = 2 ^ 21

-- The file from that byte on.
local function tail_of(file, from_byte, size)
	--: is(file, files.File)
	--: is(from_byte, Number)
	--: is(size, Number)
	--: returns(files.File)
	local tail = { is_same_as = function() return false end, size_bytes = size - from_byte, unpacked_bytes_before_start = file.unpacked_bytes_before_start and file.unpacked_bytes_before_start + from_byte, data_losses_on_change = {}, read = function() error("it's set below") end, read_part = function(range, callback)
		return file.read_part({ from_byte = from_byte + range.from_byte, byte_count = math.max(0, math.min(range.byte_count, size - from_byte - range.from_byte)) }, callback)
	end } --: is(tail, files.File)
	tail.read = function(callback) return files.read_whole_file(tail, callback) end
	return tail
end

return function(options, kind)
	--: is(options, Options)
	--: is(kind, Kind)
	local tools, beginning = options.event_loop, BEGINNINGS[kind] or ""
	local streams = weak_map() --: is(streams, Map(archives.ArchiveItem, Function({ Number }, { decompressed_random_access.ChunkStream })))
	local known = weak_map() --: is(known, Map(archives.ArchiveItem, Entry))

	-- next_ gets where the archive begins, or nil if there is none.
	local function find_beginning(steps, file, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(file, files.File)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Optional(Number) }, {}))
		--: returns()
		steps.set_current_operation(file.read_part({ from_byte = 0, byte_count = 8 }, function(head)
			if head.discriminator ~= "done" then return fail(head) end
			if head.value:sub(1, #beginning) == beginning then return next_(0) end
			if head.value:sub(1, 2) ~= "MZ" and head.value:sub(1, 4) ~= "\127ELF" then return next_(nil) end
			steps.set_current_operation(file.read_part({ from_byte = 0, byte_count = PROGRAM }, function(got)
				if got.discriminator ~= "done" then return fail(got) end
				local found = got.value:find(beginning, 1, true)
				next_(found and found - 1)
			end))
		end))
	end

	local function list(steps, file, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(file, files.File)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ archives.ArchiveListing }, {}))
		--: returns()
		find_beginning(steps, file, fail, function(from_byte)
			if not from_byte then return fail(results.failed("it isn't a " .. kind .. " archive")) end
			steps.set_current_operation(files.find_file_size(file, function(size)
				if size.discriminator ~= "done" then return fail(size) end
				local tail = tail_of(file, from_byte, size.value)
				local function open()
					--: returns(libarchives.SequentialArchive)
					return options.libarchive.open_sequential_archive(tail, tail.size_bytes, FORMATS[kind] or {}, {})
				end
				local archive, stream, before, by_path = open(), libarchive_entry_streams(tools, open), 0, {}
				--: is(by_path, Map(String, archives.ArchiveItem))
				local listing = { items = {}, problems = {}, data_losses_on_archive_change = {} } --: is(listing, archives.ArchiveListing)
				local items = listing.items
				local function go_on()
					--: returns()
					steps.set_current_operation(archive.read_next_entry(function(result)
						if result.discriminator ~= "done" then
							archive.close_archive()
							return fail(result)
						end
						local entry = result.value.entry
						if not entry then
							archive.close_archive()
							return next_(listing)
						end
						local item = { path = entry.path, discriminator = entry.discriminator, size_bytes = entry.size_bytes, changed_at_unix_seconds = entry.changed_at_unix_seconds, is_program = nil, link_target = entry.link_target, file_id = nil } --: is(item, archives.ArchiveItem)
						local own = { index = #items + 1, before_bytes = before, first = nil, is_encrypted = entry.is_encrypted } --: is(own, Entry)
						if item.discriminator == "file" then
							item.is_program, item.file_id = math.floor(entry.mode / 64) % 2 == 1, tostring(own.index)
							before = before + (entry.size_bytes or 0)
							local other_item = entry.hard_link_path and by_path[entry.hard_link_path]
							if other_item then own.first, item.file_id, item.size_bytes = known[other_item] and known[other_item].first or other_item, other_item.file_id, other_item.size_bytes end
						elseif item.discriminator == "link" and not item.link_target then item.discriminator = "other" end
						items[#items + 1], known[item], streams[item] = item, own, stream
						by_path[entry.path] = item
						if #items > archives.MAX_ITEMS then
							archive.close_archive()
							return fail(results.failed("it contains too many files to list"))
						end
						go_on()
					end))
				end
				go_on()
			end))
		end)
	end

	local function content(file, item)
		--: is(file, files.File)
		--: is(item, archives.ArchiveItem)
		--: returns(archives.ArchiveItemContent)
		local entry = assert(known[item])
		local held = entry.first or item
		local own, stream = known[held] or entry, assert(streams[held])
		if own.is_encrypted then return { unpacked_bytes_before_item = own.before_bytes, read_part = function(_, callback) return results.deliver_later(tools, callback, results.failed("it's encrypted")) end } end
		return { unpacked_bytes_before_item = own.before_bytes + (file.unpacked_bytes_before_start or 0), read_part = decompressed_random_access.create_range_reader(tools, function() return stream(own.index) end, held.size_bytes) }
	end

	return archives.create_archive_format({ event_loop = tools, codec = { name = kind, needs_size_in_advance = true, can_write_in_chunks = false, can_store_links = false, can_store_is_program = false, can_store_hard_links = false, encode_change = nil, list_items = list, open_item_content = content, is_recognized = function(file, callback)
		local steps = results.create_operation_sequence()
		find_beginning(steps, file, callback, function(found) callback(results.success(found ~= nil)) end)
		return steps.operation
	end } })
end
