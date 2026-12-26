-- Which things C may use, what needs what, and when each ends: docs/c.md, "What the rules assume". This file has no FFI.
-- An address is an opaque value to it, and what ends an object is a function that it is handed.
--
-- cells(outside) -> the functions below. outside: number_of(address) -> a Number; guard(f) -> something that calls f
--   when it's collected; unguard(guard): it doesn't any more; handles: an empty table that holds neither
--   its keys nor its values
-- What they raise is an error of whoever called the wrapper that called them. label: which parameter, for the message
--
-- Invariants:
--   * A cell lives while its count isn't 0. Its handle counts for one, each cell that needs it, and each running call.
--   * A handle that is collected is first missing in outside.handles, and noted as gone only some calls later, as LuaJIT
--     runs finalizers at the end of a collection. If the cell gets another handle in between, that takes over the count
--     of the one before (`is_held`), and what is noted later counts for nothing (`stale`).
--   * An address is in at most one living cell, whatever type its object has. So is a number, within its kind.
--   * Nothing is freed by a finalizer. Those only note that a handle is gone. LuaJIT runs them in the middle of
--     anything that allocates.
local checks = require("bind.checks")

local refuse = checks.refuse

--: local Address = checks.Address
--: Ending = { symbol = String, call = Function({ Address }, {}) }
--   The C function that gives up a reference
--: Kind = { name = String, is_number = Boolean, registry = Map(Number, Cell) }
--: Cell = { pointer = Optional(Address), kind = Optional(Kind), key = Number, ending = Optional(Ending), count = Number,
--:     blocked = Number, keeps = Map(Cell, Boolean), users = Map(Cell, Boolean), owners = List(Cell), stale = Number,
--:     is_new = Optional(Boolean), is_shown = Optional(Boolean), is_loose = Optional(Boolean),
--:     is_unknown = Optional(Boolean), is_writable = Optional(Boolean), leads_back = Optional(Boolean),
--:     is_held = Optional(Boolean), made = Optional(Made),
--:     waits = Optional(Waiting) }
--: Waiting = { called = Map(String, Number), name = String, count = Number }
--   Not finished before the function `name` was called more often than `count` for the id that has `called`.
--: Made = { name = String, address = Address, length = Number }
--   Each memory has a cell, so a new one has no field that says no: with 17 of them it took 832 bytes, and now 256.
--   ending: what ends it, if it's ours to end. blocked: how many running calls use it. keeps: what it needs. users: what
--     needs it. owners: what it lies in, if it isn't ours to end
--   is_new: the call that gave it made it, and nobody else has it. is_shown: only for the callback that runs, which ends it.
--   is_loose: was shown before, and is only there as something took a reference. is_unknown: nothing says that a callback
--     may use it. is_writable: writing to where this descriptor leads harms nobody.
--   leads_back: a callback that C only calls through what a call was given is connected to it. Never false: it's absent
--     until it's true, and then stays
--   made: which function wrote what is in this memory, where, and how many elements. Then its count is never 0 again.
--   is_held: its count includes a handle. stale: how many handles don't count any more, but haven't been noted as gone
--: Guard = {}
--: Shown = { cell = Cell, is_new = Boolean }

local NONE = {}
--: is(NONE, Map(Cell, Boolean))
local NOBODY = {}
--: is(NOBODY, List(Cell))

-- What Lua has: { kind, cell?, guard }. No type that checked code sees mentions the fields.
local Handle = {}
Handle.__index = Handle

function Handle:is_open()
	return self.cell ~= nil
end

-- Only of a kind that is a number has its type this. What it says can't be given to C, but the system has names with it, such as /proc/self/fd/7.
function Handle:get_number()
	local cell = self.cell
	if not cell or not self.kind.is_number then error("get_number: there is no number, or it's closed", 2) end
	return cell.key
end

local function new_handle(kind, cell, guard)
	--: is(kind, Kind); is(cell, Optional(Cell)); is(guard, Guard)
	return setmetatable({ kind = kind, cell = cell, guard = guard }, Handle)
end

--: Outside = { number_of = Function({ Address }, { Number }), guard = Function({ Function({}, {}) }, { Guard }),
--:     unguard = Function({ Guard }, {}), handles = Map(Cell, Handle) }

return function(outside)
	--: is(outside, Outside)
	local cells = {}
	-- living: how many objects of C's there are. freeing: how many calls are running that free one, inside of each other
	local living, freeing = 0, 0

	function cells.new(pointer)
		--: is(pointer, Optional(Address))
		local cell = { pointer = pointer, key = 0, count = 0, blocked = 0, keeps = NONE, users = NONE, owners = NOBODY,
			stale = 0 }
		--: is(cell, Cell)
		return cell
	end

	-- Sets leads_back for all that is connected to a cell.
	local function spread(cell)
		--: is(cell, Cell)
		cell.leads_back = true
		local waiting = { cell }
		--: is(waiting, List(Cell))
		local function add(other)
			--: is(other, Cell)
			if not other.leads_back then
				other.leads_back = true
				waiting[#waiting + 1] = other
			end
		end
		while #waiting > 0 do
			local one = table.remove(waiting)
			for other in pairs(one and one.keeps or NONE) do
				add(other)
			end
			for other in pairs(one and one.users or NONE) do
				add(other)
			end
		end
	end

	local function link(keeper, kept)
		--: is(keeper, Cell); is(kept, Cell)
		if keeper == kept or keeper.keeps[kept] then
			return
		end
		if keeper.keeps == NONE then
			keeper.keeps = {}
		end
		if kept.users == NONE then
			kept.users = {}
		end
		keeper.keeps[kept], kept.users[keeper] = true, true
		kept.count = kept.count + 1
	end

	local function keep(keeper, kept)
		--: is(keeper, Cell); is(kept, Cell)
		link(keeper, kept)
		if keeper.leads_back ~= kept.leads_back then
			spread(keeper.leads_back and keeper or kept)
		end
	end
	cells.keep = keep

	-- Takes one off a cell's count. At 0, C frees it, and only then what it needed.
	-- Never compiled, as C may call back when it frees something. core.lua sees to that.
	function cells.drop(cell)
		--: is(cell, Cell)
		local waiting = { cell }
		--: is(waiting, List(Cell))
		while #waiting > 0 do
			local one = table.remove(waiting)
			if one then
				one.count = one.count - 1
				if one.count == 0 then
					local kind, ending, pointer = one.kind, one.ending, one.pointer
					if kind then
						living = living - 1
						if kind.registry[one.key] == one then
							kind.registry[one.key] = nil
						end
					end
					one.ending = nil
					if ending and pointer then
						freeing = freeing + 1
						ending.call(pointer)
						freeing = freeing - 1
					end
					for kept in pairs(one.keeps) do
						kept.users[one] = nil
						waiting[#waiting + 1] = kept
					end
					-- Memory of ours can be given to C again.
					one.keeps = NONE
				end
			end
		end
	end

	-- What was let go of. Dropped only at the start of calls: their arguments are still mentioned after that, and nothing
	-- that C returned is around yet.
	local gone = {}
	--: is(gone, List(Cell))
	function cells.note_gone(cell)
		--: is(cell, Cell)
		if cell.stale > 0 then
			cell.stale = cell.stale - 1
			return
		end
		cell.is_held = false
		gone[#gone + 1] = cell
	end
	function cells.sweep()
		while gone[1] do
			local list = gone
			gone = {}
			for _, cell in ipairs(list) do
				cells.drop(cell)
			end
		end
	end

	function cells.count()
		cells.sweep()
		return living
	end

	-- Whether `one` needs `other`, itself or through others.
	local function reaches(one, other)
		--: is(one, Cell); is(other, Cell)
		if one.keeps == NONE then
			return false
		end
		local seen, waiting = { [one] = true }, { one }
		--: is(seen, Map(Cell, Boolean)); is(waiting, List(Cell))
		while #waiting > 0 do
			local next_one = table.remove(waiting)
			for kept in pairs(next_one and next_one.keeps or NONE) do
				if kept == other then
					return true
				elseif not seen[kept] then
					seen[kept] = true
					waiting[#waiting + 1] = kept
				end
			end
		end
		return false
	end

	-- Whether an object never ends, so that a call which writes to what needs it can't end it.
	local function is_static(cell)
		--: is(cell, Cell)
		return cell.kind ~= nil and not cell.ending and #cell.owners == 0
			and not (cell.is_shown or cell.is_loose or cell.is_unknown)
	end

	-- Two arguments of a call that C doesn't only read. one_writes, other_writes: whether it may write to them
	function cells.apart(label, one, other, one_writes, other_writes)
		--: is(label, String); is(one, Optional(Cell)); is(other, Optional(Cell)); is(one_writes, Boolean)
		--: is(other_writes, Boolean)
		if one and other then
			if one == other then
				error(label .. ": the same object twice in one call, which no claim is about", 3)
			elseif reaches(one, other) and (other_writes or not is_static(other))
				or reaches(other, one) and (one_writes or not is_static(one)) then
				error(label .. ": one argument needs the other, which no claim is about", 3)
			end
		end
	end

	-- Handles ----------------------------------------------------------------------------------------------------------

	-- The open handle of a cell, if there is one.
	local handles = outside.handles

	local function handle_of(kind, cell)
		--: is(kind, Kind); is(cell, Cell)
		local known = handles[cell]
		if known and known.cell then
			return known
		end
		local handle = new_handle(kind, cell, outside.guard(function()
			cells.note_gone(cell)
		end))
		-- Nothing is allocated from here on, so no finalizer runs in between.
		if cell.is_held then
			cell.stale = cell.stale + 1
		else
			cell.is_held, cell.count = true, cell.count + 1
		end
		handles[cell] = handle
		return handle
	end

	-- Takes the cell out of a handle. What counts for it has to be dropped.
	local function empty(handle, cell)
		--: is(handle, Handle); is(cell, Cell)
		handle.cell, cell.is_held = nil, false
		outside.unguard(handle.guard)
		handles[cell] = nil
	end

	-- That a value is an open handle that no running call uses. While C frees something, it may use all that was connected to
	-- that, and what was isn't known any more.
	function cells.handle(label, kind, value)
		--: is(label, String); is(kind, Kind); is(value, Handle)
		if type(value) ~= "table" or value.kind ~= kind then
			refuse(label, "a " .. kind.name, value)
			return
		end
		local cell = value.cell
		if not cell then
			error(label .. ": the " .. kind.name .. " is closed", 3)
		elseif cell.is_unknown then
			error(label .. ": nothing says what this " .. kind.name .. " is, so nothing may be called on it", 3)
		elseif cell.blocked ~= 0 or freeing > 0 then
			error(label .. ": the " .. kind.name .. " is in use by a call that is still running", 3)
		end
	end

	-- That something can be kept: not what ends with the callback, unless a reference is taken, and not memory of C's.
	function cells.keepable(label, cell, refers)
		--: is(label, String); is(cell, Cell); is(refers, Boolean)
		if cell.is_shown and not refers then
			error(label .. ": it ends with the callback, and nothing says that a reference is taken: takes_reference(it)", 3)
		elseif cell.pointer and not cell.kind then
			error(label .. ": this memory is C's, which may change it. Keep a copy", 3)
		end
	end

	-- That something lives as long as what keeps it.
	function cells.attach(label, keeper, kept)
		--: is(label, String); is(keeper, Cell); is(kept, Cell)
		if reaches(kept, keeper) or kept == keeper then
			error(label .. ": this can't be kept by what it needs itself, as neither would ever end", 3)
		elseif keeper.is_shown or keeper.is_loose then
			error(label .. ": what keeps it was only shown to a callback, and nothing says how long it lives", 3)
		elseif keeper.ending then
			if not keeper.is_new then
				error(label .. ": what keeps it may be somebody else's as well, unless something says is_new(it)", 3)
			end
			keep(keeper, kept)
		elseif #keeper.owners == 0 then
			error(label .. ": nothing says when what keeps it ends", 3)
		else
			for _, owner in ipairs(keeper.owners) do
				cells.attach(label, owner, kept)
			end
		end
	end

	-- What C gives ----------------------------------------------------------------------------------------------------

	local function register(kind, pointer, key)
		--: is(kind, Kind); is(pointer, Address); is(key, Number)
		local cell = cells.new(pointer)
		cell.kind, cell.key = kind, key
		kind.registry[key] = cell
		living = living + 1
		return cell
	end

	-- The cell of an object that C gives, if it's known.
	local function known_as(kind, key)
		--: is(kind, Kind); is(key, Number)
		local cell = kind.registry[key]
		if cell and cell.kind ~= kind then
			local other = cell.kind
			error("C gave a " .. kind.name .. " where a " .. (other and other.name or "") .. " is", 4)
		end
		return cell
	end

	-- Somebody ended it without telling: C gave out the address or number again.
	local function forget(cell)
		--: is(cell, Cell)
		local kind = cell.kind
		cell.ending = nil
		if kind then
			kind.registry[cell.key] = nil
		end
	end

	-- The handle of an object that C returned. ending: of the reference that is ours now, if it is. owners: what it lies in.
	-- needs: what it keeps. is_new: the call made it, unless `other` keeps it: what that needs is known
	function cells.object(kind, pointer, ending, is_new, owners, needs, other)
		--: is(kind, Kind); is(pointer, Address); is(ending, Optional(Ending)); is(is_new, Boolean)
		--: is(owners, List(Cell)); is(needs, List(Cell)); is(other, Optional(Cell))
		local key = outside.number_of(pointer)
		local cell = known_as(kind, key)
		if cell and other and reaches(other, cell) then
			is_new, needs = false, NOBODY
		elseif cell and ending and (is_new or kind.is_number) then
			forget(cell)
			cell = nil
		end
		if not ending then
			for _, owner in ipairs(owners) do
				if owner.is_shown then
					error("this " .. kind.name .. " belongs to something that only a callback was shown", 3)
				end
			end
			if cell and cell.is_loose and not cell.ending then
				error("this " .. kind.name .. " was only shown to a callback, and what keeps it can't show it again", 3)
			end
		end
		if not cell then
			cell = register(kind, pointer, key)
			cell.is_new, cell.ending = is_new, ending
			cell.is_writable = is_new and kind.is_number
		elseif ending and cell.ending then
			-- The same object with one more reference. The first we have is enough.
			ending.call(pointer)
		elseif ending then
			cell.ending, cell.is_loose, cell.is_shown = ending, false, false
		end
		if not cell.ending then
			for _, owner in ipairs(owners) do
				if not reaches(owner, cell) then
					keep(cell, owner)
					if cell.owners == NOBODY then
						cell.owners = {}
					end
					cell.owners[#cell.owners + 1] = owner
				end
			end
		end
		for _, need in ipairs(needs) do
			cells.attach(kind.name, cell, need)
		end
		return handle_of(kind, cell)
	end

	-- Whether a call that ends an object may go on, with the cell, which has to be dropped after it. Without the call, only
	-- the handle is given up. symbol: the C function. is_plain: it takes and gives nothing else, so C can be called later
	function cells.ending(label, handle, symbol, is_plain)
		--: is(label, String); is(handle, Handle); is(symbol, String); is(is_plain, Boolean)
		cells.sweep()
		local cell = handle.cell
		if not cell then
			return nil
		end
		local ending = cell.ending
		if ending and ending.symbol ~= symbol then
			error(label .. ": this is ended by " .. ending.symbol, 3)
		elseif not is_plain and not ending then
			error(label .. ": this isn't ours to end", 3)
		elseif not is_plain and cell.count > 1 then
			error(label .. ": something that is still there needs it", 3)
		end
		empty(handle, cell)
		if not ending or cell.count > 1 then
			cells.drop(cell)
			return nil
		end
		cell.ending = nil
		return cell
	end

	-- An object that C made just now. Unlike others, two that are there at once may have the same address, as Vulkan allows
	-- for all that isn't one itself. ending: nil if it ends with what it needs
	function cells.made(kind, pointer, ending, needs)
		--: is(kind, Kind); is(pointer, Address); is(ending, Optional(Ending)); is(needs, List(Cell))
		local cell = cells.new(pointer)
		cell.kind, cell.key, cell.ending = kind, outside.number_of(pointer), ending
		living = living + 1
		for _, need in ipairs(needs) do
			keep(cell, need)
		end
		return handle_of(kind, cell)
	end

	-- Gives up a handle: what it stands for ends once nothing needs it any more.
	function cells.let_go(handle)
		--: is(handle, Handle)
		local cell = handle.cell
		if cell then
			empty(handle, cell)
			cells.drop(cell)
		end
	end

	-- Calls that call back --------------------------------------------------------------------------------------------

	-- Marks all that is connected to some cells as used, and keeps it alive. Returns it, for `leave`.
	function cells.enter(list)
		--: is(list, List(Cell))
		local used, seen = {}, {}
		--: is(used, List(Cell)); is(seen, Map(Cell, Boolean))
		local function add(cell)
			--: is(cell, Cell)
			-- At 0, C is ending it just now, and nobody has it any more.
			if not seen[cell] and cell.count > 0 then
				seen[cell] = true
				used[#used + 1] = cell
			end
		end
		for _, cell in ipairs(list) do
			add(cell)
		end
		local at = 1
		while used[at] do
			local cell = used[at]
			for other in pairs(cell and cell.keeps or NONE) do
				add(other)
			end
			for other in pairs(cell and cell.users or NONE) do
				add(other)
			end
			at = at + 1
		end
		for _, cell in ipairs(used) do
			cell.blocked, cell.count = cell.blocked + 1, cell.count + 1
		end
		return used
	end

	-- They stay alive until the next call begins, as results can point into them.
	function cells.leave(used)
		--: is(used, List(Cell))
		for _, cell in ipairs(used) do
			cell.blocked = cell.blocked - 1
			gone[#gone + 1] = cell
		end
	end

	-- The handle of an object that C gave to a callback. given: what C may use while the call runs. shown: a list to which it is
	-- added, for `hide`. is_new: the callback may use it
	function cells.show(kind, pointer, is_new, given, shown)
		--: is(kind, Kind); is(pointer, Address); is(is_new, Boolean); is(given, List(Cell)); is(shown, List(Shown))
		local key = outside.number_of(pointer)
		local cell = known_as(kind, key)
		if not cell then
			cell = register(kind, pointer, key)
			cell.is_unknown = not is_new
			-- What it was given leads to it only if the callback makes C keep it, see `hide`.
			for _, one in ipairs(given) do
				link(cell, one)
				cell.leads_back = cell.leads_back or one.leads_back
			end
		end
		cell.is_shown = not cell.ending and #cell.owners == 0
		cell.blocked = cell.blocked + (is_new and 0 or 1)
		cell.count = cell.count + 1
		shown[#shown + 1] = { cell = cell, is_new = is_new }
		return handle_of(kind, cell)
	end

	-- After the callback.
	function cells.hide(shown)
		--: is(shown, List(Shown))
		for _, one in ipairs(shown) do
			local cell = one.cell
			cell.blocked = cell.blocked - (one.is_new and 0 or 1)
			if cell.is_shown then
				cell.is_shown, cell.is_loose = false, true
				local handle = handles[cell]
				if handle then
					empty(handle, cell)
					cells.drop(cell)
				elseif cell.is_held then
					cell.is_held, cell.stale = false, cell.stale + 1
					cells.drop(cell)
				end
			end
			cells.drop(cell)
			if cell.leads_back and cell.count > 0 then
				spread(cell)
			end
		end
	end

	return cells
end
