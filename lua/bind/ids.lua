-- Values that name something in a library: docs/c.md, "Values, ids, and asking the library". The library knows what each
-- names, so it's asked before each use, and nothing here ends one. This file has no FFI.
--
-- ids.id(label, kind, value): that a value is an id of a kind, and that what it names is there
-- ids.keep(library, id, cell): keeps the id, and a cell or nil, until the library says that the id is gone. id: or nil, if
--   there's none
-- ids.purge(library): lets go of what was kept for ids that are gone. Never while a call of the library runs
-- ids.new(kind, key, value) -> the id for what C gave, which isn't known yet. key: its bytes. value: what C takes. An Id has
--   both `kind` and `value`, which no type that checked code sees mentions
local make_cells = require("bind.cells")
local checks = require("bind.checks")

--: local Address = checks.Address
--: local Cell = make_cells.Cell

local Id = {}
Id.__index = Id

--: Owner = { busy = Number, kept = List(Kept), next_purge = Number }
--   What a library has. busy: how many of its calls are running that may call back. next_purge: how long `kept` gets before
--     it's looked through
--: Kind = { name = String, known = Map(String, Id), owner = Owner, is_there = Function({ Address }, { Boolean }) }
--   known: doesn't hold the ids. is_there: asks the library
--: Kept = { id = Id, cell = Optional(Cell) }

local function refuse_busy(label, kind)
	--: is(label, String); is(kind, Kind)
	error(label .. ": no " .. kind.name .. " can be used while a call of its library is still running", 4)
end

function Id:is_open()
	local kind = self.kind
	if kind.owner.busy > 0 then
		refuse_busy("is_open", kind)
	end
	return kind.is_there(self.value)
end

return function(drop)
	--: is(drop, Function({ Cell }, {}))
	local ids = {}

	-- key: its bytes. value: what C takes, in memory of its own
	function ids.new(kind, key, value)
		--: is(kind, Kind); is(key, String); is(value, Address)
		local id = setmetatable({ kind = kind, value = value }, Id)
		--: is(id.called, Optional(Map(String, Number)))
		kind.known[key] = id
		return id
	end

	function ids.id(label, kind, value)
		--: is(label, String); is(kind, Kind); is(value, Id)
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
		if owner.busy > 0 or #owner.kept == 0 then
			return
		end
		local list = owner.kept
		owner.kept = {}
		-- Nothing is dropped before all are looked at, as that can run code of the library.
		local gone = {}
		--: is(gone, List(Kept))
		for _, one in ipairs(list) do
			local to = one.id.kind.is_there(one.id.value) and owner.kept or gone
			to[#to + 1] = one
		end
		owner.next_purge = math.max(2 * #owner.kept, 32)
		for _, one in ipairs(gone) do
			if one.cell then
				drop(one.cell)
			end
		end
	end

	function ids.keep(owner, id, cell)
		--: is(owner, Owner); is(id, Optional(Id)); is(cell, Optional(Cell))
		if not id then
			return
		elseif #owner.kept >= owner.next_purge then
			ids.purge(owner)
		end
		owner.kept[#owner.kept + 1] = { id = id, cell = cell }
	end

	return ids
end
