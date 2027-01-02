-- Lifetimes: which objects C may use, what depends on what, and when each ends. docs/c.md, "What the rules assume". This
-- file has no FFI: addresses are opaque values, and objects are ended by functions that it's given.
--
-- cells(outside) -> the functions below. outside: number_of(address) -> a Number; guard(f) -> an object that calls f
--   when it's collected; unguard(guard): cancels that; handles: an empty table with weak keys and values
-- Errors are raised at the caller of the wrapper that called the function. label: the parameter, for the message
--
-- Invariants:
--   * A cell lives while its count isn't 0. Its handle counts as one, as do each cell that needs it and each running call.
--   * Lua can write to memory whose count is 0, which is the count of memory that only Lua uses.
--   * A collected handle first disappears from outside.handles, and is only noted as gone some calls later, because LuaJIT
--     runs finalizers at the end of a collection. If the cell gets another handle in between, that takes over the count
--     of the previous one (`is_held`), and the later note is ignored (`stale`).
--   * An address belongs to at most one living cell, whatever the type of its object. So does a number, within its kind.
--   * Finalizers never free anything. They only note that a handle is gone, because LuaJIT can run them during any
--     allocation.
local checks = require("bind.argument_checks")

local refuse = checks.refuse

--: local Address = checks.Address
--: Ending = { symbol = String, call = Function({ Address }, {}) }
--: is_data_type(Ending)
--   The C function that releases a reference
--: Kind = { name = String, is_number = Boolean, registry = Map(Number, Cell) }
--: Cell = { pointer = Optional(Address), kind = Optional(Kind), key = Number, ending = Optional(Ending), count = Number,
--:     blocked = Number, keeps = Map(Cell, Boolean), users = Map(Cell, Boolean), owners = List(Cell), stale = Number,
--:     is_new = Optional(Boolean), is_shown = Optional(Boolean), is_loose = Optional(Boolean),
--:     is_unknown = Optional(Boolean), is_writable = Optional(Boolean), leads_back = Optional(Boolean),
--:     is_held = Optional(Boolean), is_shared = Optional(Boolean), is_writable_mapping = Optional(Boolean), made = Optional(Made),
--:     waits = Optional(Waiting), places = Optional(Map(String, Held)), object_call_counts = Optional(Map(String, Number)) }
--: Kept = OneOf(String, { before = Kept, now = Kept })
--: Held = { kept = Map(Number, Kept), next = Map(Number, String) }
--   What C holds in the numbered places of an object. next: what a call puts there. It's written before the call, and kept after it, so
--   that both are alive until C has let go of the old one. After a failure nobody knows which one C has.
--: Waiting = { called = Map(String, Number), name = String, count = Number }
--   Not finished until the function `name` was called more than `count` times for the id that has `called`.
--: Made = { name = String, address = Address, length = Number }
--   Optional fields are absent instead of false, because every memory has a cell: with 17 fields set, one took 832 bytes, now 256.
--   ending: how to end it, if we own it. blocked: the number of running calls that use it. keeps: what it needs. users: what
--     needs it. owners: what it's part of, if we don't own it
--   is_new: created by the call that returned it, so nothing else has it. is_shown: only valid during the running callback.
--   is_loose: was shown earlier, and only still exists because something took a reference. is_unknown: no claim allows
--     callbacks to use it. is_writable: writing to this descriptor is harmless.
--   leads_back: it's connected to a callback that C only calls through arguments of a call. Never false; once
--     true, it stays
--   is_shared: other processes can write to this memory at any time.
--   is_writable_mapping: C's memory that Lua may write to. At the count 0 it still keeps what it needs, until Lua has released it.
--   made: which function wrote the content of this memory, where, and how many elements. Its count then never becomes 0.
--   is_held: its count includes a handle. stale: the number of handles that no longer count but haven't been noted as gone
--: Guard = {}
--: Shown = { cell = Cell, is_new = Boolean }

local NONE = {}
--: is(NONE, Map(Cell, Boolean))
local NOBODY = {}
--: is(NOBODY, List(Cell))

-- The value that Lua code has: { kind, cell?, guard }. No type visible to checked code mentions the fields.
local Handle = {}
Handle.__index = Handle

function Handle:is_open()
	return self.cell ~= nil
end

-- The type only has this method for kinds that are numbers. C functions don't accept the result, but names such as /proc/self/fd/7 contain it.
function Handle:get_number()
	local cell = self.cell
	if not cell or not self.kind.is_number then error("get_number: there is no number, or it's closed", 2) end
	return cell.key
end

local function new_handle(kind, cell, guard)
	--: is(kind, Kind); is(cell, Optional(Cell)); is(guard, Guard)
	--: returns(Handle)
	return setmetatable({ kind = kind, cell = cell, guard = guard }, Handle)
end

--: Outside = { number_of = Function({ Address }, { Number }), guard = Function({ Function({}, {}) }, { Guard }),
--:     unguard = Function({ Guard }, {}), handles = Map(Cell, Handle) }
--: is_data_type(Outside)

return function(outside)
	--: is(outside, Outside)
	local cells = {}
	-- living: the number of living C objects. freeing: the nesting depth of calls that free one
	local living, freeing = 0, 0

	function cells.new(pointer)
		--: is(pointer, Optional(Address))
		--: returns(Cell)
		local cell = { pointer = pointer, key = 0, count = 0, blocked = 0, keeps = NONE, users = NONE, owners = NOBODY,
			stale = 0 }
		--: is(cell, Cell)
		return cell
	end

	-- Sets leads_back for everything connected to a cell.
	local function spread(cell)
		--: is(cell, Cell)
		--: returns()
		cell.leads_back = true
		local waiting = { cell }
		--: is(waiting, List(Cell))
		local function add(other)
			--: is(other, Cell)
			--: returns()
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
		--: returns()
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
		--: returns()
		link(keeper, kept)
		if keeper.leads_back ~= kept.leads_back then
			spread(keeper.leads_back and keeper or kept)
		end
	end
	cells.keep = keep

	-- Decrements a cell's count. At 0, C frees the object, and only then what it needed.
	-- Must not be compiled, because C may call back while freeing. core.lua ensures that.
	function cells.drop(cell)
		--: is(cell, Cell)
		--: returns()
		local waiting = { cell }
		--: is(waiting, List(Cell))
		while #waiting > 0 do
			local one = table.remove(waiting)
			if one then
				one.count = one.count - 1
				if one.count == 0 and not one.is_writable_mapping then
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
					-- Our own memory can be passed to C again.
					one.keeps = NONE
				end
			end
		end
	end

	-- Released cells. They are only dropped at the start of calls, when the arguments are still referenced and
	-- no result of C is in use yet.
	local gone = {}
	--: is(gone, List(Cell))
	function cells.note_gone(cell)
		--: is(cell, Cell)
		--: returns()
		if cell.stale > 0 then
			cell.stale = cell.stale - 1
			return
		end
		cell.is_held = false
		cells.drop_later(cell)
	end
	-- Like `drop`, but at the start of a later call. Ending an object can run callbacks.
	function cells.drop_later(cell)
		--: is(cell, Cell)
		--: returns()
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

	-- Whether `one` needs `other`, directly or indirectly.
	local function reaches(one, other)
		--: is(one, Cell); is(other, Cell)
		--: returns(Boolean)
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

	-- Whether an object never ends, so that a call that modifies something that needs it can't end it.
	local function is_static(cell)
		--: is(cell, Cell)
		--: returns(Boolean)
		return cell.kind ~= nil and not cell.ending and #cell.owners == 0
			and not (cell.is_shown or cell.is_loose or cell.is_unknown)
	end

	-- For two arguments of a call, at least one of which C may write to. one_writes, other_writes: whether it may write to them
	function cells.apart(label, one, other, one_writes, other_writes)
		--: is(label, String); is(one, Optional(Cell)); is(other, Optional(Cell)); is(one_writes, Boolean)
		--: is(other_writes, Boolean)
		--: returns()
		if one and other then
			if one == other then
				error(label .. ": the same object twice in one call, which no claim allows", 3)
			elseif reaches(one, other) and (other_writes or not is_static(other))
				or reaches(other, one) and (one_writes or not is_static(one)) then
				error(label .. ": one argument needs the other, which no claim allows", 3)
			end
		end
	end

	-- Handles ----------------------------------------------------------------------------------------------------------

	-- The open handle of a cell, if there is one.
	local handles = outside.handles

	local function handle_of(kind, cell)
		--: is(kind, Kind); is(cell, Cell)
		--: returns(Handle)
		local known = handles[cell]
		if known and known.cell then
			return known
		end
		local handle = new_handle(kind, cell, outside.guard(function()
			cells.note_gone(cell)
		end))
		-- Nothing below allocates, so no finalizer can run in between.
		if cell.is_held then
			cell.stale = cell.stale + 1
		else
			cell.is_held, cell.count = true, cell.count + 1
		end
		handles[cell] = handle
		return handle
	end

	-- Detaches the cell from a handle. The caller must drop the handle's count.
	local function empty(handle, cell)
		--: is(handle, Handle); is(cell, Cell)
		--: returns()
		handle.cell, cell.is_held = nil, false
		outside.unguard(handle.guard)
		handles[cell] = nil
	end

	-- Checks that a value is an open handle that no running call uses. While C frees an object, no handle can be used,
	-- because C may use everything that was connected to it, and those connections are no longer known.
	function cells.handle(label, kind, value)
		--: is(label, String); is(kind, Kind); is(value, Handle)
		--: returns()
		if type(value) ~= "table" or value.kind ~= kind then
			refuse(label, "a " .. kind.name, value)
			return
		end
		local cell = value.cell
		if not cell then
			error(label .. ": the " .. kind.name .. " is closed", 3)
		elseif cell.is_unknown then
			error(label .. ": no claim says what this " .. kind.name .. " is, so it can't be used", 3)
		elseif cell.blocked ~= 0 or freeing > 0 then
			error(label .. ": the " .. kind.name .. " is in use by a call that is still running", 3)
		end
	end

	-- Checks that C may keep it: not objects that end with the callback, unless a reference is taken, nothing that a running call may write to,
	-- and not C's own memory.
	function cells.keepable(label, cell, refers)
		--: is(label, String); is(cell, Cell); is(refers, Boolean)
		--: returns()
		if cell.is_shown and not refers then
			error(label .. ": it's only valid during the callback, and no claim says that C takes a reference: takes_reference(it)", 3)
		elseif cell.blocked ~= 0 and cell.blocked == cell.count then
			-- Only running calls have it, which may still write to it, and what C keeps mustn't change. If anything else has it, they don't,
			-- because Lua couldn't have passed it to be written.
			error(label .. ": this is in use by a call that is still running, so C can't keep it", 3)
		elseif cell.pointer and not cell.kind then
			error(label .. ": this memory belongs to C, which may change it. Keep a copy", 3)
		end
	end

	-- Makes `kept` live as long as its keeper.
	function cells.attach(label, keeper, kept)
		--: is(label, String); is(keeper, Cell); is(kept, Cell)
		--: returns()
		if reaches(kept, keeper) or kept == keeper then
			error(label .. ": this can't be kept by what it needs itself, because neither would ever be released", 3)
		elseif keeper.is_shown or keeper.is_loose then
			error(label .. ": what keeps it was only passed to a callback, and no claim says how long it's valid", 3)
		elseif keeper.ending then
			if not keeper.is_new then
				error(label .. ": what keeps it may have other owners, unless a claim says is_new(it)", 3)
			end
			keep(keeper, kept)
		elseif #keeper.owners == 0 then
			error(label .. ": no claim says when what keeps it is released", 3)
		else
			for _, owner in ipairs(keeper.owners) do
				cells.attach(label, owner, kept)
			end
		end
	end

	-- The places called `name` of an object that keeps something in each until something else is put there.
	function cells.held(label, keeper, name)
		--: is(label, String); is(keeper, Cell); is(name, String)
		--: returns(Held)
		if not keeper.ending or not keeper.is_new then
			error(label .. ": what keeps it isn't an object that only Lua owns, so nobody knows how long it's needed", 3)
		end
		local places = keeper.places or {}
		local held = places[name]
		if not held then
			held = { kept = {}, next = {} }
			--: is(held, Held)
			places[name] = held
			keeper.places = places
		end
		return held
	end
	function cells.keep_both(held, index, now)
		--: is(held, Held); is(index, Number); is(now, String)
		--: returns()
		local before = held.kept[index]
		held.kept[index] = before and { before = before, now = now } or now
	end
	function cells.empty_place(keeper, name, index)
		--: is(keeper, Cell); is(name, String); is(index, Number)
		--: returns()
		local held = keeper.places and keeper.places[name]
		if held then
			held.kept[index], held.next[index] = nil, nil
		end
	end

	-- What C gives ----------------------------------------------------------------------------------------------------

	local function register(kind, pointer, key)
		--: is(kind, Kind); is(pointer, Address); is(key, Number)
		--: returns(Cell)
		local cell = cells.new(pointer)
		cell.kind, cell.key = kind, key
		kind.registry[key] = cell
		living = living + 1
		return cell
	end

	-- The cell of an object returned by C, if it's known.
	local function known_as(kind, key)
		--: is(kind, Kind); is(key, Number)
		--: returns(Optional(Cell))
		local cell = kind.registry[key]
		if cell and cell.kind ~= kind then
			local other = cell.kind
			error("C returned a " .. kind.name .. " with the address or number of a " .. (other and other.name or ""), 4)
		end
		return cell
	end

	-- For objects that C has ended without our knowledge, as it returned the same address or number for a new one.
	local function forget(cell)
		--: is(cell, Cell)
		--: returns()
		local kind = cell.kind
		cell.ending = nil
		if kind then
			kind.registry[cell.key] = nil
		end
	end

	-- The handle of an object that C returned. ending: for the reference that we now own, if any. owners: what it's part of.
	-- needs: what it keeps. is_new: the call created it, unless `other` already keeps it, in which case its needs are known
	function cells.object(kind, pointer, ending, is_new, owners, needs, other)
		--: is(kind, Kind); is(pointer, Address); is(ending, Optional(Ending)); is(is_new, Boolean)
		--: is(owners, List(Cell)); is(needs, List(Cell)); is(other, Optional(Cell))
		--: returns(Handle)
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
					error("this " .. kind.name .. " belongs to something that was only passed to a callback", 3)
				end
			end
			if cell and cell.is_loose and not cell.ending then
				error("this " .. kind.name .. " was only passed to a callback, so it can't be reached through its owner", 3)
			end
		end
		if not cell then
			cell = register(kind, pointer, key)
			cell.is_new, cell.ending = is_new, ending
			cell.is_writable = is_new and kind.is_number
		elseif ending and cell.ending then
			-- Another reference to the same object. One is enough, so it's released.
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

	-- Prepares a call that ends an object. Returns the cell, which must be dropped afterwards, or nil if C isn't called now, and only
	-- the handle is released. symbol: the C function. is_plain: it has no other arguments or results, so C can be called later. Call
	-- `sweep` before the arguments are checked, not in between, because ending an object can run callbacks, which can change memory.
	function cells.ending(label, handle, symbol, is_plain)
		--: is(label, String); is(handle, Handle); is(symbol, String); is(is_plain, Boolean)
		--: returns(Optional(Cell))
		local cell = handle.cell
		if not cell then
			return nil
		end
		local ending = cell.ending
		if ending and ending.symbol ~= symbol then
			error(label .. ": this is released by " .. ending.symbol, 3)
		elseif not is_plain and not ending then
			error(label .. ": this isn't owned by Lua, so it can't be released", 3)
		elseif not is_plain and cell.count > 1 then
			error(label .. ": something that still exists needs it", 3)
		end
		empty(handle, cell)
		if not ending or cell.count > 1 then
			cells.drop(cell)
			return nil
		end
		cell.ending = nil
		return cell
	end

	-- An object that C has just created. Two of them can have the same address at the same time, which Vulkan allows for
	-- non-dispatchable handles. ending: nil if it ends together with what it needs
	function cells.made(kind, pointer, ending, needs)
		--: is(kind, Kind); is(pointer, Address); is(ending, Optional(Ending)); is(needs, List(Cell))
		--: returns(Handle)
		local cell = cells.new(pointer)
		cell.kind, cell.key, cell.ending = kind, outside.number_of(pointer), ending
		living = living + 1
		for _, need in ipairs(needs) do
			keep(cell, need)
		end
		return handle_of(kind, cell)
	end

	-- Releases a handle. The object ends once nothing else needs it.
	function cells.let_go(handle)
		--: is(handle, Handle)
		--: returns()
		local cell = handle.cell
		if cell then
			empty(handle, cell)
			cells.drop(cell)
		end
	end

	-- Calls that call back --------------------------------------------------------------------------------------------

	-- Marks everything connected to these cells as used and keeps it alive. Returns the list, for `leave`.
	function cells.enter(list)
		--: is(list, List(Cell))
		--: returns(List(Cell))
		local used, seen = {}, {}
		--: is(used, List(Cell)); is(seen, Map(Cell, Boolean))
		local function add(cell)
			--: is(cell, Cell)
			--: returns()
			-- An object at 0 is being ended by C, and nothing references it any more. Memory at 0 is only used by Lua.
			if not seen[cell] and (cell.count > 0 or not cell.kind) then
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

	-- They stay alive until the next call begins, because results can point into them. Lua's own memory is released immediately, so
	-- that Lua can write to it again after the call. That ends no object of C.
	function cells.leave(used)
		--: is(used, List(Cell))
		--: returns()
		for _, cell in ipairs(used) do
			cell.blocked = cell.blocked - 1
			if cell.kind or cell.pointer and not cell.is_writable_mapping then
				cells.drop_later(cell)
			else
				cells.drop(cell)
			end
		end
	end

	-- The handle of an object that C passed to a callback. given: what C may use during the call. shown: a list for `hide`, to
	-- which it's added. is_new: the callback may use it
	function cells.show(kind, pointer, is_new, given, shown)
		--: is(kind, Kind); is(pointer, Address); is(is_new, Boolean); is(given, List(Cell)); is(shown, List(Shown))
		--: returns(Handle)
		local key = outside.number_of(pointer)
		local cell = known_as(kind, key)
		if not cell then
			cell = register(kind, pointer, key)
			cell.is_unknown = not is_new
			-- The opposite connection only exists if the callback makes C keep it, see `hide`.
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

	-- Called after the callback.
	function cells.hide(shown)
		--: is(shown, List(Shown))
		--: returns()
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
