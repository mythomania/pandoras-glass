-- Facts about a symbol of named_symbols.lua for naming rules: its type, its initial value and its uses.
--
-- symbol_facts(file) -> facts_of. facts_of(symbol) -> {
--   symbol_name, symbol_role: as in named_symbols.lua. symbol_type_text?: the type as in an annotation
--   value_kind?: "function", "string", "number", "boolean", "list", "map", "set" or "named" (a declared type, class or union); nil: another type, or unknown
--   can_be_nil. declared_type_name?: without type arguments. is_declared_union: whether that type is a union
--   item_type_name?, item_kind?: declared_type_name and value_kind of the items of a list
--   function_parameter_types?, function_result_types?: of a function, each as in an annotation
--   initial_name?: of a local, the last name in its initial value: `length` for `track.length`, `read` for `file.read(...)`. For the value variable of ipairs or pairs, the name of the table
--   is_copy: whether the initial value is only that name or field, not a call
--   result_position?: for `local a, b = f()`, which result of the call it gets, from 1
--   is_loop_key, is_loop_value: whether it's the first or second variable of a loop over ipairs or pairs
--   names_in_file: { [name] = true }: of all symbols declared in the file
--   symbol_uses: { list_index?, string_position?, buffer_offset?, concatenated?, is_called_as_statement?, called_for_result? }: true for each kind of use that occurs
--     is_called_as_statement: called as a statement or in `return`. called_for_result: called, and the result is used otherwise
-- }
local children = require("annotated_lua.syntax").children
local describe = require("annotated_lua.describing")

local STRING_POSITION_ARGUMENTS = { sub = { 1, 2 }, byte = { 1, 2 }, find = { 2 }, match = { 2 }, gmatch = { 2 } }
local PRIMITIVE_KINDS = { String = "string", Number = "number", Boolean = "boolean" }

-- The type without nil, and whether it can be nil. Returns nil for a union of several types without a name.
local function without_nil(value_type)
	local is_optional, depth = false, 0
	while value_type and depth < 20 do
		depth = depth + 1
		local kind = value_type.kind
		if kind == "poly" then
			value_type = value_type.body
		elseif kind == "union" and value_type.name and value_type.name ~= "Optional" then
			return value_type, is_optional
		elseif kind == "union" then
			local candidates = {}
			for _, member in ipairs(value_type.base and { value_type.base } or value_type.members) do
				if member.kind == "nil" then is_optional = true else candidates[#candidates + 1] = member end
			end
			is_optional = is_optional or value_type.base ~= nil
			if #candidates ~= 1 then return nil, is_optional end
			value_type = candidates[1]
		elseif kind == "var" then
			local candidates = {}
			for _, bound in ipairs(#value_type.lower > 0 and value_type.lower or value_type.upper) do
				if bound.kind == "nil" then is_optional = true else candidates[#candidates + 1] = bound end
			end
			if #candidates ~= 1 then return nil, is_optional end
			value_type = candidates[1]
		elseif kind == "table" and value_type.bound then
			value_type = value_type.bound
		else
			return value_type, is_optional
		end
	end
	return nil, is_optional
end

local function declared_name(value_type)
	if value_type and (value_type.declared or value_type.class or value_type.kind == "union") and value_type.name and value_type.name ~= "record" then return (value_type.name:match("^[%w_]+")) end
	return nil
end

-- The last name in an expression, and whether the expression is that name or field itself.
local function last_name(node)
	local is_copy = true
	while node do
		if node.type == "Name" then return node.name, is_copy
		elseif node.type == "Index" and node.key.type == "String" then return node.key.value, is_copy
		elseif node.type == "Index" then node, is_copy = node.object, false
		elseif node.type == "Call" then node, is_copy = node.callee, false
		elseif node.type == "MethodCall" then return node.method.value, false
		elseif node.type == "Chain" or node.type == "Paren" then node = node.expr
		elseif node.type == "Binary" and node.op == "and" then node = node.right
		else return nil, false end
	end
	return nil, false
end

return function(file)
	local parents, origins, names_in_file = {}, {}, {}
	for _, symbol in ipairs(file.symbols) do
		if symbol.from then names_in_file[symbol.name] = true end
	end
	local function visit(node)
		for _, field in ipairs(children[node.type]) do
			local child = node[field]
			for _, element in ipairs(child and (child.type and { child } or child) or {}) do
				parents[element] = node
				visit(element)
			end
		end
		if node.type == "Local" then
			for index, id in ipairs(node.names) do
				local value = node.values[index]
				local call = node.values[#node.values]
				if value and (index < #node.values or value.type ~= "Call" and value.type ~= "MethodCall") then
					origins[id] = { value = value }
				elseif call and (call.type == "Call" or call.type == "MethodCall" or call.type == "Chain") then
					origins[id] = { value = index == #node.values and call or nil, result_position = index - #node.values + 1 }
				end
			end
		elseif node.type == "GenericFor" and #node.values == 1 and node.values[1].type == "Call" then
			local call = node.values[1]
			local callee = call.callee.type == "Name" and call.callee.name
			if callee == "ipairs" or callee == "pairs" then
				if node.vars[1] then origins[node.vars[1]] = { is_loop_key = true } end
				if node.vars[2] then origins[node.vars[2]] = { value = call.args[1], is_loop_value = true } end
			end
		end
	end
	visit(file.chunk)

	local function uses_of(symbol)
		local uses = {}
		for _, occurrence in ipairs(symbol.occurrences) do
			local node, parent = occurrence.node, parents[occurrence.node]
			-- `position + 1` is still a position.
			while parent and (parent.type == "Paren" or parent.type == "Binary" and (parent.op == "+" or parent.op == "-")) do node, parent = parent, parents[parent] end
			if occurrence.in_annotation or not parent then continue end
			if parent.type == "Index" and parent.key == node then
				uses.list_index = true
			elseif parent.type == "Call" and parent.callee == node then
				local above = parents[parent]
				if above and (above.type == "CallStatement" or above.type == "Return") then uses.is_called_as_statement = true else uses.called_for_result = true end
			elseif parent.type == "MethodCall" then
				for index, argument in ipairs(parent.args) do
					if argument == node then
						for _, position in ipairs(STRING_POSITION_ARGUMENTS[parent.method.value] or {}) do uses.string_position = uses.string_position or position == index end
						uses.buffer_offset = uses.buffer_offset or (parent.method.value == "get" or parent.method.value == "set" or parent.method.value == "part") and index == 1 or nil
					end
				end
			elseif parent.type == "Call" and parent.args[1] == node and last_name(parent.callee) == "concat" then
				uses.concatenated = true
			end
		end
		return uses
	end

	return function(symbol)
		local base, is_optional = without_nil(symbol.value_type)
		local facts = { symbol_name = symbol.name, symbol_role = symbol.role, symbol_type_text = symbol.type, can_be_nil = is_optional or false, symbol_uses = uses_of(symbol), names_in_file = names_in_file, is_declared_union = base ~= nil and base.kind == "union", is_copy = false, is_loop_key = false, is_loop_value = false }
		if base then
			local kind = base.kind
			facts.declared_type_name = declared_name(base)
			if kind == "literal" then
				facts.value_kind = PRIMITIVE_KINDS[base.base.name]
			elseif kind == "prim" and not base.declared then
				facts.value_kind = PRIMITIVE_KINDS[base.name]
			elseif kind == "function" then
				facts.value_kind = "function"
				facts.function_parameter_types, facts.function_result_types = {}, {}
				for index, parameter in ipairs(base.params) do facts.function_parameter_types[index] = describe(parameter) end
				for index, result in ipairs(base.results) do facts.function_result_types[index] = describe(result) end
			elseif facts.declared_type_name then
				facts.value_kind = "named"
			elseif kind == "table" and base.index and not next(base.fields) then
				facts.value_kind = base.shape == "set" and "set" or base.shape == "list" and "list" or "map"
				local item = without_nil(base.index.value.get or base.index.value.set)
				facts.item_type_name = facts.value_kind == "list" and declared_name(item) or nil
				facts.item_kind = item and item.kind == "prim" and PRIMITIVE_KINDS[item.name] or nil
			end
		end
		local origin = symbol.declaring and origins[symbol.declaring.node]
		if origin then
			facts.result_position, facts.is_loop_key, facts.is_loop_value = origin.result_position, origin.is_loop_key or false, origin.is_loop_value or false
			facts.initial_name, facts.is_copy = last_name(origin.value)
		end
		return facts
	end
end
