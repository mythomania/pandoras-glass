-- Writes what a change makes of the places that it found. Only the tokens that differ are replaced: what stays keeps its layout and its comments.
--
-- M.plan(write, find, modules, computed) -> plan. write, find: patterns (patterns.lua). modules: { [name] = true }: the names in `write` that stand for modules.
--   computed: { ["$name"] = true }: the holes of `write` that `with` gives
-- M.edit(plan, place, context) -> edits, or nil and why it can't be written. place: { from, to, bound, node?, first, values = { ["$name"] = text } }. node: unless it's a run of statements. first: the node, or the first of the run
--   context: { source, chunk, module_name(name) -> the local that stands for it in this file, parent_of(node), gives_one(call) -> whether it has one result }
--   edit = { from, to, parts, place }: these bytes become the parts, each a text, or { from, to }: what becomes of these bytes of the source. place: a text for one that no place has
-- M.key_of(edit) -> the same text for edits that do the same
-- M.apply(source, edits, from?, to?) -> the new source, or what becomes of these bytes of it, pieces, lost. pieces: { old_from, old_to, new_from }[]: what is still there, in the order of the new source
--   lost: { [place] = true }: those with an edit that is in text which another edit replaces
local patterns = require("annotated_lua.form.patterns")
local syntax = require("annotated_lua.syntax")
local children = syntax.children
local kind_names = syntax.kind_names

local M = {}

-- Tokens that are only space between others. A `--:` that goes on with an annotation is one.
local is_space = { whitespace = true, comment = true, long_comment = true, line_directive = true, first_line = true, byte_order_mark = true, annotation_end = true,
	end_of_source = true, annotation_line = true }
local is_comment = { comment = true, long_comment = true }

-- As in syntax.lua: a higher one binds tighter.
local PRIORITY = { ["or"] = 1, ["??"] = 1, ["and"] = 2, ["<"] = 3, [">"] = 3, ["<="] = 3, [">="] = 3, ["~="] = 3, ["=="] = 3, ["|"] = 4, ["~"] = 5, ["&"] = 6, ["<<"] = 7, [">>"] = 7, ["~>>"] = 7,
	[".."] = 9, ["+"] = 10, ["-"] = 10, ["*"] = 11, ["/"] = 11, ["%"] = 11, ["^"] = 14 }
local UNARY_PRIORITY = 12
local IS_RIGHT_ASSOCIATIVE = { [".."] = true, ["^"] = true }
-- What can stand before a suffix without parentheses
local TAKES_SUFFIX = { Name = true, Index = true, Call = true, MethodCall = true, Paren = true, Chain = true }
local IS_SUFFIXED = { Index = "object", Call = "callee", MethodCall = "object" }
local HAS_SEVERAL_VALUES = { Call = true, MethodCall = true, Chain = true, Vararg = true }

-- Whether an expression needs parentheses there. parent: { type, op, field }
local function needs_parentheses(node, parent)
	if not parent or not node.type then return false end
	local kind = node.type
	if IS_SUFFIXED[parent.type] == parent.field then return not TAKES_SUFFIX[kind] and children[kind] ~= nil and kind ~= "Id" end
	if kind ~= "Binary" and kind ~= "Unary" and kind ~= "Ternary" and not (kind == "Function" and node.arrow) then return false end
	if parent.type == "Binary" then
		if kind == "Unary" then return parent.field == "left" and parent.op == "^" end
		if kind ~= "Binary" then return true end
		local own, other = PRIORITY[node.op], PRIORITY[parent.op]
		return own < other or own == other and (parent.field == "left") == (IS_RIGHT_ASSOCIATIVE[parent.op] or false)
	elseif parent.type == "Unary" then
		return kind ~= "Unary" and (kind ~= "Binary" or PRIORITY[node.op] < UNARY_PRIORITY)
	elseif parent.type == "Ternary" then
		return kind == "Ternary" or kind == "Function"
	end
	return false
end

-- The index of the token that has this byte
local function token_at(ends, count, at)
	local low, high = 1, count
	while low < high do
		local middle = math.floor((low + high) / 2)
		if ends[middle] >= at then high = middle else low = middle + 1 end
	end
	return low
end

function M.plan(write, find, modules, computed)
	local plan = { units = {}, text = write.text, find = find, write = write, is_empty = true }
	local module_at, last_in_list = {}, {}
	patterns.walk(write.node, function(node)
		if node.type == "Name" and modules[node.name] then module_at[node.from] = true end
		for _, field in ipairs(children[node.type]) do
			local value = node[field]
			if value and not value.type and (field == "args" or field == "values" or field == "items") and value[1] then
				local last = value[#value]
				last_in_list[last.type == "Item" and not last.key and last.value.from or last.from] = true
			end
		end
	end)
	for index = 1, #write.kinds do
		local kind, from, to = kind_names[write.kinds[index]], write.ends[index - 1] + 1, write.ends[index]
		if not is_space[kind] and not (find.is_stated and kind == "annotation" and not plan.units[1]) then
			local text = write.text:sub(from, to)
			local before = plan.units[#plan.units]
			local unit = { text = text, before = before and write.text:sub(before.to + 1, from - 1) or "", to = to }
			if kind == "hole" then
				unit.hole, unit.computed = find.index_of[text], computed[text] and text or nil
				unit.is_last = last_in_list[from]
				unit.parent = write.parents[write.index_of[text]]
				unit.is_sequence = text:sub(1, 2) == "$$"
			elseif module_at[from] then
				unit.module = text
			end
			plan.units[#plan.units + 1] = unit
			plan.is_empty = false
		end
	end
	-- The holes that stand last in a list of `find` already had all their values there.
	plan.was_last = {}
	patterns.walk(find.node, function(node)
		for _, field in ipairs(children[node.type]) do
			local value = node[field]
			local last = value and not value.type and (field == "args" or field == "values" or field == "items") and value[#value]
			for _, hole in ipairs(last and find.holes or {}) do
				if hole.to == last.to and hole.from >= last.from then plan.was_last[hole.index] = true end
			end
		end
	end)
	-- uses[index]: how often `write` has a hole of `find`
	plan.uses = {}
	for _, unit in ipairs(plan.units) do
		if unit.hole then plan.uses[unit.hole] = (plan.uses[unit.hole] or 0) + 1 end
	end
	return plan
end

local function has_call(one)
	local found = false
	local function visit(node)
		-- What is in a function doesn't run with it.
		if node.type == "Function" then return end
		found = found or node.type == "Call" or node.type == "MethodCall"
		for _, field in ipairs(children[node.type]) do
			local value = node[field]
			for _, inner in ipairs(value and (value.type and { value } or value) or {}) do visit(inner) end
		end
	end
	if one.type then visit(one) else
		for index = one.first, one.first + one.size - 1 do visit(one.list[index]) end
	end
	return found
end

local function range_of(one)
	if one.type then return one.from, one.to end
	if one.size == 0 then return nil end
	return one.list[one.first].from, one.list[one.first + one.size - 1].to
end

-- The longest common sequence of two lists of units: pairs of places
local function align(old, new, is_equal)
	local lengths = {}
	for one = #old + 1, 1, -1 do
		lengths[one] = {}
		for other = #new + 1, 1, -1 do
			if one > #old or other > #new then lengths[one][other] = 0
			elseif is_equal(old[one], new[other]) then lengths[one][other] = lengths[one + 1][other + 1] + 1
			else lengths[one][other] = math.max(lengths[one + 1][other], lengths[one][other + 1]) end
		end
	end
	local pairs_found, one, other = {}, 1, 1
	while one <= #old and other <= #new do
		if is_equal(old[one], new[other]) then
			pairs_found[#pairs_found + 1] = { one, other }
			one, other = one + 1, other + 1
		elseif lengths[one + 1][other] >= lengths[one][other + 1] then one = one + 1 else other = other + 1 end
	end
	return pairs_found
end

function M.edit(plan, place, context)
	local source, chunk, bound = context.source, context.chunk, place.bound
	-- What looks like a call in a type runs nothing.
	local is_type, above = false, place.first
	while above and not is_type do is_type, above = above.type == "Annotation", context.parent_of(above) end
	for index, name in ipairs(is_type and {} or plan.find.names) do
		local uses = plan.uses[index] or 0
		if uses ~= 1 and has_call(bound[index]) then
			return nil, uses == 0 and "a call in " .. name .. " would be gone" or "a call in " .. name .. " would run more than once"
		end
	end

	-- What is there now
	local old, holes = {}, {}
	for index in ipairs(plan.find.names) do
		local from, to = range_of(bound[index])
		if from then holes[#holes + 1] = { from = from, to = to, hole = index } end
	end
	table.sort(holes, function(one, other) return one.from < other.from end)
	local kinds, ends = chunk.kinds, chunk.ends
	local token, hole_index = token_at(ends, #kinds, place.from), 1
	local comments = {}
	-- `function M:size()`: the target is an Index, and its ":" stays, as it is what gives the function its `self`.
	local above_place = place.node and place.node.type == "Index" and context.parent_of(place.node)
	local is_method = above_place and above_place.type == "FunctionDecl" and above_place.method
	while token <= #kinds and ends[token - 1] + 1 <= place.to do
		local from, to = ends[token - 1] + 1, ends[token]
		while holes[hole_index] and holes[hole_index].to < from do hole_index = hole_index + 1 end
		local hole = holes[hole_index]
		if is_comment[kind_names[kinds[token]]] then comments[#comments + 1] = { from = from, to = to } end
		if hole and hole.from <= to and hole.to >= from then
			if old[#old] ~= hole then old[#old + 1] = hole end
		elseif not is_space[kind_names[kinds[token]]] then
			local text = source:sub(from, to)
			old[#old + 1] = { from = from, to = to, text = is_method and text == ":" and "." or text }
		end
		token = token + 1
	end

	-- What is to be there
	local new = {}
	for _, unit in ipairs(plan.units) do
		local one = { text = unit.text, unit = unit, hole = unit.hole }
		if unit.module then
			one.text = context.module_name(unit.module)
			one.is_module = true
		elseif unit.computed then
			one.text, one.hole = place.values[unit.computed], nil
			if one.text == "" and unit.is_sequence then one = nil end
		elseif unit.hole then
			local value = bound[unit.hole]
			if not value.type and value.size == 0 then
				one = nil
			else
				local was = plan.find.parents[unit.hole]
				local is_there_already = was and unit.parent and was.type == unit.parent.type and was.op == unit.parent.op and was.field == unit.parent.field
				one.is_wrapped = not is_there_already and needs_parentheses(value, unit.parent)
				if value.type and unit.is_last and not plan.was_last[unit.hole] and HAS_SEVERAL_VALUES[value.type] and not one.is_wrapped then
					one.is_wrapped = value.type == "Vararg" or not context.gives_one(value)
				end
			end
		end
		if one then
			new[#new + 1] = one
		elseif new[#new] and new[#new].unit.text == "," then
			-- Nothing stands in this place, so the comma before it goes, or else the one after it.
			new[#new] = nil
		else
			new.skips_comma = new.skips_comma or unit.before
		end
		if one and new.skips_comma then
			-- What comes first now stands where that stood.
			if unit.text == "," then new[#new], new.before = nil, new.skips_comma end
			new.skips_comma = nil
		elseif one and new.before then
			one.before, new.before = new.before, nil
		end
	end
	if place.node and not plan.is_empty and new[1] then
		local parent = context.parent_of(place.node)
		for _, field in ipairs(parent and children[parent.type] or {}) do
			if parent[field] == place.node and needs_parentheses(plan.write.node, { type = parent.type, op = parent.op, field = field })
				and not needs_parentheses(place.node, { type = parent.type, op = parent.op, field = field }) then
				table.insert(new, 1, { text = "(", unit = { before = "" } })
				new[#new + 1] = { text = ")", unit = { before = "" } }
			end
		end
	end

	local line_from = place.from
	while line_from > 1 and source:byte(line_from - 1) ~= 10 do line_from = line_from - 1 end
	local before_place = source:sub(line_from, place.from - 1)
	local indentation = before_place:match("^[ \t]*")
	local function with_indentation(text) return (text:gsub("\n", "\n" .. indentation)) end
	local edits = {}
	local function replace(from, to, parts)
		edits[#edits + 1] = { from = from, to = to, parts = parts, place = place }
	end
	if not new[1] then
		-- A statement that is alone on its lines takes them along.
		local from, to = place.from, place.to
		if source:sub(to + 1, to + 1) == ";" then to = to + 1 end
		local after = source:match("^[ \t]*\n", to + 1)
		local is_alone = indentation == before_place
		if plan.find.is_stated then
			if to > place.to then
				to = to + #source:match("^[ \t]*", to + 1)
				after = nil
			elseif before_place:find(";[ \t]*$") then from = from - #before_place:match(";[ \t]*$")
			else
				is_alone = before_place:find("^[ \t]*%-%-:[ \t]*$") ~= nil
				-- What follows code in its line goes with the space before it.
				if not is_alone then from = from - #(before_place:match("[ \t]*%-%-:[ \t]*$") or "") end
			end
		end
		if after and is_alone then from, to = line_from, to + #after end
		replace(from, to, {})
	else
		local matched = align(old, new, function(one, other)
			if one.hole or other.hole then return one.hole == other.hole and not other.is_wrapped end
			return one.text == other.text
		end)
		matched[#matched + 1] = { #old + 1, #new + 1 }
		local last_old, last_new = 0, 0
		for _, pair in ipairs(matched) do
			if pair[1] > last_old + 1 or pair[2] > last_new + 1 then
				local from = old[last_old] and old[last_old].to + 1 or place.from
				local to = old[pair[1]] and old[pair[1]].from - 1 or place.to
				local parts = {}
				for index = last_new + 1, pair[2] - 1 do
					local one = new[index]
					if index > 1 then parts[#parts + 1] = with_indentation(one.before or one.unit.before) end
					if one.is_wrapped then parts[#parts + 1] = "(" end
					if one.hole then
						local hole_from, hole_to = range_of(bound[one.hole])
						parts[#parts + 1] = { from = hole_from, to = hole_to }
					else
						parts[#parts + 1] = one.text
					end
					if one.is_wrapped then parts[#parts + 1] = ")" end
				end
				if new[pair[2]] and pair[2] > 1 then parts[#parts + 1] = with_indentation(new[pair[2]].before or new[pair[2]].unit.before) end
				replace(from, to, parts)
			end
			last_old, last_new = pair[1], pair[2]
		end
	end
	for _, edit in ipairs(edits) do
		for _, comment in ipairs(comments) do
			if comment.from >= edit.from and comment.to <= edit.to then
				local is_kept = false
				for _, part in ipairs(edit.parts) do is_kept = is_kept or type(part) == "table" and part.from <= comment.from and comment.to <= part.to end
				if not is_kept then return nil, "a comment in it would be gone" end
			end
		end
	end
	return edits
end

function M.key_of(edit)
	local parts = { edit.from .. "-" .. edit.to }
	for index, part in ipairs(edit.parts) do parts[index + 1] = type(part) == "string" and "=" .. part or part.from .. "-" .. part.to end
	return table.concat(parts, "\1")
end

function M.apply(source, edits, from, to)
	local sorted = { unpack(edits) }
	for index, edit in ipairs(sorted) do edit.order = index end
	table.sort(sorted, function(one, other)
		if one.from ~= other.from then return one.from < other.from end
		if one.to ~= other.to then
			-- One that only inserts comes before what is replaced there.
			if one.to < one.from or other.to < other.from then return one.to < other.to end
			return one.to > other.to
		end
		return one.order < other.order
	end)
	local out, length, pieces, written, lost = {}, 0, {}, {}, {}
	local function put(text)
		if text ~= "" then out[#out + 1], length = text, length + #text end
	end
	local function copy(from, to)
		if to >= from then
			pieces[#pieces + 1] = { old_from = from, old_to = to, new_from = length + 1 }
			put(source:sub(from, to))
		end
	end
	-- is_open[place]: a part of it is being written
	local is_open = {}
	-- The edits of the places in these bytes: what a hole stands for can have places of its own, wherever it goes.
	local function edits_in(part)
		local low, high = 1, #sorted + 1
		while low < high do
			local middle = math.floor((low + high) / 2)
			if sorted[middle].from < part.from then low = middle + 1 else high = middle end
		end
		local own = {}
		while sorted[low] and sorted[low].from <= part.to + 1 do
			local place = sorted[low].place
			if not is_open[place] and type(place) == "table" and place.from >= part.from and place.to <= part.to then own[#own + 1] = sorted[low] end
			low = low + 1
		end
		return own
	end
	local last_written
	local function emit(emit_from, emit_to, list)
		local at, index = emit_from, 1
		while index <= #list do
			local edit = list[index]
			index = index + 1
			local before = last_written
			-- Two places can change some text in the same way: two ways in which a step fits, or two steps. What is only inserted is the same just if the whole places are.
			if before and before.from == edit.from and before.to == edit.to and before.place ~= edit.place and type(edit.place) == "table" and type(before.place) == "table"
				and (edit.to >= edit.from or before.place.from == edit.place.from and before.place.to == edit.place.to) and M.key_of(before) == M.key_of(edit) then
				written[edit] = true
			elseif edit.from >= at and edit.to <= emit_to then
				last_written = edit
				copy(at, edit.from - 1)
				written[edit] = true
				is_open[edit.place] = true
				for _, part in ipairs(edit.parts) do
					if type(part) == "string" then put(part) else emit(part.from, part.to, edits_in(part)) end
				end
				is_open[edit.place] = nil
				at = edit.to + 1
			end
		end
		copy(at, emit_to)
	end
	emit(from or 1, to or #source, sorted)
	for _, edit in ipairs(sorted) do
		if not written[edit] then lost[edit.place] = true end
	end
	return table.concat(out), pieces, lost
end

return M
