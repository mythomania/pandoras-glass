-- What is asked can go in circles: what a list holds comes from a call, which gives what is in that list. The answer is the
-- least that fits: a circle is gone through again until nothing in it changes, beginning with nothing.
--
-- circles() -> ask(key, find) -> find(), or what it gave before for this key. find asks for others by the same ask.
--   It gives a list of types, or nil for "it could be anything".

-- A circle that hasn't come to rest by then could be anything.
local MOST_ROUNDS = 12

local function is_same(one, other)
	return one == other or one.kind == other.kind and (one.kind == "nil" or one.kind == "prim" and one.plain == other.plain
		or one.kind == "literal" and one.value == other.value)
end
local function is_same_list(list, other)
	if not list or not other or #list ~= #other then
		return list == other
	end
	for index, one in ipairs(list) do
		if not is_same(one, other[index]) then
			return false
		end
	end
	return true
end

return function()
	-- By key: { list, depth, is_final, is_asked }. depth: of the outermost it depends on; is_asked: in this round.
	local answers = {}
	-- Those that depend on something further out, in the order they were found.
	local waiting = {}
	-- outermost: that was asked for again since the last find began; has_changed: whether something is different in this round.
	local depth, outermost, has_changed = 0, math.huge, false

	return function(key, find)
		local answer = answers[key]
		if not answer then
			answer = { list = {} }
			answers[key] = answer
		end
		if answer.is_final then
			return answer.list
		elseif answer.is_asked then
			outermost = math.min(outermost, answer.depth)
			return answer.list
		end
		local outer, had_changed, first = outermost, has_changed, #waiting + 1
		depth = depth + 1
		local own, rounds = depth, 0
		repeat
			answer.is_asked, answer.depth = true, own
			outermost, has_changed, rounds = math.huge, false, rounds + 1
			local list = find()
			has_changed = has_changed or not is_same_list(list, answer.list)
			answer.list = list
			local is_whole = outermost >= own
			local is_over = not is_whole or outermost == math.huge or not has_changed
			if is_whole and not is_over and rounds == MOST_ROUNDS then
				is_over, answer.list = true, nil
				for index = first, #waiting do
					waiting[index].list = nil
				end
			end
			if is_whole then
				for index = #waiting, first, -1 do
					waiting[index].is_asked, waiting[index].is_final = false, is_over
					waiting[index] = nil
				end
				answer.is_final = is_over
			else
				answer.depth = outermost
				waiting[#waiting + 1] = answer
			end
		until is_over
		depth = own - 1
		if answer.is_final then
			outermost, has_changed = outer, had_changed
		else
			outermost, has_changed = math.min(outer, outermost), had_changed or has_changed
		end
		return answer.list
	end
end
