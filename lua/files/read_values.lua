-- What files say inside about themselves (a film's length, a picture's dimensions), for lists that show it of many files: taken from an index where one has read the file, else read a few
-- at a time and kept. The reader is the one that the index and the search have (files.file_search's ReadProperties), so a value is the same everywhere.
--
--   read_values.new(options) -> a Named. options:
--     tools: now_ms, wake. reader. names: the properties that lists show; others aren't kept
--     file_of(where, name, give): give(the files.File), or give(nil) if there is none any more; asked when its turn comes
--     at_once: so many files are read at the same time. most_kept: of so many files it's kept in memory; beyond that, the folders that weren't asked about for the longest are forgotten
--     indexed(where, wanted, told): what an index has read of these files of one folder. wanted: name and mark of each. told(found): by the number in `wanted`, the properties of each that the
--       index has read as it is by this mark, with this reader; told(nil): no index has the folder. nil: there are no indexes
--     saved: read() -> what `write` got last, also before a restart, or nil. write(bytes). nil: nothing is kept across restarts. most_saved: of so many files at most
--   Named, by folder and name:
--     known(where, name, mark) -> its properties; {}: it has none, or can't be read, which isn't tried again; nil: not known yet. where: its folder's address. mark: another text once
--       anything about the file is different, such as its size and when it changed: what is known of it by another mark is never told
--     want(where, name, mark, told, is_first): finds it out unless it's known or on its way; told() once it's known, later. is_first: before all that wait, as what somebody looks at; else after them
--     stop(): what waits isn't read. What is being read is still kept
--
-- One copy outside of memory: what an index has isn't saved here, and what was saved is dropped once an index turns out to have it. Saved is only what was read with this reader and
-- these names: a file from another version of either is ignored.
local file_search = require("files.file_search")
local files = require("files.file")
local property = require("search.property")
local index_protocol = require("search.index_protocol")

local M = {}

--: local Property = property.Property
--: Tools = {
--:   now_ms = Function({}, { Number }),
--:   schedule = Function({ Function({}, {}), Optional(Number) }, {}),
--: }
--: Asked = {
--:   name = String,
--:   version_tag = String,
--: }
--: Saved = {
--:   read = Function({}, { Optional(String) }),
--:   write = Function({ String }, {}),
--: }
--: Options = {
--:   event_loop = Tools,
--:   reader = file_search.PropertyReader,
--:   names = List(String),
--:   find_file = Function({ String, String, Function({ Optional(files.File) }, {}) }, {}),
--:   max_concurrent_reads = Number,
--:   most_kept = Number,
--:   indexed = Optional(Function({ String, List(Asked), Function({ Optional(Map(Number, List(Property))) }, {}) }, {})),
--:   cache_storage = Optional(Saved),
--:   most_saved = Number,
--: }
-- from: "index": an index has it. "read": it was read here. "saved": it was read before a restart, and no index was asked about it since. "failed": it couldn't be read
--: Entry = {
--:   mark = String,
--:   properties = List(Property),
--:   from = String,
--: }
-- used: larger for the one that was asked about later
--: Folder = {
--:   files = Map(String, Entry),
--:   count = Number,
--:   used = Number,
--: }
-- is_check: it's known already, and the index is only asked whether it has it too. is_begun: it's being read, or was
--: Wanted = {
--:   id = String,
--:   where = String,
--:   name = String,
--:   mark = String,
--:   told = Function({}, {}),
--:   is_first = Boolean,
--:   is_check = Boolean,
--:   is_begun = Boolean,
--: }
--: FilePropertyCache = {
--:   find_cached_properties = Function({ String, String, String }, { Optional(List(Property)) }),
--:   request_properties = Function({ String, String, String, Function({}, {}), Boolean }, {}),
--:   cancel_queued_reads = Function({}, {}),
--: }

local NONE = {} --: is(NONE, List(Property))
-- The first text of a saved file. Another one when the file is laid out differently.
local FORMAT = "read values 1"
-- So many files of a folder are asked of an index at once, and what was read is saved this long after it came (ms).
local ASKED_AT_ONCE, SAVE_MS = 256, 5000

function M.new(o)
	--: is(o, Options)
	--: returns(FilePropertyCache)
	local tools, reader, indexed, saved = o.event_loop, o.reader, o.indexed, o.cache_storage
	local wanted_names = {} --: is(wanted_names, Set(String))
	for _, name in ipairs(o.names) do wanted_names[name] = true end
	local version = reader.reader_version .. "\0" .. table.concat(o.names, " ")
	local folders, count, uses = {}, 0, 0 --: is(folders, Map(String, Folder))
	local is_loaded, is_saving = saved == nil, false
	local asked = {} --: is(asked, Map(String, Wanted))
	-- `first` is taken from its end, `rest` from `from` on.
	local first, rest, from, running = {}, {}, 1, 0 --: is(first, List(Wanted)); is(rest, List(Wanted))
	-- What an index is asked about next, by folder. `stops` counts the calls of `stop`: what an index doesn't have is only read if there was none since.
	local asking, is_asking, stops = {}, false, 0 --: is(asking, Map(String, List(Wanted)))

	local function only_wanted(all)
		--: is(all, List(Property))
		--: returns(List(Property))
		local properties = {} --: is(properties, List(Property))
		for _, one in ipairs(all) do if wanted_names[one.name] then properties[#properties + 1] = one end end
		return properties
	end

	local function folder_of(where)
		--: is(where, String)
		--: returns(Folder)
		local folder = folders[where] or { files = {}, count = 0, used = 0 } --: is(folder, Folder)
		uses = uses + 1
		folder.used = uses
		folders[where] = folder
		return folder
	end

	local function by_use()
		--: returns(List(String))
		local all = {} --: is(all, List(String))
		for where in pairs(folders) do all[#all + 1] = where end
		table.sort(all, function(a, b)
			local folder, other_folder = folders[a], folders[b]
			return (folder and folder.used or 0) < (other_folder and other_folder.used or 0)
		end)
		return all
	end

	local function load()
		--: returns()
		is_loaded = true
		local bytes = saved and saved.read()
		local list = bytes and index_protocol.decode_texts(bytes) or {}
		if list[1] ~= FORMAT or list[2] ~= version then return end
		local taker = index_protocol.create_reader(list, 3)
		for _ = 1, taker.read_next_number() do
			local folder = folder_of(taker.read_next_text())
			for _ = 1, taker.read_next_number() do
				local name, mark = taker.read_next_text(), taker.read_next_text()
				folder.files[name] = { mark = mark, properties = taker.read_next_properties(), from = "saved" }
				folder.count, count = folder.count + 1, count + 1
			end
		end
	end

	-- The folders that were asked about last come first, up to most_saved files.
	local function save()
		--: returns()
		is_saving = false
		if not saved then return end
		local out, all, left, said = { FORMAT, version, "" }, by_use(), o.most_saved, 0 --: is(out, List(String))
		for i = #all, 1, -1 do
			local where = all[i] or ""
			local folder = folders[where]
			local names = {} --: is(names, List(String))
			for name, entry in pairs(folder and folder.files or {}) do
				if (entry.from == "read" or entry.from == "saved") and #names < left then names[#names + 1] = name end
			end
			if #names == 0 or not folder then continue end
			left, said = left - #names, said + 1
			out[#out + 1], out[#out + 2] = where, tostring(#names)
			for _, name in ipairs(names) do
				local entry = folder.files[name]
				if not entry then continue end
				out[#out + 1], out[#out + 2] = name, entry.mark
				index_protocol.append_properties(out, entry.properties)
			end
		end
		out[3] = tostring(said)
		saved.write(index_protocol.encode_texts(out))
	end
	local function save_soon()
		--: returns()
		if is_saving or not saved then return end
		is_saving = true
		tools.schedule(save, tools.now_ms() + SAVE_MS)
	end

	local function keep(where, name, mark, all, how)
		--: is(where, String); is(name, String); is(mark, String); is(all, List(Property)); is(how, String)
		--: returns()
		local folder = folder_of(where)
		local before = folder.files[name]
		if not before then folder.count, count = folder.count + 1, count + 1 end
		folder.files[name] = { mark = mark, properties = all, from = how }
		if how == "read" or before and (before.from == "read" or before.from == "saved") then save_soon() end
		if count <= o.most_kept then return end
		for _, other in ipairs(by_use()) do
			local gone = folders[other]
			if other == where or not gone then continue end
			folders[other], count = nil, count - gone.count
			if count <= o.most_kept * 0.75 then break end
		end
	end

	local function entry_of(where, name, mark)
		--: is(where, String); is(name, String); is(mark, String)
		--: returns(Optional(Entry))
		if not is_loaded then load() end
		local folder = folders[where]
		local entry = folder and folder.files[name]
		if not folder or not entry or entry.mark ~= mark then return nil end
		uses = uses + 1
		folder.used = uses
		return entry
	end

	local go_on
	local function read(one)
		--: is(one, Wanted)
		--: returns()
		local function done(all, how)
			--: is(all, List(Property)); is(how, String)
			--: returns()
			keep(one.where, one.name, one.mark, all, how)
			asked[one.id] = nil
			running = running - 1
			one.told()
			go_on()
		end
		running = running + 1
		o.find_file(one.where, one.name, function(file)
			if not file then return done(NONE, "failed") end
			reader.read_properties(file, one.name, function(got) if got.discriminator == "done" then done(only_wanted(got.value or NONE), "read") else done(NONE, "failed") end end)
		end)
	end
	go_on = function()
		--: returns()
		while running < o.max_concurrent_reads do
			local one = table.remove(first)
			if not one then
				one = rest[from]
				if not one then
					rest, from = {}, 1
					return
				end
				from = from + 1
			end
			-- Something that waited among the rest and was then asked for first is read once.
			if asked[one.id] == one and not one.is_begun then
				one.is_begun = true
				read(one)
			end
		end
	end

	local function ask_index()
		--: returns()
		is_asking = false
		local all, ask = asking, indexed
		asking = {}
		if not ask then return end
		for where, list in pairs(all) do
			for at = 1, #list, ASKED_AT_ONCE do
				local some, names, since = {}, {}, stops --: is(some, List(Wanted)); is(names, List(Asked))
				for i = at, math.min(#list, at + ASKED_AT_ONCE - 1) do
					local one = list[i]
					if one then some[#some + 1], names[#names + 1] = one, { name = one.name, version_tag = one.mark } end
				end
				ask(where, names, function(found)
					for i, one in ipairs(some) do
						local properties = found and found[i]
						if one.is_check then
							local entry = entry_of(one.where, one.name, one.mark)
							if properties and entry and entry.from ~= "index" then
								entry.from = "index"
								save_soon()
							end
						elseif asked[one.id] ~= one then continue
						elseif properties then
							keep(one.where, one.name, one.mark, only_wanted(properties), "index")
							asked[one.id] = nil
							one.told()
						elseif since ~= stops then asked[one.id] = nil
						elseif one.is_first then first[#first + 1] = one
						else rest[#rest + 1] = one end
					end
					go_on()
				end)
			end
		end
	end
	local function ask_index_soon(one)
		--: is(one, Wanted)
		--: returns()
		local list = asking[one.where] or {} --: is(list, List(Wanted))
		list[#list + 1] = one
		asking[one.where] = list
		if is_asking then return end
		is_asking = true
		tools.schedule(ask_index, tools.now_ms())
	end

	local own = { find_cached_properties = function(where, name, mark)
		local entry = entry_of(where, name, mark)
		return entry and entry.properties
	end, request_properties = function(where, name, mark, callback, is_first)
		local entry = entry_of(where, name, mark)
		if entry then
			if entry.from == "saved" then
				entry.from = "read"
				if indexed then ask_index_soon({ id = "", where = where, name = name, mark = mark, told = callback, is_first = false, is_check = true, is_begun = false }) end
			end
			return
		end
		local id = where .. "\0" .. name
		local before = asked[id]
		if before and before.mark == mark then
			-- What waits among the rest goes first; what the index is being asked about goes first after that.
			if not is_first or before.is_first then return end
			before.is_first = true
			for i = from, #rest do
				if rest[i] == before then
					first[#first + 1] = before
					go_on()
					break
				end
			end
			return
		end
		local one = { id = id, where = where, name = name, mark = mark, told = callback, is_first = is_first, is_check = false, is_begun = false } --: is(one, Wanted)
		asked[id] = one
		if indexed then return ask_index_soon(one) end
		if is_first then first[#first + 1] = one else rest[#rest + 1] = one end
		go_on()
	end, cancel_queued_reads = function()
		stops = stops + 1
		for _, one in ipairs(first) do if asked[one.id] == one then asked[one.id] = nil end end
		for i = from, #rest do
			local one = rest[i]
			if one and asked[one.id] == one then asked[one.id] = nil end
		end
		for _, list in pairs(asking) do
			for i = #list, 1, -1 do
				local one = list[i]
				if one and not one.is_check then
					if asked[one.id] == one then asked[one.id] = nil end
					table.remove(list, i)
				end
			end
		end
		first, rest, from = {}, {}, 1
	end } --: is(own, FilePropertyCache)
	return own
end

return M
