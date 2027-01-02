-- Writes what a change makes of the places that it found. Only the tokens that differ are replaced: what stays keeps its layout and its comments.
--
-- M.plan(write, find, modules, computed, handed) -> plan. write, find: patterns (patterns.lua). modules: { [name] = true }: the names in `write` that stand for modules.
--   computed: { ["$name"] = true }: the holes of `write` that `with` gives
--   handed: { [name] = true }: the names in `write` that stand for what carry.lua brings there
-- M.edit(plan, place, context) -> edits, or nil and why it can't be written. place: { from, to, bound, node?, first, values = { ["$name"] = text } }. node: unless it's a run of statements. first: the node, or the first of the run
--   context: { source, chunk, module_name(name) -> the local that stands for it in this file, parent_of(node), gives_one(call) -> whether it has one result }
--     handed(name, at) -> the text for what is handed, which stands at this byte of the source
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

function M.plan(write, find, modules, computed, handed)
	local plan = { units = {}, text = write.text, find = find, write = write, is_empty = true }
	local module_at, last_in_list = {}, {}
	-- item_of[first byte of an item]: the first byte of its table
	local item_of, unit_at = {}, {}
	local handed_at, is_own = {}, {}
	patterns.walk(write.node, function(node) if node.type == "Id" then is_own[node.name] = true end end)
	patterns.walk(write.node, function(node)
		if node.type == "Name" and modules[node.name] then module_at[node.from] = true end
		if node.type == "Name" and handed[node.name] and not is_own[node.name] then handed_at[node.from], plan.has_handed = true, true end
		for _, item in ipairs(node.type == "Table" and node.items or {}) do item_of[item.from] = node.from end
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
			elseif handed_at[from] then
				unit.handed = text
			end
			-- A comma after the last item says nothing: the table that is there keeps its own way.
			if text == "}" and before and (before.text == "," or before.text == ";") then plan.units[#plan.units] = nil end
			plan.units[#plan.units + 1] = unit
			unit_at[from], unit.table_unit = unit, unit_at[item_of[from]]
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
			local before = old[#old]
			local has_comma = text == "}" and before and (before.text == "," or before.text == ";") or nil
			-- A comma after the last item belongs to the space before the "}".
			if has_comma then old[#old] = nil end
			old[#old + 1] = { from = from, to = to, text = is_method and text == ":" and "." or text, has_comma = has_comma }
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
		elseif unit.handed then
			-- Where it will stand isn't known yet, and it's nothing that is there.
			one.text = false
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
		local old_of_unit = {}
		for _, pair in ipairs(matched) do
			if new[pair[2]] then old_of_unit[new[pair[2]].unit] = pair[1] end
		end
		-- The space that the source has before old[index]
		local function space_before(index) return source:sub(old[index - 1].to + 1, old[index].from - 1) end
		-- What stands before new[index] where the source has nothing for it
		local function written_before(index)
			local one = new[index]
			-- In a table over several lines, an item gets a line like the first one.
			local table_index = one.unit.table_unit and old_of_unit[one.unit.table_unit]
			local line = table_index and old[table_index + 1] and space_before(table_index + 1):match("\n[^\n]*$")
			if line and (line:find("^\n[ \t]*$") or line:find("^\n[ \t]*%-%-:[ \t]*$")) then return line end
			return with_indentation(one.before or one.unit.before)
		end
		-- Whether the space of the source can stand where the pattern has this
		local function has_comment(space) return space:gsub("%-%-:%s", ""):find("--", 1, true) ~= nil end
		local function fits(space, in_pattern) return (space == "") == (in_pattern == "") or has_comment(space) end
		local function would_join(index, next_index)
			local pair = source:sub(old[index].to, old[index].to) .. source:sub(old[next_index].from, old[next_index].from)
			return pair:find("^[%w_][%w_]$") ~= nil or pair == "--" or pair == "[[" or pair:find("^[%w.]%.$") ~= nil
		end
		local last_old, last_new = 0, 0
		for _, pair in ipairs(matched) do
			local first_old, first_new = last_old + 1, last_new + 1
			local next_old, next_new = pair[1], pair[2]
			local goes, comes = next_old > first_old, next_new > first_new
			if goes or comes then
				local has_before, has_after = old[last_old] ~= nil, old[next_old] ~= nil
				local from, to = has_before and old[last_old].to + 1 or place.from, has_after and old[next_old].from - 1 or place.to
				local before, after = first_new > 1 and comes and written_before(first_new) or "", has_after and next_new > 1 and written_before(next_new) or ""
				if goes and comes then
					if has_before and not old[first_old].has_comma and fits(space_before(first_old), before) then from, before = old[first_old].from, "" end
					if has_after and fits(space_before(next_old), after) and not (old[next_old].has_comma and new[next_new - 1].text == "{") then to, after = old[next_old - 1].to, "" end
				elseif comes and has_before and has_after then
					local space = space_before(next_old)
					local opens = old[last_old].text
					opens = opens == "{" or opens == "(" or opens == "["
					local fits_before, fits_after = fits(space, before), fits(space, after)
					if not old[next_old].has_comma and (fits_before or not fits_after and space ~= "" and opens) then from, before = old[next_old].from, ""
					elseif old[next_old].has_comma or fits_after or space ~= "" then to, after = old[last_old].to, "" end
				elseif goes and has_before and has_after then
					local left, right = space_before(first_old), space_before(next_old)
					local opens, closes = old[last_old].text, old[next_old].text
					opens, closes = opens == "{" or opens == "(" or opens == "[", closes == "}" or closes == ")" or closes == "]"
					-- A comment in the line of what goes is about that, and so is one in a line of its own before it. Only the others stay.
					local has_left, has_right = has_comment(left:match("^[^\n]*")) and not has_comment(left:match("\n.*") or ""), has_comment(right) and not has_comment(right:match("^[^\n]*"))
					local can_be_left = not old[first_old].has_comma and (has_left or not has_comment(left))
					local can_be_right = not (old[next_old].has_comma and opens) and (has_right or not has_comment(right))
					if not opens and not closes then can_be_left, can_be_right = can_be_left and fits(left, after), can_be_right and fits(right, after) end
					local keeps_right = can_be_right and (not can_be_left or has_right or not has_left and (closes or not opens and right:find("\n") and not left:find("\n")))
					if (keeps_right or can_be_left) and not (opens and closes) and not ((keeps_right and right or left) == "" and would_join(last_old, next_old)) then
						if keeps_right then to = old[next_old - 1].to else from = old[first_old].from end
						after = ""
					end
				end
				local parts = { before }
				for index = first_new, next_new - 1 do
					local one = new[index]
					if index > first_new then parts[#parts + 1] = written_before(index) end
					if one.is_wrapped then parts[#parts + 1] = "(" end
					if one.hole then
						local hole_from, hole_to = range_of(bound[one.hole])
						parts[#parts + 1] = { from = hole_from, to = hole_to }
					else
						parts[#parts + 1] = one.text or context.handed(one.unit.handed, from)
					end
					if one.is_wrapped then parts[#parts + 1] = ")" end
				end
				parts[#parts + 1] = after
				replace(from, to, parts)
			end
			last_old, last_new = next_old, next_new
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
