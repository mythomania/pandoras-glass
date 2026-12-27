-- What files say inside about themselves (a film's length, a picture's dimensions), read a few at a time and kept, for lists that show it of many files.
-- The reader is the one that the index and the search have (files.finding's ReadProperties), so a value is the same everywhere.
--
--   read_values.new({ reader, at_once, most_kept }) -> a Store. at_once: so many files are read at the same time. most_kept: of so many files it's kept, and up to twice that
--   Store:
--     id(where, name, mark) -> what a file is kept by. where: its folder's address. mark: another text once anything about the file is different, such as its size and
--       when it changed. The reader's version is in it, so another reader reads again
--     known(id) -> its properties; {}: it has none, or can't be read, which isn't tried again; nil: not read yet
--     want(id, get, name, told, is_first): reads it unless it's known, waiting or being read; told() once it's known, later. get(give): give(the files.File), or give(nil) if there is none any more; asked when
--       its turn comes. is_first: before all that wait, as what somebody looks at; else after them
--     waiting() -> how many aren't read yet, with those that are being read
--     stop(): what waits isn't read. What is being read is still kept
--   read_values.named(store, file_of) -> a Named: the same by folder and name. file_of(where, name, give): as `get`
--   Named: known(where, name, mark), want(where, name, mark, told, is_first), stop()
--
-- Kept in memory only: after a restart they are read again.
local file_finding = require("files.finding")
local files = require("files.file")
local property = require("finding.property")

local M = {}

--: local Property = property.Property
--: Options = {
--:   reader = file_finding.ReadProperties,
--:   at_once = Number,
--:   most_kept = Number,
--: }
--: Wanted = {
--:   id = String,
--:   get = Function({ Function({ Optional(files.File) }, {}) }, {}),
--:   name = String,
--:   told = Function({}, {}),
--: }
--: Store = {
--:   id = Function({ String, String, String }, { String }),
--:   known = Function({ String }, { Optional(List(Property)) }),
--:   want = Function({ String, Function({ Function({ Optional(files.File) }, {}) }, {}), String, Function({}, {}), Boolean }, {}),
--:   waiting = Function({}, { Number }),
--:   stop = Function({}, {}),
--: }

--: Named = {
--:   known = Function({ String, String, String }, { Optional(List(Property)) }),
--:   want = Function({ String, String, String, Function({}, {}), Boolean }, {}),
--:   stop = Function({}, {}),
--: }

local NONE = {} --: is(NONE, List(Property))

function M.new(o)
	--: is(o, Options)
	local reader = o.reader
	-- Two ages: when `young` is full it becomes `old`, and what is asked for from `old` is young again.
	local young, old, count = {}, {}, 0 --: is(young, Map(String, List(Property))); is(old, Map(String, List(Property)))
	local asked = {} --: is(asked, Map(String, Boolean))
	-- `first` is taken from its end, `rest` from `from` on.
	local first, rest, from, running = {}, {}, 1, 0 --: is(first, List(Wanted)); is(rest, List(Wanted))

	local function keep(id, all)
		--: is(id, String); is(all, List(Property))
		if young[id] == nil then count = count + 1 end
		young[id] = all
		if count > o.most_kept then old, young, count = young, {}, 0 end
	end
	--: is_function(keep, { String, List(Property) }, {})
	local function known(id)
		--: is(id, String)
		local all = young[id]
		if all then return all end
		all = old[id]
		if all then keep(id, all) end
		return all
	end
	--: is_function(known, { String }, { Optional(List(Property)) })

	local go_on
	local function read(one)
		--: is(one, Wanted)
		local function done(all)
			--: is(all, List(Property))
			keep(one.id, all)
			asked[one.id] = nil
			running = running - 1
			one.told()
			go_on()
		end
		--: is_function(done, { List(Property) }, {})
		running = running + 1
		one.get(function(file)
			if not file then return done(NONE) end
			reader.read(file, one.name, function(got) done(got.is == "done" and got.value or NONE) end)
		end)
	end
	--: is_function(read, { Wanted }, {})
	go_on = function()
		while running < o.at_once do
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
			if asked[one.id] and not known(one.id) then read(one) end
		end
	end
	--: is_function(go_on, {}, {})

	local own = { id = function(where, name, mark) return reader.version .. "\0" .. where .. "\0" .. name .. "\0" .. mark end, known = known, want = function(id, get, name, told, is_first)
		if known(id) then return end
		if asked[id] and not is_first then return end
		local was_asked = asked[id]
		asked[id] = true
		local one = { id = id, get = get, name = name, told = told } --: is(one, Wanted)
		if is_first then first[#first + 1] = one elseif not was_asked then rest[#rest + 1] = one end
		go_on()
	end, waiting = function()
		local n = 0
		for _ in pairs(asked) do n = n + 1 end
		return n
	end, stop = function()
		for _, one in ipairs(first) do asked[one.id] = nil end
		for i = from, #rest do
			local one = rest[i]
			if one then asked[one.id] = nil end
		end
		first, rest, from = {}, {}, 1
	end } --: is(own, Store)
	return own
end
--: is_function(M.new, { Options }, { Store })

function M.named(store, file_of)
	--: is(store, Store); is(file_of, Function({ String, String, Function({ Optional(files.File) }, {}) }, {}))
	local own = { known = function(where, name, mark) return store.known(store.id(where, name, mark)) end, want = function(where, name, mark, told, is_first)
		store.want(store.id(where, name, mark), function(give) file_of(where, name, give) end, name, told, is_first)
	end, stop = store.stop } --: is(own, Named)
	return own
end
--: is_function(M.named, { Store, Function({ String, String, Function({ Optional(files.File) }, {}) }, {}) }, { Named })

return M
