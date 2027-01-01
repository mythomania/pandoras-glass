-- Counts how things are written in trees of syntax.lua: where the rules of a set refuse something, and which kinds
-- of nodes stand below which. All is counted and nothing is left out for being rare or frequent.
--
-- M.start(set?, has_kinds) -> counting. set: of rules.lua. has_kinds: whether to count kinds as well
--   counting.add(file, chunk, source): counts one file. Without rules and kinds it does nothing
--   counting.places: { rule, file, from, to, written? }[]: what the rules refuse, in the order of the files, in each by
--     its first byte. written: what the rule says to write there
--   counting.rows() -> { parent, kind, field, child, count }[]: so many nodes of the kind `child` are in the field of
--     nodes of `kind` that are themselves below a node of the kind `parent`; parent is "" for the node of a whole
--     file, and child is "" where a field has no node. Sorted by parent, kind, the order of the fields in
--     syntax.children, then the most frequent first, then by child.
local conditions = require("annotated_lua.form.conditions")
local rules = require("annotated_lua.form.rules")
local children = require("annotated_lua.syntax").children

local M = {}

local kinds = {}
for kind in pairs(children) do
	kinds[#kinds + 1] = kind
end
table.sort(kinds)
-- The number of each kind; 0 is no kind: no parent, or no node in a field.
local number_of = {}
local most_fields = 0
for number, kind in ipairs(kinds) do
	number_of[kind] = number
	most_fields = math.max(most_fields, #children[kind])
end
local KINDS = #kinds + 1
-- A count is at ((parent * KINDS + kind) * most_fields + field - 1) * KINDS + child.
local SLOTS = KINDS * KINDS * most_fields * KINDS

function M.start(set, has_kinds)
	local counting = { places = {} }
	local places = counting.places
	local by_kind = set and set.by_kind or {}
	local has_rules = set ~= nil and set.rules[1] ~= nil
	local counts = {}
	if has_kinds then
		for slot = 0, SLOTS - 1 do
			counts[slot] = 0
		end
	end
	local file
	local function found(rule, node, written)
		places[#places + 1] = { rule = rule, file = file, from = node.from, to = node.to, written = written }
	end
	local stack = {}
	local above = {}

	function counting.add(path, chunk, source)
		if not has_rules and not has_kinds then
			return
		end
		file = path
		conditions.set_source(source, chunk)
		local first = #places + 1
		local top = 1
		stack[1] = chunk
		above[1] = 0
		while top > 0 do
			local node = stack[top]
			local parent = above[top]
			top = top - 1
			local kind = node.type
			local refusing = by_kind[kind]
			if refusing then
				rules.try(refusing, node, source, found)
			end
			local number = number_of[kind]
			local fields = children[kind]
			local base = (parent * KINDS + number) * most_fields
			for index = #fields, 1, -1 do
				local value = node[fields[index]]
				local slot = (base + index - 1) * KINDS
				if value == nil then
					if has_kinds then
						counts[slot] = counts[slot] + 1
					end
				elseif value.type then
					if has_kinds then
						slot = slot + number_of[value.type]
						counts[slot] = counts[slot] + 1
					end
					top = top + 1
					stack[top] = value
					above[top] = number
				else
					local size = #value
					if has_kinds then
						if size == 0 then
							counts[slot] = counts[slot] + 1
						end
						for place = 1, size do
							local child = slot + number_of[value[place].type]
							counts[child] = counts[child] + 1
						end
					end
					for place = size, 1, -1 do
						top = top + 1
						stack[top] = value[place]
						above[top] = number
					end
				end
			end
		end
		-- The nodes come in the order of the source nearly: a function that is declared starts after its name.
		if #places > first then
			local order = {}
			for index, rule in ipairs(set.rules) do
				order[rule] = index
			end
			local own = {}
			for index = first, #places do
				own[#own + 1] = places[index]
			end
			table.sort(own, function(a, b)
				if a.from ~= b.from then
					return a.from < b.from
				elseif a.to ~= b.to then
					return a.to > b.to
				end
				return order[a.rule] < order[b.rule]
			end)
			for index = first, #places do
				places[index] = own[index - first + 1]
			end
		end
	end

	function counting.rows()
		local rows = {}
		for slot = 0, has_kinds and SLOTS - 1 or -1 do
			if counts[slot] > 0 then
				local child = slot % KINDS
				local rest = (slot - child) / KINDS
				local field = rest % most_fields
				rest = (rest - field) / most_fields
				local kind = rest % KINDS
				local parent = (rest - kind) / KINDS
				rows[#rows + 1] = {
					parent = kinds[parent] or "", kind = kinds[kind], index = field + 1, field = children[kinds[kind]][field + 1],
					child = kinds[child] or "", count = counts[slot],
				}
			end
		end
		table.sort(rows, function(a, b)
			if a.parent ~= b.parent then
				return a.parent < b.parent
			elseif a.kind ~= b.kind then
				return a.kind < b.kind
			elseif a.index ~= b.index then
				return a.index < b.index
			elseif a.count ~= b.count then
				return a.count > b.count
			end
			return a.child < b.child
		end)
		return rows
	end

	return counting
end

return M
