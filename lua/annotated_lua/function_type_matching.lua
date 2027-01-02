-- Which functions fit types that somebody asks for, compared as they are written in annotations: for code_lookup_commands.lua.
--
-- create_function_type_matcher({ parse_lua_source }) -> matcher. parse_lua_source: `parse` of syntax.lua
-- matcher.parse_type_text(text) -> the tree of a type as an annotation writes it, or nil if it isn't one
-- matcher.score_function_type_match(wanted_parameter_types, wanted_result_types, declaration) -> a score, higher for a closer match, or nil.
--   wanted_...: lists of trees of parse_type_text. declaration: of source_declarations.lua. Each wanted parameter type has to be the type of
--   another parameter, in any order; each wanted result type that of another result. A single capital letter stands for any type, the same one
--   wherever it is repeated. A module in front of a name doesn't count. `Optional(T)` also fits `T`, with a lower score
local function create_function_type_matcher(dependencies)
	local parse_lua_source = dependencies.parse_lua_source

	local function parse_type_text(text)
		local chunk = parse_lua_source("return " .. text)
		return chunk and chunk.body[1] and chunk.body[1].values[1]
	end

	-- The name without a module in front of it
	local function type_name(node)
		if node.type == "Name" then return node.name end
		if node.type == "Index" and node.key.type == "String" then return node.key.value end
		return nil
	end
	local function optional_content(node)
		if node.type == "Call" and type_name(node.callee) == "Optional" and #node.args == 1 then return node.args[1] end
		return nil
	end

	-- -> what the match costs, or nil. types_bound_to_letters[letter]: the type that it stood for
	local function compare_type_trees(wanted, written, types_bound_to_letters)
		local letter = wanted.type == "Name" and wanted.name:find("^%u%d?$") and wanted.name
		if letter then
			if not types_bound_to_letters[letter] then
				types_bound_to_letters[letter] = written
				return 1
			end
			return compare_type_trees(types_bound_to_letters[letter], written, {})
		end
		local wanted_name, written_name = type_name(wanted), type_name(written)
		if wanted_name and wanted_name == written_name then return 0 end
		local written_content, wanted_content = optional_content(written), optional_content(wanted)
		if written_content and not wanted_content then
			local cost = compare_type_trees(wanted, written_content, types_bound_to_letters)
			return cost and cost + 1
		elseif wanted_content and not written_content then
			local cost = compare_type_trees(wanted_content, written, types_bound_to_letters)
			return cost and cost + 1
		end
		if wanted.type ~= written.type or wanted_name or written_name then return nil end
		local total = 0
		for _, field in ipairs({ "callee", "args", "items", "key", "value" }) do
			local first, second = wanted[field], written[field]
			if type(first) == "table" and type(second) == "table" then
				local firsts, seconds = first.type and { first } or first, second.type and { second } or second
				if #firsts ~= #seconds then return nil end
				for index, one in ipairs(firsts) do
					local cost = compare_type_trees(one, seconds[index], types_bound_to_letters)
					if not cost then return nil end
					total = total + cost
				end
			elseif first ~= second then
				return nil
			end
		end
		return total
	end

	-- Gives each wanted type another one of the written ones, trying all ways. -> the lowest cost, or nil
	local function match_wanted_to_written_types(wanted, written, used, index, types_bound_to_letters)
		if index > #wanted then return 0 end
		local best = nil
		for position, one in ipairs(written) do
			if not used[position] then
				local letters_of_this_attempt = {}
				for letter, value in pairs(types_bound_to_letters) do letters_of_this_attempt[letter] = value end
				local cost = compare_type_trees(wanted[index], one, letters_of_this_attempt)
				if cost then
					used[position] = true
					local rest = match_wanted_to_written_types(wanted, written, used, index + 1, letters_of_this_attempt)
					used[position] = false
					if rest and (not best or cost + rest < best) then best = cost + rest end
				end
			end
		end
		return best
	end

	local function score_function_type_match(wanted_parameters, wanted_results, declaration)
		local parameters, results = {}, {}
		for _, parameter in ipairs(declaration.parameter_list) do
			parameters[#parameters + 1] = parameter.parameter_type_text ~= "" and parse_type_text(parameter.parameter_type_text) or nil
		end
		for _, text in ipairs(declaration.result_type_texts) do results[#results + 1] = parse_type_text(text) end
		-- A function type that is written out for the whole function, or for a member of an interface.
		local whole = declaration.declared_type_text ~= "" and parse_type_text(declaration.declared_type_text)
		if whole and optional_content(whole) then whole = optional_content(whole) end
		if whole and whole.type == "Call" and (type_name(whole.callee) == "Function" or type_name(whole.callee) == "Method") then
			local function items(table_node)
				local list = {}
				for _, item in ipairs(table_node and table_node.items or {}) do list[#list + 1] = item.value end
				return list
			end
			parameters, results = items(whole.args[1]), items(whole.args[2])
		elseif declaration.declaration_kind ~= "function" and declaration.declaration_kind ~= "interface member" then
			return nil
		end
		local types_bound_to_letters = {}
		local parameter_cost = match_wanted_to_written_types(wanted_parameters, parameters, {}, 1, types_bound_to_letters)
		local result_cost = parameter_cost and match_wanted_to_written_types(wanted_results, results, {}, 1, types_bound_to_letters)
		if not result_cost then return nil end
		local extra = #parameters - #wanted_parameters + math.max(0, #results - #wanted_results)
		return 1000 - 10 * (parameter_cost + result_cost) - extra
	end

	return { parse_type_text = parse_type_text, score_function_type_match = score_function_type_match }
end

return create_function_type_matcher
