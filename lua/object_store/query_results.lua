-- The lists of objects that store queries return, as sources for views (ui.control). A list holds 4 bytes per object, so any position can
-- be read directly.
--
-- Building a list of very many objects takes longer than a window may be blocked, so it's done in steps: the first ones when the list is
-- first read, the others in process_pending_work.
--
-- - While a list is built for the first time, it shows the objects found so far, in order. Objects that change meanwhile are left out until
--   it's complete.
-- - Up to WORK_LIMITS.max_updated_objects changed objects are moved to their new positions at once. After larger changes, or for another
--   sort field, the list stays as it was until the new one is complete, and can contain objects that no longer match.
-- - Until the store database has sorted the objects by the requested field, they are ordered by title.
local controls = require("ui.control")
local store_database = require("object_store.store_database")
local memories = require("bind.memory")
local property = require("search.property")
local sqlite_database = require("object_store.sqlite_database")

local M = {}

-- Keys are object ids. For an object that the query's is_object_accessible rejects, index_of and name return the same as for an unknown id,
-- because its position or name would reveal its sort key.
-- is_complete(): Returns whether the list is complete and in the requested order. Readers are notified when it is, and when it grows.
-- ids(): Returns the ids of all objects that count() counts, in order. Much faster than calling key_at for each.
--: QueryResult = { count = Function({}, { Number }), key_at = Function({ Number }, { Optional(String) }), index_of = Function({ String }, { Optional(Number), Boolean }), name = Function({ String }, { String }), letters = Optional(Function({ String }, { Optional(String) })), is_complete = Function({}, { Boolean }), ids = Function({}, { List(String) }), is_partially_loaded = Optional(Boolean), find_scroll_anchor = Optional(Function({ String }, { Optional(String), Boolean })) }
--: extends(QueryResult, controls.Source)
-- Called with the most parts to read. Returns whether the object matches, or nil if more parts have to be read to know.
--: MatchStepFunction = Function({ Number }, { Optional(Boolean) })
--: LinkCondition = { field = String, id = String }
-- A case-folded condition that the property index has candidates for. condition_number: Its position among all conditions of the query.
--: IndexedCondition = { condition = property.Condition, condition_number = Number }
-- object_type_name: nil for all types. sort_field: nil for the title. No object has to use these names yet.
-- links: The object has to have all of them.
-- includes_parts: The parts of an object, and their parts, count as its own. Each link and condition can be met by another one.
-- has_unindexed_conditions: Whether there are conditions that aren't in indexed_conditions.
-- root_object_id: Only this object and its parts are searched. Nothing else is read, because even the time that takes would reveal
--   something about the rest of the store.
-- create_match_step_function(object_number, at_change, former_parts, met_requirement): Checks an object as it was after at_change, or as it
--   is now if that's nil. former_parts has parts that objects had then and may not have now, by the number of the object.
--   met_requirement is known to be met by the object or one of its parts.
-- object_meets_requirement(object_number, requirement_number, at_change): Checks the object without its parts. The requirements are the
--   links, followed by all conditions.
-- is_object_accessible(object_number): Whether anything may be revealed about the object, whether it matches or not.
--: ObjectQuery = { object_type_name = Optional(String), sort_field = Optional(String), links = List(LinkCondition), includes_parts = Boolean, indexed_conditions = List(IndexedCondition), has_unindexed_conditions = Boolean, root_object_id = Optional(String),
--:     create_match_step_function = Function({ Number, Optional(Number), Optional(Map(Number, List(Number))), Optional(Number) }, { MatchStepFunction }), object_meets_requirement = Function({ Number, Number, Optional(Number) }, { Boolean }), is_object_accessible = Function({ Number }, { Boolean }) }
--: local Sorted = store_database.SortedPosition
--: ObjectNumberList = { object_numbers = memories.UInt32s, count = Number }
-- step(): Does one piece of work. Returns whether the list is complete.
-- built_list: The objects found so far.
--: ListBuildJob = { step = Function({}, { Boolean }), built_list = ObjectNumberList, sort_field_number = Number, change_log_version = Number }
-- peek(): Returns the current object, or nil at the end. advance(): Moves to the next one.
--: SortedObjectStream = { peek = Function({}, { Optional(Sorted) }), advance = Function({}, {}) }

-- max_updated_objects: The most changed objects that are moved to their new positions at once. After more, the list is rebuilt.
-- rows_per_step, scanned_objects_per_step, checked_objects_per_step: How many table rows are read, objects of a list are scanned, or
--   objects are read one by one in a step. A step takes far less than a millisecond, or a few milliseconds if it reads objects one by one.
-- max_checked_parts: The most parts that are read to update changed objects at once. If there are more, the list is rebuilt.
-- initial_step_count: How many steps run when a list is first read, for at most MAX_INITIAL_WORK_MS. More follow until MIN_INITIAL_WORK_MS.
-- Tests set smaller values.
M.WORK_LIMITS = { max_updated_objects = 64, rows_per_step = 2000, scanned_objects_per_step = 50000, checked_objects_per_step = 50, max_checked_parts = 500, initial_step_count = 6 }
local WORK_LIMITS = M.WORK_LIMITS
local MIN_INITIAL_WORK_MS, MAX_INITIAL_WORK_MS = 4, 12
-- Minimum interval (ms) between notifications that an incomplete list has grown.
local PROGRESS_INTERVAL_MS = 50
-- How many lists of all objects of a type are kept. Queries with many matches are answered by filtering them.
local MAX_CACHED_BASE_LISTS = 6
-- Up to MIN_CANDIDATE_LIMIT candidates, or MAX_CANDIDATE_FRACTION of all objects if that's more, are checked one by one and sorted. With
-- more, filtering the list of all objects is faster, because it's already sorted.
local MIN_CANDIDATE_LIMIT, MAX_CANDIDATE_FRACTION = 500, 1 / 200
-- How many candidates are read from each source in the first round. Doubles with each round.
local INITIAL_LOOKUP_COUNT = 64

local ObjectList = {}
ObjectList.__index = ObjectList
--: NamedObjectList = { cache_key = String, object_list = ObjectList }
local ObjectLists = {}
ObjectLists.__index = ObjectLists
--: ObjectListSnapshot = { object_list = ObjectList, previous_objects = ObjectNumberList, previous_sort_field_number = Number, previous_job = Optional(ListBuildJob), previous_version = Number, was_partial = Boolean }

-- now_ms: A clock of which only differences are used.
-- schedule_processing: Called when process_pending_work has something to do.
-- notify_pending_work: Called when the store database has objects to sort in its own process_pending_work.
function M.create_object_lists(database, memory, now_ms, schedule_processing, notify_pending_work)
	--: is(database, store_database.StoreDatabase)
	--: is(memory, memories.Memory)
	--: is(now_ms, Function({}, { Number }))
	--: is(schedule_processing, Function({}, {}))
	--: is(notify_pending_work, Function({}, {}))
	--: returns(ObjectLists)
	local all, bases, looked = weak_map(), {}, {}
	--: is(looked, List(ObjectListSnapshot))
	--: is(all, Map(ObjectList, Number))
	--: is(bases, List(NamedObjectList))
	-- last_query_by_list: The value of query_count when each list was last read. cached_base_lists: The most recently used one comes first.
	-- snapshots_before_change: The lists that were read during the current change, as they were before.
	return setmetatable({ store_database = database, memory = memory, now_ms = now_ms, schedule_processing = schedule_processing, notify_pending_work = notify_pending_work, last_query_by_list = all, cached_base_lists = bases, query_count = 0, created_list_count = 0, snapshots_before_change = looked }, ObjectLists)
end

-- Lists of object numbers -------------------------------------------------------------------------------------------------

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

local function append_number(memory, list, object_number)
	--: is(memory, memories.Memory)
	--: is(list, ObjectNumberList)
	--: is(object_number, Number)
	--: returns()
	if list.count == list.object_numbers:size() then reserve_capacity(memory, list, list.count + 1) end
	list.object_numbers:set(list.count, object_number)
	list.count = list.count + 1
end

-- Returns the 0-based position at which the object belongs. by_of(object_number): Returns the sort key of an object in the list.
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

-- Removes objects from the 0-based position `start` on.
local function remove_objects(list, few, start)
	--: is(list, ObjectNumberList)
	--: is(few, Map(Number, Boolean))
	--: is(start, Number)
	--: returns()
	local object_numbers, to, from = list.object_numbers, start, start
	-- Moves each run of remaining objects as a whole.
	for i = start, list.count - 1 do
		if few[object_numbers:get(i)] then
			if to ~= from then object_numbers:copy(to, object_numbers, from, i - from) end
			to, from = to + i - from, i + 1
		end
	end
	if to ~= from then object_numbers:copy(to, object_numbers, from, list.count - from) end
	list.count = to + list.count - from
end

local function is_sorted_before(a, b)
	--: is(a, Sorted)
	--: is(b, Sorted)
	--: returns(Boolean)
	return store_database.comes_before(a.sort_key, a.object_number, b.sort_key, b.object_number)
end

-- Inserts objects that aren't in the list yet. Sorts `few`.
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
	local object_numbers, last = list.object_numbers, list.count
	-- Backwards, so that no object is overwritten before it has been moved.
	for i = #few, 1, -1 do
		local place, one = places[i] or 0, few[i]
		object_numbers:copy(place + i, object_numbers, place, last - place)
		if one then object_numbers:set(place + i - 1, one.object_number) end
		last = place
	end
	list.count = list.count + #few
end

-- Keeps the first occurrence of each object.
local function remove_duplicates(memory, list, newest)
	--: is(memory, memories.Memory)
	--: is(list, ObjectNumberList)
	--: is(newest, Number)
	--: returns()
	local seen, object_numbers, to = memory.Bytes(newest + 1), list.object_numbers, 0
	for i = 0, list.count - 1 do
		local object_number = object_numbers:get(i)
		if seen:get(object_number) == 0 then
			seen:set(object_number, 1)
			object_numbers:set(to, object_number)
			to = to + 1
		end
	end
	list.count = to
end

-- Sorting in steps --------------------------------------------------------------------------------------------------------

local function create_table_stream(database, kind, field)
	--: is(database, store_database.StoreDatabase)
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
		database:for_each_sorted_object(kind, field, last, math.ceil(WORK_LIMITS.rows_per_step / 4), function(object_number, get_sort_key)
			local one = { object_number = object_number, sort_key = get_sort_key() }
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

-- Sorts objects that no table has sorted, in runs of 500 that merge_streams can combine.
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

local function merge_streams(streams)
	--: is(streams, List(SortedObjectStream))
	--: returns(SortedObjectStream)
	-- A binary heap, so that few streams are compared for each object.
	local heap = {}
	--: is(heap, List({ one = Sorted, stream = SortedObjectStream }))
	local function sift_down(i)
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
	for i = math.floor(#heap / 2), 1, -1 do sift_down(i) end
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
			sift_down(1)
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

-- Reads the objects of the given types from the tables, where they are already sorted.
local function create_full_list_job(self, kinds, order)
	--: is(self, ObjectList)
	--: is(kinds, List(Number))
	--: is(order, Number)
	--: returns(ListBuildJob)
	local database, memory = self.object_lists.store_database, self.object_lists.memory
	local into, kind = create_number_list(memory), kinds[1]
	if not kind then return create_job(self, order, function() return true end, into) end
	if #kinds == 1 then
		local last = nil
		--: is(last, Optional(Sorted))
		return create_job(self, order, function()
			local count = 0
			database:for_each_sorted_object(kind, order, last, WORK_LIMITS.rows_per_step, function(object_number, get_sort_key)
				count = count + 1
				append_number(memory, into, object_number)
				if count == WORK_LIMITS.rows_per_step then last = { object_number = object_number, sort_key = get_sort_key() } end
			end)
			return count < WORK_LIMITS.rows_per_step
		end, into)
	end
	local streams, all = {}, nil
	--: is(streams, List(SortedObjectStream))
	--: is(all, Optional(SortedObjectStream))
	return create_job(self, order, function()
		local next_kind = kinds[#streams + 1]
		if next_kind then
			streams[#streams + 1] = create_table_stream(database, next_kind, order)
			return false
		end
		local stream = all or merge_streams(streams)
		all = stream
		for _ = 1, math.ceil(WORK_LIMITS.rows_per_step / 4) do
			local one = stream.peek()
			if not one then return true end
			append_number(memory, into, one.object_number)
			stream.advance()
		end
		return false
	end, into)
end

-- To be called when a job copies another list. That one can have got another sort field since the job was created, and can contain objects
-- that were never sorted by the requested one.
local function copy_sort_field(self, from)
	--: is(self, ObjectList)
	--: is(from, ObjectList)
	--: returns()
	local own = self.build_job
	if own then own.sort_field_number = from.sort_field_number end
end

-- Keeps those objects of the base list that are in the set of each link and of each indexed condition.
local function create_filter_job(self, base, order)
	--: is(self, ObjectList)
	--: is(base, ObjectList)
	--: is(order, Number)
	--: returns(ListBuildJob)
	local database, memory, wanted = self.object_lists.store_database, self.object_lists.memory, self.query
	local into, size = create_number_list(memory), database:get_max_object_number() + 1
	local gather, sets = {}, {}
	--: is(gather, List(Function({}, { Boolean })))
	--: is(sets, List(memories.Bytes))
	-- page(after, set): Adds the next objects to the set. Returns the last number that it read, or nil at the end.
	local function add_set(page)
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
	local function add_to_set(set, list)
		--: is(set, memories.Bytes)
		--: is(list, List(Number))
		--: returns(Optional(Number))
		for _, object_number in ipairs(list) do if object_number < size then set:set(object_number, 1) end end
		return #list == WORK_LIMITS.rows_per_step and list[WORK_LIMITS.rows_per_step] or nil
	end
	for _, link in ipairs(wanted.links) do
		local name, target = database:find_name_number(link.field), database:find_object_number(link.id)
		if not name or not target then return create_job(self, order, function() return true end, into) end
		add_set(function(after, set) return add_to_set(set, database:list_linking_objects(name, target, after, WORK_LIMITS.rows_per_step)) end)
	end
	local unread, numbers = nil, {}
	--: is(unread, Optional(memories.Bytes)); is(numbers, List(Number))
	for i = 1, #wanted.links do numbers[i] = i end
	for _, one in ipairs(wanted.indexed_conditions) do
		for _, lead in ipairs(database.property_index:create_condition_cursors(one.condition)) do
			numbers[#numbers + 1] = #wanted.links + one.condition_number
			-- 1: matches. 3: may match.
			add_set(function(_, set)
				local some, is_end, is_sure = lead.read_next_candidates(WORK_LIMITS.rows_per_step)
				for _, object_number in ipairs(some) do if object_number < size and (is_sure or set:get(object_number) == 0) then set:set(object_number, is_sure and 1 or 3) end end
				return not is_end and 0 or nil
			end)
		end
	end
	if #wanted.indexed_conditions > 0 then
		-- Read before the index: an object that is indexed meanwhile is in this set, in the results of the index, or in both.
		local set, last = memory.Bytes(size), 0
		unread = set
		table.insert(gather, 1, function()
			local reached = add_to_set(set, database:list_unindexed_objects(last, WORK_LIMITS.rows_per_step))
			last = reached or last
			return reached == nil
		end)
	end
	-- Adds the parents of the matching objects to each set, and their parents. 2: this object or one of its parts matches, and its parents
	-- have been added. That is certain except for objects that changed since, which finish_job updates.
	local function propagate_to_parents(i, set)
		--: is(i, Number)
		--: is(set, memories.Bytes)
		--: returns()
		local object_number, number, is_link = 0, numbers[i] or i, i <= #wanted.links
		gather[#gather + 1] = function()
			local most, followed = math.min(size - 1, object_number + WORK_LIMITS.scanned_objects_per_step), 0
			while object_number < most and followed < WORK_LIMITS.checked_objects_per_step do
				object_number = object_number + 1
				local is_unread = not is_link and unread ~= nil and unread:get(object_number) == 1
				local has = set:get(object_number)
				if has == 1 or has == 3 or has == 0 and is_unread then
					followed = followed + 1
					local is_sure = not is_unread and has == 1
					local parent_number = (is_sure or wanted.object_meets_requirement(object_number, number, nil)) and object_number or nil
					--: is(parent_number, Optional(Number))
					if not parent_number then set:set(object_number, 0) end
					while parent_number and parent_number < size and set:get(parent_number) ~= 2 do
						set:set(parent_number, 2)
						parent_number = not database:is_deleted(parent_number, nil) and database:get_parent(parent_number, nil) or nil
					end
				end
			end
			return object_number >= size - 1
		end
	end
	if wanted.includes_parts then for i, set in ipairs(sets) do propagate_to_parents(i, set) end end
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
			-- A copy, because the base list can change before this job ends.
			if not base:refresh_and_check_built() then
				base:run_build_step()
				return false
			end
			source.object_numbers, source.count, at = memory.UInt32s(math.max(base.visible_objects.count, 1)), base.visible_objects.count, at + 1
			source.object_numbers:copy(0, base.visible_objects.object_numbers, 0, source.count)
			copy_sort_field(self, base)
			return false
		end
		local object_numbers, looked_at = source.object_numbers, 0
		count = math.min(source.count, from + WORK_LIMITS.scanned_objects_per_step)
		while from < count and looked_at < WORK_LIMITS.checked_objects_per_step do
			local object_number = object_numbers:get(from)
			local is_in, is_sure = true, are_sure
			for i = 1, #sets do
				local set = sets[i]
				if wanted.includes_parts then
					is_in = is_in and set ~= nil and object_number < size and set:get(object_number) == 2
				-- The sets of the links come first. Objects that aren't indexed yet have to be checked.
				elseif set and (object_number >= size or set:get(object_number) == 0) then
					is_in = is_in and i > #wanted.links and unread ~= nil and (object_number >= size or unread:get(object_number) == 1)
					is_sure = false
				elseif set and i > #wanted.links and (set:get(object_number) == 3 or unread and unread:get(object_number) == 1) then
					is_sure = false
				end
			end
			if is_in and not is_sure then
				looked_at = looked_at + 1
				local step = try or wanted.create_match_step_function(object_number, nil, nil, nil)
				local belongs = step(WORK_LIMITS.checked_objects_per_step)
				try = belongs == nil and step or nil
				if try then return false end
				is_in = belongs == true
			end
			from = from + 1
			if is_in then append_number(memory, into, object_number) end
		end
		return from >= source.count
	end, into)
end

-- Returns a step function that appends the merged streams to the list.
local function create_merge_step_function(memory, streams, into)
	--: is(memory, memories.Memory)
	--: is(streams, List(SortedObjectStream))
	--: is(into, ObjectNumberList)
	--: returns(Function({}, { Boolean }))
	local stream = merge_streams(streams)
	return function()
		for _ = 1, WORK_LIMITS.rows_per_step do
			local one = stream.peek()
			if not one then return true end
			append_number(memory, into, one.object_number)
			stream.advance()
		end
		return false
	end
end

-- Finds the matches through the link or condition with the fewest candidates. Reads from all in turn, more in each round, until one has no
-- more, then checks and sorts its candidates. If all have too many, continues as create_filter_job.
local function create_index_job(self, base, order)
	--: is(self, ObjectList); is(base, ObjectList); is(order, Number)
	--: returns(ListBuildJob)
	local database, memory, wanted = self.object_lists.store_database, self.object_lists.memory, self.query
	local into, sort, most = create_number_list(memory), create_run_sorter(), math.max(MIN_CANDIDATE_LIMIT, database:get_max_object_number() * MAX_CANDIDATE_FRACTION)
	-- read_next(count): Returns the next candidates, and whether they were the last ones.
	-- requirement_number: As in ObjectQuery.object_meets_requirement.
	--: CandidateSource = { read_next = Function({ Number }, { List(Number), Boolean }), candidates = List(Number), requirement_number = Number }
	local ways, unread = {}, {}
	--: is(ways, List(CandidateSource)); is(unread, List(Number))
	for i, link in ipairs(wanted.links) do
		local name, target, last = database:find_name_number(link.field), database:find_object_number(link.id), 0
		if not name or not target then return create_job(self, order, function() return true end, into) end
		ways[#ways + 1] = { read_next = function(count)
			local some = database:list_linking_objects(name, target, last, count)
			last = some[#some] or last
			return some, #some < count
		end, candidates = {}, requirement_number = i }
	end
	for _, one in ipairs(wanted.indexed_conditions) do
		for _, lead in ipairs(database.property_index:create_condition_cursors(one.condition)) do
			ways[#ways + 1] = { read_next = function(count)
				local some, is_end = lead.read_next_candidates(count)
				return some, is_end
			end, candidates = {}, requirement_number = #wanted.links + one.condition_number }
		end
	end
	local turn, size, is_any_left, last_unread, are_unread_known, chosen, finish, try = 0, INITIAL_LOOKUP_COUNT, false, 0, #wanted.indexed_conditions == 0, nil, nil, nil
	--: is(is_any_left, Boolean); is(chosen, Optional(CandidateSource)); is(finish, Optional(Function({}, { Boolean }))); is(try, Optional(MatchStepFunction))
	-- The objects to check, each once: the candidates, and with includes_parts also everything that they are part of.
	local looked, at, all, known, read = {}, 0, {}, {}, 0
	--: is(looked, Map(Number, Boolean)); is(all, List(Number)); is(known, Map(Number, Boolean))
	local function fall_back_to_filtering()
		local next_job, own = create_filter_job(self, base, order), self.build_job
		-- finish_job has to update the objects that changed since the first job was created.
		if own then next_job.change_log_version = own.change_log_version end
		self.build_job = next_job
		if self.is_partial then self.visible_objects = next_job.built_list end
		return false
	end
	return create_job(self, order, function()
		if finish then return finish() end
		if not are_unread_known then
			local some = database:list_unindexed_objects(last_unread, WORK_LIMITS.rows_per_step)
			for _, object_number in ipairs(some) do unread[#unread + 1] = object_number end
			last_unread, are_unread_known = some[#some] or last_unread, #some < WORK_LIMITS.rows_per_step
			if #unread > most then return fall_back_to_filtering() end
			return false
		end
		local way = chosen
		if not way then
			turn = turn + 1
			if turn > #ways then
				if not is_any_left then return fall_back_to_filtering() end
				turn, size, is_any_left = 1, size * 2, false
			end
			local own = ways[turn]
			if not own or #own.candidates > most then return false end
			is_any_left = true
			local some, is_end = own.read_next(math.min(size, WORK_LIMITS.rows_per_step))
			for _, object_number in ipairs(some) do own.candidates[#own.candidates + 1] = object_number end
			if is_end and #own.candidates <= most then
				chosen = own
				for _, object_number in ipairs(unread) do own.candidates[#own.candidates + 1] = object_number end
			end
			return false
		end
		for _ = 1, WORK_LIMITS.checked_objects_per_step do
			local object_number = all[read + 1]
			if object_number then
				local step = try or wanted.create_match_step_function(object_number, nil, nil, wanted.includes_parts and way.requirement_number or nil)
				local is_in = step(WORK_LIMITS.checked_objects_per_step)
				try = is_in == nil and step or nil
				if try then return false end
				read = read + 1
				if is_in then sort.add({ object_number = object_number, sort_key = database:get_sort_key(object_number, order, nil) }) end
				continue
			end
			at = at + 1
			local given = way.candidates[at]
			if not given then
				finish = create_merge_step_function(memory, sort.streams(), into)
				return false
			end
			if looked[given] then continue end
			looked[given] = true
			if not wanted.includes_parts then all[#all + 1] = given
			elseif not database:is_deleted(given, nil) and wanted.object_meets_requirement(given, way.requirement_number, nil) then
				local parent_number = given
				--: is(parent_number, Optional(Number))
				while parent_number and not known[parent_number] do
					all[#all + 1], known[parent_number] = parent_number, true
					parent_number = not database:is_deleted(parent_number, nil) and database:get_parent(parent_number, nil) or nil
				end
			end
		end
		return false
	end, into)
end


-- Finds the matches among an object and its parts, and their parts, without reading anything else in the store.
local function create_subtree_job(self, root, order)
	--: is(self, ObjectList)
	--: is(root, String)
	--: is(order, Number)
	--: returns(ListBuildJob)
	local database, memory, trying = self.object_lists.store_database, self.object_lists.memory, self.query.create_match_step_function
	local into, sort, of, top = create_number_list(memory), create_run_sorter(), database:find_name_number("of"), database:find_object_number(root)
	if not top then return create_job(self, order, function() return true end, into) end
	local found, known, at, read, last = { top }, { [top] = true }, 1, 0, 0
	--: is(known, Map(Number, Boolean))
	local finish, try = nil, nil
	--: is(finish, Optional(Function({}, { Boolean })))
	--: is(try, Optional(MatchStepFunction))
	return create_job(self, order, function()
		if finish then return finish() end
		-- Checks the objects found so far before it reads the parts of the next one.
		for _ = 1, WORK_LIMITS.checked_objects_per_step do
			local object_number = found[read + 1]
			if not object_number then break end
			local step = try or trying(object_number, nil, nil, nil)
			local is_in = step(WORK_LIMITS.checked_objects_per_step)
			try = is_in == nil and step or nil
			if try then return false end
			read = read + 1
			if is_in then sort.add({ object_number = object_number, sort_key = database:get_sort_key(object_number, order, nil) }) end
		end
		local object_number = found[at]
		if read < #found then return false end
		if object_number and of then
			local parts = database:list_linking_objects(of, object_number, last, WORK_LIMITS.checked_objects_per_step)
			for _, part in ipairs(parts) do
				if not known[part] and self.query.is_object_accessible(part) then found[#found + 1], known[part] = part, true end
			end
			last = parts[WORK_LIMITS.checked_objects_per_step] or 0
			if not parts[WORK_LIMITS.checked_objects_per_step] then at = at + 1 end
			return false
		end
		finish = create_merge_step_function(memory, sort.streams(), into)
		return false
	end, into)
end

-- Builds a list as it was after a change: the current list without all objects that changed since, plus those of them that matched then.
local function create_past_list_job(self, now, change, order)
	--: is(self, ObjectList)
	--: is(now, ObjectList)
	--: is(change, Number)
	--: is(order, Number)
	--: returns(ListBuildJob)
	local database, memory, wanted = self.object_lists.store_database, self.object_lists.memory, self.query
	local into, sort, changed, marked, parts_then = create_number_list(memory), create_run_sorter(), {}, {}, {}
	--: is(parts_then, Map(Number, List(Number)))
	--: is(changed, List(Number))
	--: is(marked, Map(Number, Boolean))
	local part, read, last, from, source = 1, 0, 0, 0, create_number_list(memory)
	local stream, try, climbed = nil, nil, 0
	--: is(stream, Optional(SortedObjectStream))
	--: is(try, Optional(MatchStepFunction))
	-- The last change that parts_then covers.
	local known_until = 0
	-- The parents of a part, then and now, can match because of it.
	local function add_parents(object_number)
		--: is(object_number, Number)
		--: returns()
		for _, parent_number in ipairs({ database:get_parent(object_number, change) or 0, database:get_parent(object_number, last) or 0 }) do
			if parent_number ~= 0 and not marked[parent_number] then changed[#changed + 1], marked[parent_number] = parent_number, true end
		end
		local parent_number = database:get_parent(object_number, change)
		if not parent_number then return end
		local list = parts_then[parent_number] or {}
		list[#list + 1] = object_number
		parts_then[parent_number] = list
	end
	-- The sort keys at the time when the list was copied, because they can change while this job runs.
	local function by_of(object_number)
		--: is(object_number, Number)
		--: returns(sqlite_database.SqliteValue)
		return database:get_sort_key(object_number, order, last)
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
			order, last, part, from = now.sort_field_number, database.last_notified_change, 2, change
			known_until = last
		elseif part == 2 then
			local reached = database:for_each_changed_object(from, known_until, WORK_LIMITS.checked_objects_per_step, function(object_number)
				--: is(object_number, Number)
				if not marked[object_number] then changed[#changed + 1], marked[object_number] = object_number, true end
			end)
			if reached then from = reached else part = wanted.includes_parts and 3 or 4 end
		elseif part == 3 then
			for _ = 1, WORK_LIMITS.checked_objects_per_step do
				local object_number = changed[climbed + 1]
				if not object_number then
					part = 4
					return false
				end
				climbed = climbed + 1
				add_parents(object_number)
			end
		elseif part == 4 then
			for _ = 1, WORK_LIMITS.checked_objects_per_step do
				local object_number = changed[read + 1]
				if not object_number then break end
				local step = try or wanted.create_match_step_function(object_number, change, parts_then, nil)
				local is_in = step(WORK_LIMITS.checked_objects_per_step)
				try = is_in == nil and step or nil
				if try then return false end
				-- A part that was moved away after known_until is neither among the current parts nor in parts_then,
				-- so the newer changes are read first.
				local newest = not is_in and wanted.includes_parts and database:get_last_change_number() or known_until
				if newest > known_until then
					part, from, known_until = 2, known_until, newest
					return false
				end
				read = read + 1
				if is_in then sort.add({ object_number = object_number, sort_key = database:get_sort_key(object_number, order, change) }) end
			end
			if read == #changed then stream, part, from = merge_streams(sort.streams()), 5, 0 end
		else
			local sorted = stream
			for _ = 1, WORK_LIMITS.checked_objects_per_step do
				local one = sorted and sorted.peek()
				-- After the last changed object, the rest of the list follows, also in several steps.
				local place = one and insertion_index_of(source, one, by_of) or source.count
				local most = math.min(place, from + WORK_LIMITS.scanned_objects_per_step)
				for i = from, most - 1 do
					local object_number = source.object_numbers:get(i)
					if not marked[object_number] then append_number(memory, into, object_number) end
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

-- Falls back to the title while no object has the requested field.
local function get_requested_sort_field(self)
	--: is(self, ObjectList)
	--: returns(Number)
	local database, order = self.object_lists.store_database, self.query.sort_field
	return order and database:find_name_number(order) or database:find_name_number("title") or 0
end

-- Returns the numbers of the object types, and the field by which they can be sorted now. Requests the missing sort orders.
local function request_sorting(self)
	--: is(self, ObjectList)
	--: returns(List(Number), Number)
	local database, wanted, order = self.object_lists.store_database, self.query, get_requested_sort_field(self)
	local kinds = {}
	--: is(kinds, List(Number))
	if wanted.root_object_id then return kinds, order end
	if wanted.object_type_name then
		local kind = database:find_name_number(wanted.object_type_name)
		if kind and #database:list_sort_fields(kind) > 0 then kinds[1] = kind end
	else
		kinds = database:list_object_types()
	end
	local is_sorted = true
	for _, kind in ipairs(kinds) do
		if not database:is_sorted(kind, order) then
			if not database:is_being_sorted(kind, order) then
				database:request_order(kind, order)
				self.object_lists.notify_pending_work()
				self.object_lists.schedule_processing()
			end
			is_sorted = database:is_sorted(kind, order) and is_sorted
		end
	end
	return kinds, is_sorted and order or database:find_name_number("title") or 0
end

-- Computed each time instead of stored, so it can't be outdated.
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
	local database, order = self.object_lists.store_database, self.sort_field_number
	return function(object_number)
		--: is(object_number, Number)
		return database:get_sort_key(object_number, order, nil)
	end
end

-- Returns the objects that changed after a version, or nil if there are too many or the change can affect other objects.
local function list_changed_objects(self, version)
	--: is(self, ObjectList)
	--: is(version, Number)
	--: returns(Optional(Map(Number, Boolean)))
	local database, few, count = self.object_lists.store_database, {}, 0
	--: is(few, Map(Number, Boolean))
	local with_parts = self.query.includes_parts
	local function add_one(found_thing)
		--: is(found_thing, Optional(Number))
		--: returns()
		local object_number = found_thing
		while object_number and not few[object_number] and count <= WORK_LIMITS.max_updated_objects do
			few[object_number], count = true, count + 1
			object_number = with_parts and database:get_parent(object_number, nil) or nil
		end
	end
	local keys = database.changes:list_changed_keys_since(version)
	if not keys then return nil end
	for _, key in ipairs(keys) do
		-- Keys with a slash aren't object ids: "parts/" and an id for an object whose parts changed, "doing/" for undo.
		if key:find("/", 1, true) then
			if key:sub(1, 6) == "parts/" then
				if self.query.root_object_id then return nil end
				if with_parts then add_one(database:find_object_number(key:sub(7))) end
			end
		else
			add_one(database:find_object_number(key))
		end
		if count > WORK_LIMITS.max_updated_objects then return nil end
	end
	return few
end

-- Moves changed objects to their current positions. Returns false and changes nothing if too many parts have to be read.
local function update_changed_objects(self, few)
	--: is(self, ObjectList)
	--: is(few, Map(Number, Boolean))
	--: returns(Boolean)
	if next(few) == nil then return true end
	local fitting, most = {}, WORK_LIMITS.max_checked_parts
	--: is(fitting, List(Sorted))
	for object_number in pairs(few) do
		local step = self.query.create_match_step_function(object_number, nil, nil, nil)
		local is_in = step(WORK_LIMITS.checked_objects_per_step)
		while is_in == nil do
			most = most - WORK_LIMITS.checked_objects_per_step
			if most <= 0 then return false end
			is_in = step(WORK_LIMITS.checked_objects_per_step)
		end
		if is_in then fitting[#fitting + 1] = { object_number = object_number, sort_key = self.object_lists.store_database:get_sort_key(object_number, self.sort_field_number, nil) } end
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
	local database, lists = self.object_lists.store_database, self.object_lists
	self.visible_objects, self.sort_field_number, self.build_job, self.is_partial = job.built_list, job.sort_field_number, nil, false
	-- A list of the past doesn't change, except for which of its objects may be shown.
	if self.at_change then
		self.change_log_version = database.changes.version
		return
	end
	local few = list_changed_objects(self, job.change_log_version)
	if few and update_changed_objects(self, few) then
		self.change_log_version = database.changes.version
	else
		remove_duplicates(lists.memory, self.visible_objects, database:get_max_object_number())
		self.change_log_version = job.change_log_version
		start_job(self)
	end
end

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

local function run_initial_steps(self)
	--: is(self, ObjectList)
	--: returns()
	local lists, steps = self.object_lists, 0
	local from = lists.now_ms()
	while self.build_job and lists.now_ms() - from < (steps < WORK_LIMITS.initial_step_count and MAX_INITIAL_WORK_MS or MIN_INITIAL_WORK_MS) do
		steps = steps + 1
		self:run_build_step()
	end
end

-- Returns whether no job is left. The list can still have another order than the requested one.
function ObjectList:refresh_and_check_built()
	--: returns(Boolean)
	self:refresh()
	return self.build_job == nil
end

-- Applies all changes since the last call, or starts a job that does.
function ObjectList:refresh()
	--: returns()
	local database, lists = self.object_lists.store_database, self.object_lists
	local version = database.changes.version
	-- During a change, the list has to be complete for the code that continues writing. It's discarded afterwards, because the change can
	-- fail.
	if database.active_change then
		database:flush()
		local before = { object_list = self, previous_objects = self.visible_objects, previous_sort_field_number = self.sort_field_number, previous_job = self.build_job, previous_version = self.change_log_version, was_partial = self.is_partial }
		--: is(before, ObjectListSnapshot)
		lists.snapshots_before_change[#lists.snapshots_before_change + 1] = before
		self.is_partial = false
		start_job(self)
		-- A step can replace the job.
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
			-- A list of the past only has to be rebuilt for a limited store, because which objects belong to that can have changed.
			is_old = self.query.root_object_id ~= nil
		else
			local few = list_changed_objects(self, self.change_log_version)
			if not few then
				-- Shows the objects found so far until the new list is complete.
				if self.is_partial then self.is_partial, self.build_job = false, nil end
				is_old = true
			elseif self.is_partial then
				-- Added again by finish_job. A reader may have read them already, and would get them a second time at another position.
				remove_objects(self.visible_objects, few, 0)
				for object_number in pairs(few) do self.deferred_objects[object_number] = true end
			else
				-- Uses the current order of the list, even if the changed objects have not been sorted by the requested field yet.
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
	-- visible_objects: While is_partial, the same list as the job's built_list.
	-- change_log_version: The version of the change log that visible_objects reflects, or -1 if it hasn't been built.
	-- deferred_objects: Changed while is_partial, and left out until the list is complete.
	local late = {}
	--: is(late, Map(Number, Boolean))
	local self = setmetatable({ object_lists = lists, query = wanted, base_list = base, at_change = change, change_log_key = "list/" .. lists.created_list_count, visible_objects = create_number_list(lists.memory), sort_field_number = 0,
		change_log_version = -1, build_job = nil, is_partial = false, deferred_objects = late, notified_at_ms = 0 }, ObjectList)
	--: is(self.build_job, Optional(ListBuildJob))
	return self
end

-- Returns the list of all objects of a type, which other lists are built from.
function base_of(lists, wanted)
	--: is(lists, ObjectLists)
	--: is(wanted, ObjectQuery)
	--: returns(ObjectList)
	local name, database = (wanted.object_type_name or "") .. "\0" .. (wanted.sort_field or ""), lists.store_database
	for i, one in ipairs(lists.cached_base_lists) do
		if one.cache_key == name then
			table.insert(lists.cached_base_lists, 1, (table.remove(lists.cached_base_lists, i)))
			return one.object_list
		end
	end
	local kind = wanted.object_type_name
	local all = { object_type_name = kind, sort_field = wanted.sort_field, links = {}, includes_parts = false, indexed_conditions = {}, has_unindexed_conditions = false, root_object_id = nil,
		create_match_step_function = function(object_number, at)
			local own = database:get_object_type(object_number, at)
			local is_in = not database:is_deleted(object_number, at) and (not kind or own ~= 0 and own == database:find_name_number(kind)) and database:had_statements(object_number, at)
			return function() return is_in end
		end, object_meets_requirement = function() return true end, is_object_accessible = function() return true end }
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
	local lists, database = self.object_lists, self.object_lists.store_database
	local function now()
		database.changes:record_read("*")
		database.changes:record_read(self.change_log_key)
		lists.query_count = lists.query_count + 1
		lists.last_query_by_list[self] = lists.query_count
		self:refresh()
		if not is_up_to_date(self) then lists.schedule_processing() end
	end
	local function by(object_number)
		--: is(object_number, Number)
		--: returns(sqlite_database.SqliteValue)
		return database:get_sort_key(object_number, self.sort_field_number, self.at_change)
	end
	local list = { count = function()
			now()
			return self.visible_objects.count
		end, key_at = function(i)
			now()
			if i < 1 or i > self.visible_objects.count then return nil end
			return database:get_object_id(self.visible_objects.object_numbers:get(i - 1))
		end, index_of = function(id)
			now()
			local object_number = database:find_object_number(id)
			local can_reach = object_number ~= nil and self.query.is_object_accessible(object_number)
			local object_numbers = self.visible_objects.object_numbers
			if can_reach then for i = 0, self.visible_objects.count - 1 do if object_numbers:get(i) == object_number then return i + 1, true end end end
			-- Its position isn't known yet. The same result for inaccessible objects, so that it doesn't reveal that they exist.
			if self.is_partial then return nil, false end
			if not object_number or not can_reach then return 1, false end
			return insertion_index_of(self.visible_objects, { object_number = object_number, sort_key = by(object_number) }, by) + 1, false
		end, name = function(id)
			now()
			local object_number = database:find_object_number(id)
			if not object_number or not self.query.is_object_accessible(object_number) then return "" end
			local shown = by(object_number)
			return type(shown) == "string" and shown or type(shown) == "number" and tostring(shown) or ""
		end, is_complete = function()
			now()
			return is_up_to_date(self)
		end, ids = function()
			now()
			return database:list_object_ids(self.visible_objects.object_numbers, self.visible_objects.count)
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

-- Returns the matches as they were after a change.
function ObjectLists:find_past_objects(wanted, change)
	--: is(wanted, ObjectQuery)
	--: is(change, Number)
	--: returns(QueryResult)
	return create_query_result(create_list(self, wanted, self:get_object_list(wanted), change))
end

-- Restores the lists that were read during a change, because it can be suspended or fail. They then follow its changes like any other list.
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

-- Continues building lists for about the given time, at least one step, the most recently read list first. Returns whether there is more to
-- do.
function ObjectLists:process_pending_work(ms)
	--: is(ms, Number)
	--: returns(Boolean)
	local from = self.now_ms()
	-- Refreshes all incomplete lists each time, because what they waited for may have been done.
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
