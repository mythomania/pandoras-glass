-- What a store means, with plain tables and nothing clever: every value that ever was is in a list, and each question looks at all of
-- it. lua/pdog_tests/store_test.lua does the same things with this and with the real one. It says nothing of who may do what, except where
-- that changes what is found.
--
--   simple.new() -> model. Values are texts: "s" and a text, "n" and a number, "b" and true or false, "l" and an id, "-" for nothing
local M = {}

local Model = {}
Model.__index = Model

function M.new() return setmetatable({ said = {}, changes = {}, now = nil }, Model) end

-- As it is now, whatever is done with this one later.
function Model:copy()
	local copy = M.new()
	copy.said = self:all_said()
	for n, change in ipairs(self.changes) do copy.changes[n] = change end
	return copy
end

function Model:all_said()
	local said = {}
	for key, list in pairs(self.said) do
		local copy = { id = list.id, field = list.field, program = list.program, item = list.item }
		for i, one in ipairs(list) do copy[i] = { value = one.value, made = one.made, ended = one.ended } end
		said[key] = copy
	end
	return said
end

-- One list for each address, oldest first: { value, made, ended }
function Model:list(id, field, program, item)
	local key = table.concat({ id, field, program, item }, "\1")
	if not self.said[key] then self.said[key] = { id = id, field = field, program = program, item = item } end
	return self.said[key]
end

local function valid(list, at)
	for _, one in ipairs(list) do
		if one.made <= at and (not one.ended or one.ended > at) then return one end
	end
end

function Model:last() return self.now and self.now.n or #self.changes end

-- Whose word a statement is: what takes back a change says again what was said before it, and that stays the word of who said it then.
function Model:whose(list, one)
	while true do
		local change = self.changes[one.made] or self.now
		local before = change.undoes and valid(list, change.undoes - 1)
		if not before or before.value ~= one.value then return one.made end
		one = before
	end
end

-- value nil: nothing is said any more. is_new: it's noted also if the same is said already
function Model:put(id, field, program, item, value, is_new)
	local list, n = self:list(id, field, program, item), self.now.n
	local last = list[#list]
	local present = last and not last.ended and last or nil
	if (present and present.value) == value then
		if not present or present.made == n then return end
		local others = self.changes[self:whose(list, present)].doing
		if not is_new and not (self.now.doing and others and others ~= self.now.doing) then return end
	end
	self.now.wrote[#self.now.wrote + 1] = list
	-- What this change has said here before, it has never said.
	if present and present.made == n then list[#list] = nil elseif present then present.ended = n end
	last = list[#list]
	if last and last ~= present and last.ended == n and last.value == value then last.ended = nil return end
	if value then list[#list + 1] = { value = value, made = n } end
end

-- f may fail; then nothing of it was -> whether it's a change
function Model:change(program, says, doing, time, f)
	local before = self:all_said()
	self.now = { n = #self.changes + 1, program = program, says = says, doing = doing, time = time, wrote = {} }
	local ok, why = pcall(f)
	local change = self.now
	self.now = nil
	if not ok or #change.wrote == 0 then self.said = before end
	-- Only the tests fail on purpose.
	if not ok and why ~= "no more" then error(why, 0) end
	if not ok or #change.wrote == 0 then return false end
	if doing then for _, one in ipairs(self.changes) do if one.doing == doing and one.undone then one.dropped = true end end end
	self.changes[change.n] = change
	return true
end

function Model:heard(id, field, item, at)
	at = at or self:last()
	local best, by
	for _, list in pairs(self.said) do
		if list.id == id and list.field == field and list.item == item then
			local one = valid(list, at)
			if one and list.program == "" then return one.value, one.made, "" end
			if one and (not best or one.made > best.made) then best, by = one, list.program end
		end
	end
	if best then return best.value, best.made, by end
end

function Model:link(id, field, at)
	local value = self:heard(id, field, "", at)
	return value and value:match("^l(.*)")
end

function Model:is_gone(id, at) return self:heard(id, "gone", "", at) == "btrue" end

-- Deleted, or what made it was taken back.
function Model:is_lost(id) return self:is_gone(id) or not self:was_there(id) end

function Model:inside(root, id)
	-- Things can be on each other in a circle, which leads nowhere.
	local known = {}
	while root and id and id ~= root do
		if known[id] then return false end
		known[id] = true
		id = self:link(id, "of")
	end
	return id ~= nil
end

function Model:was_there(id, at)
	for _, list in pairs(self.said) do if list.id == id and valid(list, at or self:last()) then return true end end
	return false
end

function Model:ids()
	local known, ids = {}, {}
	for _, list in pairs(self.said) do if not known[list.id] and list[1] then ids[#ids + 1], known[list.id] = list.id, true end end
	table.sort(ids)
	return ids
end

function Model:set(id, field, at)
	local known, items = {}, {}
	for _, list in pairs(self.said) do
		if list.id == id and list.field == field and list.item ~= "" and not known[list.item] then
			known[list.item] = true
			local value = self:heard(id, field, list.item, at)
			if value and value ~= "-" then items[#items + 1] = { value:sub(2), list.item } end
		end
	end
	table.sort(items, function(a, b) if a[1] == b[1] then return a[2] < b[2] end return a[1] < b[1] end)
	for i, item in ipairs(items) do items[i] = item[2] end
	return items
end

function Model:parts(id, at)
	local found = {}
	for _, other in ipairs(self:ids()) do if self:link(other, "of", at) == id and not self:is_gone(other, at) then found[#found + 1] = other end end
	return found
end

-- With what is on it, and on that, deleted or not.
function Model:all_inside(id)
	local all, known, i = { id }, { [id] = true }, 1
	while all[i] do
		for _, other in ipairs(self:ids()) do
			if not known[other] and self:link(other, "of") == all[i] then all[#all + 1], known[other] = other, true end
		end
		i = i + 1
	end
	return all
end

function Model:delete(id, program)
	local _, went = self:heard(id, "gone", "")
	if not self:is_gone(id) then went = nil end
	for i, other in ipairs(self:all_inside(id)) do
		local _, when = self:heard(other, "gone", "")
		if i == 1 or not self:is_gone(other) or when == went then self:put(other, "gone", program, "", "btrue") end
	end
end

-- What this is on isn't deleted.
function Model:restore(id, program)
	if not self:is_gone(id) then return end
	local _, made = self:heard(id, "gone", "")
	for _, other in ipairs(self:all_inside(id)) do
		local value, when = self:heard(other, "gone", "")
		if value == "btrue" and when == made then
			self:put(other, "gone", program, "", nil)
			if self:is_gone(other) then self:put(other, "gone", program, "", "-") end
		end
	end
end

function Model:fits(id, query, root, at)
	if self:is_gone(id, at) or not self:inside(root, id) or not self:was_there(id, at) then return false end
	if query.object_type and self:heard(id, "kind", "", at) ~= "s" .. query.object_type then return false end
	for field, to in pairs(query.links or {}) do
		local item = self:heard(id, field, to, at)
		if self:link(id, field, at) ~= to and (not item or item == "-") then return false end
	end
	local wanted = query.conditions and query.conditions[1].text:lower()
	if not wanted then return true end
	for _, list in pairs(self.said) do
		local value = list.id == id and list.item == "" and list.field ~= "kind" and self:heard(id, list.field, "", at)
		if value and value:sub(1, 1) == "s" and value:sub(2):lower():find(wanted, 1, true) then return true end
	end
	return false
end

-- By what a list is sorted, as one text that compares the same way: for whole numbers from 0 up only.
function Model:sorted_by(id, field, at)
	local value = self:heard(id, field, "", at) or "-"
	local kind = value:sub(1, 1)
	if kind == "n" then return ("1%020d"):format(tonumber(value:sub(2))) end
	return kind == "s" and "2" .. value:sub(2, 201):lower() or "3"
end

function Model:find(query, root, at)
	local found = {}
	for _, id in ipairs(self:ids()) do if self:fits(id, query, root, at) then found[#found + 1] = id end end
	return found
end

local function ended_or_made(list, n) for _, one in ipairs(list) do if one.made == n or one.ended == n then return true end end end

-- The numbers of the changes to a thing, or to what is inside of root, newest first.
function Model:log(id, root)
	local numbers = {}
	for n = #self.changes, 1, -1 do
		local is_about = false
		for _, list in pairs(self.said) do
			if (not id or list.id == id) and ended_or_made(list, n) and self:inside(root, list.id) then is_about = true end
		end
		if is_about then numbers[#numbers + 1] = n end
	end
	return numbers
end

function Model:step_of(doing, forth)
	local found
	for n, one in ipairs(self.changes) do
		if one.doing == doing and not one.dropped and (one.undone or false) == forth and not (forth and found) then found = n end
	end
	return found
end

-- -> the ids that were changed, and what was left: id, field and reason
function Model:step(program, doing, forth, time, root)
	local n = self:step_of(doing, forth)
	if not n then return {}, {} end
	local target, changed, left = self.changes[n], {}, {}
	local undone = forth and self.changes[target.undone_by] or target
	local addresses, known, ids = {}, {}, {}
	for _, one in ipairs(undone.wrote) do
		local list = self:list(one.id, one.field, one.program, one.item)
		if not known[list] then addresses[#addresses + 1], known[list], ids[one.id] = list, true, true end
	end
	local function now(list) return valid(list, self:last()) end
	-- What the change left there, and what was there before it.
	local function then_(list) return valid(list, undone.n) end
	local function wanted(list) return (valid(list, undone.n - 1) or {}).value end
	local function is_ours(list)
		local one, other = now(list), then_(list)
		if not one or not other then return one == other end
		return one.value == other.value and self:whose(list, one) == self:whose(list, other)
	end
	local function ours(id, field)
		local list = self:list(id, field, program, "")
		return known[list] and is_ours(list) and list
	end
	local function is_here(id) return self:was_there(id) and not self:is_gone(id) end
	-- Whether a thing would be there and not deleted, if as much as possible was taken back.
	local function will_be(id, seen)
		if seen[id] then return true end
		local was, will = is_here(id), nil
		if ids[id] and self:was_there(id) and not self:inside(root, id) then return was end
		local gone, of = ours(id, "gone"), ours(id, "of")
		if gone and was and wanted(gone) == "btrue" then return false end
		if was then return true end
		will = gone and wanted(gone) ~= "btrue" or ids[id] and not self:was_there(id) and self:was_there(id, undone.n - 1)
		if not will then return false end
		local on = of and (wanted(of) or ""):match("^l(.*)") or not of and self:link(id, "of")
		seen[id] = true
		return not on or will_be(on, seen)
	end
	local function said_of(id)
		local fate
		for _, list in pairs(self.said) do
			if list.id == id and now(list) and not (known[list] and is_ours(list)) then
				if list.program == "" or list.program == program then return "keep" end
				fate = "delete"
			end
		end
		return fate
	end
	local fixed, made = {}, {}
	for id in pairs(ids) do
		local of, is_gone_now = ours(id, "of"), self:was_there(id) and self:is_gone(id)
		local on = of and (wanted(of) or ""):match("^l(.*)")
		local goes = is_here(id) and not will_be(id, {})
		if self:was_there(id) and not self:inside(root, id) then
			fixed[id] = "moved_out"
		elseif is_here(id) and not self:was_there(id, undone.n - 1) then
			made[id] = true
		elseif is_here(id) then
			if on and not goes and not will_be(on, {}) then fixed[id] = "deleted" end
		elseif not will_be(id, {}) or is_gone_now and not (ours(id, "gone") and wanted(ours(id, "gone")) ~= "btrue") then
			fixed[id] = "deleted"
		end
	end
	local function top_of(id)
		local first, times = id, 0
		while made[self:link(id, "of")] and self:link(id, "of") ~= first and times < 100 do id, times = self:link(id, "of"), times + 1 end
		return id
	end
	local fates = {}
	for id in pairs(made) do
		local fate, top = said_of(id), top_of(id)
		for _, part in ipairs(self:ids()) do
			if not made[part] and self:link(part, "of") == id then
				fate = fate or "delete"
				for _, other in ipairs(self:all_inside(part)) do if said_of(other) == "keep" then fate = "keep" end end
			end
		end
		if fate and fates[top] ~= "keep" then fates[top] = fate end
	end
	local is_change = self:change(program, nil, nil, time, function()
		self.now.undoes = undone.n
		for _, list in ipairs(addresses) do
			local id, one = list.id, now(list)
			local why = fixed[id] or made[id] and fates[top_of(id)] == "keep" and "changed"
			local function leave(reason) left[id .. " " .. list.field .. " " .. reason] = true end
			if why and not (why == "deleted" and list.field == "gone" and is_ours(list) and wanted(list) == "btrue") then
				leave(why)
			elseif not (made[id] and fates[top_of(id)]) then
				if not is_ours(list) then
					leave((one and one.value) == wanted(list) and "already_reverted" or "changed")
				elseif one ~= valid(list, undone.n - 1) then
					local before = self:heard(id, list.field, list.item)
					self:put(id, list.field, list.program, list.item, wanted(list), true)
					if self:heard(id, list.field, list.item) ~= before then changed[id] = true else leave("same_value_by_others") end
				end
			end
		end
		for top, fate in pairs(fates) do
			if fate == "delete" and not self:is_gone(top) then
				for _, other in ipairs(self:all_inside(top)) do if not self:is_gone(other) then changed[other] = true end end
				self:delete(top, program)
			end
		end
	end)
	target.undone, target.dropped = not forth, target.dropped or not is_change
	if is_change and not forth then target.undone_by = #self.changes end
	return changed, left, is_change and #self.changes or nil
end

function Model:put_back(id, at, program, root, only)
	if program == "" and not only and not self:was_there(id, at) then
		if self:was_there(id) and not self:is_gone(id) then self:delete(id, "") end
		return
	end
	local lists = {}
	for _, list in pairs(self.said) do if list.id == id and (not only or list.field == only) and not (root and list.field == "of") then lists[#lists + 1] = list end end
	for _, list in ipairs(lists) do
		if list.program == program then
			local one = valid(list, at)
			self:put(id, list.field, program, list.item, one and one.value)
		end
	end
	if program ~= "" then return end
	for _, list in ipairs(lists) do
		if list.program ~= "" then
			local value = self:heard(id, list.field, list.item, at)
			if value ~= (self:heard(id, list.field, list.item)) then self:put(id, list.field, "", list.item, value or "-") end
		end
	end
end

return M
