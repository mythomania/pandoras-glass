-- What can't be changed. A place in an annotation is readonly unless it says `Mutable`. That is off (`mode` is nil) until all of our code passes with it.
--
-- A label is what makes a table readonly: a set of places, of which each has to be changeable for the table to be. As a text, so that it can be a key and can be packed.
--   ALWAYS: at least one of them never is. Other places have a number and are readonly until something needs them to be changeable: `self` without an annotation, and what an
--   annotation says of a local. Once their file is done (`freeze`), those that nothing needed stay readonly.
-- Who needs what is a Horn clause: if all of these places are changeable, that one has to be. Those that have to be are the least solution, whatever the order in which the clauses are
-- found (Dowling and Gallier 1984; for `const`, Foster, Fähndrich and Aiken, "A Theory of Type Qualifiers", 1999). So one pass over the code finds it.
--
--   mode: nil, "check", or "infer": there each place of an annotation has a number, and `needed` finds where `Mutable` is missing. One table for all files of a run
--   new_place(of?, is_of_value?) -> the label of a new place. of: { path, from, to, context, is_inferred? }, for `needed`; is_inferred: only needed if another file changes it. is_of_value: of what the file has itself, and not of what it gets,
--     as `self` is
--   join(label?, label?) -> the label of what is only changeable if both are. is_changeable(label?) -> whether it is by now
--   demand(label?, given?, fail, why?): what `label` stands for has to be changeable if `given` is, or else fail() runs, at once or when `given` gets changeable
--   when(label?, fail): runs fail() once that is changeable, at once if it is
--   settled(label) -> what it is once its file is done: a label or nil. last_place(), freeze(first): the places after `first` don't get changeable any more,
--     but those of values that nothing keeps from it do before: nothing says that others can't change these. Not of what is in them: that is of exactly one type,
--     so that either would keep others from the other one
--   needed() -> { place, why }[], in the order in which they were found
local ALWAYS = "readonly"
local M = { mode = nil, ALWAYS = ALWAYS }

local places, count, changeable, frozen, is_own = {}, 0, {}, {}, {}
-- waiting[place] = clauses that need it: { left = how many of its places aren't changeable yet, place?, why?, fail }
-- is_done: their file is, is_late: got changeable only after it was, by another one
-- own_clauses[place] = the labels given which its own file needs it
local is_done, is_late, own_clauses = {}, {}, {}
local waiting, seen, order, reasons = {}, {}, {}, {}
-- members[label] = its places; joined[label][label] = their union
local members, joined = {}, {}

function M.new_place(of, is_of_value)
	count = count + 1
	local label = tostring(count)
	places[count], members[label], is_own[count] = of or false, { count }, is_of_value
	return label
end

function M.join(first, second)
	if not first or not second or first == second then
		return first or second
	elseif first == ALWAYS or second == ALWAYS then
		return ALWAYS
	end
	local known = joined[first]
	if not known then
		known = {}
		joined[first] = known
	end
	if not known[second] then
		local all, has = {}, {}
		for _, list in ipairs({ members[first], members[second] }) do
			for _, place in ipairs(list) do
				if not has[place] then
					has[place], all[#all + 1] = true, place
				end
			end
		end
		table.sort(all)
		local label = table.concat(all, " ")
		members[label], known[second] = members[label] or all, label
	end
	return known[second]
end

function M.is_changeable(label)
	if not label then
		return true
	end
	for _, place in ipairs(members[label] or { ALWAYS }) do
		if not changeable[place] then
			return false
		end
	end
	return true
end

-- What a clause says once all of its places are changeable: that `place` is too, or else, or without one, that it fails
local function follow(clause, due)
	local place = clause.place
	if not place or frozen[place] and not changeable[place] then
		clause.fail()
	else
		due[#due + 1] = { place, clause.why }
	end
end
local function change(due)
	-- A list and no recursion, as one can lead to thousands of others.
	for _, one in ipairs(due) do
		if not changeable[one[1]] then
			changeable[one[1]], order[#order + 1], reasons[one[1]] = true, one[1], one[2]
			for _, clause in ipairs(waiting[one[1]] or {}) do
				clause.left = clause.left - 1
				if clause.left == 0 then
					follow(clause, due)
				end
			end
			waiting[one[1]] = nil
			is_late[one[1]] = is_done[one[1]]
		end
	end
end

-- Whether these places can all be changeable without a failure and without needing more of who calls a method: then they are from now on.
local function try(place)
	local due, has, left = { { place } }, { [place] = true }, {}
	for _, one in ipairs(due) do
		for _, clause in ipairs(waiting[one[1]] or {}) do
			left[clause] = (left[clause] or clause.left) - 1
			local next_place = clause.place
			if left[clause] == 0 and not (next_place and (changeable[next_place] or has[next_place])) then
				if not next_place or frozen[next_place] or not is_own[next_place] then
					return
				end
				has[next_place], due[#due + 1] = true, { next_place }
			end
		end
	end
	change({ { place } })
end

-- Adds a clause: once all places of a label are changeable, `follow` it. For one with ALWAYS, never
local function add(label, clause)
	if label == ALWAYS then
		return
	end
	local open = {}
	for _, place in ipairs(label and members[label] or {}) do
		open[#open + 1] = not changeable[place] and place or nil
	end
	clause.left = #open
	if #open == 0 then
		local due = {}
		follow(clause, due)
		return change(due)
	end
	for _, place in ipairs(open) do
		if not frozen[place] then
			waiting[place] = waiting[place] or {}
			table.insert(waiting[place], clause)
		end
	end
end

-- Runs fail() once a label is changeable, at once if it is.
function M.when(label, fail)
	add(label, { fail = fail })
end

function M.demand(label, given, fail, why)
	if not label or given == ALWAYS then
		return
	elseif label == ALWAYS then
		return add(given, { fail = fail })
	end
	for _, place in ipairs(members[label]) do
		local key = place .. "<" .. (given or "")
		if not changeable[place] and (frozen[place] or not seen[key]) then
			seen[key] = true
			if places[place] and places[place].is_inferred and not is_done[place] then
				own_clauses[place] = own_clauses[place] or {}
				table.insert(own_clauses[place], given or "")
			end
			add(given, { place = place, why = why, fail = fail })
		end
	end
end

-- What a label is for other files.
function M.settled(label)
	if M.mode == "infer" then
		return label
	end
	return not M.is_changeable(label) and ALWAYS or nil
end
function M.last_place()
	return count
end
function M.freeze(first)
	if M.mode ~= "check" then
		for place = first + 1, count do
			is_done[place] = true
		end
		return
	end
	local last = count
	for place = first + 1, last do
		if is_own[place] and not changeable[place] then
			try(place)
		end
	end
	for place = first + 1, last do
		frozen[place], waiting[place] = true, nil
	end
end

function M.needed()
	-- What a file finds itself once `Mutable` is written in the declarations isn't missing there.
	local has_changed
	repeat
		has_changed = false
		for _, place in ipairs(order) do
			for _, label in ipairs(is_late[place] and own_clauses[place] or {}) do
				local is_found = true
				for _, one in ipairs(members[label] or {}) do
					is_found = is_found and changeable[one] and not (is_late[one] and places[one] and places[one].is_inferred)
				end
				if is_found then
					is_late[place], has_changed = nil, true
					break
				end
			end
		end
	until not has_changed
	local list = {}
	for _, place in ipairs(order) do
		list[#list + 1] = places[place] and (not places[place].is_inferred or is_late[place]) and { place = places[place], why = reasons[place] } or nil
	end
	return list
end
function M.all_places()
	return places
end
return M
