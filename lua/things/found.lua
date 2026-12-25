-- The lists that a store finds, as sources for views (ui.control). Each holds the numbers of its things in their order, 4 bytes for
-- each, so any place in it is there at once.
--
-- A list of very many things can take longer to make than anybody should wait. So it's made in pieces, a few when it's asked for the
-- first time, which is all of it for some thousand things, and the others by `work`:
--   Until it's done, it has what was found so far, from the beginning: it only grows at its end.
--   After a change it's right again at once. Only if very much was changed, or it's to be sorted by something new, it stays as it was
--     until the new one is done; then things can be in it that don't belong there any more.
--   What was never sorted by a field is in the order of the titles until it is (kept:tidy).
--
--   found.new(kept, memory, now_ms, later, tidy) -> lists. now_ms: a clock of which only differences count. later(): called when there is
--     something for `work`; tidy(): for kept:tidy
--   lists:find(wanted) -> Result, whose keys are ids. Of an id that `can_reach` refuses it says as much as of one that nothing has: its
--     name or its place would tell what the list is sorted by
--   lists:past(wanted, change) -> Result: as it was after that change
--   lists:work(ms) -> whether there is more to do. Goes on with what was asked for last
--   Wanted: kind, order: names, which may not be used yet; nil: any, and the title. links: field and id of what it links to.
--     words: folded, "" for any. root: only this thing and what is on it; then nothing else is looked at, so not even the time that it
--       takes says anything about the rest of the store
--     fits(thing, at) -> whether it belongs in it. can_reach(thing): whether anything may be said about it, fitting or not
local controls = require("ui.control")
local kept_things = require("things.kept")
local memories = require("bind.memory")
local rows = require("things.rows")

local M = {}

-- is_done: whether it's all of it. A reader is told when that changes, or when there is more
--: Result = { count = Function({}, { Number }), key_at = Function({ Number }, { Optional(String) }), index_of = Function({ String }, { Optional(Number), Boolean }), name = Function({ String }, { String }), is_done = Function({}, { Boolean }), is_far = Optional(Boolean) }
--: extends(Result, controls.Source)
--: Wanted = { kind = Optional(String), order = Optional(String), links = Map(String, String), words = String, root = Optional(String),
--:     fits = Function({ Number, Optional(Number) }, { Boolean }), can_reach = Function({ Number }, { Boolean }) }
--: local Sorted = kept_things.Sorted
--: Things = { things = memories.UInt32s, count = Number }
-- step() -> whether it's done. into: what it has made so far
--: Job = { step = Function({}, { Boolean }), into = Things, order = Number, version = Number }
-- What gives things in their order: first() -> the next one, nil for none; next(): goes on to the one after it
--: Stream = { first = Function({}, { Optional(Sorted) }), next = Function({}, {}) }

-- few: after a change of at most so many things, they are put where they belong at once.
-- rows, walked, read: how much one step does: rows of a table, things of a list, things that have to be read one by one. Each is far below
--   a millisecond, or a few for what has to be read.
-- first: what is done at once when a list is first asked for: so many steps, but not for longer than MOST_FIRST_MS, and more until FIRST_MS.
-- A test makes them small.
M.AMOUNTS = { few = 64, rows = 2000, walked = 50000, read = 50, first = 6 }
local AMOUNTS = M.AMOUNTS
local FIRST_MS, MOST_FIRST_MS = 4, 12
-- How often who shows a list that isn't done is told of what is new in it (ms).
local TOLD_MS = 50
-- So many lists of all things of a kind are kept, as searches begin with them.
local BASES = 6

local Found = {}
Found.__index = Found
--: Base = { name = String, list = Found }
local Lists = {}
Lists.__index = Lists

function M.new(kept, memory, now_ms, later, tidy)
	--: is(kept, kept_things.Kept)
	--: is(memory, memories.Memory)
	--: is(now_ms, Function({}, { Number }))
	--: is(later, Function({}, {}))
	--: is(tidy, Function({}, {}))
	local all, bases = weak_map(), {}
	--: is(all, Map(Found, Number))
	--: is(bases, List(Base))
	-- all: those that aren't done, or not in the order that's wanted, and when they were last asked for, as a count. bases: the last ones asked for
	return setmetatable({ kept = kept, memory = memory, now_ms = now_ms, later = later, tidy = tidy, all = all, bases = bases, asked = 0, made = 0 }, Lists)
end
--: is_function(M.new, { kept_things.Kept, memories.Memory, Function({}, { Number }), Function({}, {}), Function({}, {}) }, { Lists })

-- Things ------------------------------------------------------------------------------------------------------------------

local function none(memory)
	--: is(memory, memories.Memory)
	local things = { things = memory.UInt32s(64), count = 0 }
	--: is(things, Things)
	return things
end
--: is_function(none, { memories.Memory }, { Things })

local function make_room(memory, list, count)
	--: is(memory, memories.Memory)
	--: is(list, Things)
	--: is(count, Number)
	if count <= list.things:size() then return end
	local larger = memory.UInt32s(count * 2)
	larger:copy(0, list.things, 0, list.count)
	list.things = larger
end

local function add(memory, list, thing)
	--: is(memory, memories.Memory)
	--: is(list, Things)
	--: is(thing, Number)
	if list.count == list.things:size() then make_room(memory, list, list.count + 1) end
	list.things:set(list.count, thing)
	list.count = list.count + 1
end

-- How many come before this one. by_of(thing): what those in it are sorted by.
local function place_for(list, one, by_of)
	--: is(list, Things)
	--: is(one, Sorted)
	--: is(by_of, Function({ Number }, { rows.Value }))
	local low, high = 0, list.count
	while low < high do
		local middle = math.floor((low + high) / 2)
		local other = list.things:get(middle)
		if kept_things.comes_before(by_of(other), other, one.by, one.thing) then low = middle + 1 else high = middle end
	end
	return low
end

-- Takes a few out.
local function take_out(list, few)
	--: is(list, Things)
	--: is(few, Map(Number, Boolean))
	local things, to, from = list.things, 0, 0
	-- What stays is moved together, as whole parts between those that go.
	for i = 0, list.count - 1 do
		if few[things:get(i)] then
			if to ~= from then things:copy(to, things, from, i - from) end
			to, from = to + i - from, i + 1
		end
	end
	if to ~= from then things:copy(to, things, from, list.count - from) end
	list.count = to + list.count - from
end

local function before(a, b)
	--: is(a, Sorted)
	--: is(b, Sorted)
	return kept_things.comes_before(a.by, a.thing, b.by, b.thing)
end

-- Puts a few in, which aren't in it.
local function put_in(memory, list, few, by_of)
	--: is(memory, memories.Memory)
	--: is(list, Things)
	--: is(few, List(Sorted))
	--: is(by_of, Function({ Number }, { rows.Value }))
	table.sort(few, before)
	local places = {}
	--: is(places, List(Number))
	for i, one in ipairs(few) do places[i] = place_for(list, one, by_of) end
	make_room(memory, list, list.count + #few)
	local things, last = list.things, list.count
	-- From the end, so that nothing is moved over what has to be moved still.
	for i = #few, 1, -1 do
		local place, one = places[i] or 0, few[i]
		things:copy(place + i, things, place, last - place)
		if one then things:set(place + i - 1, one.thing) end
		last = place
	end
	list.count = list.count + #few
end

-- Of what is in it several times only the first.
local function each_once(memory, list, newest)
	--: is(memory, memories.Memory)
	--: is(list, Things)
	--: is(newest, Number)
	local seen, things, to = memory.Bytes(newest + 1), list.things, 0
	for i = 0, list.count - 1 do
		local thing = things:get(i)
		if seen:get(thing) == 0 then
			seen:set(thing, 1)
			things:set(to, thing)
			to = to + 1
		end
	end
	list.count = to
end

-- Sorting in pieces -------------------------------------------------------------------------------------------------------

-- The things of a kind, from the table that has them sorted.
local function stored(kept, kind, field)
	--: is(kept, kept_things.Kept)
	--: is(kind, Number); is(field, Number)
	local page, at, last = {}, 1, nil
	--: is(page, List(Sorted))
	--: is(last, Optional(Sorted))
	local is_end = false
	local function fill()
		if at <= #page or is_end then return end
		local next_page = {}
		--: is(next_page, List(Sorted))
		kept:in_order(kind, field, last, math.ceil(AMOUNTS.rows / 4), function(thing, by)
			local one = { thing = thing, by = by() }
			--: is(one, Sorted)
			next_page[#next_page + 1] = one
		end)
		page, at, last, is_end = next_page, 1, next_page[#next_page], #next_page == 0
	end
	local stream = { first = function()
			fill()
			return page[at]
		end, next = function() at = at + 1 end }
	--: is(stream, Stream)
	return stream
end
--: is_function(stored, { kept_things.Kept, Number, Number }, { Stream })

-- Things that nothing has sorted: added one by one, they are streams of a few hundred each.
local function sorter()
	local streams, run = {}, {}
	--: is(streams, List(Stream))
	--: is(run, List(Sorted))
	local function finish()
		local sorted, at = run, 1
		table.sort(sorted, before)
		local stream = { first = function() return sorted[at] end, next = function() at = at + 1 end }
		--: is(stream, Stream)
		if #sorted > 0 then streams[#streams + 1] = stream end
		run = {}
	end
	return { add = function(one)
			--: is(one, Sorted)
			run[#run + 1] = one
			if #run == 500 then finish() end
		end, streams = function()
			finish()
			return streams
		end }
end
--: is_function(sorter, {}, { { add = Function({ Sorted }, {}), streams = Function({}, { List(Stream) }) } })

-- Several streams as one.
local function merged(streams)
	--: is(streams, List(Stream))
	-- A heap: each comes before the two at twice its place. So with many streams, few are looked at for each thing.
	local heap = {}
	--: is(heap, List({ one = Sorted, stream = Stream }))
	local function sink(i)
		--: is(i, Number)
		while true do
			local least, at = heap[i], i
			for child = 2 * i, 2 * i + 1 do
				local other = heap[child]
				if other and least and before(other.one, least.one) then least, at = other, child end
			end
			local moved = heap[i]
			if at == i or not least or not moved then return end
			heap[i], heap[at], i = least, moved, at
		end
	end
	for _, stream in ipairs(streams) do
		local one = stream.first()
		if one then heap[#heap + 1] = { one = one, stream = stream } end
	end
	for i = math.floor(#heap / 2), 1, -1 do sink(i) end
	local stream = { first = function()
			local top = heap[1]
			return top and top.one
		end, next = function()
			local top = heap[1]
			if not top then return end
			top.stream.next()
			local one = top.stream.first()
			if one then
				top.one = one
			else
				local last = table.remove(heap)
				if last and heap[1] then heap[1] = last end
			end
			sink(1)
		end }
	--: is(stream, Stream)
	return stream
end
--: is_function(merged, { List(Stream) }, { Stream })

-- Jobs --------------------------------------------------------------------------------------------------------------------

local base_of

local function job(self, order, step, into)
	--: is(self, Found)
	--: is(order, Number)
	--: is(step, Function({}, { Boolean }))
	--: is(into, Things)
	return { step = step, into = into, order = order, version = self.lists.kept.changes.version }
end
--: is_function(job, { Found, Number, Function({}, { Boolean }), Things }, { Job })

-- All of a kind, or all: they are sorted already.
local function read_all(self, kinds, order)
	--: is(self, Found)
	--: is(kinds, List(Number))
	--: is(order, Number)
	local kept, memory = self.lists.kept, self.lists.memory
	local into, kind = none(memory), kinds[1]
	if not kind then return job(self, order, function() return true end, into) end
	if #kinds == 1 then
		local last = nil
		--: is(last, Optional(Sorted))
		return job(self, order, function()
			local count = 0
			kept:in_order(kind, order, last, AMOUNTS.rows, function(thing, by)
				count = count + 1
				add(memory, into, thing)
				if count == AMOUNTS.rows then last = { thing = thing, by = by() } end
			end)
			return count < AMOUNTS.rows
		end, into)
	end
	local streams, all = {}, nil
	--: is(streams, List(Stream))
	--: is(all, Optional(Stream))
	return job(self, order, function()
		local next_kind = kinds[#streams + 1]
		if next_kind then
			streams[#streams + 1] = stored(kept, next_kind, order)
			return false
		end
		local stream = all or merged(streams)
		all = stream
		for _ = 1, math.ceil(AMOUNTS.rows / 4) do
			local one = stream.first()
			if not one then return true end
			add(memory, into, one.thing)
			stream.next()
		end
		return false
	end, into)
end

-- A job begins with another list as that is by now, which can be sorted by something else than when the job began: something new can be
-- in it that was never sorted by what's wanted.
local function take_order(self, from)
	--: is(self, Found)
	--: is(from, Found)
	local own = self.job
	if own then own.order = from.order end
	self.is_sorted = from.is_sorted
end

-- Those of a list that are in some sets.
local function choose(self, base, order)
	--: is(self, Found)
	--: is(base, Found)
	--: is(order, Number)
	local kept, memory, wanted = self.lists.kept, self.lists.memory, self.wanted
	local into, size = none(memory), kept:newest() + 1
	local gather, sets = {}, {}
	--: is(gather, List(Function({}, { Boolean })))
	--: is(sets, List(memories.Bytes))
	-- Fills a set by pages: page(after) -> the last number, nil if there are no more.
	local function fill(page)
		--: is(page, Function({ Number, memories.Bytes }, { Optional(Number) }))
		local set, last = memory.Bytes(size), 0
		sets[#sets + 1] = set
		gather[#gather + 1] = function()
			local reached = page(last, set)
			last = reached or last
			return reached == nil
		end
	end
	local function mark(set, list)
		--: is(set, memories.Bytes)
		--: is(list, List(Number))
		for _, thing in ipairs(list) do if thing < size then set:set(thing, 1) end end
		return #list == AMOUNTS.rows and list[AMOUNTS.rows] or nil
	end
	--: is_function(mark, { memories.Bytes, List(Number) }, { Optional(Number) })
	for field, id in pairs(wanted.links) do
		local name, target = kept:name(field), kept:find(id)
		if not name or not target then return job(self, order, function() return true end, into) end
		fill(function(after, set) return mark(set, kept:linking(name, target, after, AMOUNTS.rows)) end)
	end
	local words, unread = wanted.words, nil
	--: is(unread, Optional(memories.Bytes))
	-- Of longer ones, the index finds more than there is.
	local start = kept_things.beginning(words, kept_things.FOUND)
	if words ~= "" then
		fill(function(after, set)
			local count, last = 0, 0
			kept:matching(start, after, AMOUNTS.rows, function(number, thing)
				count, last = count + 1, number
				if thing < size then set:set(thing, 1) end
			end)
			return count == AMOUNTS.rows and last or nil
		end)
		-- After the words: what is read meanwhile was unread then, or is found in the index, or both.
		local set, last = memory.Bytes(size), 0
		unread = set
		table.insert(gather, 1, function()
			local reached = mark(set, kept:unread(last, AMOUNTS.rows))
			last = reached or last
			return reached == nil
		end)
	end
	local at, from, count = 1, 0, 0
	local source = none(memory)
	return job(self, order, function()
		local next_page = gather[at]
		if next_page then
			if next_page() then at = at + 1 end
			return false
		end
		if at == #gather + 1 then
			-- As the list is now, whatever happens to it later.
			if not base:is_whole() then
				base:step()
				return false
			end
			source.things, source.count, at = memory.UInt32s(math.max(base.shown.count, 1)), base.shown.count, at + 1
			source.things:copy(0, base.shown.things, 0, source.count)
			take_order(self, base)
			return false
		end
		local things, looked_at = source.things, 0
		count = math.min(source.count, from + AMOUNTS.walked)
		while from < count and looked_at < AMOUNTS.read do
			local thing = things:get(from)
			from = from + 1
			local is_in, is_sure = true, #start == #words
			for i = 1, #sets do
				local set = sets[i]
				-- The words are the last set. What isn't read yet has to be looked at.
				if set and (thing >= size or set:get(thing) == 0) then
					is_in = is_in and i == #sets and unread ~= nil and (thing >= size or unread:get(thing) == 1)
					is_sure = false
				elseif set and i == #sets and unread and unread:get(thing) == 1 then
					is_sure = false
				end
			end
			if is_in and not is_sure then
				looked_at = looked_at + 1
				is_in = wanted.fits(thing, nil)
			end
			if is_in then add(memory, into, thing) end
		end
		return from >= source.count
	end, into)
end
--: is_function(choose, { Found, Found, Number }, { Job })

-- Puts all that a stream gives into a list.
local function pour(memory, streams, into)
	--: is(memory, memories.Memory)
	--: is(streams, List(Stream))
	--: is(into, Things)
	local stream = merged(streams)
	return function()
		for _ = 1, AMOUNTS.rows do
			local one = stream.first()
			if not one then return true end
			add(memory, into, one.thing)
			stream.next()
		end
		return false
	end
end
--: is_function(pour, { memories.Memory, List(Stream), Things }, { Function({}, { Boolean }) })

-- What is on a thing, found from there, and what is on that.
local function walk(self, root, order)
	--: is(self, Found)
	--: is(root, String)
	--: is(order, Number)
	local kept, memory, fits = self.lists.kept, self.lists.memory, self.wanted.fits
	local into, sort, of, top = none(memory), sorter(), kept:name("of"), kept:find(root)
	if not top then return job(self, order, function() return true end, into) end
	local found, known, at, read, last = { top }, { [top] = true }, 1, 0, 0
	--: is(known, Map(Number, Boolean))
	local finish = nil
	--: is(finish, Optional(Function({}, { Boolean })))
	return job(self, order, function()
		if finish then return finish() end
		-- As many are looked at as can be, then what is on the next one is asked for.
		for _ = 1, AMOUNTS.read do
			local thing = found[read + 1]
			if not thing then break end
			read = read + 1
			if fits(thing, nil) then sort.add({ thing = thing, by = kept:sorted_by(thing, order, nil) }) end
		end
		local thing = found[at]
		if read < #found then return false end
		if thing and of then
			local parts = kept:linking(of, thing, last, AMOUNTS.read)
			for _, part in ipairs(parts) do
				if not known[part] and self.wanted.can_reach(part) then found[#found + 1], known[part] = part, true end
			end
			last = parts[AMOUNTS.read] or 0
			if not parts[AMOUNTS.read] then at = at + 1 end
			return false
		end
		finish = pour(memory, sort.streams(), into)
		return false
	end, into)
end
--: is_function(walk, { Found, String, Number }, { Job })

-- How a list was after a change: as it is now, without all that was changed since, and with what of that belonged there then.
local function look_back(self, now, change, order)
	--: is(self, Found)
	--: is(now, Found)
	--: is(change, Number)
	--: is(order, Number)
	local kept, memory, fits = self.lists.kept, self.lists.memory, self.wanted.fits
	local into, sort, changed, marked = none(memory), sorter(), {}, {}
	--: is(changed, List(Number))
	--: is(marked, Map(Number, Boolean))
	local part, read, last, from, source = 1, 0, 0, 0, none(memory)
	local stream = nil
	--: is(stream, Optional(Stream))
	-- By what they were sorted by when the list was taken, as they can change later.
	local function by_of(thing)
		--: is(thing, Number)
		return kept:sorted_by(thing, order, last)
	end
	--: is_function(by_of, { Number }, { rows.Value })
	return job(self, order, function()
		if part == 1 then
			if not now:is_whole() then
				now:step()
				return false
			end
			source.things, source.count = memory.UInt32s(math.max(now.shown.count, 1)), now.shown.count
			source.things:copy(0, now.shown.things, 0, source.count)
			take_order(self, now)
			order, last, part, from = now.order, kept.seen, 2, change
		elseif part == 2 then
			local reached = kept:changed_since(from, last, AMOUNTS.read, function(thing)
				--: is(thing, Number)
				if not marked[thing] then changed[#changed + 1], marked[thing] = thing, true end
			end)
			if reached then from = reached else part = 3 end
		elseif part == 3 then
			for _ = 1, AMOUNTS.read do
				local thing = changed[read + 1]
				if not thing then break end
				read = read + 1
				if fits(thing, change) then sort.add({ thing = thing, by = kept:sorted_by(thing, order, change) }) end
			end
			if read == #changed then stream, part, from = merged(sort.streams()), 4, 0 end
		else
			local sorted = stream
			for _ = 1, AMOUNTS.read do
				local one = sorted and sorted.first()
				-- Without a next one, all that is left, but not in one step.
				local place = one and place_for(source, one, by_of) or source.count
				local most = math.min(place, from + AMOUNTS.walked)
				for i = from, most - 1 do
					local thing = source.things:get(i)
					if not marked[thing] then add(memory, into, thing) end
				end
				from = math.max(from, most)
				if from < place then return false end
				if not one then return true end
				add(memory, into, one.thing)
				if sorted then sorted.next() end
			end
		end
		return false
	end, into)
end
--: is_function(look_back, { Found, Found, Number, Number }, { Job })

-- Lists -------------------------------------------------------------------------------------------------------------------

-- The kinds that a list can have, and by what they can be sorted now -> kinds, field, whether that is what's wanted, and
-- what is
local function sorting(self)
	--: is(self, Found)
	local kept, wanted = self.lists.kept, self.wanted
	local kinds, title = {}, kept:name("title") or 0
	--: is(kinds, List(Number))
	local order = wanted.order and kept:name(wanted.order) or title
	if wanted.root then return kinds, order, true, order end
	if wanted.kind then
		local kind = kept:name(wanted.kind)
		if kind and #kept:fields(kind) > 0 then kinds[1] = kind end
	else
		kinds = kept:kinds()
	end
	local is_sorted = true
	for _, kind in ipairs(kinds) do
		if not kept:is_sorted(kind, order) then
			is_sorted = false
			if not kept:is_being_sorted(kind, order) then
				kept:sort(kind, order)
				self.lists.tidy()
				self.lists.later()
			end
			is_sorted = kept:is_sorted(kind, order) and is_sorted
		end
	end
	return kinds, is_sorted and order or title, is_sorted, order
end
--: is_function(sorting, { Found }, { List(Number), Number, Boolean, Number })

local function begin(self)
	--: is(self, Found)
	local wanted, change = self.wanted, self.change
	local kinds, order, is_sorted = sorting(self)
	self.is_sorted = is_sorted
	local base = self.base
	if change and base then
		self.job = look_back(self, base, change, order)
	elseif wanted.root then
		self.job = walk(self, wanted.root, order)
	elseif base then
		self.job = choose(self, base, order)
	else
		self.job = read_all(self, kinds, order)
	end
	self.lists.all[self] = self.lists.asked
	self.lists.later()
end

local function by_now(self)
	--: is(self, Found)
	local kept, order = self.lists.kept, self.order
	return function(thing)
		--: is(thing, Number)
		return kept:sorted_by(thing, order, nil)
	end
end
--: is_function(by_now, { Found }, { Function({ Number }, { rows.Value }) })

-- The things that were written to after a version, or nil if they're too many or can matter for others.
local function changed_after(self, version)
	--: is(self, Found)
	--: is(version, Number)
	local kept, few, count = self.lists.kept, {}, 0
	--: is(few, Map(Number, Boolean))
	local keys = kept.changes:since(version)
	if not keys then return nil end
	for _, key in ipairs(keys) do
		-- What isn't an id says that something was put on a thing, or is about undo.
		if key:find("/", 1, true) then
			if self.wanted.root and key:sub(1, 6) == "parts/" then return nil end
		else
			local thing = kept:find(key)
			if thing and not few[thing] then few[thing], count = true, count + 1 end
			if count > AMOUNTS.few then return nil end
		end
	end
	return few
end
--: is_function(changed_after, { Found, Number }, { Optional(Map(Number, Boolean)) })

-- Puts what was changed where it belongs now.
local function put_right(self, few)
	--: is(self, Found)
	--: is(few, Map(Number, Boolean))
	if next(few) == nil then return end
	take_out(self.shown, few)
	local fitting = {}
	--: is(fitting, List(Sorted))
	for thing in pairs(few) do
		if self.wanted.fits(thing, nil) then fitting[#fitting + 1] = { thing = thing, by = self.lists.kept:sorted_by(thing, self.order, nil) } end
	end
	put_in(self.lists.memory, self.shown, fitting, by_now(self))
end

function Found:tell()
	self.told_at = self.lists.now_ms()
	self.lists.kept.changes:tell(self.key)
end

local function finish(self, job)
	--: is(self, Found)
	--: is(job, Job)
	local kept, lists = self.lists.kept, self.lists
	self.shown, self.order, self.job, self.is_partial = job.into, job.order, nil, false
	if self.is_sorted then lists.all[self] = nil end
	-- The past stays as it was, but for what may be seen of it.
	if self.change then
		self.version = kept.changes.version
		return
	end
	local few = changed_after(self, job.version)
	if few then
		self.version = kept.changes.version
		put_right(self, few)
	else
		each_once(lists.memory, self.shown, kept:newest())
		self.version = job.version
		begin(self)
	end
end

-- A piece of what is to be done.
function Found:step()
	local job = self.job
	if not job then return end
	if job.step() then
		finish(self, job)
		self:tell()
	elseif self.is_partial and job.into.count > 0 and self.lists.now_ms() - self.told_at >= TOLD_MS then
		self:tell()
	end
end

-- Does as much at once as nobody notices.
local function hurry(self)
	--: is(self, Found)
	local lists, steps = self.lists, 0
	local from = lists.now_ms()
	while self.job and lists.now_ms() - from < (steps < AMOUNTS.first and MOST_FIRST_MS or FIRST_MS) do
		steps = steps + 1
		self:step()
	end
end

-- Whether it's all of it, though maybe not in the order that's wanted.
function Found:is_whole()
	self:look()
	return self.job == nil
end

-- Makes it right, or begins to.
function Found:look()
	local kept, lists = self.lists.kept, self.lists
	local version = kept.changes.version
	if self.version == version and not kept.current and (self.is_sorted or kept.orders == self.orders) then return end
	-- What is sorted while it's being made has to be seen once it's done.
	if not self.job then self.orders = kept.orders end
	-- In the middle of a change, what is there now may not stay, and has to be right for who goes on writing.
	if kept.current then
		kept:flush()
		if self.base then self.base:look() end
		begin(self)
		local job = self.job
		while job and not job.step() do end
		if job then self.shown, self.order = job.into, job.order end
		self.job, self.version, self.is_partial, lists.all[self] = nil, -1, false, nil
		return
	end
	if self.version < 0 then
		self.shown, self.is_partial, self.version = none(lists.memory), true, version
		begin(self)
		local job = self.job
		if job then self.shown, self.order = job.into, job.order end
		return hurry(self)
	end
	if self.version == version or self.change then
		-- Of the past only what is in a smaller store can be other things now.
		if self.version ~= version and self.wanted.root and not self.job then begin(self) end
		self.version = version
		if not self.is_sorted and not self.job then
			local _, order, is_sorted = sorting(self)
			self.is_sorted = is_sorted
			if order ~= self.order then
				begin(self)
				hurry(self)
			end
		end
		return
	end
	local _, order, is_sorted, best = sorting(self)
	-- It was, if nothing had this field or kind when it was looked at last.
	self.is_sorted = is_sorted or best == self.order
	if not self.is_sorted then
		lists.all[self] = lists.asked
		lists.later()
	end
	-- Those that are new don't need the table to be put where they belong. So the list stays sorted, though they were never sorted before.
	local few = (order == self.order or best == self.order) and changed_after(self, self.version) or nil
	self.version = version
	if few and not self.is_partial then return put_right(self, few) end
	if few then
		-- They come back when the rest is there, where they belong then.
		take_out(self.shown, few)
		return
	end
	-- What there is so far stays, until all is there.
	if self.is_partial then self.is_partial, self.job = false, nil end
	if not self.job then
		begin(self)
		hurry(self)
	end
end

local function make(lists, wanted, base, change)
	--: is(lists, Lists)
	--: is(wanted, Wanted)
	--: is(base, Optional(Found))
	--: is(change, Optional(Number))
	lists.made = lists.made + 1
	-- shown: what it has. is_partial: that is what the job has found so far. order: what it's sorted by. version: of the changes that are
	-- in it; -1: none. is_sorted: whether that's the order that is wanted; orders: those there were when it was last looked at
	local self = setmetatable({ lists = lists, wanted = wanted, base = base, change = change, key = "list/" .. lists.made, shown = none(lists.memory), order = 0,
		version = -1, job = nil, is_partial = false, is_sorted = true, orders = nil, told_at = 0 }, Found)
	--: is(self.job, Optional(Job))
	--: is(self.orders, Optional(Map(Number, List(Number))))
	return self
end
--: is_function(make, { Lists, Wanted, Optional(Found), Optional(Number) }, { Found })

-- All of a kind, in an order: what others are chosen from.
function base_of(lists, wanted)
	--: is(lists, Lists)
	--: is(wanted, Wanted)
	local name, kept = (wanted.kind or "") .. "\0" .. (wanted.order or ""), lists.kept
	for i, one in ipairs(lists.bases) do
		if one.name == name then
			table.insert(lists.bases, 1, (table.remove(lists.bases, i)))
			return one.list
		end
	end
	local kind = wanted.kind
	local all = { kind = kind, order = wanted.order, links = {}, words = "", root = nil,
		fits = function(thing, at)
			if kept:is_gone(thing, at) then return false end
			local own = kept:kind(thing, at)
			if kind and (own == 0 or own ~= kept:name(kind)) then return false end
			return kept:was_there(thing, at)
		end, can_reach = function() return true end }
	--: is(all, Wanted)
	local base = { name = name, list = make(lists, all, nil, nil) }
	--: is(base, Base)
	table.insert(lists.bases, 1, base)
	lists.bases[BASES + 1] = nil
	return base.list
end
--: is_function(base_of, { Lists, Wanted }, { Found })

local function source(self)
	--: is(self, Found)
	local lists, kept = self.lists, self.lists.kept
	local function now()
		kept.changes:read("*")
		kept.changes:read(self.key)
		lists.asked = lists.asked + 1
		self:look()
		if self.job then
			lists.all[self] = lists.asked
			lists.later()
		end
	end
	local function by(thing)
		--: is(thing, Number)
		return kept:sorted_by(thing, self.order, self.change)
	end
	--: is_function(by, { Number }, { rows.Value })
	local list = { count = function()
			now()
			return self.shown.count
		end, key_at = function(i)
			now()
			if i < 1 or i > self.shown.count then return nil end
			return kept:id(self.shown.things:get(i - 1))
		end, index_of = function(id)
			now()
			local thing = kept:find(id)
			local can_reach = thing ~= nil and self.wanted.can_reach(thing)
			local things = self.shown.things
			if can_reach then for i = 0, self.shown.count - 1 do if things:get(i) == thing then return i + 1, true end end end
			-- Whether it comes later isn't known yet. The same for what can't be reached, or it would tell that there is such a thing.
			if self.is_partial then return nil, false end
			if not thing or not can_reach then return 1, false end
			return place_for(self.shown, { thing = thing, by = by(thing) }, by) + 1, false
		end, name = function(id)
			now()
			local thing = kept:find(id)
			if not thing or not self.wanted.can_reach(thing) then return "" end
			local shown = by(thing)
			return type(shown) == "string" and shown or type(shown) == "number" and tostring(shown) or ""
		end, is_done = function()
			now()
			return self.job == nil and self.is_sorted
		end }
	--: is(list, Result)
	return list
end
--: is_function(source, { Found }, { Result })

function Lists:wanted(wanted)
	--: is(wanted, Wanted)
	if wanted.root then return make(self, wanted, nil, nil) end
	local base = base_of(self, wanted)
	if wanted.words == "" and next(wanted.links) == nil then return base end
	return make(self, wanted, base, nil)
end

function Lists:find(wanted)
	--: is(wanted, Wanted)
	return source(self:wanted(wanted))
end

function Lists:past(wanted, change)
	--: is(wanted, Wanted)
	--: is(change, Number)
	return source(make(self, wanted, self:wanted(wanted), change))
end

function Lists:work(ms)
	--: is(ms, Number)
	local from = self.now_ms()
	-- What had to be sorted first may be sorted now.
	local unsorted = {}
	--: is(unsorted, List(Found))
	for list in pairs(self.all) do unsorted[#unsorted + 1] = list end
	for _, list in ipairs(unsorted) do
		if not list.job and list.orders ~= self.kept.orders then
			list:look()
			if list.is_sorted then list:tell() end
		end
	end
	repeat
		local newest, asked = nil, -1
		--: is(newest, Optional(Found))
		for list, at in pairs(self.all) do if list.job and at > asked then newest, asked = list, at end end
		if not newest then return false end
		newest:look()
		newest:step()
	until self.now_ms() - from >= ms
	return true
end

M.Lists, M.Found = Lists, Found

return M
