-- Makes the errors, in the form of lua/annotated_lua/source_file.lua, when a constraint doesn't hold: which place is to blame, and
-- which others are needed to understand it. The wordings are in messages.lua.
--
-- A site is a place in a program where a value meets a demand: { file, node, kind, ... }. node: the value.
--   kind "argument": { callee, position, is_method, func, is_missing }    "operand": { op, wants }     "field": { key }:
--     what is read from or written to the node, and "index" the same with an unknown key            "call"
--   "is": { wanted }: the type that is stated    "set": { target, target_node }: what is assigned to
--   "handled": { of }: the If, and what it tests
--   "key": { whole }: the Index that it is the key of. "field" and "index" have it too
--   The others demand nothing themselves: "value", "missing", "changed", "capture", "function", "use": { is_captured },
--     "literal": { instances, entry }: the field that some instances lack, if that is what it is about
local new_reasons = require("annotated_lua.reasons")
local messages = require("annotated_lua.messages")
local source_file = require("annotated_lua.source_file")
local label = messages.label

local DEMANDS = { argument = true, operand = true, field = true, index = true, call = true, set = true,
	handled = true, key = true }

local IS_LOOP = { While = true, Repeat = true, NumericFor = true, GenericFor = true }

local DEPTH = 3

-- Whether `show` writes the text of a literal type instead of what it is.
local shows_literals = false

-- The type as it would be written, as far as it can be. depth: how much of it is still shown
local function show(type, depth)
	depth = depth or DEPTH
	local kind = type.kind
	if depth <= 0 then
		return "..."
	elseif type.args and not type.constructor.is_record then
		local args = {}
		for index, one in ipairs(type.args) do
			-- What is wrong is what came last, so the first bound is what it was by then. One without any can be all types.
			local bound = one.kind == "var" and (one.lower[1] or one.upper[1] or type.constructor.params[index]) or one
			args[index] = show(bound, depth - (#type.args > 1 and 1 or 0.5))
		end
		return type.name .. "(" .. table.concat(args, ", ") .. ")"
	elseif kind == "prim" or kind == "param" or kind == "constructor" then
		return type.name
	elseif kind == "stored" then
		return type.of.name
	elseif kind == "union" and type.base and type.base.args then
		return "Optional(" .. show(type.base, depth) .. ")"
	elseif kind == "literal" then
		return shows_literals and messages.literal(type.value) or type.base.name
	elseif kind == "poly" then
		return show(type.body, depth)
	elseif kind == "union" and type.name then
		return type.name
	elseif kind == "union" then
		local names, has_nil, seen = {}, false, {}
		for _, member in ipairs(type.members) do
			local name = member.kind ~= "nil" and show(member, depth - 1)
			has_nil = has_nil or not name
			if name and not seen[name] then
				seen[name] = true
				names[#names + 1] = name
			end
		end
		if #names > 1 and depth == DEPTH and not has_nil then
			return table.concat(names, " or ")
		end
		if #names == 1 and has_nil and depth == DEPTH and type.base and type.base.kind == "literal" and shows_literals then
			return names[1] .. " or nil"
		end
		local text = #names > 1 and "OneOf(" .. table.concat(names, ", ") .. ")" or names[1] or "nil"
		return has_nil and "Optional(" .. text .. ")" or text
	elseif kind == "function" then
		return type.declared and type.name or type.made_for and show(type.made_for, depth) or "Function"
	elseif kind == "table" then
		if type.name == "record" and type.declared then
			-- One that is written out in another type.
			local fields = {}
			for index = 1, depth > 1 and math.min(#type.order, 4) or 0 do
				local key = type.order[index]
				fields[index] = index == 4 and "..." or messages.entry(key, show(type.fields[key].get, depth - 1))
			end
			return "{ " .. (fields[1] and table.concat(fields, ", ") or "...") .. " }"
		elseif type.name or type.bound then
			return type.name or show(type.bound, depth)
		elseif type.index then
			local entry = type.index
			local key, value = entry.key.get or entry.key.set, entry.value.get or entry.value.set
			local of, item = key and show(key, depth - 1) or "Number", show(value, depth - 1)
			if type.shape == "set" then
				return "Set(" .. of .. ")"
			elseif of == "Number" and type.shape ~= "map" then
				return item == "..." and "List" or "List(" .. item .. ")"
			end
			return of == "..." and "table" or "Map(" .. of .. ", " .. item .. ")"
		end
		return "table"
	elseif kind == "var" then
		local bounds = #type.lower > 0 and type.lower or type.upper
		if #bounds == 1 then
			return show(bounds[1], depth - 1)
		end
		return "..."
	elseif kind == "ordered" then
		return type.base and type.base.name or "Number or String"
	end
	return kind == "nil" and "nil" or "value"
end

-- The `returns` that says what a pack of types.lua has, or nil if one of its types can't be written
local function show_values(pack)
	local texts = {}
	for index, type in ipairs(pack) do
		local found = {}
		for _, one in ipairs(type.kind == "var" and type.lower or { type }) do
			found[#found + 1] = one.kind == "nil" and "Nil" or show(one)
		end
		texts[index] = #found == 1 and found[1] or #found == 0 and "?" or "OneOf(" .. table.concat(found, ", ") .. ")"
	end
	return "(" .. table.concat(texts, ", ") .. ")"
end
local function show_returns(pack)
	local texts = {}
	for index, type in ipairs(pack) do
		local names, seen, has_nil = {}, {}, false
		for _, one in ipairs(type.kind == "var" and type.lower or { type }) do
			local name = show(one)
			has_nil = has_nil or name == "nil"
			if name ~= "nil" and not seen[name] then
				seen[name], names[#names + 1] = true, name
			end
		end
		local text = #names > 1 and "OneOf(" .. table.concat(names, ", ") .. ")" or names[1] or "Nil"
		if text:find("...", 1, true) or text:find("%f[%w_]table%f[^%w_]") or text:find("%f[%w_]Function%f[^%w_(]") or text:find("%f[%w_]value%f[^%w_]") or text:find(" or ", 1, true) then
			return nil
		end
		texts[index] = has_nil and #names > 0 and not text:find("^Optional%(") and "Optional(" .. text .. ")" or text
	end
	return not pack.rest and #texts > 0 and "returns(" .. table.concat(texts, ", ") .. ")" or nil
end

-- How many letters have to be added, removed, replaced or swapped to make one word of the other.
local function distance(first, second)
	local before, row = nil, {}
	for column = 0, #second do
		row[column] = column
	end
	for index = 1, #first do
		local next_row = { [0] = index }
		for column = 1, #second do
			local is_same = first:byte(index) == second:byte(column)
			next_row[column] = math.min(row[column] + 1, next_row[column - 1] + 1, row[column - 1] + (is_same and 0 or 1))
			if index > 1 and column > 1 and first:byte(index) == second:byte(column - 1)
				and first:byte(index - 1) == second:byte(column) then
				next_row[column] = math.min(next_row[column], before[column - 2] + 1)
			end
		end
		before, row = row, next_row
	end
	return row[#second]
end

-- The one of the names that `name` is likely a typo of, or nil. A third of it may differ, as in rustc and TypeScript.
local function similar(name, names)
	local best, best_distance
	name = tostring(name)
	for _, other in ipairs(names) do
		local most = math.max(#name, 3) / 3
		local found = type(other) == "string" and math.abs(#name - #other) <= most and distance(name:lower(), other:lower())
		if found and found < #name and found <= most and (not best or found < best_distance
			or found == best_distance and other < best) then
			best, best_distance = other, found
		end
	end
	return best
end

-- Whether a field of instances is only there because it was read.
local function is_never_set(instances, key)
	local type = instances.fields[key].get
	for _, lower in ipairs(type.lower or { type }) do
		if lower.kind ~= "nil" then
			return false
		end
	end
	return true
end

-- What a variable of a finished file is the type of: its own, that of the nearest one that it is bound to, or what it
-- was found in; and whether it is all of that, and not only a part of a function in it.
local function owner_of(variable)
	local list, seen = { variable }, { [variable] = true }
	for _, one in ipairs(list) do
		if one.of then
			return one.of, true
		end
		for _, bounds in ipairs({ one.lower or {}, one.upper or {} }) do
			for _, bound in ipairs(bounds) do
				if bound.kind == "var" and bound.file == variable.file and not seen[bound] then
					seen[bound] = true
					list[#list + 1] = bound
				end
			end
		end
	end
	local found_in = variable.found_in
	local within = found_in and found_in.within
	return within or found_in, not within
end

local function names_in(type)
	local list = {}
	for key in pairs(type.fields) do
		if not type.literals or not is_never_set(type, key) then
			list[#list + 1] = key
		end
	end
	for key in pairs(type.class and type.class.fields or {}) do
		list[#list + 1] = key
	end
	return list
end

-- errors(source_of, types) -> fail(site, inside, is_inner, kind, lhs, rhs, from, to, key) -> an error
--   source_of(file) -> its bytes
--   kind: what is wrong, one of those that types.lua hands to state.fail. inside?: { key, owner, is_absent, outer }: the
--     field in which it was found, when a table was compared with a declared type
--   is_inner: it is about something in what the site demands, or that comes out of it
local function errors(source_of, types)
	local reason_of = new_reasons(types, show)

	-- The source of a place, if it is short.
	local function text_of(node, file)
		local text = source_of(file):sub(node.from, node.to)
		return #text <= 50 and not text:find("\n") and text or nil
	end

	-- Two types that have the same name, as text with the files that they are from; or nil.
	local function namesakes(lhs, rhs)
		for _, other in ipairs(rhs and (rhs.members or { rhs }) or {}) do
			if lhs ~= other and lhs.name and lhs.name == other.name and lhs.file and other.file and lhs.file ~= other.file then
				return show(lhs) .. " of " .. lhs.file, show(other) .. " of " .. other.file
			end
		end
	end

	local function name_of(type)
		return (type.name or type.bound) and show(type)
	end

	-- Whether a test of it holds afterwards, see paths.lua.
	local function is_place(node)
		while node.type == "Index" and (node.key.type == "Name" or node.key.type == "String" or node.key.type == "Number") do
			node = node.object
		end
		return node.type == "Name"
	end

	-- Whether a Table node gives this field a text.
	local function has_text(node, key)
		for _, item in ipairs(node.items or {}) do
			if item.key and item.key.value == key and item.value.type == "String" then
				return true
			end
		end
		return false
	end

	-- A field that tells the cases of a OneOf apart, and its text in the first of them; or nil.
	local function tag_of(union)
		for _, member in ipairs(union.members) do
			for _, key in ipairs(member.order or {}) do
				if member.fields[key].tag then
					return key, member.fields[key].tag
				end
			end
		end
	end

	-- The declared type that something would have to be: rhs, or the only one among its cases; or nil.
	local function needed_of(rhs)
		local found
		for _, member in ipairs(rhs and (rhs.members or { rhs }) or {}) do
			if member.declared then
				if found then
					return nil
				end
				found = member
			end
		end
		return found
	end

	-- A type as this file has to write it. args?: as text
	local function written(type, file, args)
		local module = type.file ~= file and type.file:match("([^/]+)%.lua$")
		if module then
			for name, path in source_of(file):gmatch("local ([%a_][%w_]*) = require%(\"([%w_.]+)\"%)") do
				if ("/" .. type.file):sub(-#path - 5) == "/" .. path:gsub("%.", "/") .. ".lua" then
					module = name
				end
			end
		end
		return (module and module .. "." or "") .. type.name
			.. (args and "(" .. table.concat(args, ", ") .. ")" or "")
	end

	-- Whether it is a function without a name for its type, where one with a name is needed.
	local function is_undeclared(lhs, rhs)
		local needed = lhs.kind == "function" and not lhs.declared and not lhs.made_for and needed_of(rhs)
		return needed and needed.kind == "function" and needed or nil
	end

	-- What is wrong of a function where `wanted` is needed: "takes" or "returns", or nil if it isn't about a part of one.
	local function part_in(wanted, lhs, rhs)
		local function has(list, type)
			for _, one in ipairs(list) do
				for _, member in ipairs(one.members or { one }) do
					if one == type or member == type then
						return true
					end
				end
			end
			return false
		end
		for _, one in ipairs(wanted.kind == "var" and { wanted.lower[1], wanted.upper[1] } or wanted.members or { wanted }) do
			if one.kind == "function" and rhs ~= one and has(one.params, lhs) then
				return "takes"
			elseif one.kind == "function" and has(one.results, rhs) then
				return "returns"
			end
		end
	end

	-- What only is missing for lhs to be an rhs in this file, if it is a declaration; or nil. what?: the value, if `is` can
	-- name it
	local function declaration_of(lhs, rhs, file, what)
		local reason = rhs and reason_of(lhs, rhs)
		if lhs.is_library and rhs and rhs.kind == "function" then
			return what and messages.library_function(what, #rhs.params) or nil
		elseif not reason or reason.missing or reason.difference or reason.is_parent or not rhs.file then
			return rhs and lhs.file and name_of(lhs) and rhs.name == "record" and lhs.name ~= "record" and lhs.kind == "table"
				and messages.unnamed_type(show(lhs)) or nil
		end
		-- One with parameters extends the other for all types, if that has the same.
		local letters = {}
		for index, arg in ipairs(lhs.args or {}) do
			letters[arg] = lhs.constructor.params[index].name
		end
		local function with_letters(type)
			local args = type.args and {}
			for index, arg in ipairs(type.args or {}) do
				args[index] = lhs.args and letters[arg] or not lhs.args and show(arg)
				if not args[index] then
					return nil
				end
			end
			return written(type, file, args)
		end
		if not lhs.name or lhs.name == "record" then
			return what and messages.declare_it(what, with_letters(rhs) or show(rhs)) or nil
		elseif not lhs.file or not with_letters(rhs) then
			return nil
		end
		return messages.extend(with_letters(lhs), with_letters(rhs), reason.fits, lhs.kind == "function")
	end

	-- The type of the list or map whose item is wrong, or nil.
	local function whole_of(site, to, rhs)
		local whole = site.wanted and site.wanted.kind == "table" and site.wanted or to.wanted
		return whole and rhs and whole.kind == "table" and whole.index and rhs ~= whole and whole or nil
	end

	-- If the value is a function: whether it is about what that returns ("returns") or what it is called with ("takes").
	local function part_of_function(site, is_inner, from, to, lhs, rhs)
		local is_function = site.node.type == "Function"
		for _, wanted in ipairs(site.wanted and (site.wanted.kind == "var" and site.wanted.upper or { site.wanted }) or {}) do
			is_function = is_function or wanted.kind == "function"
		end
		if not is_function or site.kind == "argument" and site.position <= (site.is_method and 1 or 0) then
			return nil
		end
		if site.extended and to ~= site then
			-- What the method takes has the place of the method.
			return "takes"
		end
		return is_inner and "returns" or (from.kind == "argument" and from ~= site
			or site.wanted and (lhs.kind ~= "function" and rhs.kind ~= "function" or part_in(site.wanted, lhs, rhs) == "takes")) and "takes"
			or nil
	end

	-- The first line, and how to fix it. value?: of the field that is wrong, in a table that is written out. from: the site
	-- that lhs comes from. to: the one that rhs does
	-- what?: the source of what is wrong.
	local function message_of(site, inside, kind, lhs, rhs, key, is_inner, value, from, to, what)
		for _, member in ipairs(rhs and (rhs.members or { rhs }) or {}) do
			shows_literals = shows_literals or member.kind == "literal"
		end
		local got, wanted = lhs and show(lhs), rhs and (rhs.kind == "some" and "value" or show(rhs))
		shows_literals = false
		local own, other = namesakes(lhs, rhs)
		got, wanted = own or got, other or wanted
		local position = site.position and site.position - (site.is_method and 1 or 0)
		local is_nil = lhs.kind == "nil"
		-- The usual sentence. of?: the value, if that isn't `what`. who?: what needs it, if it isn't that of the site
		local function needs(who, of, wants)
			local who_needs = messages.who
			who = who or site.kind == "argument" and who_needs.callee(site.callee) or site.kind == "operand" and who_needs.operator(site.op)
				or site.kind == "set" and site.target and who_needs.target(site.target)
				or site.kind == "key" and who_needs.key(text_of(site.whole.object, site.file)) or nil
			local needed = needed_of(rhs)
			local reason = needed and reason_of(lhs, needed)
			local text = needed and ((needed == rhs or other) and (wants or wanted) or show(needed))
			of, wants = of or site.node.type ~= "Table" and site.node.type ~= "Function" and what or nil, wants or wanted
			if site.kind == "is" and not who then
				return messages.is_not(of, wants, got, reason, text, got == "Function")
			end
			return messages.needs(who, wants, of, got, reason, text, got == "Function")
		end
		local whole_type = is_inner and whole_of(site, to, rhs)
		if site.extended then
			local field, is_method = site.extended.fields[site.key], site.extended.fields[site.key].is_method
			local extended, own_type = from.instances or lhs, what
			if kind == "no field" or kind == "unset" and not lhs.fields[key] or is_nil and extended.literals and is_never_set(extended, site.key) then
				return messages.missing_extended(site.key, own_type, show(site.extended), is_method)
			elseif kind == "kind" and (is_nil and not is_method and ((extended.fields or {})[site.key] or field).get.kind ~= "function"
				or rhs == site.wanted) then
				return messages.wrong_extended(site.key, own_type, show(site.extended), show(field.get), got)
			end
			what = what .. (is_method and ":" or ".") .. site.key
		end
		if kind == "escapes" then
			return messages.any_kept(lhs.name)
		elseif lhs.kind == "param" and kind == "kind" and rhs.kind ~= "param" and not inside and not is_inner
			and not part_of_function(site, is_inner, from, to, lhs, rhs) then
			if rhs.kind == "some" then
				return messages.key_nil(what), messages.test_first(what, is_place(site.node))
			elseif site.kind == "field" or site.kind == "index" then
				return messages.any_field(what, lhs.name, site.kind == "field" and site.key)
			elseif site.op == "#" then
				return messages.any_field(what, lhs.name)
			end
			return messages.any_use(what, lhs.name, site.wants or wanted)
		elseif kind == "count" then
			return messages.count_returned((site.extended or is_place(site.node)) and what or nil, key.given, key.wanted, key.can_be_nil, key.is_path)
		elseif kind == "lines" then
			local ways = {}
			for index, line in ipairs(rhs.results.lines) do
				ways[index] = show_values(line)
			end
			return messages.other_lines((site.extended or is_place(site.node)) and what or nil, show_values(key), ways)
		elseif kind == "returned" then
			return messages.returned(what, got)
		elseif kind == "counts" then
			return messages.counts_returned(site.callee or what, key.given, key.wanted)
		elseif kind == "untyped" and lhs.file ~= site.file then
			return messages.no_type_there(lhs.label, lhs.file, name_of(rhs))
		elseif kind == "made" then
			return messages.no_type(lhs.label, lhs.returned_by, name_of(rhs))
		elseif from.kind == "capture" and kind == "kind" and lhs.kind == "prim" then
			-- A Number that is used for more than that is one where a String is needed.
			wanted = rhs.kind == "table" and not name_of(rhs) and not rhs.index and "String" or wanted
			return messages.captured(what, wanted, (wanted == "String" or wanted == "Number") and wanted:lower())
		elseif kind == "closed" then
			local of, is_all = owner_of(rhs)
			of = of or {}
			local owner = of.name or of.table and (of.table.label or of.table.name)
			local within = not owner and of.table and of.table.found_in or {}
			within = within.within or within
			if type(within.key) == "string" then
				owner = (within.table.label and within.table.label .. "." or "") .. within.key
			end
			local key = type(of.key) == "string" and of.key or nil
			local name = owner and key and owner .. "." .. key or owner or key
			local type = owner and is_all and (lhs.kind == "prim" or lhs.kind == "literal") and rhs.kind == "var" and #rhs.lower < 2
				and (rhs.lower[1] and rhs.lower[1].kind == "nil" and "Optional(" .. got .. ")" or #rhs.lower == 0 and got)
			if type and of.table and of.key == nil then
				local index, is_list = of.table.index, of.table.is_list
				if of.table.kind then
					-- A table of the file being checked. Of another one, interface.lua has kept the answer.
					is_list = index and (#index.key.get.lower == 1 and 1 or 0)
				end
				type = is_list and is_list == 1 and "List(" .. got .. ")"
			end
			return messages.needs_type_there(name, rhs.file, is_all and got or nil, type)
		elseif kind == "unhandled" then
			return messages.not_exhaustive(site.of, got)
		elseif kind == "no field" and lhs.class and type(key) == "number" then
			return messages.instance_items(name_of(lhs))
		elseif kind == "no field" then
			local is_method = site.is_method
			if name_of(lhs) then
				return messages.no_field(key, name_of(lhs), similar(key, names_in(lhs)), is_method)
			end
			local target = site.target_node
			local object = target and target.key and target.key.value == key and target.object or nil
			what = site.node.type ~= "Table" and what or nil
			return messages.no_field_on_table(key, lhs.label or object and text_of(object, site.file) or not object and what,
				object ~= nil and lhs.open)
		elseif lhs.unstated == "argument" then
			local is_optional = false
			for _, member in ipairs(rhs and rhs.members or {}) do
				is_optional = is_optional or member.kind == "nil"
			end
			if site.extended then
				return messages.unstated_argument(what, is_optional, wanted)
			end
			return messages.unstated_argument(is_place(site.node) and what or nil, is_optional)
		elseif lhs.unstated then
			return messages.unstated(what, from.node and text_of(from.node, from.file))
		elseif rhs and rhs.kind == "nothing" then
			return messages.too_many_results((site.extended or is_place(site.node)) and what or nil)
		elseif kind == "too many" or kind == "too few" then
			return messages.count_passed(what, key, kind == "too many" and "more" or "fewer")
		elseif kind == "extra" then
			return messages.no_field(key, show(rhs), similar(key, names_in(rhs)))
		elseif kind == "method" then
			return messages.method_value(key, site.whole and text_of(site.whole.object, site.file))
		elseif kind == "not a map" then
			return messages.not_a_map(lhs.label or site.whole and text_of(site.whole.object, site.file)
				or site.target_node and text_of(site.target_node.object, site.file) or what)
		elseif kind == "read-only" or kind == "tag" then
			local field = key ~= nil and lhs.fields[key]
			local target = site.target or key ~= nil and tostring(key) or nil
			if field and field.tag then
				return messages.constant(target, field.tag)
			elseif not field and key ~= nil and lhs.class and lhs.class.fields[key] then
				return messages.class_field(target, lhs.name, key)
			end
			return messages.read_only(target)
		elseif kind == "readonly" then
			return messages.readonly(site.target or not is_inner and is_place(site.node) and what or nil, show(lhs))
		elseif kind == "metamethod" then
			return messages.metamethod(key)
		elseif kind == "late" then
			return messages.field_twice(tostring(key), lhs.name or lhs.class_name)
		elseif kind == "needs class" then
			return messages.needs_class(show(rhs), key)
		elseif kind == "early" then
			return messages.undefined_yet(site.target or (lhs.label or lhs.class and lhs.class.label or lhs.name) .. "." .. key)
		elseif kind == "unset" then
			local whole = site.whole and text_of(site.whole, site.file)
			if type(key) == "number" then
				return messages.possibly_nil(whole)
			end
			return messages.unassigned(lhs.label and lhs.label .. "." .. key or whole or key)
		elseif inside and inside.is_absent then
			return messages.missing_field(inside.key, show(inside.owner))
		elseif inside then
			what = value and text_of(value, site.file)
			shows_literals = rhs ~= nil and rhs.kind == "literal"
			local wants = other or show(inside.owner.fields[inside.key].get)
			shows_literals = false
			local is_literal = value and (value.type == "Table" or value.type == "Function")
			local who = messages.who.field(inside.key, show(inside.owner))
			local part = part_in(inside.owner.fields[inside.key].get, lhs, rhs)
			if part then
				return messages[part](who, not is_literal and what or nil, wanted, part == "takes" and is_undeclared(lhs, rhs) and "any function" or got),
					part == "takes" and is_undeclared(lhs, rhs) and messages.name_it(written(is_undeclared(lhs, rhs), site.file)) or false
			end
			if value and value.type == "Table" and lhs.kind ~= "table" and lhs.kind ~= "nil" then
				local index = inside.owner.fields[inside.key].get.index
				local is_key = index and rhs == (index.key.get or index.key.set) and rhs ~= (index.value.get or index.value.set)
				return messages[is_key and "contains_key" or "contains"](who, nil, wants, got)
			elseif is_literal or not what then
				return messages.needs(who, wants, nil, got)
			end
			return needs(who, what, wants)
		elseif whole_type and (kind == "kind" or kind == "untyped") then
			local entry, keys = whole_type.index.value, whole_type.index.key
			local callee = site.kind == "argument" and position > 0 and messages.who.callee(site.callee) or nil
			what = is_place(site.node) and what or nil
			shows_literals = whole_type.shape == "set"
			local items, whole = show(entry.get or entry.set), show(whole_type)
			shows_literals = false
			if kind == "kind" and rhs == (keys.get or keys.set) and rhs ~= (entry.get or entry.set) then
				return messages.contains_key(callee, what, whole, got)
			end
			if other or items == "..." or rhs.kind == "ordered" then
				-- What it holds is only known from what is wrong with it.
				items = other or wanted
				whole = "List(" .. items .. ")"
			end
			local help
			if kind == "kind" and lhs == (entry.get or entry.set) and lhs.name and (rhs.base or rhs).name then
				-- What is in it would do, but not for what can be put in.
				items, got, help = got, show(rhs.base or rhs), messages.same_items(got)
				whole = "List(" .. items .. ")"
			end
			if kind == "untyped" or is_undeclared(lhs, rhs) then
				local message, how = messages.contains_untyped(what, items, kind == "untyped" and what and show(whole_type), kind ~= "untyped")
				return message, how or false
			end
			return messages.contains(callee, what, whole, got), help
		elseif kind == "kind" and part_of_function(site, is_inner, from, to, lhs, rhs) then
			local part = part_of_function(site, is_inner, from, to, lhs, rhs)
			local line = part == "returns" and site.gives and show_returns(site.gives)
			return messages[part](not site.extended and position and messages.who.callee(site.callee) or nil,
				(site.extended or is_place(site.node)) and what or nil, wanted, part == "takes" and is_undeclared(lhs, rhs) and "any function" or got),
				is_undeclared(lhs, rhs) and (part == "takes" and messages.name_it(written(is_undeclared(lhs, rhs), site.file)) or false) or line and messages.write_returns(line) or nil
		elseif is_nil and site.is_missing then
			return messages.no_argument(position, site.callee, wanted)
		elseif is_nil and (site.node.type ~= "Nil" or site.kind ~= "argument" and site.kind ~= "operand" or position == 0) then
			if site.kind == "call" and site.is_method and from.instances and is_never_set(from.instances, what) then
				return messages.no_field(what, from.instances.name, similar(what, names_in(from.instances)), true)
			elseif site.kind == "argument" and position > 0 then
				return needs()
			elseif site.op == "[]" or site.kind == "key" then
				return messages.key_nil(what)
			elseif site.kind == "is" or site.kind == "set" then
				return needs()
			elseif from.kind == "changed" then
				if from.node.type == "Function" then
					return messages.nil_later(what)
				elseif IS_LOOP[from.node.type] then
					return messages.nil_by_loop(what)
				elseif from.by_library then
					return messages.nil_by_library(what)
				end
				return messages.nil_again(what, text_of(from.node, from.file))
			end
			return messages.possibly_nil(what)
		elseif kind == "no index" and rhs and rhs.shape then
			return needs()
		elseif site.kind == "index" or kind == "no index" then
			local whole = site.whole or site.target_node
			whole = whole and text_of(whole, site.file)
			if lhs.class then
				return messages.instance_items(name_of(lhs))
			elseif name_of(lhs) and lhs.kind == "table" then
				local object = site.target_node and site.target_node.object
				return messages.unknown_key(object and text_of(object, site.file) or what, got, whole)
			end
			return messages.no_items(what, got, whole)
		elseif site.kind == "call" then
			return messages.call(what, got)
		elseif site.kind == "field" and lhs.kind ~= "table" then
			if site.key == nil then
				return messages.no_items(what, got, nil)
			end
			return messages.no_fields(what, got, site.key, site.is_method)
		elseif lhs.kind == "table" and lhs.open and not lhs.class and rhs.kind == "union" and tag_of(rhs) then
			if has_text(lhs.node, (tag_of(rhs))) then
				return messages.no_type(lhs.label, lhs.returned_by, wanted)
			end
			return messages.no_case(what, wanted, tag_of(rhs))
		elseif lhs.kind == "table" and lhs.class_name then
			return messages.class_as_instance(lhs.class_name, wanted)
		elseif site.node.type == "Function" and site.kind ~= "argument" and is_undeclared(lhs, rhs) then
			return messages.no_function_type(written(is_undeclared(lhs, rhs), site.file))
		elseif site.kind == "operand" and rhs.kind == "ordered" and rhs.base then
			return messages.compare(wanted, got)
		end
		return needs(nil, nil, site.kind == "operand" and site.wants or nil)
	end

	return function(site, inside, is_inner, kind, lhs, rhs, from, to, key)
		-- What a field is set in isn't a table: that is about the object, and not about the value.
		if to.kind == "set" and kind == "kind" and not is_inner and rhs.kind == "table" and not rhs.declared
			and not rhs.shape and to.target_node.object then
			local key, index, object = next(rhs.fields), rhs.index, nil
			if key and rhs.fields[key].set then
				object = { kind = "field", file = to.file, node = to.target_node.object, key = key }
			elseif index and index.value.set then
				object = { kind = "index", file = to.file, node = to.target_node.object, whole = to.target_node }
			end
			if object then
				site, from, to = site == to and object or site, from == to and object or from, object
			end
		end
		if kind == "unhandled" then
			-- It can arrive from an assignment further down.
			site, from = to, to
		end
		-- What demands something says it. If the value only arrives here at a demand from elsewhere, or is only a part of
		-- what this place is about, that is the place. But no file has an error because of another one that uses it.
		is_inner = is_inner or site.kind == "set"
		local is_here = kind == "closed" or DEMANDS[site.kind] and not (is_inner and DEMANDS[to.kind] and to.node ~= site.node
			and to.file == site.file)
		local at = (is_here or kind == "incomplete" or kind == "early" or kind == "returned") and site or DEMANDS[to.kind] and to.file == site.file and to
			or DEMANDS[from.kind] and from.file == site.file and from or site
		if kind == "untyped" and lhs.file == site.file and not (is_inner and whole_of(at, to, rhs) and is_place(at.node)) then
			-- Its type is missing where it is made.
			kind, to, at = "made", DEMANDS[at.kind] and at or to, { kind = "literal", file = lhs.file, node = lhs.node }
		end
		local name = text_of(at.node, at.file)
		-- What is wrong in a table that is written out is the value of a field, if it has one.
		local wrong
		local items = (inside or kind == "extra") and at.node.type == "Table" and at.node.items or {}
		for _, item in ipairs(items) do
			if item.key and item.key.value == (inside and inside.key or key) and not (inside and inside.is_absent) then
				wrong = kind == "extra" and item or item.value
			end
		end
		local message, help
		if kind == "incomplete" then
			message, help = messages.incomplete(lhs.label, key, at.is_captured, to == from)
		else
			message, help = message_of(at, inside, kind, lhs, rhs, key, is_inner, wrong, from, to, name)
		end
		local has_none = help == false
		help = help or not has_none and (kind == "kind" and key == "same" and messages.same_parameters(rhs.name)
			or kind == "kind" and rhs.kind == "param" and lhs.kind ~= "param" and messages.only_known(rhs.name)
			or kind == "kind" and declaration_of(lhs, needed_of(rhs), at.file, (wrong or not inside) and is_place(wrong or at.node)
			and (wrong and text_of(wrong, at.file) or not wrong and name))) or nil
		if lhs.kind == "nil" and kind == "kind" and not at.is_missing and not (inside and inside.is_absent)
			and not at.extended and not part_of_function(at, is_inner, from, to, lhs, rhs) then
			local value = wrong or at.node
			local field = from.kind == "changed" and (from.path.key or from.path.root.name)
			local what = value.type ~= "Nil" and value.type ~= "Table" and (wrong and text_of(wrong, at.file) or name)
			if from.kind ~= "missing" and from.kind ~= "literal" and what then
				help = messages.test_first(what, is_place(value), field and (type(field) == "string" and field:match("^[%a_][%w_]*$")
					or "value"))
			end
		end
		local is_target = kind == "read-only" or kind == "readonly" or kind == "tag" or kind == "no field" or kind == "metamethod"
		local node = is_target and at.target_node or (is_target or kind == "early" or kind == "unset") and at.whole
			or wrong or at.node
		local places = {}
		-- Another place, if it isn't part of this one.
		local function show_too(other, text)
			local other_node, around = other.node, wrong and at.node or node
			local is_within = other_node and other.file == at.file and other_node.from >= around.from
				and other_node.to <= around.to
			if other_node and not is_within and not (other.kind == "changed" and other_node.type == "Function") then
				places[#places + 1] = { file = other.file, from = other_node.from, to = other_node.to, text = text }
			end
		end
		local of = kind == "closed" and owner_of(rhs)
		if of then
			local fields = of.table and of.key ~= nil and of.table.fields
			local set_at = of.set_at or fields and fields[of.key] and fields[of.key].set_at
			show_too({ file = rhs.file, node = of.node or set_at and (set_at.target_node or set_at.node) or of.table.node },
				label.no_type)
		elseif kind == "count" or kind == "counts" then
			for index, func in ipairs({ lhs, kind == "counts" and rhs or nil }) do
				if func.site then
					show_too(func.site, label.gives(index == 1 and key.given or key.wanted))
				end
			end
		elseif kind == "early" then
			show_too({ file = at.file, node = to }, label.defined)
		elseif kind == "incomplete" then
			show_too({ file = to.file, node = to.target_node or to.node }, label.assigned)
		elseif kind == "no field" and not at.whole and not at.target_node then
			local use = to == at and from or to
			show_too({ file = use.file, node = use.target_node or use.whole or use.node }, label.used)
		elseif kind == "kind" and lhs.kind == "nil" then
			show_too(from, from.kind == "missing" and label.gives_nothing or from.kind == "changed"
				and (IS_LOOP[from.node.type] and label.loop or from.by_library and label.library or label.changed) or label.is_nil)
		elseif kind == "kind" or kind == "untyped" or kind == "made" then
			if from.kind == "capture" then
				show_too(from, label.captured)
			elseif from.kind == "value" or from.kind == "literal" then
				show_too(from, label.is_type(show(lhs)))
			end
			-- A type that is written says it by itself.
			if to.kind ~= "is" and to.kind ~= "function" and rhs and at.kind ~= "field" and at.kind ~= "call" then
				show_too(to, label.used_as(show(rhs)))
			end
		end
		local is_field = kind == "no field" or kind == "unset" or kind == "incomplete"
		local origin = lhs.kind == "nil" and (from.entry or from.since or from.node)
			or is_field and (name_of(lhs) or tostring(lhs)) .. " " .. tostring(key)
			or kind == "early" and to
			or kind == "closed" and (of and (of.key == nil and of.table or of) or rhs)
			or kind == "kind" and is_undeclared(lhs, rhs) and (lhs.site and lhs.site.node or lhs)
			or kind == "made" and (lhs.returned_by and lhs.file .. " " .. lhs.returned_by or at.node) or nil
		return { file = at.file, from = node.from, to = node.to, message = message, help = help, places = places,
			origin = origin }
	end
end

-- The errors as text, each with its help on a line of its own below the source.
local function show_all(problems, sources)
	local texts = {}
	for index, problem in ipairs(problems) do
		texts[index] = source_file.show(problem, sources) .. (problem.help and "\n  help: " .. problem.help or "")
	end
	return table.concat(texts, "\n\n")
end

return { errors = errors, show = show, show_returns = show_returns, similar = similar, show_all = show_all }
