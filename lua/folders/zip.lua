-- What is in a ZIP archive (APPNOTE.TXT 6.3.10 of PKWARE), as a folder.
--
--   zip({ tools, look }) -> a folder.Folder. tools: also { memory: bind.memory, unix_time() }. look(told): tells the archive, a folder.File, as it is now
--     (folder.find). An empty file is an archive with nothing in it
--
-- An archive can't be changed in place: each change writes a new one, and puts it where the old one was with what that File offers. So a change takes as long as
-- the archive is large, and either all of it is there or nothing. One change waits for the other. In pieces, if the File can do that; else the whole archive
-- is in memory. A file in it is in memory as a whole.
-- What nothing here can do: archives above 4 GB or with more than 65535 entries (ZIP64), and content that is encrypted or packed in another way than "deflate".
-- Such entries are listed, renamed and kept as they are, but not read. Names that no folder can hold, such as "/a" or "../a", aren't listed, but kept.
-- When something was changed is known if the archive says it in UTC, as Info-ZIP does; else it has a time without a time zone.
local bit = require("bit")
local deflates = require("deflate")
local folders = require("folders.folder")
local inflates = require("inflate")
local memories = require("bind.memory")
local results = require("results")

--: Tools = { now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), unix_time = Function({}, { Number }), memory = memories.Memory }
--: extends(Tools, results.Tools)
--: Options = { tools = Tools, look = Function({ results.Told(folders.File) }, { results.Running }) }
--: local Running = results.Running
--: local Nothing = results.Nothing
-- One in the archive, as its directory describes it (section 4.3.12). path: with "/" at the end for a folder. at: where it begins; next_at: where what follows begins
-- when: its time as it's written, 4 bytes. new_path: what it's to be called. new: all of one that isn't there yet
--: Entry = { path = String, made_by = Number, needs = Number, flags = Number, method = Number, when = String, crc = Number, packed_bytes = Number, size = Number, extra = String, comment = String, inner = Number, outer = Number, at = Number, next_at = Number, new_path = Optional(String), new = Optional(List(String)) }
-- first_at: where the first entry begins, as something can be before it, such as the program that unpacks it. comment: with its length
--: Directory = { archive = folders.File, entries = List(Entry), first_at = Number, comment = String }
-- Bytes of the archive as it was, or new ones
--: Segment = { from_byte = Number, count_bytes = Number, text = Optional(String) }

local ENTRY, LISTED, END = "PK\3\4", "PK\1\2", "PK\5\6"
local END_BYTES, LISTED_BYTES, ENTRY_BYTES = 22, 46, 30
local LONGEST_COMMENT, MOST_ENTRIES, MOST_BYTES = 65535, 65534, 2 ^ 32 - 2
local STORED, DEFLATED = 0, 8
local IS_ENCRYPTED, HAS_SIZES_AFTER, IS_UTF8 = 1, 8, 0x800
-- 4.4.2.2: made on Unix, whose modes are in the upper half of the outer attributes; 3.0 of the format
local UNIX = 3 * 256 + 30
local KINDS, FOLDER, FILE, LINK = 0x10000, 0x4000, 0x8000, 0xA000
-- Bytes of the archive at once; and those that are packed or unpacked before others have their turn.
local PIECE, IN_A_ROW = 4 * 2 ^ 20, 131072

local function number(text, at, count)
	--: is(text, String)
	--: is(at, Number)
	--: is(count, Number)
	local value = 0
	for i = at + count - 1, at, -1 do value = value * 256 + (text:byte(i) or 0) end
	return value
end
local function two(value)
	--: is(value, Number)
	return string.char(value % 256, math.floor(value / 256) % 256)
end
local function four(value)
	--: is(value, Number)
	return two(value % 65536) .. two(math.floor(value / 65536))
end
local function mode_of(entry)
	--: is(entry, Entry)
	return math.floor(entry.made_by / 256) == 3 and math.floor(entry.outer / 65536) or 0
end
local function kind_of(entry)
	--: is(entry, Entry)
	local mode = mode_of(entry)
	return mode - mode % 0x1000
end
-- 4.5 and extrafld.txt of Info-ZIP, "UT": the first bit says that there is a time.
local function changed_at(extra)
	--: is(extra, String)
	local at = 1
	while at + 4 <= #extra do
		local size = number(extra, at + 2, 2)
		if extra:sub(at, at + 1) == "UT" and size >= 5 and number(extra, at + 4, 1) % 2 == 1 then return number(extra, at + 5, 4) end
		at = at + 4 + size
	end
	return nil
end
--: is_function(changed_at, { String }, { Optional(Number) })
-- 4.4.6: since 1980, in steps of two seconds
local function written_time(unix)
	--: is(unix, Number)
	local days = math.floor(unix / 86400)
	-- Howard Hinnant's civil_from_days
	local shifted = days + 719468
	local era = math.floor(shifted / 146097)
	local of_era = shifted - era * 146097
	local year_of_era = math.floor((of_era - math.floor(of_era / 1460) + math.floor(of_era / 36524) - math.floor(of_era / 146096)) / 365)
	local of_year = of_era - (365 * year_of_era + math.floor(year_of_era / 4) - math.floor(year_of_era / 100))
	local month_from_march = math.floor((5 * of_year + 2) / 153)
	local day = of_year - math.floor((153 * month_from_march + 2) / 5) + 1
	local month = month_from_march < 10 and month_from_march + 3 or month_from_march - 9
	local year = year_of_era + era * 400 + (month <= 2 and 1 or 0)
	if year < 1980 then return two(0) .. two(33) end
	local second = math.floor(unix % 86400)
	return two(math.floor(second / 3600) * 2048 + math.floor(second / 60) % 60 * 32 + math.floor(second % 60 / 2)) .. two((year - 1980) * 512 + month * 32 + day)
end
local function is_utf8(text)
	--: is(text, String)
	local left = 0
	for i = 1, #text do
		local byte = text:byte(i) or 0
		if left > 0 then
			if byte < 128 or byte >= 192 then return false end
			left = left - 1
		elseif byte >= 128 then
			left = byte >= 240 and byte < 248 and 3 or byte >= 224 and byte < 240 and 2 or byte >= 194 and byte < 224 and 1 or -1
			if left < 0 then return false end
		end
	end
	return left == 0
end
-- Whether somebody else has made something else of it. Where it is in the archive changes with everything around it.
local function is_same(a, b)
	--: is(a, Entry)
	--: is(b, Entry)
	return a.path == b.path and a.crc == b.crc and a.size == b.size and a.packed_bytes == b.packed_bytes and a.when == b.when and a.outer == b.outer and changed_at(a.extra) == changed_at(b.extra)
end

return function(options)
	--: is(options, Options)
	local tools = options.tools
	local deflate, inflate = deflates(tools.memory), inflates(tools.memory)
	local M = {}
	-- What each folder's paths begin with, for what is moved into one.
	local places = weak_map() --: is(places, Map(folders.Folder, String))
	local files = weak_map() --: is(files, Map(folders.File, String))

	-- fail or next_ once each: next_ with the archive as it is now
	local function read(steps, fail, next_)
		--: is(steps, results.Steps)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Directory }, {}))
		steps.now(options.look(function(looked)
			if looked.is ~= "done" then return fail(looked) end
			local archive = looked.value
			local size = archive.size_bytes
			local function broken() fail(results.failed(archive.name .. " isn't a ZIP archive, or a part of it is missing")) end
			if size == 0 then return next_({ archive = archive, entries = {}, first_at = 0, comment = "\0\0" }) end
			local tail = math.min(size, END_BYTES + LONGEST_COMMENT)
			steps.now(archive.read_part({ from_byte = size - tail, count_bytes = tail }, function(got)
				if got.is ~= "done" then return fail(got) end
				local text, at = got.value, nil
				--: is(at, Optional(Number))
				for i = #text - END_BYTES + 1, 1, -1 do
					if text:sub(i, i + 3) == END and i + END_BYTES - 1 + number(text, i + 20, 2) == #text then
						at = i
						break
					end
				end
				if not at then return broken() end
				local count, bytes, from = number(text, at + 10, 2), number(text, at + 12, 4), number(text, at + 16, 4)
				if count == 65535 or bytes == 2 ^ 32 - 1 or from == 2 ^ 32 - 1 then return fail(results.failed(archive.name .. " is a ZIP archive of the kind for more than 4 GB, which can't be read here")) end
				local comment, listed_at = text:sub(at + 20), size - tail + at - 1 - bytes
				-- What was put before the archive afterwards isn't in its own numbers.
				local shift = listed_at - from
				if shift < 0 then return broken() end
				steps.now(archive.read_part({ from_byte = listed_at, count_bytes = bytes }, function(listed)
					if listed.is ~= "done" then return fail(listed) end
					local list, entries, own = listed.value, {}, 1
					--: is(entries, List(Entry))
					for i = 1, count do
						local names, extras, comments = number(list, own + 28, 2), number(list, own + 30, 2), number(list, own + 32, 2)
						local after = own + LISTED_BYTES + names + extras + comments
						if list:sub(own, own + 3) ~= LISTED or after > #list + 1 then return broken() end
						local extra_at = own + LISTED_BYTES + names
						entries[i] = { path = list:sub(own + LISTED_BYTES, extra_at - 1), made_by = number(list, own + 4, 2), needs = number(list, own + 6, 2), flags = number(list, own + 8, 2), method = number(list, own + 10, 2),
							when = list:sub(own + 12, own + 15), crc = number(list, own + 16, 4), packed_bytes = number(list, own + 20, 4), size = number(list, own + 24, 4), extra = list:sub(extra_at, extra_at + extras - 1),
							comment = list:sub(extra_at + extras, after - 1), inner = number(list, own + 36, 2), outer = number(list, own + 38, 4), at = shift + number(list, own + 42, 4), next_at = listed_at, new_path = nil, new = nil }
						own = after
					end
					table.sort(entries, function(a, b) return a.at < b.at end)
					for i, one in ipairs(entries) do
						local following = entries[i + 1]
						if following then one.next_at = following.at end
						if one.at + ENTRY_BYTES + one.packed_bytes > one.next_at then return broken() end
					end
					local first = entries[1]
					next_({ archive = archive, entries = entries, first_at = first and first.at or listed_at, comment = comment })
				end))
			end))
		end))
	end

	-- Hands over all of it, a piece at a time.
	local function pour(steps, archive, segments, take, fail, next_)
		--: is(steps, results.ProgressingSteps)
		--: is(archive, folders.File)
		--: is(segments, List(Segment))
		--: is(take, Function({ String, results.Told(Nothing) }, { Running }))
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({}, {}))
		-- Those that follow each other are read at once, and short ones go together.
		local merged, total = {}, 0
		--: is(merged, List(Segment))
		for _, one in ipairs(segments) do
			local last, text = merged[#merged], one.text
			total = total + one.count_bytes
			if last and not last.text and not text and last.from_byte + last.count_bytes == one.from_byte then last.count_bytes = last.count_bytes + one.count_bytes
			else merged[#merged + 1] = { from_byte = one.from_byte, count_bytes = one.count_bytes, text = text } end
		end
		local index, done, waiting, waiting_bytes = 1, 0, {}, 0
		--: is(waiting, List(String))
		local go_on
		local function hand_over(after)
			--: is(after, Function({}, {}))
			local piece = table.concat(waiting)
			waiting, waiting_bytes = {}, 0
			steps.now(take(piece, function(taken)
				if taken.is ~= "done" then return fail(taken) end
				done = done + #piece
				steps.tell_progress({ done = done, total = total, unit = "bytes" })
				after()
			end))
		end
		local function got(piece)
			--: is(piece, String)
			waiting[#waiting + 1] = piece
			waiting_bytes = waiting_bytes + #piece
			if waiting_bytes >= PIECE then return hand_over(go_on) end
			return go_on()
		end
		function go_on()
			if steps.is_stopped() then return fail({ is = "stopped" }) end
			local one = merged[index]
			if not one then
				if waiting_bytes > 0 then return hand_over(next_) end
				return next_()
			end
			local text = one.text
			if text then
				index = index + 1
				return got(text)
			end
			local count = math.min(PIECE, one.count_bytes)
			if count == 0 then
				index = index + 1
				return go_on()
			end
			steps.now(archive.read_part({ from_byte = one.from_byte, count_bytes = count }, function(part)
				if part.is ~= "done" then return fail(part) end
				if #part.value ~= count then return fail(results.failed(archive.name .. " was changed since")) end
				one.from_byte, one.count_bytes = one.from_byte + count, one.count_bytes - count
				got(part.value)
			end))
		end
		go_on()
	end

	-- Writes the archive with the entries that `directory` has by now.
	local function write(steps, directory, fail, next_)
		--: is(steps, results.ProgressingSteps)
		--: is(directory, Directory)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({}, {}))
		local archive, entries = directory.archive, directory.entries
		local segments, listed, at = {}, {}, directory.first_at
		--: is(segments, List(Segment)); is(listed, List(String))
		local function add(from, count, text)
			--: is(from, Number)
			--: is(count, Number)
			--: is(text, Optional(String))
			segments[#segments + 1] = { from_byte = from, count_bytes = text and #text or count, text = text }
			at = at + (text and #text or count)
		end
		segments[1] = { from_byte = 0, count_bytes = directory.first_at, text = nil }
		local function finish()
			local texts = table.concat(listed)
			if at + #texts > MOST_BYTES or #entries > MOST_ENTRIES then return fail(results.failed(archive.name .. " would get too large for a ZIP archive")) end
			segments[#segments + 1] = { from_byte = 0, count_bytes = #texts, text = texts }
			local last = END .. "\0\0\0\0" .. two(#entries) .. two(#entries) .. four(#texts) .. four(at) .. directory.comment
			segments[#segments + 1] = { from_byte = 0, count_bytes = #last, text = last }
			local in_pieces = archive.replace_in_pieces
			local function replaced(result)
				--: is(result, results.Result(folders.File))
				if result.is == "done" then next_() else fail(result) end
			end
			--: is(replaced, results.Told(folders.File))
			if at <= PIECE or not in_pieces then
				local whole = {}
				--: is(whole, List(String))
				return pour(steps, archive, segments, function(piece, told)
					whole[#whole + 1] = piece
					return results.later(tools, told, results.nothing)
				end, fail, function() steps.now(archive.replace(table.concat(whole), replaced)) end)
			end
			steps.now(in_pieces(function(begun)
				if begun.is ~= "done" then return fail(begun) end
				local writing = begun.value
				local function give_up(trouble)
					--: is(trouble, results.Trouble)
					writing.give_up(function() fail(trouble) end)
				end
				pour(steps, archive, segments, writing.write, give_up, function()
					steps.now(writing.finish(function(result) if result.is == "done" then next_() else give_up(result) end end))
				end)
			end))
		end
		local function list(entry, path, from)
			--: is(entry, Entry)
			--: is(path, String)
			--: is(from, Number)
			listed[#listed + 1] = LISTED .. two(entry.made_by) .. two(entry.needs) .. two(entry.flags) .. two(entry.method) .. entry.when .. four(entry.crc) .. four(entry.packed_bytes) .. four(entry.size)
				.. two(#path) .. two(#entry.extra) .. two(#entry.comment) .. "\0\0" .. two(entry.inner) .. four(entry.outer) .. four(from) .. path .. entry.extra .. entry.comment
		end
		local function go_on(index)
			--: is(index, Number)
			if steps.is_stopped() then return fail({ is = "stopped" }) end
			for i = index, #entries do
				local entry = entries[i]
				if not entry then break end
				local new, path = entry.new, entry.new_path
				if new then
					list(entry, entry.path, at)
					for _, text in ipairs(new) do add(0, 0, text) end
				elseif not path then
					list(entry, entry.path, at)
					add(entry.at, entry.next_at - entry.at, nil)
				else
					-- The name is also before the content (section 4.3.7).
					return steps.now(archive.read_part({ from_byte = entry.at, count_bytes = ENTRY_BYTES }, function(got)
						if got.is ~= "done" then return fail(got) end
						local head = got.value
						local rest = entry.at + ENTRY_BYTES + number(head, 27, 2)
						if head:sub(1, 4) ~= ENTRY or rest > entry.next_at then return fail(results.failed(archive.name .. " is broken")) end
						-- 4.4.4: the name says itself how it's written. The rest stays, even if this flag is for the comment, too.
						local flags = entry.flags
						if is_utf8(path) and path:find("[\128-\255]") and math.floor(flags / IS_UTF8) % 2 == 0 then flags = flags + IS_UTF8 end
						entry.flags = flags
						list(entry, path, at)
						add(0, 0, head:sub(1, 6) .. two(flags) .. head:sub(9, 26) .. two(#path) .. head:sub(29, 30) .. path)
						add(rest, entry.next_at - rest, nil)
						go_on(i + 1)
					end))
				end
			end
			finish()
		end
		--: is_function(go_on, { Number }, {})
		go_on(1)
	end

	-- One change after the other: they would all replace the same archive.
	local queue, is_busy = {}, false
	--: is(queue, List(Function({ Function({}, {}) }, {})))
	local function work()
		local first = queue[1]
		if is_busy or not first then return end
		is_busy = true
		table.remove(queue, 1)
		first(function()
			is_busy = false
			tools.wake(work, tools.now_ms())
		end)
	end
	-- edit(directory) -> what next_ gets once the archive has it, or nil and why not
	local function change(edit, told, next_)
		--: is(edit, Function({ Directory }, { Optional(Entry), Optional(String) }))
		--: is(told, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Entry }, {}))
		local steps = results.steps_with_progress()
		queue[#queue + 1] = function(done)
			local function fail(trouble)
				--: is(trouble, results.Trouble)
				done()
				told(trouble)
			end
			if steps.is_stopped() then return fail({ is = "stopped" }) end
			read(steps, fail, function(directory)
				local entry, why = edit(directory)
				if not entry then return fail(results.failed(why or "it can't be done")) end
				write(steps, directory, fail, function()
					done()
					next_(entry)
				end)
			end)
		end
		tools.wake(work, tools.now_ms())
		return steps.running
	end
	--: is_function(change, { Function({ Directory }, { Optional(Entry), Optional(String) }), Function({ results.Trouble }, {}), Function({ Entry }, {}) }, { Running })

	local function name_of(path)
		--: is(path, String)
		return path:match("([^/]*)/?$") or path
	end
	-- What has this path: a file or a link, or a folder, which doesn't need an entry of its own.
	local function is_there(directory, path)
		--: is(directory, Directory)
		--: is(path, String)
		for _, one in ipairs(directory.entries) do if (one.new_path or one.path) == path or one.path:sub(1, #path + 1) == path .. "/" then return true end end
		return false
	end
	-- The last of those with the same name is what counts, as whoever unpacks them one after the other ends with it.
	local function find(directory, entry)
		--: is(directory, Directory)
		--: is(entry, Entry)
		local found = nil
		--: is(found, Optional(Entry))
		for _, one in ipairs(directory.entries) do if one.path == entry.path then found = one end end
		if found and is_same(found, entry) then return found, nil end
		return nil, name_of(entry.path) .. " was changed since"
	end
	--: is_function(find, { Directory, Entry }, { Optional(Entry), Optional(String) })
	local function drop(directory, path)
		--: is(directory, Directory)
		--: is(path, String)
		local kept = {}
		--: is(kept, List(Entry))
		for _, one in ipairs(directory.entries) do if one.path ~= path then kept[#kept + 1] = one end end
		directory.entries = kept
	end

	-- next_ gets a new entry with this content.
	local function pack(steps, path, mode, content, fail, next_)
		--: is(steps, results.Steps)
		--: is(path, String)
		--: is(mode, Number)
		--: is(content, String)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Entry }, {}))
		local packed, packed_bytes, crc, at = {}, 0, 0, 0
		--: is(packed, List(String))
		local function finish()
			if #content > MOST_BYTES or #path > 65535 then return fail(results.failed(name_of(path) .. " is too large for a ZIP archive")) end
			local method = DEFLATED
			if packed_bytes >= #content then packed, packed_bytes, method = { content }, #content, STORED end
			local now = math.floor(tools.unix_time())
			local extra, flags, when = "UT" .. two(5) .. "\1" .. four(now), is_utf8(path) and path:find("[\128-\255]") and IS_UTF8 or 0, written_time(now)
			local head = ENTRY .. two(20) .. two(flags) .. two(method) .. when .. four(crc) .. four(packed_bytes) .. four(#content) .. two(#path) .. two(#extra) .. path .. extra
			table.insert(packed, 1, head)
			-- 4.4.15: the lower half of the outer attributes is for MS-DOS, where 16 says that it's a folder
			next_({ path = path, made_by = UNIX, needs = 20, flags = flags, method = method, when = when, crc = crc, packed_bytes = packed_bytes, size = #content, extra = extra, comment = "", inner = 0,
				outer = mode * 65536 + (path:sub(-1) == "/" and 16 or 0), at = 0, next_at = 0, new_path = nil, new = packed })
		end
		local function step()
			if steps.is_stopped() then return fail({ is = "stopped" }) end
			if at >= #content then return finish() end
			local piece = content:sub(at + 1, at + IN_A_ROW)
			at = at + #piece
			-- crc32 may give a number below zero.
			crc = inflate.crc32(crc, piece) % 2 ^ 32
			-- Films and pictures are packed already: it's tried only as long as it helps.
			if at == #piece or packed_bytes < (at - #piece) * 0.95 then
				local part = deflate.pack(piece, at >= #content)
				packed[#packed + 1], packed_bytes = part, packed_bytes + #part
			else packed_bytes = math.huge end
			tools.wake(step, tools.now_ms())
		end
		--: is_function(step, {}, {})
		tools.wake(step, tools.now_ms())
	end

	-- The content of one that is there.
	local function unpack_entry(steps, directory, entry, fail, next_)
		--: is(steps, results.ProgressingSteps)
		--: is(directory, Directory)
		--: is(entry, Entry)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ String }, {}))
		local name, archive = name_of(entry.path), directory.archive
		if entry.flags % 2 == IS_ENCRYPTED then return fail(results.failed(name .. " is encrypted")) end
		if entry.method ~= STORED and entry.method ~= DEFLATED then return fail(results.failed(name .. " is packed in a way that can't be read here")) end
		steps.now(archive.read_part({ from_byte = entry.at, count_bytes = ENTRY_BYTES }, function(head)
			if head.is ~= "done" then return fail(head) end
			local from = entry.at + ENTRY_BYTES + number(head.value, 27, 2) + number(head.value, 29, 2)
			steps.now(archive.read_part({ from_byte = from, count_bytes = entry.packed_bytes }, function(got)
				if got.is ~= "done" then return fail(got) end
				local packed, parts, decoder, at, crc, size = got.value, {}, inflate.decoder(), 0, 0, 0
				--: is(parts, List(String))
				local function broken() fail(results.failed(name .. " is broken")) end
				if #packed ~= entry.packed_bytes then return broken() end
				local function emit(chunk)
					--: is(chunk, String)
					parts[#parts + 1], size = chunk, size + #chunk
				end
				-- As gzip data, whose head and end say no more than what is known here (RFC 1952).
				if entry.method == DEFLATED then decoder:push("\31\139\8\0\0\0\0\0\0\255", emit) end
				local function step()
					if steps.is_stopped() then return fail({ is = "stopped" }) end
					local piece = packed:sub(at + 1, at + IN_A_ROW)
					at = at + #piece
					if entry.method == STORED then
						crc = inflate.crc32(crc, piece) % 2 ^ 32
						emit(piece)
					elseif not decoder:push(piece, emit) then return broken() end
					-- Something small can be made to unpack to more than there is memory for.
					if size > entry.size then return broken() end
					steps.tell_progress({ done = size, total = entry.size, unit = "bytes" })
					if at < #packed then return tools.wake(step, tools.now_ms()) end
					if entry.method == DEFLATED and not (decoder:push(four(entry.crc) .. four(entry.size), emit) and decoder:finish()) or entry.method == STORED and crc ~= entry.crc or size ~= entry.size then return broken() end
					next_(table.concat(parts))
				end
				--: is_function(step, {}, {})
				step()
			end))
		end))
	end

	local function removing(entry, told)
		--: is(entry, Entry)
		--: is(told, results.Told(Nothing))
		return change(function(directory)
			local found, why = find(directory, entry)
			if found then drop(directory, found.path) end
			return found, why
		end, told, function() told(results.nothing) end)
	end
	--: is_function(removing, { Entry, results.Told(Nothing) }, { Running })

	-- path: without "/" at the end, also for a folder. entry: nil for a folder
	local function rename(path, entry, to, told, next_)
		--: is(path, String)
		--: is(entry, Optional(Entry))
		--: is(to, String)
		--: is(told, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Entry }, {}))
		local problem = folders.problem_of_name(name_of(to))
		if problem then
			local why = results.failed(problem)
			tools.wake(function() told(why) end, tools.now_ms())
			return { stop = function() end }
		end
		return change(function(directory)
			if is_there(directory, to) then return nil, "there is something called " .. name_of(to) .. " already" end
			if entry then
				local found, why = find(directory, entry)
				for _, one in ipairs(directory.entries) do if found and one.path == path then one.new_path = to end end
				return found, why
			end
			if to:sub(1, #path + 1) == path .. "/" then return nil, name_of(path) .. " can't be put into itself" end
			local first = nil
			--: is(first, Optional(Entry))
			for _, one in ipairs(directory.entries) do
				if one.path:sub(1, #path + 1) == path .. "/" then
					one.new_path = to .. one.path:sub(#path + 1)
					first = first or one
				end
			end
			return first, name_of(path) .. " isn't there any more"
		end, told, function(renamed)
			renamed.path, renamed.new_path = renamed.new_path or renamed.path, nil
			next_(renamed)
		end)
	end
	--: is_function(rename, { String, Optional(Entry), String, Function({ results.Trouble }, {}), Function({ Entry }, {}) }, { Running })
	-- nil, and `told`, if it's of another archive
	local function into(place, told)
		--: is(place, folders.NewPlace)
		--: is(told, Function({ results.Trouble }, {}))
		local own = places[place.folder]
		if own then return own .. place.name end
		tools.wake(function() told(results.failed("that folder isn't in this archive")) end, tools.now_ms())
		return nil
	end
	--: is_function(into, { folders.NewPlace, Function({ results.Trouble }, {}) }, { Optional(String) })

	-- before: what it replaces, or nil if there has to be nothing
	local function put(path, mode, content, before, told, next_)
		--: is(path, String)
		--: is(mode, Number)
		--: is(content, String)
		--: is(before, Optional(Entry))
		--: is(told, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Entry }, {}))
		local steps = results.steps_with_progress()
		pack(steps, path, mode, content, told, function(new)
			local changing = change(function(directory)
				if before then
					local found, why = find(directory, before)
					if not found then return nil, why end
					drop(directory, path)
				else
					local bare = path:gsub("/$", "")
					if is_there(directory, bare) then return nil, "there is something called " .. name_of(path) .. " already" end
				end
				directory.entries[#directory.entries + 1] = new
				return new, nil
			end, told, function(entry)
				-- Its content isn't needed any more.
				entry.new = nil
				next_(entry)
			end)
			local follow = changing.follow_progress
			if follow then follow(steps.tell_progress) end
			steps.now(changing)
		end)
		return steps.running
	end
	--: is_function(put, { String, Number, String, Optional(Entry), Function({ results.Trouble }, {}), Function({ Entry }, {}) }, { Running })

	function M.file(entry)
		--: is(entry, Entry)
		local path, mode = entry.path, mode_of(entry)
		if mode > 0 then mode = FILE + mode % 0x1000 end
		local name, kept = name_of(path), nil
		--: is(kept, Optional(String))
		local beside = path:sub(1, #path - #name)
		local function content_of(is_same_one, told)
			--: is(is_same_one, Boolean)
			--: is(told, results.Told(String))
			local steps = results.steps_with_progress()
			read(steps, told, function(directory)
				local found, why = find(directory, entry)
				if not found and not is_same_one then for _, one in ipairs(directory.entries) do if one.path == path then found = one end end end
				if not found then return told(results.failed(why or "it isn't there")) end
				unpack_entry(steps, directory, found, told, function(content) told(results.done(content)) end)
			end)
			return steps.running
		end
		--: is_function(content_of, { Boolean, results.Told(String) }, { Running })
		local function renamed(to, told)
			--: is(to, String)
			--: is(told, results.Told(folders.File))
			return rename(path, entry, to, told, function(now) told(results.done(M.file(now))) end)
		end
		--: is_function(renamed, { String, results.Told(folders.File) }, { Running })
		local own = { is = "file", name = name, is_same_as = function(other) return files[other] == path end, size_bytes = entry.size, changed_at_unix_seconds = changed_at(entry.extra), is_program = mode % 128 >= 64,
			read = function(told) return content_of(false, told) end,
			read_part = function(range, told)
				local function cut(content)
					--: is(content, String)
					local last = range.from_byte + range.count_bytes
					-- Unpacking begins at the front, so somebody who reads all parts would do it again for each. It's kept until the last.
					kept = last < #content and content or nil
					return results.done(content:sub(range.from_byte + 1, last))
				end
				local own = kept
				if not own then return content_of(true, function(result) if result.is == "done" then told(cut(result.value)) else told(result) end end) end
				local steps = results.steps()
				read(steps, told, function(directory)
					local found, why = find(directory, entry)
					if found then told(cut(own)) else told(results.failed(why or "it isn't there")) end
				end)
				return steps.running
			end,
			replace = function(content, told)
				return put(path, mode > 0 and mode or FILE + 420, content, entry, told, function(now) told(results.done(M.file(now))) end) -- 0644
			end,
			remove = function(told) return removing(entry, told) end,
			rename = function(to, told) return renamed(folders.problem_of_name(to) and "" or beside .. to, told) end,
			move_to = function(place, told)
				local to = into(place, told)
				if not to then return { stop = function() end } end
				return renamed(folders.problem_of_name(place.name) and "" or to, told)
			end,
			set_is_program = function(whether, told)
				local rights = mode > 0 and mode or FILE + 420
				-- 0111, for those who may read it
				local all = rights - rights % 512
				for _, who in ipairs({ 64, 8, 1 }) do
					local own = math.floor(rights / who) % 8
					all = all + who * (own - own % 2 + (whether and own >= 4 and 1 or 0))
				end
				return change(function(directory)
					local found, why = find(directory, entry)
					if found then found.outer, found.made_by = all * 65536 + found.outer % 65536, 3 * 256 + found.made_by % 256 end
					return found, why
				end, told, function(now) told(results.done(M.file(now))) end)
			end } --: is(own, folders.File)
		files[own] = path
		return own
	end
	--: is_function(M.file, { Entry }, { folders.File })

	local function link(entry, leads_to)
		--: is(entry, Entry)
		--: is(leads_to, String)
		return { is = "link", name = name_of(entry.path), leads_to = leads_to, remove = function(told) return removing(entry, told) end }
	end
	--: is_function(link, { Entry, String }, { folders.Link })

	-- path: without "/" at the end
	function M.subfolder(path)
		--: is(path, String)
		local name = name_of(path)
		local beside = path:sub(1, #path - #name)
		local function renamed(to, told)
			--: is(to, String)
			--: is(told, results.Told(folders.Subfolder))
			return rename(path, nil, to, told, function() told(results.done(M.subfolder(to))) end)
		end
		--: is_function(renamed, { String, results.Told(folders.Subfolder) }, { Running })
		local own = folders.subfolder(name, M.folder(path .. "/"), function(other) return places[other] == path .. "/" end, function(told)
			return change(function(directory)
				local found = nil
				--: is(found, Optional(Entry))
				for _, one in ipairs(directory.entries) do
					if one.path == path .. "/" then found = one elseif one.path:sub(1, #path + 1) == path .. "/" then return nil, name .. " isn't empty" end
				end
				if found then drop(directory, found.path) end
				return found, name .. " isn't there any more"
			end, told, function() told(results.nothing) end)
		end, function(to, told) return renamed(folders.problem_of_name(to) and "" or beside .. to, told) end, function(place, told)
			local to = into(place, told)
			if not to then return { stop = function() end } end
			return renamed(folders.problem_of_name(place.name) and "" or to, told)
		end)
		places[own] = path .. "/"
		return own
	end
	--: is_function(M.subfolder, { String }, { folders.Subfolder })

	-- path: with "/" at the end, or ""
	function M.folder(path)
		--: is(path, String)
		local function problem_of(name, told)
			--: is(name, String)
			--: is(told, Function({ results.Trouble }, {}))
			local problem = folders.problem_of_name(name)
			if not problem then return false end
			local why = results.failed(problem)
			tools.wake(function() told(why) end, tools.now_ms())
			return true
		end
		local own = {
			list = function(told)
				local steps = results.steps_with_progress()
				read(steps, told, function(directory)
					local by_name, order, items = {}, {}, {}
					--: is(by_name, Map(String, Entry)); is(order, List(String)); is(items, List(folders.Entry))
					for _, one in ipairs(directory.entries) do
						local rest = one.path:sub(1, #path) == path and one.path:sub(#path + 1) or ""
						local name = rest:match("^[^/]+") or ""
						if not folders.problem_of_name(name) then
							if not by_name[name] then order[#order + 1] = name end
							by_name[name] = one
						end
					end
					local function go_on(index)
						--: is(index, Number)
						local name = order[index]
						local entry = by_name[name or ""]
						if not name or not entry then return told(results.part(items, nil)) end
						if entry.path ~= path .. name or kind_of(entry) == FOLDER then items[#items + 1] = M.subfolder(path .. name)
						elseif kind_of(entry) == LINK then
							return unpack_entry(steps, directory, entry, told, function(leads_to)
								items[#items + 1] = link(entry, leads_to)
								go_on(index + 1)
							end)
						-- Info-ZIP calls what was piped to it a pipe, but it has content like any file.
						else items[#items + 1] = M.file(entry) end
						return go_on(index + 1)
					end
					--: is_function(go_on, { Number }, {})
					go_on(1)
				end)
				return steps.running
			end,
			add_file = function(file, told)
				if problem_of(file.name, told) then return { stop = function() end } end
				return put(path .. file.name, FILE + 420, file.content, nil, told, function(entry) told(results.done(M.file(entry))) end)
			end,
			add_folder = function(name, told)
				if problem_of(name, told) then return { stop = function() end } end
				return put(path .. name .. "/", FOLDER + 493, "", nil, told, function() told(results.done(M.subfolder(path .. name))) end) -- 0755
			end,
			add_link = function(new, told)
				if problem_of(new.name, told) then return { stop = function() end } end
				if new.leads_to == "" or new.leads_to:find("%z") then return results.later(tools, told, results.failed("a link can't lead to that")) end
				return put(path .. new.name, LINK + 511, new.leads_to, nil, told, function(entry) told(results.done(link(entry, new.leads_to))) end) -- 0777
			end,
		} --: is(own, folders.Folder)
		places[own] = path
		return own
	end
	--: is_function(M.folder, { String }, { folders.Folder })

	return M.folder("")
end
