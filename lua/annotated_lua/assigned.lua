-- What is surely assigned when a program gets to a place: definite assignment, chapter 16 of the Java Language
-- Specification. What counts there for local variables does here for fields of a table in the function that makes it, and
-- for locals without a value. As in Java, a function may only use what is assigned before the function itself is made;
-- for the functions of a block see definitions.lua.
--
-- assigned() -> { add, has, mark, since, undo, meet }. An entry is any table that stands for a field or a local.
--   That of a field has the table it is in as `held_by`, whose may_lack says that there are paths without one of its fields.
--   add(entry); has(entry)
--   mark() -> where we are; since(mark) -> what was added after it; undo(mark) takes that back
--   meet(lists): adds what is in each of the lists: paths meet here, and these are what each has assigned
--: Lacking = { may_lack = Optional(Boolean) }
--: Assignable = { held_by = Optional(Lacking) }
local function new_assigned()
	local certain, trail = {}, {}
	--: is(certain, Map(Assignable, Boolean)); is(trail, List(Assignable))
	local assigned = {}

	function assigned.add(entry)
		if not certain[entry] then
			certain[entry] = true
			trail[#trail + 1] = entry
		end
	end
	--: is_function(assigned.add, { Assignable }, {})
	function assigned.has(entry)
		return certain[entry] == true
	end
	--: is_function(assigned.has, { Assignable }, { Boolean })
	function assigned.mark()
		return #trail
	end
	function assigned.since(mark)
		local list = {}
		for index = mark + 1, #trail do
			list[#list + 1] = trail[index]
		end
		return list
	end
	--: is_function(assigned.since, { Number }, { List(Assignable) })
	function assigned.undo(mark)
		for _ = mark + 1, #trail do
			local entry = table.remove(trail)
			if entry then
				certain[entry] = nil
				if entry.held_by then
					entry.held_by.may_lack = true
				end
			end
		end
	end
	--: is_function(assigned.undo, { Number }, {})
	function assigned.meet(lists)
		local counts = {} --: is(counts, Map(Assignable, Number))
		for _, list in ipairs(lists) do
			for _, entry in ipairs(list) do
				counts[entry] = (counts[entry] or 0) + 1
			end
		end
		for _, entry in ipairs(lists[1] or {}) do
			if counts[entry] == #lists then
				assigned.add(entry)
			end
		end
	end
	--: is_function(assigned.meet, { List(List(Assignable)) }, {})
	return assigned
end
return new_assigned
