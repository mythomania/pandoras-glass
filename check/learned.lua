-- What is learned about a file by going through it until nothing new comes out: section 5 of docs/types.md, step 6.
--
-- Whatever can change meanwhile is read and written through here, and through nothing else:
--   a cell, { value, same?, build? }: something that is written while the file is gone through. same(a, b): whether two
--     values are no change; if there is none, only one that is the same object. build(): makes a value if there is none
--   what a function `get` gives that is handed to state.ask: something that only changes when what is around the
--     definitions is gone through again
--   what a function gives that is handed to state.ask_types: something that only changes when a slot is raised, which
--     the solver says, see solver.follow
--   what is known, state.known(owner, key): a cell for the type of a result, a field, a captured local and so on
--
-- A definition is gone through in a run, which keeps what it read, with the values, and what it said: calls of functions
-- that write, by state.say. What a run says depends on nothing but what it reads. So if all that a run read has the same
-- values again, it would say the same again, and that is said without going through the definition. If nothing that it
-- read has been written since, it has been said already.
--
-- The order is that of going through everything each time, as it decides which of several places comes first in messages.
--
-- learned(follow) -> state. unit: a definition or the file, with what this keeps in it: `runs` and `is_current`, whether
-- nothing that its last run read has changed.
local core = require("core")

-- Runs that are kept for each definition. What isn't kept is gone through again.
local MOST_RUNS = 16

local identical

local function identical_lists(a, b)
	if #a ~= #b then
		return false
	end
	for index = 1, #a do
		if not identical(a[index], b[index]) then
			return false
		end
	end
	return true
end

local function same_items(a, b)
	if a == b then
		return true
	elseif not a or not b or #a ~= #b then
		return false
	end
	for index = 1, #a do
		if a[index] ~= b[index] then
			return false
		end
	end
	return true
end

local function same_slots(a, b)
	return a == b or a ~= nil and b ~= nil and same_items(a.params, b.params) and same_items(a.results, b.results)
		and a.endless == b.endless and a.any_number == b.any_number
end

-- Whether two types of core.lua are the same for whoever reads them. That is more than core.same: functions also need
-- the same slots, see solve.lua.
function identical(a, b)
	if a == b then
		return true
	elseif type(a) ~= "table" or type(b) ~= "table" or a.kind ~= b.kind then
		return false
	elseif a.kind == "Optional" then
		return identical(a.of, b.of)
	elseif a.kind == "Map" then
		return identical(a.key, b.key) and identical(a.value, b.value)
	elseif a.kind == "OneOf" then
		return same_items(a.cases, b.cases)
	elseif a.kind == "Function" then
		return same_slots(a.slots, b.slots) and identical_lists(a.params, b.params) and identical_lists(a.results, b.results)
	end
	return core.same(a, b) and a.is_any == b.is_any
end

local function same_lists(a, b)
	return a == b or type(a) == "table" and type(b) == "table" and identical_lists(a, b)
end

-- Of answers of find.lua: a type, the parts of a function type, or a list of types, some of which can be false.
local function same_answers(a, b)
	if not a or not b then
		return a == b
	elseif a.kind then
		return b.kind ~= nil and identical(a, b)
	elseif a.params then
		return b.params ~= nil and same_slots(a.slots, b.slots) and same_lists(a.params, b.params)
			and same_lists(a.results, b.results)
	end
	return same_lists(a, b)
end

-- Of what translate.lua makes of the signature of a definition.
local function same_signatures(a, b)
	return same_lists(a.params, b.params) and same_lists(a.results, b.results)
		and same_slots(a.slots, b.slots) and same_lists(a.type_params, b.type_params)
		and a.has_error == b.has_error and a.has_written_results == b.has_written_results
end

-- Of its sources and bindings.
local function same_source(a, b)
	while a ~= b do
		if not a or not b or a.node ~= b.node or a.id ~= b.id or a.slot ~= b.slot or a.is_absent ~= b.is_absent
			or a.position ~= b.position or a.is_tested ~= b.is_tested then
			return false
		end
		a, b = a.from, b.from
	end
	return true
end

local function same_bindings(a, b)
	if a == b then
		return true
	elseif not a or not b then
		return false
	elseif a.thing or b.thing then
		local one, other = a.thing, b.thing
		if one ~= other and not (one and other and one.kind == "library" and other.kind == "library"
			and one.name == other.name) then
			return false
		end
	end
	return identical(a.type, b.type) and (a.ref == nil) == (b.ref == nil) and a.func == b.func
		and a.fixed == b.fixed and same_source(a, b)
end

-- follow: that of solve.lua, for the file
local function learned(follow)
	local state = {}
	local run  -- the one that is going on: { unit, cells, values, count, asked, said, is_saying }
	local known, all_known, units = {}, {}, {}

	-----------------------------------------------------------------------------------------------------------------
	-- Reading and writing

	local function current(cell)
		if cell.value == nil and cell.build then
			cell.value = cell.build()
		end
		return cell.value
	end

	-- cell.run: the last run that read or wrote it. What a run wrote itself is nothing that it depends on.
	function state.read(cell)
		local value = current(cell)
		if run and cell.run ~= run then
			local count = run.count + 1
			cell.run, run.count, run.cells[count], run.values[count] = run, count, cell, value
			cell.readers = cell.readers or {}
			cell.readers[run.unit] = true
		end
		return value
	end

	function state.write(cell, value)
		if cell.value == value or value ~= nil and cell.same and cell.same(cell.value, value) then
			return
		end
		cell.value = value
		cell.run = run or cell.run
		for unit in pairs(cell.readers or {}) do
			unit.is_current = false
		end
		cell.readers = nil
	end

	-- get(a, b, c), for what isn't a cell. same(value, other): whether two answers are no change.
	function state.ask(get, same, a, b, c)
		local value = get(a, b, c)
		if run then
			run.asked[#run.asked + 1] = { get = get, same = same, a = a, b = b, c = c, value = value }
		end
		return value
	end

	-- The same for what is found out about types.
	function state.ask_types(get, same, a, b, c)
		if not run then
			return get(a, b, c)
		end
		local value = follow(run.reader, get, a, b, c)
		run.types[#run.types + 1] = { get = get, same = same, a = a, b = b, c = c, value = value }
		return value
	end

	-- Calls a function that writes. It has to say the same if it is called again and what it reads is the same.
	function state.say(what, ...)
		if not run or run.is_saying then
			return what(...)
		end
		run.said[#run.said + 1] = { what = what, count = select("#", ...), ... }
		run.is_saying = true
		local first, second = what(...)
		run.is_saying = false
		return first, second
	end

	-- Calls something that no run is to depend on.
	function state.aside(what, ...)
		local outer = run
		run = nil
		local first, second = what(...)
		run = outer
		return first, second
	end

	-----------------------------------------------------------------------------------------------------------------
	-- Runs

	local function is_same_again(one)
		for index = 1, one.count do
			local cell, before = one.cells[index], one.values[index]
			local value = current(cell)
			if value ~= before and not (cell.same and value ~= nil and before ~= nil and cell.same(value, before)) then
				return false
			end
		end
		for _, asked in ipairs(one.asked) do
			local value = asked.get(asked.a, asked.b, asked.c)
			if value ~= asked.value and not asked.same(value, asked.value) then
				return false
			end
		end
		if one.reader.type == nil then
			one.reader.type = true
			for _, asked in ipairs(one.types) do
				local value = follow(one.reader, asked.get, asked.a, asked.b, asked.c)
				if value ~= asked.value and not asked.same(value, asked.value) then
					one.reader.type = nil
					return false
				end
			end
		end
		return true
	end

	-- go_through(unit): goes through it.
	local function record(unit, go_through)
		local outer = run
		local made = { unit = unit, cells = {}, values = {}, count = 0, asked = {}, types = {}, reader = { type = true },
			said = {} }
		run = made
		go_through(unit)
		run = outer
		return made
	end

	local function add_unit(unit)
		if not unit.runs then
			unit.runs, units[#units + 1] = {}, unit
		end
	end

	-- Says what a definition says as things are now.
	function state.visit(unit, go_through)
		add_unit(unit)
		if unit.is_current then
			return
		end
		unit.is_current = true
		local outer = run
		run = nil
		for index = #unit.runs, 1, -1 do
			local one = unit.runs[index]
			if is_same_again(one) then
				for place = 1, one.count do
					local cell = one.cells[place]
					cell.readers = cell.readers or {}
					cell.readers[unit] = true
				end
				for _, said in ipairs(one.said) do
					said.what(unpack(said, 1, said.count))
				end
				run = outer
				return
			end
		end
		run = outer
		if #unit.runs == MOST_RUNS then
			table.remove(unit.runs, 1)
		end
		unit.runs[#unit.runs + 1] = record(unit, go_through)
	end

	-- Goes through all that is around the definitions, which calls state.visit for them. That is never left out.
	function state.go_through(unit, go_through)
		add_unit(unit)
		for _, one in ipairs(units) do
			one.is_current = false
		end
		unit.is_current = true
		record(unit, go_through)
	end

	-----------------------------------------------------------------------------------------------------------------
	-- What is known

	local function cell_of(owner, key)
		local own = known[owner]
		if not own then
			own = {}
			known[owner] = own
		end
		local cell = own[key]
		if not cell then
			cell = { same = identical }
			own[key], all_known[#all_known + 1] = cell, cell
		end
		return cell
	end

	function state.known(owner, key)
		return state.read(cell_of(owner, key))
	end

	-- Where what is known of `key` first became Optional, or nothing.
	local function source_cell(owner, key)
		local cell = cell_of(owner, key)
		if not cell.source then
			cell.source = {}
			all_known[#all_known + 1] = cell.source
		end
		return cell.source
	end
	function state.source(owner, key)
		return state.read(source_cell(owner, key))
	end

	function state.set_known(owner, key, value)
		state.write(cell_of(owner, key), value)
	end
	function state.set_source(owner, key, source)
		if not state.source(owner, key) then
			state.write(source_cell(owner, key), source)
		end
	end

	-- Forgets what is known, to learn it again from the start.
	function state.forget()
		for _, cell in ipairs(all_known) do
			state.write(cell, nil)
		end
		for _, unit in ipairs(units) do
			unit.is_current = false
		end
	end

	-- What is known stays, and nothing is recorded any more.
	function state.finish()
		for _, unit in ipairs(units) do
			unit.runs = nil
		end
		units, all_known = {}, {}
	end

	return state
end

return {
	new = learned, identical = identical, same_items = same_items, same_answers = same_answers,
	same_signatures = same_signatures, same_bindings = same_bindings,
}
