-- The lists that a store finds, as sources for views (ui.control). Each holds the numbers of its things in their order, 4 bytes for
-- each, so any place in it is there at once.
--
-- A list of very many things can take longer to make than anybody should wait. So it's made in pieces, a few when it's asked for the
-- first time, which is all of it if few fit, or for some thousand things, and the others by `work`:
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
--   Wanted: kind, order: names, which may not be used yet; nil: any, and the title. links: all that it has to link to.
--     leading: the conditions that things can be found by in kept.values, their texts folded. number: which one of all it is, for meets
--     has_more: whether something is asked for that nothing can be found by. root: only this thing and what is on it; then nothing else is looked at, so not even the time that it
--       takes says anything about the rest of the store
--     with_parts: what is on it counts as its own. meets(thing, i): whether a thing by itself has the i-th link or, after those, meets the i-th condition
--     trying(thing, at, parts_then, met) -> step(most) -> whether it belongs in it, or nil: not known yet, as it has more than `most` parts to be
--       looked at. parts_then: for the past, what was on things and may not be any more. met: the link or condition that is known to be met, by it or a part of it
--     can_reach(thing): whether anything may be said about it, fitting or not
local controls = require("ui.control")
local store_database = require("object_store.store_database")
local memories = require("bind.memory")
local property = require("search.property")
local sqlite_database = require("object_store.sqlite_database")

local M = {}

-- is_done: whether it's all of it. A reader is told when that changes, or when there is more. ids(): all that count() has now, in their order,
-- for who wants every one of them: far faster than key_at for each, but with very many it takes a while
--: QueryResult = { count = Function({}, { Number }), key_at = Function({ Number }, { Optional(String) }), index_of = Function({ String }, { Optional(Number), Boolean }), name = Function({ String }, { String }), letters = Optional(Function({ String }, { Optional(String) })), is_complete = Function({}, { Boolean }), ids = Function({}, { List(String) }), is_partially_loaded = Optional(Boolean), find_scroll_anchor = Optional(Function({ String }, { Optional(String), Boolean })) }
--: extends(QueryResult, controls.Source)
--: MatchStepFunction = Function({ Number }, { Optional(Boolean) })
--: LinkCondition = { field = String, id = String }
--: IndexedCondition = { condition = property.Condition, condition_number = Number }
--: ObjectQuery = { object_type_name = Optional(String), sort_field = Optional(String), links = List(LinkCondition), with_parts = Boolean, indexed_conditions = List(IndexedCondition), has_unindexed_conditions = Boolean, root_object_id = Optional(String),
--:     trying = Function({ Number, Optional(Number), Optional(Map(Number, List(Number))), Optional(Number) }, { MatchStepFunction }), meets = Function({ Number, Number, Optional(Number) }, { Boolean }), can_reach = Function({ Number }, { Boolean }) }
--: local Sorted = store_database.SortedPosition
--: ObjectNumberList = { object_numbers = memories.UInt32s, count = Number }
-- step() -> whether it's done. into: what it has made so far
--: ListBuildJob = { step = Function({}, { Boolean }), built_list = ObjectNumberList, sort_field_number = Number, change_log_version = Number }
-- What gives things in their order: first() -> the next one, nil for none; next(): goes on to the one after it
--: SortedObjectStream = { peek = Function({}, { Optional(Sorted) }), advance = Function({}, {}) }

-- few: after a change of at most so many things, they are put where they belong at once.
-- rows, walked, read: how much one step does: rows of a table, things of a list, things that have to be read one by one. Each is far below
--   a millisecond, or a few for what has to be read.
-- parts: how many parts of a changed thing are looked at to put it where it belongs at once. With more, the list is made anew.
-- first: what is done at once when a list is first asked for: so many steps, but not for longer than MOST_FIRST_MS, and more until FIRST_MS.
-- A test makes them small.
M.AMOUNTS = { few = 64, rows = 2000, walked = 50000, read = 50, parts = 500, first = 6 }
local AMOUNTS = M.AMOUNTS
local MIN_INITIAL_WORK_MS, MAX_INITIAL_WORK_MS = 4, 12
-- How often who shows a list that isn't done is told of what is new in it (ms).
local PROGRESS_INTERVAL_MS = 50
-- So many lists of all things of a kind are kept, as searches begin with them for which much fits.
local MAX_CACHED_BASE_LISTS = 6
-- What fits is looked at one by one and sorted if it's no more than this, or this part of the things there are. Else going through all of them, which are sorted already, takes less than looking at each that fits.
local MIN_CANDIDATE_LIMIT, MAX_CANDIDATE_FRACTION = 500, 1 / 200
-- So many are looked up at first.
local INITIAL_LOOKUP_COUNT = 64

local ObjectList = {}
ObjectList.__index = ObjectList
--: NamedObjectList = { cache_key = String, object_list = ObjectList }
local ObjectLists = {}
ObjectLists.__index = ObjectLists
--: ObjectListSnapshot = { object_list = ObjectList, previous_objects = ObjectNumberList, previous_sort_field_number = Number, previous_job = Optional(ListBuildJob), previous_version = Number, was_partial = Boolean }

function M.create_object_lists(kept, memory, now_ms, later, tidy)
	--: is(kept, store_database.StoreDatabase)
	--: is(memory, memories.Memory)
	--: is(now_ms, Function({}, { Number }))
	--: is(later, Function({}, {}))
	--: is(tidy, Function({}, {}))
	--: returns(ObjectLists)
	local all, bases, looked = weak_map(), {}, {}
	--: is(looked, List(ObjectListSnapshot))
	--: is(all, Map(ObjectList, Number))
	--: is(bases, List(NamedObjectList))
	-- all: those that somebody has asked for something, and when they were last asked, as a count. bases: the last ones asked for.
	-- looked: those that a change has asked, as they were before
	return setmetatable({ store_database = kept, memory = memory, now_ms = now_ms, schedule_processing = later, notify_pending_work = tidy, last_query_by_list = all, cached_base_lists = bases, query_count = 0, created_list_count = 0, snapshots_before_change = looked }, ObjectLists)
end

-- Things ------------------------------------------------------------------------------------------------------------------

local function create_number_list(memory)
	--: is(memory, memories.Memory)
	--: returns(ObjectNumberList)
	local things = { object_numbers = memory.UInt32s(64), count = 0 }
	--: is(things, ObjectNumberList)
	return things
end

local function reserve_capacity(memory, list, count)
	--: is(memory, memories.Memory)
	--: is(list, ObjectNumberList)
	--: is(count, Number)
	--: returns()
	if count <= list.object_numbers:size() then return end
	local larger = memory.UInt32s(count * 2)
	larger:copy(0, list.object_numbers, 0, list.count)
	list.object_numbers = larger
end

local function append_number(memory, list, thing)
	--: is(memory, memories.Memory)
	--: is(list, ObjectNumberList)
	--: is(thing, Number)
	--: returns()
	if list.count == list.object_numbers:size() then reserve_capacity(memory, list, list.count + 1) end
	list.object_numbers:set(list.count, thing)
	list.count = list.count + 1
end

-- How many come before this one. by_of(thing): what those in it are sorted by.
local function insertion_index_of(list, one, by_of)
	--: is(list, ObjectNumberList)
	--: is(one, Sorted)
	--: is(by_of, Function({ Number }, { sqlite_database.SqliteValue }))
	--: returns(Number)
	local low, high = 0, list.count
	while low < high do
		local middle = math.floor((low + high) / 2)
		local other = list.object_numbers:get(middle)
		if store_database.comes_before(by_of(other), other, one.sort_key, one.object_number) then low = middle + 1 else high = middle end
	end
	return low
end

-- Takes a few out, from the place `start` on.
local function remove_objects(list, few, start)
	--: is(list, ObjectNumberList)
	--: is(few, Map(Number, Boolean))
	--: is(start, Number)
	--: returns()
	local things, to, from = list.object_numbers, start, start
	-- What stays is moved together, as whole parts between those that go.
	for i = start, list.count - 1 do
		if few[things:get(i)] then
			if to ~= from then things:copy(to, things, from, i - from) end
			to, from = to + i - from, i + 1
		end
	end
	if to ~= from then things:copy(to, things, from, list.count - from) end
	list.count = to + list.count - from
end

local function is_sorted_before(a, b)
	--: is(a, Sorted)
	--: is(b, Sorted)
	--: returns(Boolean)
	return store_database.comes_before(a.sort_key, a.object_number, b.sort_key, b.object_number)
end

-- Puts a few in, which aren't in it.
local function insert_objects(memory, list, few, by_of)
	--: is(memory, memories.Memory)
	--: is(list, ObjectNumberList)
	--: is(few, List(Sorted))
	--: is(by_of, Function({ Number }, { sqlite_database.SqliteValue }))
	--: returns()
	table.sort(few, is_sorted_before)
	local places = {}
	--: is(places, List(Number))
	for i, one in ipairs(few) do places[i] = insertion_index_of(list, one, by_of) end
	reserve_capacity(memory, list, list.count + #few)
	local things, last = list.object_numbers, list.count
	-- From the end, so that nothing is moved over what has to be moved still.
	for i = #few, 1, -1 do
		local place, one = places[i] or 0, few[i]
		things:copy(place + i, things, place, last - place)
		if one then things:set(place + i - 1, one.object_number) end
		last = place
	end
	list.count = list.count + #few
end

-- Of what is in it several times only the first.
local function remove_duplicates(memory, list, newest)
	--: is(memory, memories.Memory)
	--: is(list, ObjectNumberList)
	--: is(newest, Number)
	--: returns()
	local seen, things, to = memory.Bytes(newest + 1), list.object_numbers, 0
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
local function create_table_stream(kept, kind, field)
	--: is(kept, store_database.StoreDatabase)
	--: is(kind, Number); is(field, Number)
	--: returns(SortedObjectStream)
	local page, at, last = {}, 1, nil
	--: is(page, List(Sorted))
	--: is(last, Optional(Sorted))
	local is_end = false
	local function fill()
		if at <= #page or is_end then return end
		local next_page = {}
		--: is(next_page, List(Sorted))
		kept:for_each_sorted_object(kind, field, last, math.ceil(AMOUNTS.rows / 4), function(thing, by)
			local one = { object_number = thing, sort_key = by() }
			--: is(one, Sorted)
			next_page[#next_page + 1] = one
		end)
		page, at, last, is_end = next_page, 1, next_page[#next_page], #next_page == 0
	end
	local stream = { peek = function()
			fill()
			return page[at]
		end, advance = function() at = at + 1 end }
	--: is(stream, SortedObjectStream)
	return stream
end

-- Things that nothing has sorted: added one by one, they are streams of a few hundred each.
local function create_run_sorter()
	--: returns({ add = Function({ Sorted }, {}), streams = Function({}, { List(SortedObjectStream) }) })
	local streams, run = {}, {}
	--: is(streams, List(SortedObjectStream))
	--: is(run, List(Sorted))
	local function finish()
		local sorted, at = run, 1
		table.sort(sorted, is_sorted_before)
		local stream = { peek = function() return sorted[at] end, advance = function() at = at + 1 end }
		--: is(stream, SortedObjectStream)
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

-- Several streams as one.
local function merge_streams(streams)
	--: is(streams, List(SortedObjectStream))
	--: returns(SortedObjectStream)
	-- A heap: each comes before the two at twice its place. So with many streams, few are looked at for each thing.
	local heap = {}
	--: is(heap, List({ one = Sorted, stream = SortedObjectStream }))
	local function sink(i)
		--: is(i, Number)
		--: returns()
		while true do
			local least, at = heap[i], i
			for child = 2 * i, 2 * i + 1 do
				local other = heap[child]
				if other and least and is_sorted_before(other.one, least.one) then least, at = other, child end
			end
			local moved = heap[i]
			if at == i or not least or not moved then return end
			heap[i], heap[at], i = least, moved, at
		end
	end
	for _, stream in ipairs(streams) do
		local one = stream.peek()
		if one then heap[#heap + 1] = { one = one, stream = stream } end
	end
	for i = math.floor(#heap / 2), 1, -1 do sink(i) end
	local stream = { peek = function()
			local top = heap[1]
			return top and top.one
		end, advance = function()
			local top = heap[1]
			if not top then return end
			top.stream.advance()
			local one = top.stream.peek()
			if one then
				top.one = one
			else
				local last = table.remove(heap)
				if last and heap[1] then heap[1] = last end
			end
			sink(1)
		end }
	--: is(stream, SortedObjectStream)
	return stream
end

-- Jobs --------------------------------------------------------------------------------------------------------------------

local base_of

local function create_job(self, order, step, into)
	--: is(self, ObjectList)
	--: is(order, Number)
	--: is(step, Function({}, { Boolean }))
	--: is(into, ObjectNumberList)
	--: returns(ListBuildJob)
	return { step = step, built_list = into, sort_field_number = order, change_log_version = self.object_lists.store_database.changes.version }
end

-- All of a kind, or all: they are sorted already.
local function create_full_list_job(self, kinds, order)
	--: is(self, ObjectList)
	--: is(kinds, List(Number))
	--: is(order, Number)
	--: returns(ListBuildJob)
	local kept, memory = self.object_lists.store_database, self.object_lists.memory
	local into, kind = create_number_list(memory), kinds[1]
	if not kind then return create_job(self, order, function() return true end, into) end
	if #kinds == 1 then
		local last = nil
		--: is(last, Optional(Sorted))
		return create_job(self, order, function()
			local count = 0
			kept:for_each_sorted_object(kind, order, last, AMOUNTS.rows, function(thing, by)
				count = count + 1
				append_number(memory, into, thing)
				if count == AMOUNTS.rows then last = { object_number = thing, sort_key = by() } end
			end)
			return count < AMOUNTS.rows
		end, into)
	end
	local streams, all = {}, nil
	--: is(streams, List(SortedObjectStream))
	--: is(all, Optional(SortedObjectStream))
	return create_job(self, order, function()
		local next_kind = kinds[#streams + 1]
		if next_kind then
			streams[#streams + 1] = create_table_stream(kept, next_kind, order)
			return false
		end
		local stream = all or merge_streams(streams)
		all = stream
		for _ = 1, math.ceil(AMOUNTS.rows / 4) do
			local one = stream.peek()
			if not one then return true end
			append_number(memory, into, one.object_number)
			stream.advance()
		end
		return false
	end, into)
end

-- A job begins with another list as that is by now, which can be sorted by something else than when the job began: something new can be
-- in it that was never sorted by what's wanted.
local function copy_sort_field(self, from)
	--: is(self, ObjectList)
	--: is(from, ObjectList)
	--: returns()
	local own = self.build_job
	if own then own.sort_field_number = from.sort_field_number end
end

-- Those of a list that are in some sets.
local function create_filter_job(self, base, order)
	--: is(self, ObjectList)
	--: is(base, ObjectList)
	--: is(order, Number)
	--: returns(ListBuildJob)
	local kept, memory, wanted = self.object_lists.store_database, self.object_lists.memory, self.query
	local into, size = create_number_list(memory), kept:get_max_object_number() + 1
	local gather, sets = {}, {}
	--: is(gather, List(Function({}, { Boolean })))
	--: is(sets, List(memories.Bytes))
	-- Fills a set by pages: page(after) -> the last number, nil if there are no more.
	local function fill(page)
		--: is(page, Function({ Number, memories.Bytes }, { Optional(Number) }))
		--: returns()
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
		--: returns(Optional(Number))
		for _, thing in ipairs(list) do if thing < size then set:set(thing, 1) end end
		return #list == AMOUNTS.rows and list[AMOUNTS.rows] or nil
	end
	for _, link in ipairs(wanted.links) do
		local name, target = kept:find_name_number(link.field), kept:find_object_number(link.id)
		if not name or not target then return create_job(self, order, function() return true end, into) end
		fill(function(after, set) return mark(set, kept:list_linking_objects(name, target, after, AMOUNTS.rows)) end)
	end
	local unread, numbers = nil, {}
	--: is(unread, Optional(memories.Bytes)); is(numbers, List(Number))
	for i = 1, #wanted.links do numbers[i] = i end
	for _, one in ipairs(wanted.indexed_conditions) do
		for _, lead in ipairs(kept.property_index:create_condition_cursors(one.condition)) do
			numbers[#numbers + 1] = #wanted.links + one.condition_number
			-- 1 for what fits, 3 for what may.
			fill(function(_, set)
				local some, is_end, is_sure = lead.read_next_candidates(AMOUNTS.rows)
				for _, thing in ipairs(some) do if thing < size and (is_sure or set:get(thing) == 0) then set:set(thing, is_sure and 1 or 3) end end
				return not is_end and 0 or nil
			end)
		end
	end
	if #wanted.indexed_conditions > 0 then
		-- Before those: what is filed meanwhile was unread then, or is found there, or both.
		local set, last = memory.Bytes(size), 0
		unread = set
		table.insert(gather, 1, function()
			local reached = mark(set, kept:list_unindexed_objects(last, AMOUNTS.rows))
			last = reached or last
			return reached == nil
		end)
	end
	-- With parts, each set gets the things that what is in it is on, and that is on: 2 for what is sure and has been followed. Then all is
	-- sure, but for what has changed since, which is put right at the end.
	local function follow(i, set)
		--: is(i, Number)
		--: is(set, memories.Bytes)
		--: returns()
		local thing, number, is_link = 0, numbers[i] or i, i <= #wanted.links
		gather[#gather + 1] = function()
			local most, followed = math.min(size - 1, thing + AMOUNTS.walked), 0
			while thing < most and followed < AMOUNTS.read do
				thing = thing + 1
				local is_unread = not is_link and unread ~= nil and unread:get(thing) == 1
				local has = set:get(thing)
				if has == 1 or has == 3 or has == 0 and is_unread then
					followed = followed + 1
					local is_sure = not is_unread and has == 1
					local on = (is_sure or wanted.meets(thing, number, nil)) and thing or nil
					--: is(on, Optional(Number))
					if not on then set:set(thing, 0) end
					while on and on < size and set:get(on) ~= 2 do
						set:set(on, 2)
						on = not kept:is_deleted(on, nil) and kept:get_parent(on, nil) or nil
					end
				end
			end
			return thing >= size - 1
		end
	end
	if wanted.with_parts then for i, set in ipairs(sets) do follow(i, set) end end
	local at, from, count = 1, 0, 0
	local source, try, are_sure = create_number_list(memory), nil, not wanted.has_unindexed_conditions
	--: is(try, Optional(MatchStepFunction))
	return create_job(self, order, function()
		local next_page = gather[at]
		if next_page then
			if next_page() then at = at + 1 end
			return false
		end
		if at == #gather + 1 then
			-- As the list is now, whatever happens to it later.
			if not base:refresh_and_check_built() then
				base:run_build_step()
				return false
			end
			source.object_numbers, source.count, at = memory.UInt32s(math.max(base.visible_objects.count, 1)), base.visible_objects.count, at + 1
			source.object_numbers:copy(0, base.visible_objects.object_numbers, 0, source.count)
			copy_sort_field(self, base)
			return false
		end
		local things, looked_at = source.object_numbers, 0
		count = math.min(source.count, from + AMOUNTS.walked)
		while from < count and looked_at < AMOUNTS.read do
			local thing = things:get(from)
			local is_in, is_sure = true, are_sure
			for i = 1, #sets do
				local set = sets[i]
				if wanted.with_parts then
					is_in = is_in and set ~= nil and thing < size and set:get(thing) == 2
				-- The links are the first sets. What isn't filed yet has to be looked at.
				elseif set and (thing >= size or set:get(thing) == 0) then
					is_in = is_in and i > #wanted.links and unread ~= nil and (thing >= size or unread:get(thing) == 1)
					is_sure = false
				elseif set and i > #wanted.links and (set:get(thing) == 3 or unread and unread:get(thing) == 1) then
					is_sure = false
				end
			end
			if is_in and not is_sure then
				looked_at = looked_at + 1
				local step = try or wanted.trying(thing, nil, nil, nil)
				local belongs = step(AMOUNTS.read)
				try = belongs == nil and step or nil
				if try then return false end
				is_in = belongs == true
			end
			from = from + 1
			if is_in then append_number(memory, into, thing) end
		end
		return from >= source.count
	end, into)
end

-- Puts all that a stream gives into a list.
local function create_merge_step_function(memory, streams, into)
	--: is(memory, memories.Memory)
	--: is(streams, List(SortedObjectStream))
	--: is(into, ObjectNumberList)
	--: returns(Function({}, { Boolean }))
	local stream = merge_streams(streams)
	return function()
		for _ = 1, AMOUNTS.rows do
			local one = stream.peek()
			if not one then return true end
			append_number(memory, into, one.object_number)
			stream.advance()
		end
		return false
	end
end

-- Those that fit, by the link or the condition that the fewest have, as long as these are few. All are looked up in turns, more each time, until one has no more. What it gave is looked at and sorted. Else it
-- goes on as `choose`.
local function create_index_job(self, base, order)
	--: is(self, ObjectList); is(base, ObjectList); is(order, Number)
	--: returns(ListBuildJob)
	local kept, memory, wanted = self.object_lists.store_database, self.object_lists.memory, self.query
	local into, sort, most = create_number_list(memory), create_run_sorter(), math.max(MIN_CANDIDATE_LIMIT, kept:get_max_object_number() * MAX_CANDIDATE_FRACTION)
	-- more(count) -> the next things, and whether that was all. number: which link or condition it's from
	--: Way = { more = Function({ Number }, { List(Number), Boolean }), given = List(Number), number = Number }
	local ways, unread = {}, {}
	--: is(ways, List(Way)); is(unread, List(Number))
	for i, link in ipairs(wanted.links) do
		local name, target, last = kept:find_name_number(link.field), kept:find_object_number(link.id), 0
		if not name or not target then return create_job(self, order, function() return true end, into) end
		ways[#ways + 1] = { more = function(count)
			local some = kept:list_linking_objects(name, target, last, count)
			last = some[#some] or last
			return some, #some < count
		end, given = {}, number = i }
	end
	for _, one in ipairs(wanted.indexed_conditions) do
		for _, lead in ipairs(kept.property_index:create_condition_cursors(one.condition)) do
			ways[#ways + 1] = { more = function(count)
				local some, is_end = lead.read_next_candidates(count)
				return some, is_end
			end, given = {}, number = #wanted.links + one.condition_number }
		end
	end
	local turn, size, is_any_left, last_unread, are_unread_known, chosen, finish, try = 0, INITIAL_LOOKUP_COUNT, false, 0, #wanted.indexed_conditions == 0, nil, nil, nil
	--: is(is_any_left, Boolean); is(chosen, Optional(Way)); is(finish, Optional(Function({}, { Boolean }))); is(try, Optional(MatchStepFunction))
	-- What may fit, each once: from the way, and with parts also what these are on.
	local looked, at, all, known, read = {}, 0, {}, {}, 0
	--: is(looked, Map(Number, Boolean)); is(all, List(Number)); is(known, Map(Number, Boolean))
	local function give_up()
		local next_job, own = create_filter_job(self, base, order), self.build_job
		-- What was changed since this began comes back at the end of that one.
		if own then next_job.change_log_version = own.change_log_version end
		self.build_job = next_job
		if self.is_partial then self.visible_objects = next_job.built_list end
		return false
	end
	return create_job(self, order, function()
		if finish then return finish() end
		if not are_unread_known then
			local some = kept:list_unindexed_objects(last_unread, AMOUNTS.rows)
			for _, thing in ipairs(some) do unread[#unread + 1] = thing end
			last_unread, are_unread_known = some[#some] or last_unread, #some < AMOUNTS.rows
			if #unread > most then return give_up() end
			return false
		end
		local way = chosen
		if not way then
			turn = turn + 1
			if turn > #ways then
				if not is_any_left then return give_up() end
				turn, size, is_any_left = 1, size * 2, false
			end
			local own = ways[turn]
			if not own or #own.given > most then return false end
			is_any_left = true
			local some, is_end = own.more(math.min(size, AMOUNTS.rows))
			for _, thing in ipairs(some) do own.given[#own.given + 1] = thing end
			if is_end and #own.given <= most then
				chosen = own
				for _, thing in ipairs(unread) do own.given[#own.given + 1] = thing end
			end
			return false
		end
		for _ = 1, AMOUNTS.read do
			local thing = all[read + 1]
			if thing then
				local step = try or wanted.trying(thing, nil, nil, wanted.with_parts and way.number or nil)
				local is_in = step(AMOUNTS.read)
				try = is_in == nil and step or nil
				if try then return false end
				read = read + 1
				if is_in then sort.add({ object_number = thing, sort_key = kept:get_sort_key(thing, order, nil) }) end
				continue
			end
			at = at + 1
			local given = way.given[at]
			if not given then
				finish = create_merge_step_function(memory, sort.streams(), into)
				return false
			end
			if looked[given] then continue end
			looked[given] = true
			if not wanted.with_parts then all[#all + 1] = given
			elseif not kept:is_deleted(given, nil) and wanted.meets(given, way.number, nil) then
				local on = given
				--: is(on, Optional(Number))
				while on and not known[on] do
					all[#all + 1], known[on] = on, true
					on = not kept:is_deleted(on, nil) and kept:get_parent(on, nil) or nil
				end
			end
		end
		return false
	end, into)
end


-- What is on a thing, found from there, and what is on that.
local function create_subtree_job(self, root, order)
	--: is(self, ObjectList)
	--: is(root, String)
	--: is(order, Number)
	--: returns(ListBuildJob)
	local kept, memory, trying = self.object_lists.store_database, self.object_lists.memory, self.query.trying
	local into, sort, of, top = create_number_list(memory), create_run_sorter(), kept:find_name_number("of"), kept:find_object_number(root)
	if not top then return create_job(self, order, function() return true end, into) end
	local found, known, at, read, last = { top }, { [top] = true }, 1, 0, 0
	--: is(known, Map(Number, Boolean))
	local finish, try = nil, nil
	--: is(finish, Optional(Function({}, { Boolean })))
	--: is(try, Optional(MatchStepFunction))
	return create_job(self, order, function()
		if finish then return finish() end
		-- As many are looked at as can be, then what is on the next one is asked for.
		for _ = 1, AMOUNTS.read do
			local thing = found[read + 1]
			if not thing then break end
			local step = try or trying(thing, nil, nil, nil)
			local is_in = step(AMOUNTS.read)
			try = is_in == nil and step or nil
			if try then return false end
			read = read + 1
			if is_in then sort.add({ object_number = thing, sort_key = kept:get_sort_key(thing, order, nil) }) end
		end
		local thing = found[at]
		if read < #found then return false end
		if thing and of then
			local parts = kept:list_linking_objects(of, thing, last, AMOUNTS.read)
			for _, part in ipairs(parts) do
				if not known[part] and self.query.can_reach(part) then found[#found + 1], known[part] = part, true end
			end
			last = parts[AMOUNTS.read] or 0
			if not parts[AMOUNTS.read] then at = at + 1 end
			return false
		end
		finish = create_merge_step_function(memory, sort.streams(), into)
		return false
	end, into)
end

-- How a list was after a change: as it is now, without all that was changed since, and with what of that belonged there then.
local function create_past_list_job(self, now, change, order)
	--: is(self, ObjectList)
	--: is(now, ObjectList)
	--: is(change, Number)
	--: is(order, Number)
	--: returns(ListBuildJob)
	local kept, memory, wanted = self.object_lists.store_database, self.object_lists.memory, self.query
	local into, sort, changed, marked, parts_then = create_number_list(memory), create_run_sorter(), {}, {}, {}
	--: is(parts_then, Map(Number, List(Number)))
	--: is(changed, List(Number))
	--: is(marked, Map(Number, Boolean))
	local part, read, last, from, source = 1, 0, 0, 0, create_number_list(memory)
	local stream, try, climbed = nil, nil, 0
	--: is(stream, Optional(SortedObjectStream))
	--: is(try, Optional(MatchStepFunction))
	-- Until which change parts_then has what was on things.
	local known_until = 0
	-- What a thing was on then, and is on now, can have been found by it.
	local function climb(thing)
		--: is(thing, Number)
		--: returns()
		for _, on in ipairs({ kept:get_parent(thing, change) or 0, kept:get_parent(thing, last) or 0 }) do
			if on ~= 0 and not marked[on] then changed[#changed + 1], marked[on] = on, true end
		end
		local on = kept:get_parent(thing, change)
		if not on then return end
		local list = parts_then[on] or {}
		list[#list + 1] = thing
		parts_then[on] = list
	end
	-- By what they were sorted by when the list was taken, as they can change later.
	local function by_of(thing)
		--: is(thing, Number)
		--: returns(sqlite_database.SqliteValue)
		return kept:get_sort_key(thing, order, last)
	end
	return create_job(self, order, function()
		if part == 1 then
			if not now:refresh_and_check_built() then
				now:run_build_step()
				return false
			end
			source.object_numbers, source.count = memory.UInt32s(math.max(now.visible_objects.count, 1)), now.visible_objects.count
			source.object_numbers:copy(0, now.visible_objects.object_numbers, 0, source.count)
			copy_sort_field(self, now)
			order, last, part, from = now.sort_field_number, kept.last_notified_change, 2, change
			known_until = last
		elseif part == 2 then
			local reached = kept:for_each_changed_object(from, known_until, AMOUNTS.read, function(thing)
				--: is(thing, Number)
				if not marked[thing] then changed[#changed + 1], marked[thing] = thing, true end
			end)
			if reached then from = reached else part = wanted.with_parts and 3 or 4 end
		elseif part == 3 then
			for _ = 1, AMOUNTS.read do
				local thing = changed[climbed + 1]
				if not thing then
					part = 4
					return false
				end
				climbed = climbed + 1
				climb(thing)
			end
		elseif part == 4 then
			for _ = 1, AMOUNTS.read do
				local thing = changed[read + 1]
				if not thing then break end
				local step = try or wanted.trying(thing, change, parts_then, nil)
				local is_in = step(AMOUNTS.read)
				try = is_in == nil and step or nil
				if try then return false end
				-- What was moved away since, by whomever, wasn't found on it now nor among what was on it then.
				local newest = not is_in and wanted.with_parts and kept:get_last_change_number() or known_until
				if newest > known_until then
					part, from, known_until = 2, known_until, newest
					return false
				end
				read = read + 1
				if is_in then sort.add({ object_number = thing, sort_key = kept:get_sort_key(thing, order, change) }) end
			end
			if read == #changed then stream, part, from = merge_streams(sort.streams()), 5, 0 end
		else
			local sorted = stream
			for _ = 1, AMOUNTS.read do
				local one = sorted and sorted.peek()
				-- Without a next one, all that is left, but not in one step.
				local place = one and insertion_index_of(source, one, by_of) or source.count
				local most = math.min(place, from + AMOUNTS.walked)
				for i = from, most - 1 do
					local thing = source.object_numbers:get(i)
					if not marked[thing] then append_number(memory, into, thing) end
				end
				from = math.max(from, most)
				if from < place then return false end
				if not one then return true end
				append_number(memory, into, one.object_number)
				if sorted then sorted.advance() end
			end
		end
		return false
	end, into)
end

-- Lists -------------------------------------------------------------------------------------------------------------------

-- By what a list should be sorted. Nothing may have that field yet, and then it's by title.
local function get_requested_sort_field(self)
	--: is(self, ObjectList)
	--: returns(Number)
	local kept, order = self.object_lists.store_database, self.query.sort_field
	return order and kept:find_name_number(order) or kept:find_name_number("title") or 0
end

-- The kinds that a list can have, and by what they can be sorted now. Has them sorted as they should be, if they aren't.
local function request_sorting(self)
	--: is(self, ObjectList)
	--: returns(List(Number), Number)
	local kept, wanted, order = self.object_lists.store_database, self.query, get_requested_sort_field(self)
	local kinds = {}
	--: is(kinds, List(Number))
	if wanted.root_object_id then return kinds, order end
	if wanted.object_type_name then
		local kind = kept:find_name_number(wanted.object_type_name)
		if kind and #kept:list_sort_fields(kind) > 0 then kinds[1] = kind end
	else
		kinds = kept:list_object_types()
	end
	local is_sorted = true
	for _, kind in ipairs(kinds) do
		if not kept:is_sorted(kind, order) then
			if not kept:is_being_sorted(kind, order) then
				kept:request_order(kind, order)
				self.object_lists.notify_pending_work()
				self.object_lists.schedule_processing()
			end
			is_sorted = kept:is_sorted(kind, order) and is_sorted
		end
	end
	return kinds, is_sorted and order or kept:find_name_number("title") or 0
end

-- Whether it's all of it, in the order that's wanted. Nothing notes that, so nothing can be noted wrongly.
local function is_up_to_date(self)
	--: is(self, ObjectList)
	--: returns(Boolean)
	return self.build_job == nil and self.change_log_version >= 0 and self.sort_field_number == get_requested_sort_field(self)
end

local function start_job(self)
	--: is(self, ObjectList)
	--: returns()
	local wanted, change = self.query, self.at_change
	local kinds, order = request_sorting(self)
	local base = self.base_list
	if change and base then
		self.build_job = create_past_list_job(self, base, change, order)
	elseif wanted.root_object_id then
		self.build_job = create_subtree_job(self, wanted.root_object_id, order)
	elseif base then
		local is_led = #wanted.links + #wanted.indexed_conditions > 0
		self.build_job = is_led and create_index_job(self, base, order) or create_filter_job(self, base, order)
	else
		self.build_job = create_full_list_job(self, kinds, order)
	end
	self.object_lists.schedule_processing()
end

local function create_sort_key_function(self)
	--: is(self, ObjectList)
	--: returns(Function({ Number }, { sqlite_database.SqliteValue }))
	local kept, order = self.object_lists.store_database, self.sort_field_number
	return function(thing)
		--: is(thing, Number)
		return kept:get_sort_key(thing, order, nil)
	end
end

-- The things that were written to after a version, or nil if they're too many or can matter for others.
local function list_changed_objects(self, version)
	--: is(self, ObjectList)
	--: is(version, Number)
	--: returns(Optional(Map(Number, Boolean)))
	local kept, few, count = self.object_lists.store_database, {}, 0
	--: is(few, Map(Number, Boolean))
	local with_parts = self.query.with_parts
	local function add_one(found_thing)
		--: is(found_thing, Optional(Number))
		--: returns()
		local thing = found_thing
		while thing and not few[thing] and count <= AMOUNTS.few do
			few[thing], count = true, count + 1
			thing = with_parts and kept:get_parent(thing, nil) or nil
		end
	end
	local keys = kept.changes:list_changed_keys_since(version)
	if not keys then return nil end
	for _, key in ipairs(keys) do
		-- What isn't an id says that something was put on a thing, or is about undo.
		if key:find("/", 1, true) then
			if key:sub(1, 6) == "parts/" then
				if self.query.root_object_id then return nil end
				if with_parts then add_one(kept:find_object_number(key:sub(7))) end
			end
		else
			add_one(kept:find_object_number(key))
		end
		if count > AMOUNTS.few then return nil end
	end
	return few
end

-- Puts what was changed where it belongs now. -> false, and nothing is changed: that takes too long
local function update_changed_objects(self, few)
	--: is(self, ObjectList)
	--: is(few, Map(Number, Boolean))
	--: returns(Boolean)
	if next(few) == nil then return true end
	local fitting, most = {}, AMOUNTS.parts
	--: is(fitting, List(Sorted))
	for thing in pairs(few) do
		local step = self.query.trying(thing, nil, nil, nil)
		local is_in = step(AMOUNTS.read)
		while is_in == nil do
			most = most - AMOUNTS.read
			if most <= 0 then return false end
			is_in = step(AMOUNTS.read)
		end
		if is_in then fitting[#fitting + 1] = { object_number = thing, sort_key = self.object_lists.store_database:get_sort_key(thing, self.sort_field_number, nil) } end
	end
	remove_objects(self.visible_objects, few, 0)
	insert_objects(self.object_lists.memory, self.visible_objects, fitting, create_sort_key_function(self))
	return true
end

function ObjectList:notify_readers()
	--: returns()
	self.notified_at_ms = self.object_lists.now_ms()
	self.object_lists.store_database.changes:notify_readers(self.change_log_key)
end

local function finish_job(self, job)
	--: is(self, ObjectList)
	--: is(job, ListBuildJob)
	--: returns()
	local kept, lists = self.object_lists.store_database, self.object_lists
	self.visible_objects, self.sort_field_number, self.build_job, self.is_partial = job.built_list, job.sort_field_number, nil, false
	-- The past stays as it was, but for what may be seen of it.
	if self.at_change then
		self.change_log_version = kept.changes.version
		return
	end
	local few = list_changed_objects(self, job.change_log_version)
	if few and update_changed_objects(self, few) then
		self.change_log_version = kept.changes.version
	else
		remove_duplicates(lists.memory, self.visible_objects, kept:get_max_object_number())
		self.change_log_version = job.change_log_version
		start_job(self)
	end
end

-- A piece of what is to be done.
function ObjectList:run_build_step()
	--: returns()
	local job = self.build_job
	if not job then return end
	local count = job.built_list.count
	local is_over = job.step()
	if self.is_partial and next(self.deferred_objects) ~= nil then remove_objects(job.built_list, self.deferred_objects, count) end
	if is_over then
		finish_job(self, job)
		self:notify_readers()
	elseif self.is_partial and job.built_list.count > 0 and self.object_lists.now_ms() - self.notified_at_ms >= PROGRESS_INTERVAL_MS then
		self:notify_readers()
	end
end

-- Does as much at once as nobody notices.
local function run_initial_steps(self)
	--: is(self, ObjectList)
	--: returns()
	local lists, steps = self.object_lists, 0
	local from = lists.now_ms()
	while self.build_job and lists.now_ms() - from < (steps < AMOUNTS.first and MAX_INITIAL_WORK_MS or MIN_INITIAL_WORK_MS) do
		steps = steps + 1
		self:run_build_step()
	end
end

-- Whether it's all of it, though maybe not in the order that's wanted.
function ObjectList:refresh_and_check_built()
	--: returns(Boolean)
	self:refresh()
	return self.build_job == nil
end

-- Makes it right, or begins to.
function ObjectList:refresh()
	--: returns()
	local kept, lists = self.object_lists.store_database, self.object_lists
	local version = kept.changes.version
	-- In the middle of a change, what is there now may not stay, and has to be right for who goes on writing.
	if kept.active_change then
		kept:flush()
		local before = { object_list = self, previous_objects = self.visible_objects, previous_sort_field_number = self.sort_field_number, previous_job = self.build_job, previous_version = self.change_log_version, was_partial = self.is_partial }
		--: is(before, ObjectListSnapshot)
		lists.snapshots_before_change[#lists.snapshots_before_change + 1] = before
		self.is_partial = false
		start_job(self)
		-- It can go on as another one.
		local job, is_over = self.build_job, false
		while job and not is_over do
			is_over = job.step()
			job = self.build_job
		end
		if job then self.visible_objects, self.sort_field_number = job.built_list, job.sort_field_number end
		self.build_job, self.change_log_version, self.is_partial = nil, -1, false
		return
	end
	if self.change_log_version < 0 then
		local late = {}
		--: is(late, Map(Number, Boolean))
		self.visible_objects, self.is_partial, self.change_log_version, self.deferred_objects = create_number_list(lists.memory), true, version, late
		start_job(self)
		local job = self.build_job
		if job then self.visible_objects, self.sort_field_number = job.built_list, job.sort_field_number end
		return run_initial_steps(self)
	end
	local is_old = false
	if self.change_log_version ~= version then
		if self.at_change then
			-- Of the past only what is in a smaller store can be other things now.
			is_old = self.query.root_object_id ~= nil
		else
			local few = list_changed_objects(self, self.change_log_version)
			if not few then
				-- What there is so far stays, until all is there.
				if self.is_partial then self.is_partial, self.build_job = false, nil end
				is_old = true
			elseif self.is_partial then
				-- They come back when the rest is there, where they belong then, and not before: they can have been read already, and be read
				-- again at another place.
				remove_objects(self.visible_objects, few, 0)
				for thing in pairs(few) do self.deferred_objects[thing] = true end
			else
				-- Wherever they belong in the order that it has. So it stays sorted, though they were never sorted before.
				is_old = not update_changed_objects(self, few)
				request_sorting(self)
			end
		end
		self.change_log_version = version
	end
	if self.build_job or not is_old and is_up_to_date(self) then return end
	local _, order = request_sorting(self)
	if is_old or order ~= self.sort_field_number then
		start_job(self)
		run_initial_steps(self)
	end
end

local function create_list(lists, wanted, base, change)
	--: is(lists, ObjectLists)
	--: is(wanted, ObjectQuery)
	--: is(base, Optional(ObjectList))
	--: is(change, Optional(Number))
	--: returns(ObjectList)
	lists.created_list_count = lists.created_list_count + 1
	-- shown: what it has. is_partial: that is what the job has found so far. order: what it's sorted by. version: of the changes that are
	-- in it; -1: none. late: what was changed while it's partial
	local late = {}
	--: is(late, Map(Number, Boolean))
	local self = setmetatable({ object_lists = lists, query = wanted, base_list = base, at_change = change, change_log_key = "list/" .. lists.created_list_count, visible_objects = create_number_list(lists.memory), sort_field_number = 0,
		change_log_version = -1, build_job = nil, is_partial = false, deferred_objects = late, notified_at_ms = 0 }, ObjectList)
	--: is(self.build_job, Optional(ListBuildJob))
	return self
end

-- All of a kind, in an order: what others are chosen from.
function base_of(lists, wanted)
	--: is(lists, ObjectLists)
	--: is(wanted, ObjectQuery)
	--: returns(ObjectList)
	local name, kept = (wanted.object_type_name or "") .. "\0" .. (wanted.sort_field or ""), lists.store_database
	for i, one in ipairs(lists.cached_base_lists) do
		if one.cache_key == name then
			table.insert(lists.cached_base_lists, 1, (table.remove(lists.cached_base_lists, i)))
			return one.object_list
		end
	end
	local kind = wanted.object_type_name
	local all = { object_type_name = kind, sort_field = wanted.sort_field, links = {}, with_parts = false, indexed_conditions = {}, has_unindexed_conditions = false, root_object_id = nil,
		trying = function(thing, at)
			local own = kept:get_object_type(thing, at)
			local is_in = not kept:is_deleted(thing, at) and (not kind or own ~= 0 and own == kept:find_name_number(kind)) and kept:had_statements(thing, at)
			return function() return is_in end
		end, meets = function() return true end, can_reach = function() return true end }
	--: is(all, ObjectQuery)
	local base = { cache_key = name, object_list = create_list(lists, all, nil, nil) }
	--: is(base, NamedObjectList)
	table.insert(lists.cached_base_lists, 1, base)
	lists.cached_base_lists[MAX_CACHED_BASE_LISTS + 1] = nil
	return base.object_list
end

local function create_query_result(self)
	--: is(self, ObjectList)
	--: returns(QueryResult)
	local lists, kept = self.object_lists, self.object_lists.store_database
	local function now()
		kept.changes:record_read("*")
		kept.changes:record_read(self.change_log_key)
		lists.query_count = lists.query_count + 1
		lists.last_query_by_list[self] = lists.query_count
		self:refresh()
		if not is_up_to_date(self) then lists.schedule_processing() end
	end
	local function by(thing)
		--: is(thing, Number)
		--: returns(sqlite_database.SqliteValue)
		return kept:get_sort_key(thing, self.sort_field_number, self.at_change)
	end
	local list = { count = function()
			now()
			return self.visible_objects.count
		end, key_at = function(i)
			now()
			if i < 1 or i > self.visible_objects.count then return nil end
			return kept:get_object_id(self.visible_objects.object_numbers:get(i - 1))
		end, index_of = function(id)
			now()
			local thing = kept:find_object_number(id)
			local can_reach = thing ~= nil and self.query.can_reach(thing)
			local things = self.visible_objects.object_numbers
			if can_reach then for i = 0, self.visible_objects.count - 1 do if things:get(i) == thing then return i + 1, true end end end
			-- Whether it comes later isn't known yet. The same for what can't be reached, or it would tell that there is such a thing.
			if self.is_partial then return nil, false end
			if not thing or not can_reach then return 1, false end
			return insertion_index_of(self.visible_objects, { object_number = thing, sort_key = by(thing) }, by) + 1, false
		end, name = function(id)
			now()
			local thing = kept:find_object_number(id)
			if not thing or not self.query.can_reach(thing) then return "" end
			local shown = by(thing)
			return type(shown) == "string" and shown or type(shown) == "number" and tostring(shown) or ""
		end, is_complete = function()
			now()
			return is_up_to_date(self)
		end, ids = function()
			now()
			return kept:list_object_ids(self.visible_objects.object_numbers, self.visible_objects.count)
		end }
	--: is(list, QueryResult)
	return list
end

function ObjectLists:get_object_list(wanted)
	--: is(wanted, ObjectQuery)
	--: returns(ObjectList)
	if wanted.root_object_id then return create_list(self, wanted, nil, nil) end
	local base = base_of(self, wanted)
	if #wanted.indexed_conditions + #wanted.links == 0 and not wanted.has_unindexed_conditions then return base end
	return create_list(self, wanted, base, nil)
end

function ObjectLists:find_objects(wanted)
	--: is(wanted, ObjectQuery)
	--: returns(QueryResult)
	return create_query_result(self:get_object_list(wanted))
end

function ObjectLists:find_past_objects(wanted, change)
	--: is(wanted, ObjectQuery)
	--: is(change, Number)
	--: returns(QueryResult)
	return create_query_result(create_list(self, wanted, self:get_object_list(wanted), change))
end

-- What a change was told isn't for anybody else: it may stand still in the middle, or come to nothing. So each list that it asked is again
-- as it was, and follows what was changed like any other.
function ObjectLists:restore_lists_after_change()
	--: returns()
	for i = #self.snapshots_before_change, 1, -1 do
		local one = self.snapshots_before_change[i]
		if one then
			local list = one.object_list
			list.visible_objects, list.sort_field_number, list.build_job, list.change_log_version, list.is_partial = one.previous_objects, one.previous_sort_field_number, one.previous_job, one.previous_version, one.was_partial
		end
	end
	if self.snapshots_before_change[1] then
		local none_yet = {}
		--: is(none_yet, List(ObjectListSnapshot))
		self.snapshots_before_change = none_yet
	end
end

function ObjectLists:process_pending_work(ms)
	--: is(ms, Number)
	--: returns(Boolean)
	local from = self.now_ms()
	-- All that aren't done, each time: whatever kept them from it may be over.
	local open = {}
	--: is(open, List(ObjectList))
	for list in pairs(self.last_query_by_list) do if not is_up_to_date(list) then open[#open + 1] = list end end
	for _, list in ipairs(open) do list:refresh() end
	repeat
		local newest, asked = nil, -1
		--: is(newest, Optional(ObjectList))
		for list, at in pairs(self.last_query_by_list) do if list.build_job and at > asked then newest, asked = list, at end end
		if not newest then return false end
		newest:refresh()
		newest:run_build_step()
	until self.now_ms() - from >= ms
	return true
end

M.Lists, M.Found = ObjectLists, ObjectList

return M
