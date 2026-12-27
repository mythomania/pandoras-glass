-- ZIP archives (APPNOTE.TXT 6.3.10 of PKWARE), so also jar, docx, epub and what else is one: a Format of lua/files/inside.lua.
--
--   zip(tools) -> the Format. tools: { now_ms, wake, unix_time(), memory: bind.memory }. An empty file is an archive with nothing in it
--
-- What nothing here can do: read content that is encrypted or compressed with another method than "deflate". Such entries are there, and are renamed and kept as they are.
-- When something was changed is known if the archive says it in UTC, as Info-ZIP does; else it has a time without a time zone.
-- Entries that overlap have no honest reason, and are how a small archive unpacks to a huge one, so such an archive fails.
-- What was signed is only known by the names of the signatures: META-INF of a jar, and those of Office's documents. An APK's is behind the last entry.
local archives = require("files.archive")
local deflates = require("deflate")
local files = require("files.file")
local inflates = require("inflate")
local memories = require("bind.memory")
local results = require("results")
local unpacked = require("files.unpacked")

--: Tools = { now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), unix_time = Function({}, { Number }), memory = memories.Memory }
--: extends(Tools, unpacked.Tools)
--: extends(Tools, results.Tools)
--: local Running = results.Running
-- One in the archive, as its directory describes it (section 4.3.12). at: where it begins; next_at: where what follows begins
--: Entry = { path = String, made_by = Number, needs = Number, flags = Number, method = Number, when = String, crc = Number, packed_bytes = Number, size = Number, extra = String, comment = String, inner = Number, outer = Number, at = Number, next_at = Number }
-- first_at: where the first entry begins, as something can be before it, such as the program that unpacks it. comment: with its length
--: Directory = { entries = List(Entry), first_at = Number, comment = String }

local ENTRY, LISTED, END, AFTER = "PK\3\4", "PK\1\2", "PK\5\6", "PK\7\8"
local END_64, PLACE_64 = "PK\6\6", "PK\6\7"
local END_BYTES, LISTED_BYTES, ENTRY_BYTES, END_64_BYTES, PLACE_64_BYTES = 22, 46, 30, 56, 20
local LONGEST_COMMENT, ALL_ONES_16, ALL_ONES = 65535, 65535, 2 ^ 32 - 1
local STORED, DEFLATED = 0, 8
local IS_ENCRYPTED, HAS_SIZES_AFTER, IS_UTF8 = 1, 8, 0x800
-- 4.4.2.2: made on Unix, whose modes are in the upper half of the outer attributes; 3.0 of the format
local UNIX = 3 * 256 + 30
-- 4.4.3.2: what it needs to unpack "deflate" and folders, or ZIP64
local PLAIN, NEEDS_64 = 20, 45
local KINDS, FOLDER, FILE, LINK = 0x10000, 0x4000, 0x8000, 0xA000
-- More than that isn't where a link leads.
local LONGEST_LINK = 65536
-- What may be more than it was said, once it's packed.
local ROOM_64 = 2 ^ 31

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
local function eight(value)
	--: is(value, Number)
	return four(value % 2 ^ 32) .. four(math.floor(value / 2 ^ 32))
end
-- 4.5 and extrafld.txt of Info-ZIP, "UT": the first bit says that there is a time. 4.5.5, NTFS (0x000a): after 4 reserved bytes, the attribute 1 with 24 bytes begins with the time in
-- steps of 100 ns since 1601. The time of 4.4.6 isn't taken, because it's in the time zone of whoever packed it, which the archive doesn't say.
local function changed_at(extra)
	--: is(extra, String)
	local at = 1
	while at + 4 <= #extra do
		local size = number(extra, at + 2, 2)
		if extra:sub(at, at + 1) == "UT" and size >= 5 and number(extra, at + 4, 1) % 2 == 1 then return number(extra, at + 5, 4) end
		if number(extra, at, 2) == 10 and size >= 16 and number(extra, at + 8, 2) == 1 and number(extra, at + 10, 2) >= 8 then return number(extra, at + 12, 8) / 1e7 - 11644473600 end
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
-- The extra field without the one for ZIP64 (4.5.3), and that one.
local function without_64(extra)
	--: is(extra, String)
	local at, kept, found = 1, {}, nil
	--: is(kept, List(String)); is(found, Optional(String))
	while at + 4 <= #extra + 1 do
		local size = number(extra, at + 2, 2)
		if extra:sub(at, at + 1) == "\1\0" then found = extra:sub(at + 4, at + 3 + size) else kept[#kept + 1] = extra:sub(at, at + 3 + size) end
		at = at + 4 + size
	end
	kept[#kept + 1] = extra:sub(at)
	return table.concat(kept), found
end
--: is_function(without_64, { String }, { String, Optional(String) })

local function read_entries(list, count, shift, listed_at)
	--: is(list, String)
	--: is(count, Number)
	--: is(shift, Number)
	--: is(listed_at, Number)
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
				if value ~= ALL_ONES then return value end
				from = from + 8
				return number(long, from - 8, 8)
			end
			size = take(size)
			packed_bytes = take(packed_bytes)
			at = take(at)
		end
		entries[i] = { path = list:sub(own + LISTED_BYTES, extra_at - 1), made_by = number(list, own + 4, 2), needs = number(list, own + 6, 2), flags = number(list, own + 8, 2), method = number(list, own + 10, 2),
			when = list:sub(own + 12, own + 15), crc = number(list, own + 16, 4), packed_bytes = packed_bytes, size = size, extra = extra, comment = list:sub(extra_at + extras, after - 1), inner = number(list, own + 36, 2),
			outer = number(list, own + 38, 4), at = shift + at, next_at = listed_at }
		own = after
	end
	local by_place = {}
	--: is(by_place, List(Entry))
	for i, one in ipairs(entries) do by_place[i] = one end
	table.sort(by_place, function(a, b) return a.at < b.at end)
	for i, one in ipairs(by_place) do
		local following = by_place[i + 1]
		if following then one.next_at = following.at end
		if one.at < 0 or one.at + ENTRY_BYTES + #one.path + one.packed_bytes > one.next_at then return nil, "entries overlap or are missing" end
	end
	local first = by_place[1]
	return { entries = entries, first_at = first and first.at or listed_at, comment = "" }, nil
end
--: is_function(read_entries, { String, Number, Number, Number }, { Optional(Directory), Optional(String) })

return function(tools)
	--: is(tools, Tools)
	local deflate, inflate = deflates(tools.memory), inflates(tools.memory)
	local directories = weak_map() --: is(directories, Map(archives.Listing, Directory))
	local known = weak_map() --: is(known, Map(archives.Item, Entry))

	-- next_ gets how many entries there are, the bytes of the directory, where it begins and by how much all is behind where it says, and the comment.
	local function find_end(steps, file, fail, next_)
		--: is(steps, results.Steps)
		--: is(file, files.File)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Number, Number, Number, Number, String }, {}))
		steps.now(files.find_size(file, function(sized)
			if sized.is ~= "done" then return fail(sized) end
			local size = sized.value
			if size == 0 then return next_(0, 0, 0, 0, "\0\0") end
			local tail = math.min(size, END_BYTES + LONGEST_COMMENT + PLACE_64_BYTES)
			steps.now(file.read_part({ from_byte = size - tail, count_bytes = tail }, function(got)
				if got.is ~= "done" then return fail(got) end
				local text, found = got.value, nil
				--: is(found, Optional(Number))
				for i = #text - END_BYTES + 1, 1, -1 do
					if text:sub(i, i + 3) == END and i + END_BYTES - 1 + number(text, i + 20, 2) == #text then
						found = i
						break
					end
				end
				if not found then return fail(results.failed("it isn't a ZIP archive, or it's incomplete")) end
				local at = found
				local count, bytes, from, comment = number(text, at + 10, 2), number(text, at + 12, 4), number(text, at + 16, 4), text:sub(at + 20)
				local ends_at = size - tail + at - 1
				if text:sub(at - PLACE_64_BYTES, at - PLACE_64_BYTES + 3) ~= PLACE_64 then
					local listed_at = ends_at - bytes
					-- What was put before the archive afterwards isn't in its own numbers.
					if listed_at < from then return fail(results.failed("this ZIP archive is incomplete")) end
					return next_(count, bytes, listed_at, listed_at - from, comment)
				end
				-- 4.3.14 and 4.3.15: right before that, but for data that nobody has defined.
				local said = number(text, at - PLACE_64_BYTES + 8, 8)
				local function read_64(place, or_else)
					--: is(place, Number)
					--: is(or_else, Function({}, {}))
					if place < 0 or place + END_64_BYTES > ends_at then return or_else() end
					steps.now(file.read_part({ from_byte = place, count_bytes = END_64_BYTES }, function(long)
						if long.is ~= "done" then return fail(long) end
						local own = long.value
						if own:sub(1, 4) ~= END_64 then return or_else() end
						local long_bytes, long_from = number(own, 41, 8), number(own, 49, 8)
						local listed_at = place - long_bytes
						if listed_at < long_from then return fail(results.failed("this ZIP archive is incomplete")) end
						next_(number(own, 33, 8), long_bytes, listed_at, listed_at - long_from, comment)
					end))
				end
				--: is_function(read_64, { Number, Function({}, {}) }, {})
				read_64(ends_at - PLACE_64_BYTES - END_64_BYTES, function()
					read_64(said, function() fail(results.failed("this ZIP archive is incomplete")) end)
				end)
			end))
		end))
	end

	-- Where the content of an entry begins: behind a head that has a name and an extra field of its own.
	local function find_content(steps, file, entry, fail, next_)
		--: is(steps, results.Steps)
		--: is(file, files.File)
		--: is(entry, Entry)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Number }, {}))
		steps.now(file.read_part({ from_byte = entry.at, count_bytes = ENTRY_BYTES }, function(head)
			if head.is ~= "done" then return fail(head) end
			local from = entry.at + ENTRY_BYTES + number(head.value, 27, 2) + number(head.value, 29, 2)
			if head.value:sub(1, 4) ~= ENTRY or from + entry.packed_bytes > entry.next_at then return fail(results.failed("it's damaged: its local file header doesn't match the central directory")) end
			next_(from)
		end))
	end

	local function content(file, item)
		--: is(file, files.File)
		--: is(item, archives.Item)
		local entry = assert(known[item])
		local why = entry.flags % 2 == IS_ENCRYPTED and "it's encrypted" or entry.method ~= STORED and entry.method ~= DEFLATED and "its compression method isn't supported" or nil
		if why then return { unpacks_before_bytes = nil, read_part = function(_, told) return results.later(tools, told, results.failed(why)) end } end
		if entry.method == STORED then
			local from, crc, checked = nil, 0, 0
			--: is(from, Optional(Number))
			local function read_part(range, told)
				--: is(range, files.Range)
				--: is(told, results.Told(String))
				local steps, count = results.steps(), math.max(0, math.min(range.count_bytes, entry.size - range.from_byte))
				local function go_on(begins_at)
					--: is(begins_at, Number)
					from = begins_at
					steps.now(file.read_part({ from_byte = begins_at + range.from_byte, count_bytes = count }, function(got)
						if got.is ~= "done" then return told(got) end
						if #got.value ~= count then return told(results.failed("the archive is incomplete")) end
						if checked ~= range.from_byte or entry.packed_bytes ~= entry.size then return told(got) end
						-- Whoever reads it from the beginning on gets it checked.
						unpacked.slowly(tools, steps, got.value, function(slice)
							crc, checked = inflate.crc32(crc, slice) % 2 ^ 32, checked + #slice
							return nil
						end, function()
							if steps.is_stopped() then
								checked = -1
								return told({ is = "stopped" })
							end
							if checked == entry.size and crc ~= entry.crc then told(results.failed("it's damaged: the checksum doesn't match")) else told(got) end
						end)
					end))
				end
				if from then go_on(from) else find_content(steps, file, entry, told, go_on) end
				return steps.running
			end
			--: is_function(read_part, { files.Range, results.Told(String) }, { Running })
			return { read_part = read_part, unpacks_before_bytes = file.unpacks_before_bytes and file.unpacks_before_bytes + entry.at }
		end
		local function start()
			local stream = nil
			--: is(stream, Optional(unpacked.Stream))
			return { read = function(told)
				local steps = results.steps()
				local function go_on(own)
					--: is(own, unpacked.Stream)
					steps.now(own.read(told))
				end
				if stream then go_on(stream) else
					find_content(steps, file, entry, told, function(from)
						-- As gzip data, whose head and end say no more than what is known here (RFC 1952).
						local own = unpacked.inflating(tools, file, from, entry.packed_bytes, "\31\139\8\0\0\0\0\0\0\255", four(entry.crc) .. four(entry.size % 2 ^ 32))
						stream = own
						go_on(own)
					end)
				end
				return steps.running
			end, close = function() if stream then stream.close() end end }
		end
		--: is_function(start, {}, { unpacked.Stream })
		return { read_part = unpacked.reader(tools, start, entry.size), unpacks_before_bytes = (file.unpacks_before_bytes or 0) + (file.unpacks_before_bytes and entry.at or 0) }
	end
	--: is_function(content, { files.File, archives.Item }, { archives.Content })

	local function list(steps, file, fail, next_)
		--: is(steps, results.Steps)
		--: is(file, files.File)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ archives.Listing }, {}))
		find_end(steps, file, fail, function(count, bytes, listed_at, shift, comment)
			if count > archives.MOST_ITEMS or files.problem_of_size(bytes) then return fail(results.failed("it contains too many files to list")) end
			steps.now(file.read_part({ from_byte = listed_at, count_bytes = math.max(1, bytes) }, function(listed)
				if listed.is ~= "done" then return fail(listed) end
				local directory, why = read_entries(listed.value, count, shift, listed_at)
				if not directory then return fail(results.failed("this ZIP archive is damaged: " .. (why or ""))) end
				directory.comment = comment
				local items, links, loses, is_signed = {}, {}, {}, false
				--: is(items, List(archives.Item)); is(links, List(archives.Item)); is(loses, List(results.Loss))
				for i, entry in ipairs(directory.entries) do
					local kind = kind_of(entry)
					local item = { path = entry.path, is = "file", size_bytes = entry.size, changed_at_unix_seconds = changed_at(entry.extra), is_program = math.floor(mode_of(entry) / 64) % 2 == 1, leads_to = nil, file_id = nil } --: is(item, archives.Item)
					if entry.path:sub(-1) == "/" or kind == FOLDER then item.is = "folder" elseif kind == LINK then item.is = "link" end
					known[item], items[i] = entry, item
					if item.is == "link" then links[#links + 1] = item end
					local upper = entry.path:upper()
					for _, kind_of_signature in ipairs({ "RSA", "DSA", "EC", "SF" }) do is_signed = is_signed or upper:find("^META%-INF/[^/]*%." .. kind_of_signature .. "$") ~= nil end
					is_signed = is_signed or entry.path:find("^_xmlsignatures/") ~= nil
				end
				local listing = { items = items, problems = {}, loses_if_changed = loses } --: is(listing, archives.Listing)
				directories[listing] = directory
				local function finish()
					if is_signed then loses[1] = { what = "its signature", why = "it only applies to the current content" } end
					next_(listing)
				end
				-- An APK can have its signature right before the directory.
				local at = 0
				local function next_link()
					at = at + 1
					local link = links[at]
					if link then
						if (link.size_bytes or 0) > LONGEST_LINK then
							link.is = "other"
							return next_link()
						end
						return steps.now(content(file, link).read_part({ from_byte = 0, count_bytes = LONGEST_LINK }, function(got)
							if got.is == "done" then link.leads_to = got.value else link.is = "other" end
							next_link()
						end))
					end
					if is_signed or listed_at < 16 or #directory.entries == 0 then return finish() end
					steps.now(file.read_part({ from_byte = listed_at - 16, count_bytes = 16 }, function(got)
						if got.is ~= "done" then return fail(got) end
						is_signed = got.value == "APK Sig Block 42"
						finish()
					end))
				end
				--: is_function(next_link, {}, {})
				next_link()
			end))
		end)
	end

	local function utf8_flag(path)
		--: is(path, String)
		return is_utf8(path) and path:find("[\128-\255]") and IS_UTF8 or 0
	end

	-- next_ gets a new entry with this content, and its bytes.
	local function pack(steps, new, fail, next_)
		--: is(steps, results.Steps)
		--: is(new, archives.New)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Entry, List(String) }, {}))
		local whole = new.is == "link" and new.leads_to or new.content or ""
		local packed, packed_bytes, crc, at = {}, 0, 0, 0
		--: is(packed, List(String))
		unpacked.slowly(tools, steps, whole, function(piece)
			at = at + #piece
			-- crc32 may give a number below zero.
			crc = inflate.crc32(crc, piece) % 2 ^ 32
			-- Films and pictures are packed already: it's tried only as long as it helps.
			if at == #piece or packed_bytes < (at - #piece) * 0.95 then
				local part = deflate.pack(piece, at >= #whole)
				packed[#packed + 1], packed_bytes = part, packed_bytes + #part
			else packed_bytes = math.huge end
			return nil
		end, function()
			if steps.is_stopped() then return fail({ is = "stopped" }) end
			local method = DEFLATED
			if packed_bytes >= #whole then packed, packed_bytes, method = { whole }, #whole, STORED end
			next_({ path = new.path, made_by = UNIX, needs = PLAIN, flags = 0, method = method, when = "", crc = crc, packed_bytes = packed_bytes, size = #whole, extra = "", comment = "", inner = 0, outer = 0, at = 0, next_at = 0 }, packed)
		end)
	end

	local function write(steps, job, fail, next_)
		--: is(steps, results.ProgressingSteps)
		--: is(job, archives.Job)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ archives.Writer }, {}))
		local directory = assert(directories[job.listing])
		local before, listed, at, new = { archives.part(0, directory.first_at) }, {}, directory.first_at, job.new
		--: is(before, List(archives.Segment)); is(listed, List(String))
		local count = 0
		local function put(segment)
			--: is(segment, archives.Segment)
			before[#before + 1] = segment
			at = at + segment.count_bytes
		end
		local function list_entry(entry, path, from)
			--: is(entry, Entry)
			--: is(path, String)
			--: is(from, Number)
			-- 4.5.3: only those that don't fit, in this order
			local long = (entry.size >= ALL_ONES and eight(entry.size) or "") .. (entry.packed_bytes >= ALL_ONES and eight(entry.packed_bytes) or "") .. (from >= ALL_ONES and eight(from) or "")
			local extra = (long ~= "" and "\1\0" .. two(#long) .. long or "") .. entry.extra
			count = count + 1
			listed[#listed + 1] = LISTED .. two(entry.made_by) .. two(long ~= "" and math.max(NEEDS_64, entry.needs) or entry.needs) .. two(entry.flags) .. two(entry.method) .. entry.when .. four(entry.crc)
				.. four(math.min(entry.packed_bytes, ALL_ONES)) .. four(math.min(entry.size, ALL_ONES)) .. two(#path) .. two(#extra) .. two(#entry.comment) .. "\0\0" .. two(entry.inner) .. four(entry.outer)
				.. four(math.min(from, ALL_ONES)) .. path .. extra .. entry.comment
		end
		--: is_function(list_entry, { Entry, String, Number }, {})
		local function ending(from)
			--: is(from, Number)
			local texts = table.concat(listed)
			local long = ""
			if count >= ALL_ONES_16 or #texts >= ALL_ONES or from >= ALL_ONES then
				long = END_64 .. eight(END_64_BYTES - 12) .. two(UNIX) .. two(NEEDS_64) .. four(0) .. four(0) .. eight(count) .. eight(count) .. eight(#texts) .. eight(from) .. PLACE_64 .. four(0) .. eight(from + #texts) .. four(1)
			end
			return { archives.text(texts .. long .. END .. "\0\0\0\0" .. two(math.min(count, ALL_ONES_16)):rep(2) .. four(math.min(#texts, ALL_ONES)) .. four(math.min(from, ALL_ONES)) .. directory.comment) }
		end
		--: is_function(ending, { Number }, { List(archives.Segment) })

		local function add_new()
			if not new then return next_({ before = before, piece = function() return "" end, after = function() return ending(at) end, size_bytes = nil }) end
			local is_folder, own = new.is == "folder", new
			local path = is_folder and own.path .. "/" or own.path
			if #path > ALL_ONES_16 then return fail(results.failed("the name is too long for a ZIP archive")) end
			local now = math.floor(tools.unix_time())
			local when, extra = written_time(now), "UT" .. two(5) .. "\1" .. four(now)
			local mode = is_folder and FOLDER + 493 or own.is == "link" and LINK + 511 or FILE + (own.is_program and 493 or 420)
			-- 4.4.15: the lower half of the outer attributes is for MS-DOS, where 16 says that it's a folder
			local outer = mode * 65536 + (is_folder and 16 or 0)
			if own.is ~= "file" or own.content then
				return pack(steps, own, fail, function(entry, packed)
					entry.when, entry.extra, entry.outer, entry.flags = when, extra, outer, utf8_flag(path)
					local from = at
					put(archives.text(ENTRY .. two(PLAIN) .. two(entry.flags) .. two(entry.method) .. when .. four(entry.crc) .. four(entry.packed_bytes) .. four(entry.size) .. two(#path) .. two(#extra) .. path .. extra))
					for _, text in ipairs(packed) do put(archives.text(text)) end
					list_entry(entry, path, from)
					next_({ before = before, piece = function() return "" end, after = function() return ending(at) end, size_bytes = nil })
				end)
			end
			-- Its sizes are only known at the end, and are behind it (4.3.9). They have 8 bytes if the head has the field for them.
			local is_long = (own.size_bytes or ALL_ONES) > ROOM_64
			local long = is_long and "\1\0" .. two(16) .. ("\0"):rep(16) or ""
			local entry = { path = path, made_by = UNIX, needs = is_long and NEEDS_64 or PLAIN, flags = HAS_SIZES_AFTER + utf8_flag(path), method = DEFLATED, when = when, crc = 0, packed_bytes = 0, size = 0, extra = extra, comment = "", inner = 0, outer = outer, at = 0, next_at = 0 } --: is(entry, Entry)
			local from, ones = at, is_long and four(ALL_ONES) or four(0)
			put(archives.text(ENTRY .. two(entry.needs) .. two(entry.flags) .. two(DEFLATED) .. when .. four(0) .. ones .. ones .. two(#path) .. two(#long + #extra) .. path .. long .. extra))
			next_({ before = before, size_bytes = nil, piece = function(text)
				local packed = deflate.pack(text, false)
				entry.crc, entry.size, entry.packed_bytes = inflate.crc32(entry.crc, text) % 2 ^ 32, entry.size + #text, entry.packed_bytes + #packed
				return packed
			end, after = function()
				local last = deflate.pack("", true)
				entry.packed_bytes = entry.packed_bytes + #last
				local sizes = is_long and eight(entry.packed_bytes) .. eight(entry.size) or four(entry.packed_bytes) .. four(entry.size)
				local text = last .. AFTER .. four(entry.crc) .. sizes
				list_entry(entry, path, from)
				local segments = ending(at + entry.packed_bytes - #last + #text)
				table.insert(segments, 1, archives.text(text))
				return segments
			end })
		end

		local function go_on(index)
			--: is(index, Number)
			if steps.is_stopped() then return fail({ is = "stopped" }) end
			for i = index, #job.kept do
				local kept = job.kept[i]
				if not kept then break end
				local entry, path, is_program = assert(known[kept.item]), kept.path, kept.is_program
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
					entry = { path = entry.path, made_by = UNIX, needs = entry.needs, flags = entry.flags, method = entry.method, when = entry.when, crc = entry.crc, packed_bytes = entry.packed_bytes, size = entry.size, extra = entry.extra,
						comment = entry.comment, inner = entry.inner, outer = own.outer, at = entry.at, next_at = entry.next_at }
				end
				if not path then
					list_entry(entry, entry.path, at)
					put(archives.part(entry.at, entry.next_at - entry.at))
				else
					local written = entry.path:sub(-1) == "/" and path .. "/" or path
					-- The name is also before the content (section 4.3.7).
					return steps.now(job.file.read_part({ from_byte = entry.at, count_bytes = ENTRY_BYTES }, function(got)
						if got.is ~= "done" then return fail(got) end
						local head = got.value
						local rest = entry.at + ENTRY_BYTES + number(head, 27, 2)
						if head:sub(1, 4) ~= ENTRY or rest > entry.next_at then return fail(results.failed("the archive is damaged")) end
						-- 4.4.4: the name says itself how it's written. The rest stays, even if this flag is for the comment, too.
						local flags = entry.flags
						if utf8_flag(written) > 0 and math.floor(flags / IS_UTF8) % 2 == 0 then flags = flags + IS_UTF8 end
						list_entry({ path = written, made_by = entry.made_by, needs = entry.needs, flags = flags, method = entry.method, when = entry.when, crc = entry.crc, packed_bytes = entry.packed_bytes, size = entry.size, extra = entry.extra,
							comment = entry.comment, inner = entry.inner, outer = entry.outer, at = 0, next_at = 0 }, written, at)
						put(archives.text(head:sub(1, 6) .. two(flags) .. head:sub(9, 26) .. two(#written) .. head:sub(29, 30) .. written))
						put(archives.part(rest, entry.next_at - rest))
						go_on(i + 1)
					end))
				end
			end
			add_new()
		end
		--: is_function(go_on, { Number }, {})
		go_on(1)
	end

	local function recognize(file, told)
		--: is(file, files.File)
		--: is(told, results.Told(Boolean))
		if file.size_bytes == 0 then return results.later(tools, told, results.done(false)) end
		if not file.size_bytes then
			-- Its end can only be found by unpacking all of it.
			return file.read_part({ from_byte = 0, count_bytes = 4 }, function(got)
				if got.is == "done" then told(results.done(got.value == ENTRY or got.value == END)) else told(got) end
			end)
		end
		local steps = results.steps()
		find_end(steps, file, function(trouble) if trouble.is == "failed" then told(results.done(false)) else told(trouble) end end, function() told(results.done(true)) end)
		return steps.running
	end
	--: is_function(recognize, { files.File, results.Told(Boolean) }, { Running })

	return archives.format({ tools = tools, codec = { name = "ZIP", needs_size = false, takes_pieces = true, has_links = true, has_programs = true, has_same_files = false, recognize = recognize, list = list, content = content, write = write } })
end
