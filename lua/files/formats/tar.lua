-- tar archives: a Format of lua/files/inside.lua. POSIX ustar and pax (IEEE Std 1003.1-2024, "pax"), and the long names and large numbers of GNU tar.
--
--   tar(tools) -> the Format. tools: { now_ms, wake, unix_time() }. An empty file is an archive with nothing in it
--
-- One file can be there under several names (hard links); only the first of them has the content. When that one goes, the next one gets it.
-- There is no directory: to list what is in it, all of it is gone through, and unpacked if it's in a gzip.
-- What GNU tar packs without its holes (sparse files) is there, but can't be read. What is behind the end of an archive isn't kept when it's changed.
local archives = require("files.archive")
local files = require("files.file")
local results = require("results")

--: local Running = results.Running
--: Tools = { now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), unix_time = Function({}, { Number }) }
--: extends(Tools, results.Tools)
-- One in the archive. at: where it begins, with what is only about it; next_at: where that of the next one begins. records: what pax says about it. first: whose content it has. leads_to: of a link that is there once more
--: Entry = { header = String, records = Map(String, String), at = Number, content_at = Number, count_bytes = Number, next_at = Number, path = String, first = Optional(archives.Item), problem = Optional(String), leads_to = Optional(String) }
-- In the order of the archive. count_bytes > 0: what is for all that follow, and stays
--: Block = { item = Optional(archives.Item), at = Number, count_bytes = Number }

local BLOCK = 512
-- Read at once while it's gone through.
local AHEAD = 131072
-- More than that has nobody to say about one file.
local MOST_ABOUT_ONE = 2 ^ 22
-- What 11 octal digits can say.
local LARGEST = 8 ^ 11 - 1
local NAME, PREFIX, LINK_NAME = { 0, 100 }, { 345, 155 }, { 157, 100 }
--: is(NAME, List(Number)); is(PREFIX, List(Number)); is(LINK_NAME, List(Number))
local FILE, SAME_FILE, LINK, FOLDER = "0", "1", "2", "5"

local function text(header, where)
	--: is(header, String)
	--: is(where, List(Number))
	local from, count = where[1] or 0, where[2] or 0
	return header:sub(from + 1, from + count):match("^[^%z]*") or ""
end
local function number(header, from, count)
	--: is(header, String); is(from, Number); is(count, Number)
	if (header:byte(from + 1) or 0) < 128 then return tonumber(header:sub(from + 1, from + count):match("^[%s%z]*([0-7]+)") or "0", 8) or 0 end
	-- GNU: the bytes themselves, but for the first bit.
	local all = (header:byte(from + 1) or 0) % 64
	for i = 2, count do all = all * 256 + (header:byte(from + i) or 0) end
	return all
end
--: is_function(number, { String, Number, Number }, { Number })
local function set(header, from, field)
	--: is(header, String); is(from, Number); is(field, String)
	return header:sub(1, from) .. field .. header:sub(from + #field + 1)
end
--: is_function(set, { String, Number, String }, { String })
local function sum_of(header)
	--: is(header, String)
	local sum = 8 * 32
	for i = 1, BLOCK do if i <= 148 or i > 156 then sum = sum + (header:byte(i) or 0) end end
	return sum
end
local function is_header(header)
	--: is(header, String)
	return #header == BLOCK and header:find("[^%z]") ~= nil and number(header, 148, 8) == sum_of(header)
end
local function summed(header) return set(header, 148, ("%06o\0 "):format(sum_of(header))) end
--: is_function(summed, { String }, { String })
local function padding(count)
	--: is(count, Number)
	return ("\0"):rep(-count % BLOCK)
end

local function read_records(content)
	--: is(content, String)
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
--: is_function(read_records, { String }, { Optional(Map(String, String)) })
local function write_records(records)
	--: is(records, Map(String, String))
	local names, all = {}, {}
	--: is(names, List(String)); is(all, List(String))
	for name in pairs(records) do names[#names + 1] = name end
	table.sort(names)
	for i, name in ipairs(names) do
		local rest = " " .. name .. "=" .. (records[name] or "") .. "\n"
		-- The length has its own digits in it.
		local count = #rest + 1
		while #tostring(count) + #rest > count do count = count + 1 end
		all[i] = count .. rest
	end
	return table.concat(all)
end
--: is_function(write_records, { Map(String, String) }, { String })

local function with_mode(header, is_program)
	--: is(header, String); is(is_program, Boolean)
	local mode = number(header, 100, 8)
	local all = mode - mode % 512
	for _, who in ipairs({ 64, 8, 1 }) do
		local rights = math.floor(mode / who) % 8
		all = all + who * (rights - rights % 2 + (is_program and rights >= 4 and 1 or 0))
	end
	return set(header, 100, ("%07o\0"):format(all % 8 ^ 7))
end
--: is_function(with_mode, { String, Boolean }, { String })

local function new_header(kind, mode, size, seconds)
	--: is(kind, String); is(mode, Number); is(size, Number); is(seconds, Number)
	return ("\0"):rep(100) .. ("%07o\0"):format(mode) .. ("0000000\0"):rep(2) .. ("%011o\0"):format(size > LARGEST and 0 or size) .. ("%011o\0"):format(seconds) .. (" "):rep(8) .. kind .. ("\0"):rep(100) .. "ustar\0" .. "00" .. ("\0"):rep(247)
end
--: is_function(new_header, { String, Number, Number, Number }, { String })
-- The header with these names, after a pax header with what doesn't fit into it.
local function write_head(header, own, path, leads_to)
	--: is(header, String)
	--: is(own, Map(String, String))
	--: is(path, String); is(leads_to, Optional(String))
	local records = {}
	--: is(records, Map(String, String))
	for name, value in pairs(own) do if name ~= "path" and name ~= "linkpath" then records[name] = value end end
	if #path > 100 then records.path = path end
	if leads_to and #leads_to > 100 then records.linkpath = leads_to end
	local function field(value)
		--: is(value, String)
		value = value:sub(1, 100)
		return value .. ("\0"):rep(100 - #value)
	end
	header = set(header, 0, field(path))
	header = set(header, 157, field(leads_to or ""))
	-- GNU's own format has other things there, which mean nothing without the name.
	if header:sub(258, 262) == "ustar" and header:sub(263, 263) ~= " " then header = set(header, 345, ("\0"):rep(155)) end
	local before = ""
	if next(records) ~= nil then
		local content = write_records(records)
		local name = path:gsub("/+$", ""):match("[^/]*$") or ""
		local about = set(new_header("x", 420, #content, 0), 0, "PaxHeaders/" .. name:sub(1, 80))
		before = summed(about) .. content .. padding(#content)
	end
	return before .. summed(header)
end
--: is_function(write_head, { String, Map(String, String), String, Optional(String) }, { String })

return function(tools)
	--: is(tools, Tools)
	local blocks_of = weak_map() --: is(blocks_of, Map(archives.Listing, List(Block)))
	local known = weak_map() --: is(known, Map(archives.Item, Entry))

	local function list(steps, file, fail, next_)
		--: is(steps, results.Steps)
		--: is(file, files.File)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ archives.Listing }, {}))
		local items, blocks, problems, by_path = {}, {}, {}, {}
		--: is(items, List(archives.Item)); is(blocks, List(Block)); is(problems, List(String)); is(by_path, Map(String, archives.Item))
		-- global: what pax says about all that follow. own: about the next one. begins_at: where what is said about it begins. map_bytes: of what else is before a sparse file
		local at, ahead, ahead_at, global, own, begins_at, looked, map_bytes = 0, "", 0, {}, {}, 0, 0, 0
		--: is(global, Map(String, String)); is(own, Map(String, String))
		local go_on, look
		-- take gets fewer bytes at the end of the file.
		local function with(count, take)
			--: is(count, Number)
			--: is(take, Function({ String }, {}))
			if at >= ahead_at and at + count <= ahead_at + #ahead then return take(ahead:sub(at - ahead_at + 1, at - ahead_at + count)) end
			steps.now(file.read_part({ from_byte = at, count_bytes = math.max(count, AHEAD) }, function(got)
				if got.is ~= "done" then return fail(got) end
				ahead, ahead_at = got.value, at
				take(ahead:sub(1, count))
			end))
		end
		--: is_function(with, { Number, Function({ String }, {}) }, {})
		local function finish()
			local listing = { items = items, problems = problems, loses_if_changed = {} } --: is(listing, archives.Listing)
			blocks_of[listing] = blocks
			next_(listing)
		end
		local function broken() fail(results.failed("this tar archive is broken, or a part of it is missing")) end
		local function add(header)
			--: is(header, String)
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
			local item = { path = path, is = "other", size_bytes = nil, changed_at_unix_seconds = tonumber(records.mtime or "") or number(header, 136, 12), is_program = nil, leads_to = nil, file_id = nil } --: is(item, archives.Item)
			local entry = { header = header, records = given, at = begins_at, content_at = at + BLOCK + map_bytes, count_bytes = size, next_at = at + BLOCK + map_bytes + math.ceil(size / BLOCK) * BLOCK, path = path, first = nil, problem = nil, leads_to = nil } --: is(entry, Entry)
			local clean = archives.clean(path) or path
			if kind == FOLDER or path:sub(-1) == "/" and kind ~= LINK and kind ~= SAME_FILE then item.is = "folder"
			elseif kind == LINK then item.is, item.leads_to = "link", leads_to
			elseif kind == SAME_FILE then
				local other = by_path[archives.clean(leads_to) or leads_to]
				local first = other and known[other]
				if other and first and other.is == "file" then
					entry.first = first.first or other
					item.is, item.size_bytes, item.is_program, item.file_id = "file", other.size_bytes, other.is_program, other.file_id
				elseif other and other.is == "link" then
					-- GNU tar writes one that it comes to again like this, too.
					item.is, item.leads_to, entry.leads_to = "link", other.leads_to, other.leads_to
				else problems[#problems + 1] = path .. " is the same file as " .. leads_to .. ", which isn't there before it" end
			elseif kind == FILE or kind == "\0" or kind == "7" or kind == "S" then
				item.is, item.size_bytes, item.is_program, item.file_id = "file", size, math.floor(mode / 64) % 2 == 1, tostring(#items + 1)
				if kind == "S" or records["GNU.sparse.major"] or records["GNU.sparse.map"] then entry.problem, item.size_bytes = "it's packed without its holes, which can't be read here", nil end
			end
			items[#items + 1], known[item], by_path[clean] = item, entry, item
			blocks[#blocks + 1] = { item = item, at = begins_at, count_bytes = 0 }
			at = entry.next_at
			begins_at, map_bytes = at, 0
			go_on()
		end
		--: is_function(add, { String }, {})
		function look(header)
			--: is(header, String)
			if #header == 0 then return finish() end
			if #header < BLOCK then return broken() end
			if not header:find("[^%z]") then
				at = at + BLOCK
				-- The end is two of these. One alone means nothing, as with GNU tar.
				return with(BLOCK, function(another) if another:find("[^%z]") then look(another) else finish() end end)
			end
			if not is_header(header) then return broken() end
			local kind, count = header:sub(157, 157), number(header, 124, 12)
			if kind == "S" and header:byte(483) ~= 0 then
				-- Its map goes on in more blocks, and each says at 504 whether there is another one.
				local start = at
				local function skip()
					at = at + BLOCK
					with(BLOCK, function(block)
						if #block < BLOCK then return broken() end
						map_bytes = map_bytes + BLOCK
						if map_bytes > MOST_ABOUT_ONE then return broken() end
						if block:byte(505) ~= 0 then return skip() end
						at = start
						add(header)
					end)
				end
				--: is_function(skip, {}, {})
				return skip()
			end
			if kind ~= "x" and kind ~= "g" and kind ~= "L" and kind ~= "K" and kind ~= "X" then return add(header) end
			if count > MOST_ABOUT_ONE then return broken() end
			at = at + BLOCK
			with(count, function(content)
				if #content < count then return broken() end
				at = at + count + -count % BLOCK
				if kind == "L" then own.path = content:match("^[^%z]*") or ""
				elseif kind == "K" then own.linkpath = content:match("^[^%z]*") or ""
				else
					local records = read_records(content)
					if not records then return broken() end
					local into = kind == "g" and global or own
					for name, value in pairs(records) do into[name] = value end
					if kind == "g" then
						blocks[#blocks + 1] = { item = nil, at = begins_at, count_bytes = at - begins_at }
						begins_at = at
					end
				end
				go_on()
			end)
		end
		function go_on()
			looked = looked + 1
			if steps.is_stopped() then return fail({ is = "stopped" }) end
			if #items > archives.MOST_ITEMS then return fail(results.failed("there is more in it than can be listed")) end
			-- Others have their turn.
			if looked % 100 == 0 then return tools.wake(function() with(BLOCK, look) end, tools.now_ms()) end
			with(BLOCK, look)
		end
		go_on()
	end

	local function content(file, item)
		--: is(file, files.File)
		--: is(item, archives.Item)
		local own = assert(known[item])
		local entry = own.first and known[own.first] or own
		local before = file.unpacks_before_bytes
		return { unpacks_before_bytes = before and before + entry.content_at, read_part = function(range, told)
			if entry.problem then return results.later(tools, told, results.failed(entry.problem)) end
			local count = math.max(0, math.min(range.count_bytes, entry.count_bytes - range.from_byte))
			-- Even if there is nothing to read, as the archive can have been changed.
			return file.read_part({ from_byte = count > 0 and entry.content_at + range.from_byte or 0, count_bytes = count }, function(got)
				if got.is == "done" and #got.value ~= count then told(results.failed("the archive ended too early")) else told(got) end
			end)
		end }
	end
	--: is_function(content, { files.File, archives.Item }, { archives.Content })

	local function write(_, job, fail, next_)
		--: is(job, archives.Job)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ archives.Writer }, {}))
		local new, before, stays, holders = job.new, {}, {}, {}
		--: is(before, List(archives.Segment)); is(stays, Map(archives.Item, archives.Kept)); is(holders, Map(archives.Item, String))
		for _, kept in ipairs(job.kept) do stays[kept.item] = kept end
		for _, block in ipairs(assert(blocks_of[job.listing])) do
			local item = block.item
			local kept = item and stays[item]
			if not item then before[#before + 1] = archives.part(block.at, block.count_bytes)
			elseif kept then
				local entry = assert(known[item])
				local first = entry.first
				local path, holder = kept.path or entry.path, first and holders[first]
				if entry.leads_to then
					-- As a link of its own, since the other one can go.
					before[#before + 1] = archives.text(write_head(set(entry.header, 156, LINK), entry.records, path, entry.leads_to))
				elseif first and not holder then
					-- It's the first of those that are left, so it gets the content.
					holders[first] = path
					local with_content = assert(known[first])
					local records = {}
					--: is(records, Map(String, String))
					for name, value in pairs(with_content.records) do records[name] = value end
					local header = with_content.header
					if kept.is_program ~= nil then header = with_mode(header, kept.is_program) end
					before[#before + 1] = archives.text(write_head(header, records, path, nil))
					before[#before + 1] = archives.part(with_content.content_at, with_content.next_at - with_content.content_at)
				else
					if not first then holders[item] = path end
					local link = text(entry.header, LINK_NAME)
					local leads_to = holder or entry.records.linkpath or link ~= "" and link or nil
					local is_same = kept.path == nil and kept.is_program == nil and (not first or archives.clean(entry.records.linkpath or link) == archives.clean(holder or ""))
					if is_same then before[#before + 1] = archives.part(entry.at, entry.next_at - entry.at)
					else
						local header = entry.header
						if kept.is_program ~= nil then header = with_mode(header, kept.is_program) end
						before[#before + 1] = archives.text(write_head(header, entry.records, item.is == "folder" and path:gsub("/*$", "/") or path, leads_to))
						before[#before + 1] = archives.part(entry.content_at, entry.next_at - entry.content_at)
					end
				end
			end
		end
		local total = 0
		local function after()
			local filled = new and new.is == "file" and not new.same_as and padding(new.content and #new.content or new.size_bytes or 0) or ""
			return { archives.text(filled .. ("\0"):rep(2 * BLOCK)) }
		end
		--: is_function(after, {}, { List(archives.Segment) })
		if new then
			local content_bytes = new.content and #new.content or new.size_bytes or 0
			local same_as, now, records, kind = new.same_as, tools.unix_time(), {}, FILE
			--: is(records, Map(String, String))
			local leads_to, path = new.leads_to, new.path
			if same_as then
				local entry = assert(known[same_as])
				leads_to, kind, content_bytes = holders[entry.first or same_as], SAME_FILE, 0
				if not leads_to then return fail(results.failed("that file isn't in this archive any more")) end
			elseif new.is == "folder" then path, kind, content_bytes = path .. "/", FOLDER, 0
			elseif new.is == "link" then kind, content_bytes = LINK, 0 end
			if content_bytes > LARGEST then records.size = ("%.0f"):format(content_bytes) end
			before[#before + 1] = archives.text(write_head(new_header(kind, (new.is == "folder" or new.is_program) and 493 or new.is == "link" and 511 or 420, content_bytes, math.floor(now)), records, path, leads_to))
			if new.content then before[#before + 1] = archives.text(new.content) end
			if not new.content then total = content_bytes end
		end
		for _, one in ipairs(before) do total = total + one.count_bytes end
		for _, one in ipairs(after()) do total = total + one.count_bytes end
		next_({ before = before, piece = function(piece) return piece end, after = after, size_bytes = total })
	end

	return archives.format({ tools = tools, codec = { name = "tar", needs_size = true, takes_pieces = true, has_links = true, has_programs = true, has_same_files = true, list = list, content = content, write = write, recognize = function(file, told)
		return file.read_part({ from_byte = 0, count_bytes = BLOCK }, function(got) if got.is == "done" then told(results.done(is_header(got.value))) else told(got) end end)
	end } })
end
