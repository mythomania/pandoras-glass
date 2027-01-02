-- Ids: values that name something in a library. docs/c.md, "Values, ids, and asking the library". The library knows whether
-- an id is valid, so it's asked before each use, and nothing here ends one. This file has no FFI.
--
-- ids.id(label, kind, value): checks that a value is an id of this kind, and that it's still valid
-- ids.keep(library, id, cell): keeps the id, and a cell or nil, until the library says that the id is no longer valid. id:
--   nil if there is none
-- ids.purge(library): releases what was kept for invalid ids. Never call it while a call of the library runs
-- ids.new(kind, key, value) -> an id for a value from C that isn't known yet. key: its bytes. value: for C. An Id
--   has the fields `kind` and `value`, which no type visible to checked code mentions
local make_cells = require("bind.lifetimes")
local checks = require("bind.argument_checks")

--: local Address = checks.Address
--: local Cell = make_cells.Cell

local Id = {}
Id.__index = Id

--: Owner = { busy = Number, kept = List(Kept), next_purge = Number }
--   A library. busy: the number of its running calls that may call back. next_purge: the size of `kept` at which it's
--     purged next
--: Kind = { name = String, known = Map(String, Id), owner = Owner, is_there = Function({ Address }, { Boolean }) }
--   known: weak. is_there: asks the library
--: Kept = { id = Id, cell = Optional(Cell) }

local function refuse_busy(label, kind)
	--: is(label, String); is(kind, Kind)
	--: returns()
	error(label .. ": no " .. kind.name .. " can be used while a call of its library is still running", 4)
end

function Id:is_open()
	local kind = self.kind
	if kind.owner.busy > 0 then
		refuse_busy("is_open", kind)
	end
	return kind.is_there(self.value)
end

-- drop_later: releases a cell at the start of a later call. `keep` is called after a call's arguments have been checked, and ending an
-- object can run callbacks, which can change those.
return function(drop_later)
	--: is(drop_later, Function({ Cell }, {}))
	local ids = {}

	-- key: its bytes. value: for C, in its own memory
	function ids.new(kind, key, value)
		--: is(kind, Kind); is(key, String); is(value, Address)
		--: returns(Id)
		local id = setmetatable({ kind = kind, value = value }, Id)
		--: is(id.called, Optional(Map(String, Number)))
		kind.known[key] = id
		return id
	end

	function ids.id(label, kind, value)
		--: is(label, String); is(kind, Kind); is(value, Id)
		--: returns()
		if type(value) ~= "table" or value.kind ~= kind then
			checks.refuse(label, "a " .. kind.name, value)
		elseif kind.owner.busy > 0 then
			refuse_busy(label, kind)
		elseif not kind.is_there(value.value) then
			error(label .. ": the " .. kind.name .. " is gone", 3)
		end
	end

	function ids.purge(owner)
		--: is(owner, Owner)
		--: returns()
		if owner.busy > 0 or #owner.kept == 0 then
			return
		end
		local list = owner.kept
		owner.kept = {}
		for _, one in ipairs(list) do
			if one.id.kind.is_there(one.id.value) then
				owner.kept[#owner.kept + 1] = one
			elseif one.cell then
				drop_later(one.cell)
			end
		end
		owner.next_purge = math.max(2 * #owner.kept, 32)
	end

	function ids.keep(owner, id, cell)
		--: is(owner, Owner); is(id, Optional(Id)); is(cell, Optional(Cell))
		--: returns()
		if not id then
			return
		elseif #owner.kept >= owner.next_purge then
			ids.purge(owner)
		end
		owner.kept[#owner.kept + 1] = { id = id, cell = cell }
	end

	return ids
end
