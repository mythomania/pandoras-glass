-- Renames symbols of named_symbols.lua in a file. Refuses renames that would change the program or shadow another name.
--
-- renaming(outside, provided) -> { edits_of }. outside: of starting.lua. provided: the globals of Lua by name, which must not be shadowed
--   edits_of(file, new_names) -> { source, count, refusals }. file: of named_symbols.lua. new_names: { [symbol key] = new name }, for symbols of all files
--     source: the new source text, the same as before if nothing was renamed. count: of occurrences renamed
--     refusals: a list of { key, name, new_name, from, reason, is_field, other_key? }. other_key: the field that is in the way because it gets another name or none. A refused local keeps its name, and the others are renamed
--       A refused field or type has to keep its name in all files, so the caller removes its key and starts again
--   A local is refused if its scope overlaps with that of another local with the new name, unless both had the same name before.
--   Every result is verified: name resolution must be unchanged, and the bytecode must be identical except for renamed fields, or, for these, the syntax tree (form/same_tree.lua says why).
local children = require("annotated_lua.syntax").children
local new_names_checker = require("annotated_lua.names")
local repository = require("pdog.conventions")
local same_of = require("annotated_lua.form.same")
local same_tree = require("annotated_lua.form.same_tree")
local syntax = require("annotated_lua.syntax")

local KEYWORDS = {}
for word in ("and break continue const do else elseif end false for function goto if in local nil not or repeat return then true until while"):gmatch("%a+") do KEYWORDS[word] = true end

-- scopes[Id] = the last byte of the declaration's scope. The scope is assumed to start at the declaration itself, earlier than in Lua, so that `local x = x` counts as shadowing.
local function read_scopes(chunk)
	local scopes = {}
	local function visit(node, scope_end)
		local node_type = node.type
		if node_type == "Id" then scopes[node] = scope_end end
		local is_scope = node_type == "Function" or node_type == "NumericFor" or node_type == "GenericFor" or node_type == "Do" or node_type == "While" or node_type == "Repeat"
			or node_type == "Clause" or node_type == "If"
		local inner_end = is_scope and node.to or scope_end
		for _, field in ipairs(children[node_type]) do
			local child = node[field]
			if child and child.type then
				visit(child, inner_end)
			else
				for _, element in ipairs(child or {}) do visit(element, inner_end) end
			end
		end
	end
	visit(chunk, chunk.to)
	return scopes
end

local function apply_edits(source, edits)
	table.sort(edits, function(a, b) return a.from < b.from end)
	local parts, position = {}, 1
	for _, edit in ipairs(edits) do
		if edit.from >= position then
			parts[#parts + 1], parts[#parts + 2] = source:sub(position, edit.from - 1), edit.new_name
			position = edit.to + 1
		end
	end
	parts[#parts + 1] = source:sub(position)
	return table.concat(parts)
end

return function(outside, provided)
	local compare = same_of(outside.compile).compare

	-- The declaration of each name in a source, as its index among all names, so that the results are equal for two sources that differ only in names.
	local function resolved(path, chunk)
		local names = new_names_checker(repository, outside.names, { path })(path, chunk)
		local ordinals, list = {}, {}
		local function visit(node)
			if node.type == "Id" or node.type == "Name" then
				list[#list + 1] = node
				ordinals[node] = #list
			end
			for _, field in ipairs(children[node.type]) do
				local child = node[field]
				if child and child.type then
					visit(child)
				else
					for _, element in ipairs(child or {}) do visit(element) end
				end
			end
		end
		visit(chunk)
		local result = {}
		for index, node in ipairs(list) do
			local declaration = names.declarations[node]
			result[index] = type(declaration) == "table" and (ordinals[declaration] or "self of " .. (ordinals[declaration.target] or ordinals[declaration.target.object] or "?")) or declaration or node.type == "Name" and node.name or "declared"
		end
		return result
	end
	local function is_same_program(path, before, after, renamed_fields)
		local chunk_before, chunk_after = syntax.parse(before), syntax.parse(after)
		if not chunk_after then return false, "the new source can't be parsed" end
		local first, second = resolved(path, chunk_before), resolved(path, chunk_after)
		for index = 1, math.max(#first, #second) do
			if first[index] ~= second[index] then return false, "a name would resolve to another declaration" end
		end
		local verdict, detail = compare(before, after, renamed_fields)
		if verdict == "identical" or renamed_fields and (verdict == "renamed" or verdict == "different" and same_tree(chunk_before, chunk_after, renamed_fields)) then return true, nil end
		return false, detail or "the bytecode differs"
	end

	local function edits_of(file, new_names)
		local refusals, edits_by_symbol = {}, {}
		local scopes, taken = read_scopes(file.chunk), {}
		local function refuse(symbol, new_name, from, reason, is_field)
			refusals[#refusals + 1] = { key = symbol.key, name = symbol.name, new_name = new_name, from = from, reason = reason, is_field = is_field }
		end
		-- taken[name]: the declarations that have this name now or after the renaming
		local declarations = {}
		for _, symbol in ipairs(file.symbols) do
			local id = symbol.declaring and symbol.declaring.node
			if id and id.type == "Id" then declarations[#declarations + 1] = { symbol = symbol, from = id.from, to = scopes[id] or file.chunk.to, new_name = new_names[symbol.key] } end
		end
		local global_uses = {}
		for _, occurrence in ipairs(file.naming.list()) do
			if occurrence.kind == "global" then global_uses[occurrence.name] = true end
		end
		for _, declaration in ipairs(declarations) do
			local name = declaration.symbol.name
			taken[name] = taken[name] or {}
			table.insert(taken[name], declaration)
		end
		local is_renamed = false
		for _, declaration in ipairs(declarations) do
			local symbol, new_name = declaration.symbol, declaration.new_name
			if new_name and new_name ~= symbol.name then
				local reason = not new_name:find("^[%a_][%w_]*$") and "it isn't an identifier" or KEYWORDS[new_name] and "it's a keyword"
					or (provided[new_name] or global_uses[new_name]) and "it would shadow the global '" .. new_name .. "'" or nil
				for _, other in ipairs(taken[new_name] or {}) do
					local is_overlapping = other.from <= declaration.to and declaration.from <= other.to
					if not reason and is_overlapping and other ~= declaration and other.symbol.name ~= symbol.name then
						reason = "'" .. new_name .. "' is another name in the same scope"
					end
				end
				if reason then
					refuse(symbol, new_name, declaration.from, reason, false)
					declaration.new_name = nil
				else
					taken[new_name] = taken[new_name] or {}
					table.insert(taken[new_name], declaration)
					edits_by_symbol[#edits_by_symbol + 1], is_renamed = { symbol = symbol, new_name = new_name, occurrences = symbol.occurrences, is_field = false }, true
				end
			end
		end
		for _, symbol in ipairs(file.symbols) do
			local new_name = new_names[symbol.key]
			if new_name and new_name ~= symbol.name and (symbol.role == "field" or symbol.role == "type") then
				if file.is_fixed and not file.is_derived then
					refuse(symbol, new_name, symbol.occurrences[1].from, "it's used in a third-party file or one whose names others chose", true)
				else
					edits_by_symbol[#edits_by_symbol + 1], is_renamed = { symbol = symbol, new_name = new_name, occurrences = symbol.occurrences, is_field = true }, true
				end
			end
		end
		-- An occurrence can refer to several fields (a union of types), which then all need the same new name.
		for _, occurrence in ipairs(file.unresolved) do
			local wanted, is_mixed = nil, false
			for index, key in ipairs(occurrence.keys) do
				is_mixed = is_mixed or index > 1 and new_names[key] ~= wanted
				wanted = index == 1 and new_names[key] or wanted
			end
			if is_mixed then
				for _, key in ipairs(occurrence.keys) do
					local new_name = new_names[key]
					if new_name then
						refuse({ key = key, name = occurrence.name }, new_name, occurrence.from, "a use of it can also refer to a field that isn't renamed", true)
						for _, other_key in ipairs(occurrence.keys) do
							if new_names[other_key] ~= new_name then refusals[#refusals].other_key = other_key break end
						end
					end
				end
			elseif wanted then
				edits_by_symbol[#edits_by_symbol + 1], is_renamed = { symbol = { key = occurrence.keys[1], name = occurrence.name }, new_name = wanted, occurrences = { occurrence }, is_field = true }, true
			end
		end
		if not is_renamed then return { source = file.source, count = 0, refusals = refusals } end

		-- Locals first: their bytecode must be identical. Then fields, in rounds with only one new name for each old name, as `compare` requires.
		local function edits_for(is_wanted)
			local edits = {}
			for _, group in ipairs(edits_by_symbol) do
				for _, occurrence in ipairs(is_wanted(group) and group.occurrences or {}) do
					edits[#edits + 1] = { from = occurrence.from, to = occurrence.to, new_name = group.new_name }
				end
			end
			return edits
		end
		local round_count, rounds_by_name = 0, {}
		for _, group in ipairs(edits_by_symbol) do
			if group.is_field then
				local rounds = rounds_by_name[group.symbol.name] or {}
				rounds_by_name[group.symbol.name] = rounds
				if not rounds[group.new_name] then
					rounds.count = (rounds.count or 0) + 1
					rounds[group.new_name] = rounds.count
					round_count = math.max(round_count, rounds.count)
				end
				group.round = rounds[group.new_name]
			else
				group.round = 0
			end
		end
		local before = file.source
		for round = 0, round_count do
			local after = apply_edits(file.source, edits_for(function(group) return group.round <= round end))
			local renamed_fields = {}
			for _, group in ipairs(edits_by_symbol) do
				if group.is_field and group.round == round then renamed_fields[group.symbol.name] = group.new_name end
			end
			local is_same, detail = is_same_program(file.path, before, after, round > 0 and renamed_fields or nil)
			if not is_same then
				for _, group in ipairs(edits_by_symbol) do
					if group.round == round then refuse(group.symbol, group.new_name, group.occurrences[1].from, detail, group.is_field) end
				end
				return { source = file.source, count = 0, refusals = refusals }
			end
			before = after
		end
		return { source = before, count = #edits_for(function() return true end), refusals = refusals }
	end

	return { edits_of = edits_of }
end
