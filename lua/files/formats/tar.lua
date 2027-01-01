-- tar archives: a Format of lua/files/container_formats.lua. POSIX ustar and pax (IEEE Std 1003.1-2024, "pax"), and the long names and large numbers of GNU tar.
--
--   tar(tools) -> the Format. tools: { now_ms, wake, now_unix_seconds() }. An empty file is an archive with nothing in it
--
-- One file can be there under several names (hard links); only the first of them has the content. When that one goes, the next one gets it.
-- There is no directory: to list what is in it, all of it is gone through, and decompressed if it's gzipped.
-- GNU tar's sparse files are listed, but can't be read. What is behind the end of an archive isn't kept when it's changed.
local archives = require("files.archive")
local files = require("files.file")
local tar_headers = require("files.formats.tar_headers")
local results = require("results")

--: local Running = results.Operation
--: EventLoopWithUnixTime = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_unix_seconds = Function({}, { Number }) }
--: extends(EventLoopWithUnixTime, results.EventLoop)
-- One in the archive. at: where it begins, with what is only about it; next_at: where that of the next one begins. records: what pax says about it. first: whose content it has. leads_to: of a link that is there once more
--: Entry = { header = String, records = Map(String, String), at = Number, content_at = Number, count_bytes = Number, next_at = Number, path = String, first = Optional(archives.ArchiveItem), problem = Optional(String), leads_to = Optional(String) }
-- In the order of the archive. count_bytes > 0: what is for all that follow, and stays
--: Block = { item = Optional(archives.ArchiveItem), at = Number, count_bytes = Number }

local BLOCK = tar_headers.BLOCK
-- Read at once while it's gone through.
local AHEAD = 131072
-- More than that has nobody to say about one file.
local MOST_ABOUT_ONE = 2 ^ 22
local LARGEST = tar_headers.LARGEST
local NAME, PREFIX, LINK_NAME = { 0, 100 }, { 345, 155 }, { 157, 100 }
--: is(NAME, List(Number)); is(PREFIX, List(Number)); is(LINK_NAME, List(Number))
local FILE, SAME_FILE, LINK, FOLDER = tar_headers.FILE, tar_headers.SAME_FILE, tar_headers.LINK, tar_headers.FOLDER
local set, sum_of, padding, new_header, write_head = tar_headers.set, tar_headers.sum_of, tar_headers.padding, tar_headers.new_header, tar_headers.write_head

local function text(header, where)
	--: is(header, String)
	--: is(where, List(Number))
	--: returns(String)
	local from, count = where[1] or 0, where[2] or 0
	return header:sub(from + 1, from + count):match("^[^%z]*") or ""
end
local function number(header, from, count)
	--: is(header, String); is(from, Number); is(count, Number)
	--: returns(Number)
	if (header:byte(from + 1) or 0) < 128 then return tonumber(header:sub(from + 1, from + count):match("^[%s%z]*([0-7]+)") or "0", 8) or 0 end
	-- GNU: the bytes themselves, but for the first bit.
	local all = (header:byte(from + 1) or 0) % 64
	for i = 2, count do all = all * 256 + (header:byte(from + i) or 0) end
	return all
end
local function is_header(header)
	--: is(header, String)
	--: returns(Boolean)
	return #header == BLOCK and header:find("[^%z]") ~= nil and number(header, 148, 8) == sum_of(header)
end

local function read_records(content)
	--: is(content, String)
	--: returns(Optional(Map(String, String)))
	local records, from = {}, 1
	--: is(records, Map(String, String))
	while from <= #content do
		local length, start = content:match("^(%d+) ()", from)
		local count = tonumber(length or "") or 0
		if not start or count == 0 or content:sub(from + count - 1, from + count - 1) ~= "\n" then return nil end
		local name, value = content:sub(start, from + count - 2):match("^([^=]*)=(.*)$")
		if name and value then records[name] = value end
		from = from + count
	end
	return records
end

local function with_mode(header, is_program)
	--: is(header, String); is(is_program, Boolean)
	--: returns(String)
	local mode = number(header, 100, 8)
	local all = mode - mode % 512
	for _, who in ipairs({ 64, 8, 1 }) do
		local rights = math.floor(mode / who) % 8
		all = all + who * (rights - rights % 2 + (is_program and rights >= 4 and 1 or 0))
	end
	return set(header, 100, ("%07o\0"):format(all % 8 ^ 7))
end


return function(tools)
	--: is(tools, EventLoopWithUnixTime)
	local blocks_of = weak_map() --: is(blocks_of, Map(archives.ArchiveListing, List(Block)))
	local known = weak_map() --: is(known, Map(archives.ArchiveItem, Entry))

	local function list(steps, file, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(file, files.File)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ archives.ArchiveListing }, {}))
		--: returns()
		local items, blocks, problems, by_path = {}, {}, {}, {}
		--: is(items, List(archives.ArchiveItem)); is(blocks, List(Block)); is(problems, List(String)); is(by_path, Map(String, archives.ArchiveItem))
		-- global: what pax says about all that follow. own: about the next one. begins_at: where what is said about it begins. map_bytes: of what else is before a sparse file
		local position, ahead, ahead_at, global, own, begins_at, looked, map_bytes = 0, "", 0, {}, {}, 0, 0, 0
		--: is(global, Map(String, String)); is(own, Map(String, String))
		local go_on, look
		-- take gets fewer bytes at the end of the file.
		local function with(count, take)
			--: is(count, Number)
			--: is(take, Function({ String }, {}))
			--: returns()
			if position >= ahead_at and position + count <= ahead_at + #ahead then return take(ahead:sub(position - ahead_at + 1, position - ahead_at + count)) end
			steps.set_current_operation(file.read_part({ from_byte = position, byte_count = math.max(count, AHEAD) }, function(got)
				if got.discriminator ~= "done" then return fail(got) end
				ahead, ahead_at = got.value, position
				take(ahead:sub(1, count))
			end))
		end
		local function finish()
			local listing = { items = items, problems = problems, data_losses_on_archive_change = {} } --: is(listing, archives.ArchiveListing)
			blocks_of[listing] = blocks
			next_(listing)
		end
		local function broken() fail(results.failed("this tar archive is damaged or incomplete")) end
		local function add(header)
			--: is(header, String)
			--: returns()
			local records, given = {}, own
			--: is(records, Map(String, String))
			for name, value in pairs(global) do records[name] = value end
			for name, value in pairs(own) do records[name] = value end
			own = {}
			local is_ustar = header:sub(258, 262) == "ustar" and header:sub(263, 263) ~= " "
			local kind, prefix, name, size = header:sub(157, 157), is_ustar and text(header, PREFIX) or "", text(header, NAME), tonumber(records.size or "") or number(header, 124, 12)
			local path, leads_to = records.path or (prefix ~= "" and prefix .. "/" or "") .. name, records.linkpath or text(header, LINK_NAME)
			if size < 0 or size ~= math.floor(size) then return broken() end
			-- Links and folders have none, whatever they say (as GNU tar and libarchive read them).
			if kind == SAME_FILE or kind == LINK or kind == FOLDER or kind == "3" or kind == "4" or kind == "6" then size = 0 end
			local mode = number(header, 100, 8)
			local item = { path = path, discriminator = "other", size_bytes = nil, changed_at_unix_seconds = tonumber(records.mtime or "") or number(header, 136, 12), is_program = nil, link_target = nil, file_id = nil } --: is(item, archives.ArchiveItem)
			local entry = { header = header, records = given, at = begins_at, content_at = position + BLOCK + map_bytes, count_bytes = size, next_at = position + BLOCK + map_bytes + math.ceil(size / BLOCK) * BLOCK, path = path, first = nil, problem = nil, leads_to = nil } --: is(entry, Entry)
			local clean = archives.normalize_path(path) or path
			if kind == FOLDER or path:sub(-1) == "/" and kind ~= LINK and kind ~= SAME_FILE then item.discriminator = "folder"
			elseif kind == LINK then item.discriminator, item.link_target = "link", leads_to
			elseif kind == SAME_FILE then
				local other_item = by_path[archives.normalize_path(leads_to) or leads_to]
				local first = other_item and known[other_item]
				if other_item and first and other_item.discriminator == "file" then
					entry.first = first.first or other_item
					item.discriminator, item.size_bytes, item.is_program, item.file_id = "file", other_item.size_bytes, other_item.is_program, other_item.file_id
				elseif other_item and other_item.discriminator == "link" then
					-- GNU tar writes one that it comes to again like this, too.
					item.discriminator, item.link_target, entry.leads_to = "link", other_item.link_target, other_item.link_target
				else problems[#problems + 1] = path .. " is a hard link to " .. leads_to .. ", which isn't a file earlier in the archive" end
			elseif kind == FILE or kind == "\0" or kind == "7" or kind == "S" then
				item.discriminator, item.size_bytes, item.is_program, item.file_id = "file", size, math.floor(mode / 64) % 2 == 1, tostring(#items + 1)
				if kind == "S" or records["GNU.sparse.major"] or records["GNU.sparse.map"] then entry.problem, item.size_bytes = "it's a sparse file, which isn't supported", nil end
			end
			items[#items + 1], known[item], by_path[clean] = item, entry, item
			blocks[#blocks + 1] = { item = item, at = begins_at, count_bytes = 0 }
			position = entry.next_at
			begins_at, map_bytes = position, 0
			go_on()
		end
		function look(header)
			--: is(header, String)
			--: returns()
			if #header == 0 then return finish() end
			if #header < BLOCK then return broken() end
			if not header:find("[^%z]") then
				position = position + BLOCK
				-- The end is two of these. One alone means nothing, as with GNU tar.
				return with(BLOCK, function(another) if another:find("[^%z]") then look(another) else finish() end end)
			end
			if not is_header(header) then return broken() end
			local kind, count = header:sub(157, 157), number(header, 124, 12)
			if kind == "S" and header:byte(483) ~= 0 then
				-- Its map goes on in more blocks, and each says at 504 whether there is another one.
				local start = position
				local function skip()
					--: returns()
					position = position + BLOCK
					with(BLOCK, function(block)
						if #block < BLOCK then return broken() end
						map_bytes = map_bytes + BLOCK
						if map_bytes > MOST_ABOUT_ONE then return broken() end
						if block:byte(505) ~= 0 then return skip() end
						position = start
						add(header)
					end)
				end
				return skip()
			end
			if kind ~= "x" and kind ~= "g" and kind ~= "L" and kind ~= "K" and kind ~= "X" then return add(header) end
			if count > MOST_ABOUT_ONE then return broken() end
			position = position + BLOCK
			with(count, function(content)
				if #content < count then return broken() end
				position = position + count + -count % BLOCK
				if kind == "L" then own.path = content:match("^[^%z]*") or ""
				elseif kind == "K" then own.linkpath = content:match("^[^%z]*") or ""
				else
					local records = read_records(content)
					if not records then return broken() end
					local into = kind == "g" and global or own
					for name, value in pairs(records) do into[name] = value end
					if kind == "g" then
						blocks[#blocks + 1] = { item = nil, at = begins_at, count_bytes = position - begins_at }
						begins_at = position
					end
				end
				go_on()
			end)
		end
		function go_on()
			looked = looked + 1
			if steps.is_canceled() then return fail({ discriminator = "stopped" }) end
			if #items > archives.MAX_ITEMS then return fail(results.failed("it contains too many files to list")) end
			-- Others have their turn.
			if looked % 100 == 0 then return tools.schedule(function() with(BLOCK, look) end, tools.now_ms()) end
			with(BLOCK, look)
		end
		go_on()
	end

	local function content(file, item)
		--: is(file, files.File)
		--: is(item, archives.ArchiveItem)
		--: returns(archives.ArchiveItemContent)
		local own = assert(known[item])
		local entry = own.first and known[own.first] or own
		local before = file.unpacked_bytes_before_start
		return { unpacked_bytes_before_item = before and before + entry.content_at, read_part = function(range, callback)
			if entry.problem then return results.deliver_later(tools, callback, results.failed(entry.problem)) end
			local count = math.max(0, math.min(range.byte_count, entry.count_bytes - range.from_byte))
			-- Even if there is nothing to read, as the archive can have been changed.
			return file.read_part({ from_byte = count > 0 and entry.content_at + range.from_byte or 0, byte_count = count }, function(got)
				if got.discriminator == "done" and #got.value ~= count then callback(results.failed("the archive is incomplete")) else callback(got) end
			end)
		end }
	end

	local function write(_, job, fail, next_)
		--: is(job, archives.ArchiveChange)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ archives.ArchiveChangeWriter }, {}))
		--: returns()
		local new, before, stays, holders = job.added_item, {}, {}, {}
		--: is(before, List(archives.ArchiveSegment)); is(stays, Map(archives.ArchiveItem, archives.KeptItem)); is(holders, Map(archives.ArchiveItem, String))
		for _, kept in ipairs(job.kept_items) do stays[kept.item] = kept end
		for _, block in ipairs(assert(blocks_of[job.listing])) do
			local item = block.item
			local kept = item and stays[item]
			if not item then before[#before + 1] = archives.create_range_segment(block.at, block.count_bytes)
			elseif kept then
				local entry = assert(known[item])
				local first = entry.first
				local path, holder = kept.new_path or entry.path, first and holders[first]
				if entry.leads_to then
					-- As a link of its own, since the other one can go.
					before[#before + 1] = archives.segment_from_bytes(write_head(set(entry.header, 156, LINK), entry.records, path, entry.leads_to))
				elseif first and not holder then
					-- It's the first of those that are left, so it gets the content.
					holders[first] = path
					local with_content = assert(known[first])
					local records = {}
					--: is(records, Map(String, String))
					for name, value in pairs(with_content.records) do records[name] = value end
					local header = with_content.header
					if kept.new_is_program ~= nil then header = with_mode(header, kept.new_is_program) end
					before[#before + 1] = archives.segment_from_bytes(write_head(header, records, path, nil))
					before[#before + 1] = archives.create_range_segment(with_content.content_at, with_content.next_at - with_content.content_at)
				else
					if not first then holders[item] = path end
					local link = text(entry.header, LINK_NAME)
					local leads_to = holder or entry.records.linkpath or link ~= "" and link or nil
					local is_same = kept.new_path == nil and kept.new_is_program == nil and (not first or archives.normalize_path(entry.records.linkpath or link) == archives.normalize_path(holder or ""))
					if is_same then before[#before + 1] = archives.create_range_segment(entry.at, entry.next_at - entry.at)
					else
						local header = entry.header
						if kept.new_is_program ~= nil then header = with_mode(header, kept.new_is_program) end
						before[#before + 1] = archives.segment_from_bytes(write_head(header, entry.records, item.discriminator == "folder" and path:gsub("/*$", "/") or path, leads_to))
						before[#before + 1] = archives.create_range_segment(entry.content_at, entry.next_at - entry.content_at)
					end
				end
			end
		end
		local total = 0
		local function after()
			--: returns(List(archives.ArchiveSegment))
			local filled = new and new.discriminator == "file" and not new.hard_link_target and padding(new.content and #new.content or new.size_bytes or 0) or ""
			return { archives.segment_from_bytes(filled .. ("\0"):rep(2 * BLOCK)) }
		end
		if new then
			local content_bytes = new.content and #new.content or new.size_bytes or 0
			local same_as, now, records, kind = new.hard_link_target, tools.now_unix_seconds(), {}, FILE
			--: is(records, Map(String, String))
			local leads_to, path = new.link_target, new.path
			if same_as then
				local entry = assert(known[same_as])
				leads_to, kind, content_bytes = holders[entry.first or same_as], SAME_FILE, 0
				if not leads_to then return fail(results.failed("that file is no longer in this archive")) end
			elseif new.discriminator == "folder" then path, kind, content_bytes = path .. "/", FOLDER, 0
			elseif new.discriminator == "link" then kind, content_bytes = LINK, 0 end
			if content_bytes > LARGEST then records.size = ("%.0f"):format(content_bytes) end
			before[#before + 1] = archives.segment_from_bytes(write_head(new_header(kind, (new.discriminator == "folder" or new.is_program) and 493 or new.discriminator == "link" and 511 or 420, content_bytes, math.floor(now)), records, path, leads_to))
			if new.content then before[#before + 1] = archives.segment_from_bytes(new.content) end
			if not new.content then total = content_bytes end
		end
		for _, segment in ipairs(before) do total = total + segment.byte_count end
		for _, segment in ipairs(after()) do total = total + segment.byte_count end
		next_({ segments_before_content = before, encode_content_chunk = function(piece) return piece end, get_segments_after_content = after, archive_size_bytes = total })
	end

	return archives.create_archive_format({ event_loop = tools, codec = { name = "tar", needs_size_in_advance = true, can_write_in_chunks = true, can_store_links = true, can_store_is_program = true, can_store_hard_links = true, list_items = list, open_item_content = content, encode_change = write, is_recognized = function(file, callback)
		return file.read_part({ from_byte = 0, byte_count = BLOCK }, function(got) if got.discriminator == "done" then callback(results.success(is_header(got.value))) else callback(got) end end)
	end } })
end
