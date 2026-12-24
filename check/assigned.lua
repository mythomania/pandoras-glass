-- What is surely assigned when a program gets to a place: definite assignment, chapter 16 of the Java Language
-- Specification. What counts there for local variables does here for fields of a table in the function that makes it, and
-- for locals without a value. As in Java, a function may only use what is assigned before the function itself is made;
-- for the functions of a block see definitions.lua.
--
-- assigned() -> { add, has, mark, since, undo, meet }. An entry is any table that stands for a field or a local.
--   That of a field has the `table` it is in, whose may_lack says that there are paths without one of its fields.
--   add(entry); has(entry)
--   mark() -> where we are; since(mark) -> what was added after it; undo(mark) takes that back
--   meet(lists): adds what is in each of the lists: paths meet here, and these are what each has assigned
return function()
	local certain, trail = {}, {}
	local assigned = {}

	function assigned.add(entry)
		if not certain[entry] then
			certain[entry] = true
			trail[#trail + 1] = entry
		end
	end
	function assigned.has(entry)
		return certain[entry] == true
	end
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
	function assigned.undo(mark)
		for index = #trail, mark + 1, -1 do
			local entry = trail[index]
			certain[entry] = nil
			if entry.table then
				entry.table.may_lack = true
			end
			trail[index] = nil
		end
	end
	function assigned.meet(lists)
		local counts = {}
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
	return assigned
end
