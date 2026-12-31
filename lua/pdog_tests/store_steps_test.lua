-- The store (object_store.store) against lua/pdog_tests/store/simple.lua, which means the same with plain tables. SEED chooses the random steps, COUNT how many.
local support = ...
local simple = require("pdog_tests.store.simple")

local opened = support.load("store/opened.lua")
local open, finish, with_file, list_of, text_has, words, standing_still, in_small_pieces = opened.open, opened.finish, opened.with_file, opened.list_of, opened.text_has, opened.words, opened.standing_still, opened.in_small_pieces
local eq, memory = support.eq, support.memory

local T = {}

-- How often a list wasn't done when it was compared.
local unfinished = 0

-- What a value is in store/simple.lua.
local function told(value, id)
	if id then return "l" .. id end
	if value == nil then return "-" end
	if type(value) == "number" then return "n" .. value end
	return (type(value) == "string" and "s" or "b") .. tostring(value)
end

local FIELDS = { "title", "text", "a", "tags", "next" }
local QUERIES = { {}, { object_type = "song" }, { object_type = "page", order = "a" }, { object_type = "song", conditions = text_has("OTHER") }, { conditions = text_has("x"), order = "text" } }

-- is_slow: it's called with standing_still
local function random_steps(seed, count, is_slow)
	local stood_still = 0
	with_file(function(path)
		local function random(most)
			seed = seed * 16807 % 2147483647
			return seed % most + 1
		end
		local function one_of(list) return list[random(#list)] end
		local model = simple.new()
		-- Two that have it open, as two processes would.
		local keepers = { open(path), open(path) }
		-- carried: lists that go on being made while things change, each with what it's of
		local things, roots, sources, carried = {}, {}, { {}, {} }, { {}, {} }
		local long = ("a longer text to be changed at one place; "):rep(30)
		local function scopes(k)
			local all = { { store = keepers[k].user_store, program = "" }, { store = keepers[k].create_program_store({ program = "all", version = "1" }), program = "all" } }
			for i, id in ipairs(roots) do
				local thing = keepers[k].user_store.find_object(id)
				if thing then
					all[#all + 1] = { store = keepers[k].create_program_store({ program = "p" .. i, version = "1" }, thing), program = "p" .. i, root = id }
				end
			end
			return all
		end
		local function handle(scope, id)
			if scope.root and not model:inside(scope.root, id) then return nil end
			return scope.store.find_object(id)
		end
		local function value()
			local kind = random(8)
			if kind == 1 then return nil end
			if kind == 2 then return random(50) end
			if kind == 3 then return random(2) == 1 end
			if kind < 6 then
				local at = random(#long)
				long = long:sub(1, at) .. "X" .. long:sub(at + random(3))
				return long
			end
			return one_of({ "one", "Other", "", "x", "Zebra" }) .. random(4)
		end
		-- One thing that is written, in the store and in the model.
		local function write(scope, thing)
			local id, program, field, what = thing.id, scope.program, one_of(FIELDS), random(12)
			-- What a program makes belongs to its page, and on a deleted one nothing new can be.
			local is_new = scope.root ~= nil and not model:inside(scope.root, id)
			if is_new then
				if model:is_lost(scope.root) then return end
				model:put(id, "of", program, "", "l" .. scope.root)
			end
			if what <= 5 then
				local v = value()
				thing.set(field, v)
				model:put(id, field, program, "", told(v))
			elseif what == 6 then
				thing.remove_own_statement(field)
				model:put(id, field, program, "", nil)
			elseif what == 7 then
				local kind = one_of({ "song", "page" })
				thing.set("kind", kind)
				model:put(id, "kind", program, "", "s" .. kind)
			elseif what == 8 and random(3) == 1 then
				thing.delete()
				model:delete(id, program)
			elseif what == 8 and not is_new then
				local on = model:link(id, "of")
				if not (on and model:is_lost(on)) then
					thing.restore()
					model:restore(id, program)
				end
			else
				local other = #things > 0 and handle(scope, one_of(things)) or thing
				if what == 9 then
					thing.set_link(field, other)
					model:put(id, field, program, "", "l" .. other.id)
				elseif what == 10 then
					thing.remove_link(field, other)
					model:put(id, field, program, other.id, "-")
				elseif what == 11 and not model:is_lost(other.id) and not model:inside(id, other.id) and id ~= scope.root then
					thing.set_link("of", other)
					model:put(id, "of", program, "", "l" .. other.id)
				else
					local at = "p" .. random(9)
					thing.add_object_link(field, other, at)
					model:put(id, field, program, other.id, "s" .. at)
				end
			end
		end
		local function key(ids) local set = {} for id in pairs(ids) do set[#set + 1] = id end table.sort(set) return words(set) end
		local function same_look(look, id, at, readable, not_its_parts)
			for _, field in ipairs(FIELDS) do
				if readable or field == "title" then
					local v, l = look.text(field), look.link(field)
					if v == nil then v = look.number(field) end
					if v == nil then v = look.flag(field) end
					local expected = model:heard(id, field, "", at) or "-"
					if told(v, l and l.id) ~= expected then error(("%s of %s at %s: %s, not %s"):format(field, id, tostring(at), told(v, l and l.id), expected), 0) end
				end
			end
			if not readable then return end
			for _, field in ipairs({ "tags", "next" }) do
				local ids = {}
				for i, other in ipairs(look.links(field)) do ids[i] = other.id end
				eq(words(ids), words(model:set(id, field, at)), field)
			end
			if not not_its_parts then
			local ids = {}
			for i, other in ipairs(look.list_child_objects()) do ids[i] = other.id end
			eq(words(ids), words(model:parts(id, at)), "parts")
			end
			eq(look.is_deleted(), model:is_gone(id, at))
		end
		-- The same things, and in an order that is right; which of two that are sorted by the same comes first is left open.
		local function same_list(ids, query, root, at)
			local sorted, last = {}, ""
			for i, id in ipairs(ids) do
				sorted[i] = id
				local by = model:sorted_by(id, query.order or "title", at)
				assert(last <= by, "not in order")
				last = by
			end
			table.sort(sorted)
			eq(words(sorted), words(model:find(query, root, at)))
		end
		local function same_past(ids, numbers) for i, entry in ipairs(ids) do ids[i] = entry.change_number end eq(words(ids), words(numbers)) end

		local function compare(k)
			local all, last = scopes(k), #model.changes
			local scope, at = one_of(all), random(last + 1) - 1
			for _ = 1, 3 do
				if #things == 0 then return end
				local id = one_of(things)
				local thing = scope.store.find_object(id)
				local is_there = model.said and model:inside(scope.root, id)
				if thing then
					assert(is_there, "out of reach")
					same_look(thing, id, nil, true) same_look(thing.create_snapshot(), id, nil, true) same_look(thing.at(at), id, at, true)
					local numbers = model:log(id, scope.root)
					same_past(thing.log(nil, 1000), numbers)
					local some, before = {}, random(last + 1)
					for _, n in ipairs(numbers) do if n < before and #some < 3 then some[#some + 1] = n end end
					same_past(thing.log(before, 3), some)
					local all_said, theirs = {}, {}
					for i, one in ipairs(thing.list_past_values("text", nil, 1000)) do all_said[i] = one.change_number .. " " .. (one.superseded_by_change or "") .. one.author.program end
					for _, list in pairs(model.said) do
						if list.id == id and list.field == "text" and list.item == "" then
							for _, one in ipairs(list) do theirs[#theirs + 1] = one.made .. " " .. (one.ended or "") .. list.program end
						end
					end
					table.sort(all_said) table.sort(theirs)
					eq(words(all_said), words(theirs), "who said what when")
					for _, one in ipairs(thing.list_past_values("text", nil, 5)) do
						local found = false
						for _, list in pairs(model.said) do
							if list.id == id and list.field == "text" and list.item == "" and list.program == one.author.program then
								for _, other in ipairs(list) do
									if other.made == one.change_number then found = other.value == told(one.read_value(), one.read_linked_object_id()) and other.ended == one.superseded_by_change end
								end
							end
						end
						assert(found, "a value that never was")
					end
				elseif is_there then
					eq(model:was_there(id), false, "it should be there")
				end
			end
			local query = one_of(QUERIES)
			if random(3) == 1 then query = { links = { [one_of(FIELDS)] = one_of(things) } } end
			if random(2) == 1 then query = { object_type = one_of({ "song", "page", false }) or nil, order = one_of(FIELDS), conditions = query.conditions, links = query.links } end
			for i = #carried[k], 1, -1 do
				local one = carried[k][i]
				local ids = list_of(one.list)
				if one.list.is_complete() then
					same_list(list_of(one.list), one.query, one.root, one.at)
					if one.at or random(4) == 1 then table.remove(carried[k], i) end
				else
					unfinished = unfinished + 1
					local seen = {}
					for _, id in ipairs(ids) do
						if seen[id] then error("twice in a list that isn't done", 0) end
						seen[id] = true
					end
				end
			end
			if #carried[k] < 4 and not scope.root then
				local then_ = random(2) == 1 and at or nil
				carried[k][#carried[k] + 1] = { list = then_ and scope.store.at(then_).find_objects(query) or scope.store.find_objects(query), query = query, at = then_ }
				return
			end
			local now, then_ = scope.store.find_objects(query), scope.store.at(at).find_objects(query)
			while not (now.is_complete() and then_.is_complete()) do keepers[k].process_pending_work(0.3) end
			same_list(list_of(now), query, scope.root)
			same_list(list_of(then_), query, scope.root, at)
			-- Lists that are kept from step to step, and only look at what changed.
			for i, one in ipairs(QUERIES) do
				sources[k][i] = sources[k][i] or keepers[k].user_store.find_objects(one)
				local list = list_of(sources[k][i])
				if sources[k][i].is_complete() then
					if random(2) == 1 then same_list(list, one) end
				else
					unfinished = unfinished + 1
					local seen = {}
					for _, id in ipairs(list) do
						if seen[id] then error("twice in a list that isn't done", 0) end
						seen[id] = true
					end
				end
			end
			if scope.root then same_past(scope.store.log(nil, 1000), model:log(nil, scope.root)) else eq(#scope.store.log(nil, 1000), last) end
		end

		-- What everybody sees while a change is under way: what there was before it.
		local function look_meanwhile(before)
			local now = model
			model = before
			local ok, why = xpcall(function()
				for k = 1, 2 do
					keepers[k].detect_external_changes()
					for _ = 1, #things > 0 and 2 or 0 do
						local id = one_of(things)
						local thing = keepers[k].user_store.find_object(id)
						if thing then same_look(thing, id, nil, true) else eq(model:was_there(id), false) end
					end
					eq(#keepers[k].user_store.log(nil, 1000), #model.changes)
					local i = random(#QUERIES)
					sources[k][i] = sources[k][i] or keepers[k].user_store.find_objects(QUERIES[i])
					local list = list_of(sources[k][i])
					if sources[k][i].is_complete() then same_list(list, QUERIES[i]) end
				end
			end, support.traceback)
			model = now
			if not ok then error("meanwhile: " .. why, 0) end
		end
		-- begin(ended): begins a change by the k-th -> as pcall, but once it's over
		local function until_over(k, begin)
			local before = is_slow and model:copy()
			local is_ended, trouble, later = false, nil, nil
			local ok, result = pcall(begin, function(why, back) is_ended, trouble, later = true, why, back end)
			if not is_slow or not ok or result then return ok, result end
			while not is_ended do
				eq(keepers[k].get_pending_change_count(), 1)
				stood_still = stood_still + 1
				if random(4) == 1 then look_meanwhile(before) end
				keepers[k].process_pending_work(0)
			end
			return not trouble, trouble or later or true
		end

		local writer = assert(require("object_store.sqlite_database").open_database(support.sqlite, path))
		for step = 1, count do
			local ok, why = xpcall(function()
				local k = random(2)
				-- Some of what isn't done at once, or none, or all of it.
				if random(3) == 1 then keepers[k].process_pending_work(random(20) / 10) elseif random(9) == 1 then finish(keepers[k]) end
				-- As a program does it before it shows anything.
				keepers[k].detect_external_changes()
				if random(5) == 1 and #carried[k] < 6 then
					-- Asked for while somebody else is writing.
					local query = { object_type = one_of({ "song", "page", false }) or nil, order = one_of(FIELDS) }
					eq(writer:run_transaction(function()
						local list = keepers[k].user_store.find_objects(query)
						list.count_items()
						for _ = 1, random(3) do keepers[k].process_pending_work(1) end
						carried[k][#carried[k] + 1] = { list = list, query = query }
					end), true)
				end
				local all = scopes(k)
				local scope, what = one_of(all), random(20)
				local doing = random(2) == 1 and "d" .. random(2) or nil
				local key_of_doing = doing and scope.program .. (scope.root or "") .. doing
				if what <= 13 then
					local is_failing, now = random(9) == 1, opened.time + 10
					local new = scope.store.create_object()
					local ids = {}
					local function f(write_one)
						for i = 1, random(5) do
							local thing = #things > 0 and random(4) > 1 and handle(scope, ids[i] or one_of(things)) or new
							write_one(thing)
						end
						if is_failing then error("no more", 0) end
					end
					-- Both at once: a change of the model inside of one of the store.
					local wrote
					local done, trouble = until_over(k, function(ended)
						return (doing and scope.store.get_undo_history(doing) or scope.store).change({ "x" }, function()
							wrote = model:change(scope.program, "x", key_of_doing, now, function() f(function(thing) write(scope, thing) end) end)
							if is_failing then error("no more", 0) end
						end, ended)
					end)
					eq(done, not is_failing, trouble)
					if wrote and scope.store.find_object(new.id) then
						things[#things + 1] = new.id
						if scope.program == "" and #roots < 2 then roots[#roots + 1] = new.id end
					end
				elseif what <= 17 and doing then
					local forth = random(3) == 1
					local ok, back = until_over(k, function(ended) return scope.store.get_undo_history(doing)[forth and "redo_last_change" or "undo_last_change"](ended) end)
					eq(ok, true, back)
					local changed, left, change = model:step(scope.program, key_of_doing, forth, opened.time, scope.root)
					table.sort(back.changed_object_ids)
					local reasons = {}
					for _, one in ipairs(back.unreverted_fields) do reasons[one.id .. " " .. one.field .. " " .. one.unreverted_reason] = true end
					eq(words(back.changed_object_ids), key(changed), "taken back") eq(key(reasons), key(left), "left") eq(back.undo_change_number, change)
				elseif #things > 0 and #model.changes > 0 then
					local at, id, only = random(#model.changes) - 1, one_of(things), random(3) == 1 and one_of(FIELDS) or nil
					local thing = scope.store.find_object(id)
					if thing then
						local ok, why = until_over(k, function(ended)
							return scope.store.change({ "x" }, function()
								model:change(scope.program, "x", nil, opened.time, function()
									thing.restore_state(at, only)
									model:put_back(id, at, scope.program, scope.root, only)
								end)
							end, ended)
						end)
						eq(ok, true, why)
						if scope.program == "" and not only then same_look(thing, id, model:was_there(id, at) and at or nil, true, true) end
					end
				end
				for other = 1, 2 do
					keepers[other].detect_external_changes()
					compare(other)
				end
				if random(opened.tick > 1 and 12 or 60) == 1 then
					keepers[k].close()
					keepers[k], sources[k], carried[k] = open(path), {}, {}
				end
			end, support.traceback)
			if not ok then error(("step %d: %s"):format(step, why), 0) end
		end
		for k = 1, 2 do
			finish(keepers[k])
			for _, one in ipairs(carried[k]) do
				-- What it had is made anew after a change, and then sorted.
				one.list.count_items()
				finish(keepers[k])
				eq(one.list.is_complete(), true, "never done")
				same_list(list_of(one.list), one.query, one.root, one.at)
			end
		end
		writer:close()
		for k = 1, 2 do keepers[k].close() end
	end)
	return stood_still
end

function T.random_steps_do_what_plain_tables_do()
	local first = support.setting("SEED", 1)
	random_steps(first, support.setting("COUNT", 150))
end

function T.random_steps_in_small_pieces_do_what_plain_tables_do()
	local first = support.setting("SEED", 1)
	in_small_pieces(function() for seed = first, first + 2 do random_steps(seed, support.setting("COUNT", 150)) end end)
	assert(unfinished > 20, "all was done at once")
end

-- Every change stands still at each value that it writes, and nobody sees any of it until all is there.
function T.random_steps_that_stand_still_do_what_plain_tables_do()
	local first, stood_still = support.setting("SEED", 1), 0
	standing_still(function() stood_still = random_steps(first, support.setting("COUNT", 150), true) end)
	assert(stood_still > 200, "nothing stood still")
end

return T
