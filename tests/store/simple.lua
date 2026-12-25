-- What a store means, with plain tables and nothing clever: every value that ever was is in a list, and each question looks at all of
-- it. tests/store_test.lua does the same things with this and with the real one. It says nothing of who may do what, except where
-- that changes what is found.
--
--   simple.new() -> model. Values are texts: "s" and a text, "n" and a number, "b" and true or false, "l" and an id, "-" for nothing
local M = {}

local Model = {}
Model.__index = Model

function M.new() return setmetatable({ said = {}, changes = {}, now = nil }, Model) end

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

-- value nil: nothing is said any more
function Model:put(id, field, program, item, value)
	local list, n = self:list(id, field, program, item), self.now.n
	local last = list[#list]
	local present = last and not last.ended and last or nil
	if (present and present.value) == value then return end
	self.now.wrote[#self.now.wrote + 1] = list
	-- What this change has said here before, it has never said.
	if present and present.made == n then list[#list] = nil elseif present then present.ended = n end
	last = list[#list]
	if last and last.ended == n and last.value == value then last.ended = nil return end
	if value then list[#list + 1] = { value = value, made = n } end
end

-- f may fail; then nothing of it was -> whether it's a change
function Model:change(program, says, doing, time, f)
	local before = {}
	for key, list in pairs(self.said) do
		local copy = { id = list.id, field = list.field, program = list.program, item = list.item }
		for i, one in ipairs(list) do copy[i] = { value = one.value, made = one.made, ended = one.ended } end
		before[key] = copy
	end
	self.now = { n = #self.changes + 1, program = program, says = says, doing = doing, time = time, wrote = {} }
	local ok = pcall(f)
	local change = self.now
	self.now = nil
	if not ok or #change.wrote == 0 then self.said = before return false end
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
	for i, other in ipairs(self:all_inside(id)) do if i == 1 or not self:is_gone(other) then self:put(other, "gone", program, "", "btrue") end end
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
	if query.kind and self:heard(id, "kind", "", at) ~= "s" .. query.kind then return false end
	for field, to in pairs(query.links or {}) do
		local item = self:heard(id, field, to, at)
		if self:link(id, field, at) ~= to and (not item or item == "-") then return false end
	end
	if not query.words then return true end
	for _, list in pairs(self.said) do
		local value = list.id == id and list.item == "" and list.field ~= "kind" and self:heard(id, list.field, "", at)
		if value and value:sub(1, 1) == "s" and value:sub(2):lower():find(query.words:lower(), 1, true) then return true end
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

-- -> the ids that were changed, and those that were left
function Model:step(program, doing, forth, time, root)
	local n = self:step_of(doing, forth)
	if not n then return {}, {} end
	local target, changed, left, reachable = self.changes[n], {}, {}, {}
	-- What was moved out of a smaller store meanwhile stays.
	for _, one in ipairs(target.wrote) do reachable[one.id] = self:inside(root, one.id) or not self:was_there(one.id) end
	self:change(program, nil, nil, time, function()
		local done = {}
		for _, one in ipairs(target.wrote) do
			-- By its address: after an error there are other lists.
			local list = self:list(one.id, one.field, one.program, one.item)
			if not done[list] then
				done[list] = true
				local before, after, present = valid(list, n - 1), valid(list, n), valid(list, self:last())
				local expected, wanted = after, before
				if forth then expected, wanted = before, after end
				if reachable[one.id] and (present and present.value) == (expected and expected.value) then
					self:put(list.id, list.field, list.program, list.item, wanted and wanted.value)
					changed[list.id] = true
				elseif (present and present.value) ~= (wanted and wanted.value) then
					left[list.id] = true
				end
			end
		end
	end)
	target.undone = not forth
	return changed, left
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
