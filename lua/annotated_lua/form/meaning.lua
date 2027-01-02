-- What the nodes of a file mean: what a name refers to and what type an expression has. For the conditions of changes.lua.
--
-- meaning(world) -> M. world:
--   read(path) -> the source of a file. resolve(path, name) -> the file that `require(name)` finds there, or nil
--   is_typed(path) -> whether the types of a file are checked. find_names(path, chunk) -> the result of names.lua. globals: { [name] = true }: what the language provides
--   check() -> the checker that the facts of the current file came from. above: { ["path:Name"] = "path:Name"[] }: what all files say about which type extends which
--   extensions_id: a text that stands for all of that
-- M.open(file): the file that all questions are about from now on:
--   { path, source, chunk, facts, is_typed, answers, has_new_answers }. facts: of facts.lua for this chunk, false if there are none, or nil if nobody has looked
--   answers: { [question] = { answers, reason } }: what needed facts, of an earlier time when the file and all that its types depend on was the same
-- M.NEEDS_FACTS: what a question throws that needs facts while file.facts is nil
-- M.symbol(path, names) -> symbol: what a module returns (names = {}), one of its fields or types (`{ "Gap" }`), or a field of such a type (`{ "Gap", "size" }`)
--   symbol = { key, path, names }. Indexed with any other name it gives the symbol of that field
-- M.global(names) -> the same for what the language provides, such as { "table", "concat" }
-- M.is_known(symbol) -> whether its file has that name at all
-- M.stands_for(node, symbol) -> whether an expression or a name refers to the symbol, as an answer of conditions.ask
-- M.names_of(symbol) -> { [name] = true }: what it is called in this file, with the locals that are declared as it
-- M.module_name(path, node) -> the local that stands for a required file where `node` is, or nil
-- M.find_local_modules() -> { [Id] = path }: the locals of this file that stand for a required file
-- M.call_gives_one(node) -> whether a call has exactly one result, as an answer of conditions.ask
-- M.fields_of_type(node, type) -> the fields that a value has whose type is this one, each as "name|path:Type.name " with what declares it, as an answer of conditions.ask. type: as a condition has it
-- M.may_be_function(node) -> whether the value of an expression can be a function, as an answer of conditions.ask
-- M.has_field(path, type_name, name) -> whether the declaration of this type names this field, also if that can't be told
-- M.promised_by(key) -> the declared type that says what the field with this key is, as "path Type.field", or "" if only its value says it; as an answer of conditions.ask
-- M.facts: what a condition can call:
--   refers_to($x, results.Gap.size, ...): whether $x refers to one of these. For a field, what declares it counts, wherever it is used
--   uses($x, results.Gap.size, ...): whether something in $x or $$x refers to one of these
--   is($x, String), is($x, results.Gap), is($x, Optional(List(results.Gap))): whether all that $x can be there is of the type
--   wants($x, results.Side): whether $x is of that type and its place wants exactly that, nil aside: an argument, a field, a result, what it is compared with
--   declared($x): where the field or type that $x names is declared: { path, type_name, name, text }. text: the type that is declared for a field
--   type_text($x): its type as an annotation writes it
--   role($x): "local", "field", "type", "global", "file" (the text in `require("...")`), or nil. in_annotation($x). path(): of the file
--   local_declaration_line($x): the line on which the local variable that $x names is declared, or nil
local conditions = require("annotated_lua.form.conditions")
local describe = require("annotated_lua.describing")
local new_annotations = require("annotated_lua.annotations")
local new_naming = require("annotated_lua.naming")
local patterns = require("annotated_lua.form.patterns")
local source_file = require("annotated_lua.source_file")
local syntax = require("annotated_lua.syntax")
local children = syntax.children
local ask = conditions.ask
local parent_of = conditions.parent_of

local YES, NO, OPEN = { true }, { false }, { true, false }
-- What is asked in an argument of these counts as read
local TYPE_WORDS = { "Optional", "List", "Map", "Set", "OneOf", "Method", "Rest", "Mutable", "Boolean", "Top" }

return function(world)
	local M = { NEEDS_FACTS = {} }
	local file

	local symbol_type = {}
	local function new_symbol(key, path, names, global)
		return setmetatable({ key = key, path = path, names = names, global = global }, symbol_type)
	end
	function M.symbol(path, names)
		return new_symbol(path .. ":" .. table.concat(names, "."), path, names, nil)
	end
	function M.global(names)
		return new_symbol("global:" .. table.concat(names, "."), nil, names, true)
	end
	local function field_of(symbol, name)
		local names = { unpack(symbol.names) }
		names[#names + 1] = name
		return symbol.global and M.global(names) or M.symbol(symbol.path, names)
	end
	symbol_type.__index = function(symbol, name)
		return type(name) == "string" and name ~= "global" and name ~= "path" and name ~= "type" and field_of(symbol, name) or nil
	end
	local function is_symbol(value)
		return getmetatable(value) == symbol_type
	end
	M.is_symbol = is_symbol

	-- What others can name in a file: { by_from = { [byte] = { name, text, type_name, key } }, returned: the Id of the local that it returns }
	local parts_by_path = {}
	local function read_parts(path, chunk, names, source)
		local naming = new_naming(path, chunk, names, { parts_of = function() end })
		local by_from = {}
		for from, part in pairs(naming.parts.by_from) do
			local key = part.key:gsub("^[.:]", "")
			local type_name, name = key:match("^(.*)%.([^.]*)$")
			local whole = part.whole_from and source:sub(part.whole_from, part.whole_to)
			by_from[from] = { key = key, name = name or key, type_name = type_name or "", text = whole and whole:gsub("^[^=]-=%s*", "") or "" }
		end
		-- The nodes would keep the whole tree.
		for _, record in pairs(naming.parts.records) do record.node = nil end
		return { parts = naming.parts, by_from = by_from }
	end
	local function parts_of(path)
		if parts_by_path[path] == nil then
			local source = world.read(path)
			local chunk = source and syntax.parse(source)
			parts_by_path[path] = chunk and read_parts(path, chunk, (world.find_names(path, chunk)), source) or false
		end
		return parts_by_path[path] or nil
	end

	function M.is_known(symbol)
		local source = world.read(symbol.path)
		for _, name in ipairs(symbol.names) do
			if not source:find("%f[%w_]" .. name:gsub("%W", "%%%0") .. "%f[^%w_]") then return false end
		end
		return true
	end

	-- What a file has besides what it's opened with is made when it's first asked for, as most files need little of it:
	--   names: of names.lua. own: of read_parts. naming: of naming.lua, and by_node[node] = occurrence of it
	--   values[Id]: what a local is declared as, if nothing else is ever assigned to it. modules[Id]: the file that it stands for. returned: the Id of the local that the file returns, or false
	local makers = {}
	function makers.names()
		local names = world.find_names(file.path, file.chunk)
		return file.facts and { declarations = file.facts.declarations, requires = names.requires } or names
	end
	function makers.own()
		return read_parts(file.path, file.chunk, file.names, file.source)
	end
	function makers.naming()
		local check = file.facts and world.check()
		return new_naming(file.path, file.chunk, file.names, { facts = file.facts or nil, file_of = check and check.file_of or function() end,
			parts_of = function(path)
				local found = parts_of(path)
				return found and found.parts
			end })
	end
	function makers.by_node()
		local by_node = {}
		for _, one in ipairs(file.naming.list()) do by_node[one.node] = one end
		return by_node
	end
	local function read_locals(wanted)
		local is_required, assigned = {}, {}
		for _, one in ipairs(file.names.requires) do is_required[one.call] = one.file end
		file.values, file.modules, file.returned = {}, {}, false
		local function assign(target)
			if target.type == "Name" then assigned[file.names.declarations[target] or ""] = true end
		end
		patterns.walk(file.chunk, function(node)
			if node.type == "Local" then
				for index, id in ipairs(node.names) do
					local value = node.values[index]
					if value and is_required[value] then file.modules[id] = is_required[value]
					elseif value and (value.type == "Name" or value.type == "Index") then file.values[id] = value end
				end
			elseif node.type == "Assign" then
				for _, target in ipairs(node.targets) do assign(target) end
			elseif node.type == "CompoundAssign" or node.type == "FunctionDecl" then
				assign(node.target)
			end
		end)
		for id in pairs(assigned) do file.values[id], file.modules[id] = nil, nil end
		local last = file.chunk.body[#file.chunk.body]
		if last and last.type == "Return" and #last.values == 1 and last.values[1].type == "Name" then
			local id = file.names.declarations[last.values[1]]
			if type(id) == "table" and not assigned[id] then file.returned = id end
		end
		return file[wanted]
	end
	for _, name in ipairs({ "values", "modules", "returned" }) do makers[name] = function() return read_locals(name) end end
	local when_asked = { __index = function(own, name)
		local value = makers[name] and makers[name]()
		own[name] = value
		return value
	end }
	function M.open(new_file)
		if new_file == file and rawget(file, "opened_chunk") == file.chunk and rawget(file, "opened_facts") == rawget(file, "facts") then return end
		for name in pairs(makers) do new_file[name] = nil end
		new_file.about, new_file.by_name = nil, nil
		new_file.assigned, new_file.params, new_file.opened_chunk, new_file.opened_facts = nil, nil, new_file.chunk, rawget(new_file, "facts")
		file = setmetatable(new_file, when_asked)
		conditions.set_source(file.source, file.chunk)
	end

	-- What a name or a field refers to as far as names alone say it, or nil
	local function named_symbol(node, depth)
		if node.type == "Paren" then return named_symbol(node.expr, depth) end
		if depth > 8 then return nil end
		if node.type == "Name" or node.type == "Id" then
			local id = node.type == "Id" and node or file.names.declarations[node]
			if type(id) == "string" then return M.global({ id }) end
			if not id then return nil end
			if id.type == "Name" then return M.symbol(file.path, { id.name }) end
			if file.modules[id] then return M.symbol(file.modules[id], {}) end
			if id == file.returned then return M.symbol(file.path, {}) end
			return file.values[id] and named_symbol(file.values[id], depth + 1) or nil
		elseif node.type == "Index" and node.key.type == "String" then
			local object = named_symbol(node.object, depth + 1)
			return object and field_of(object, node.key.value) or nil
		end
		return nil
	end

	-- The Name, Id or String that says what a node names, and its text
	local function name_node(node)
		if node.type == "Index" or node.type == "Item" then node = node.key elseif node.type == "MethodCall" then node = node.method end
		if not node then return nil end
		if node.type == "Name" or node.type == "Id" then return node, node.name end
		if node.type == "String" then return node, node.value end
		return nil
	end

	-- find() -> answers, reason: from facts. Kept under the question.
	local function ask_facts(question, node, find)
		local key = node.from .. ":" .. node.to .. ":" .. question
		local known = file.answers[key]
		if not known then
			if file.facts == nil then error(M.NEEDS_FACTS, 0) end
			local answers, reason
			if file.facts then answers, reason = find() else answers, reason = OPEN, "the file has no types" end
			known = { answers, reason or "" }
			file.answers[key], file.has_new_answers = known, true
		end
		return ask(key, known[1], known[2])
	end

	local function start_of(own)
		return own.type == "String" and own.to - own.from - 1 == #own.value and own.from + 1 or own.from
	end

	-- The types that a type stands for where it isn't all known: what arrives in a variable, and the cases of a union without a name
	local function cases_of(whole)
		local list, seen, left = {}, {}, { whole }
		while #left > 0 do
			local one = table.remove(left)
			if not seen[one] then
				seen[one] = true
				if one.kind == "var" then
					if #one.lower == 0 then return nil end
					for _, bound in ipairs(one.lower) do left[#left + 1] = bound end
				elseif one.kind == "union" and (not one.name or one.name == "Optional") then
					for _, member in ipairs(one.members) do left[#left + 1] = member end
				elseif one.kind == "poly" and one.body.kind ~= "function" then
					left[#left + 1] = one.body
				else
					list[#list + 1] = one
				end
			end
		end
		return list
	end

	-- What declares a field: a list of { path, name, type_name, key, text }; why_loose: why it may also be another one. Or nil and why that isn't known
	local function declarations_of(own)
		local occurrence = file.by_node[own]
		local origins = file.naming.origins(occurrence)
		local found = {}
		-- Where only the uses of a value tell its type, it can be of another type that fits them as well.
		local object = occurrence.above.object
		local object_type = object and file.facts and file.facts.type(object)
		local is_known = not object or object_type and cases_of(object_type) ~= nil or occurrence.above.object.type == "Name" and file.modules[file.names.declarations[object]] ~= nil
		for index, origin in ipairs(origins) do
			local parts = origin.path == file.path and file.own or parts_of(origin.path)
			local part = parts and parts.by_from[origin.from]
			found[index] = { path = origin.path, name = occurrence.name, type_name = part and part.type_name or "", text = part and part.text or "", key = part and part.key or occurrence.name,
				-- Without a declared type, a table of a file without types can still be meant as one of a declared type.
				why_loose = not is_known and "the type of what it is a field of isn't known"
					or not (part and part.text ~= "") and not (file.is_typed and world.is_typed(origin.path)) and "a field of a table without a declared type" or nil }
		end
		if found[1] then return found end
		if not object_type then return nil, "the type of what it is a field of isn't known" end
		local text = describe(object_type)
		if text:find("?", 1, true) then return nil, "the type of what it is a field of isn't known" end
		return nil, "a key of " .. (#text < 50 and text or "a value") .. ", which isn't declared as a field"
	end

	local function refers_to(node, symbols)
		if not node then return false end
		if node.type == "Paren" then return refers_to(node.expr, symbols) end
		local own, text = name_node(node)
		if not own then return false end
		-- A key that is asked about by itself means the field that it is the key of.
		local around = own == node and own.type == "String" and parent_of(own) or node
		if own == node and own.type == "String" and not file.by_node[own] then return false end
		local named = (around.type == "Index" or around.type == "Name" or around.type == "Id") and named_symbol(around, 0)
		local is_deep, has_name = false, false
		local part = file.own.by_from[start_of(own)]
		for index = 1, #symbols do
			local symbol = symbols[index]
			if named and named.key == symbol.key then return true end
			if not symbol.global then
				if part and symbol.path == file.path and part.key == table.concat(symbol.names, ".") then return true end
				has_name = has_name or symbol.names[#symbol.names] == text
				is_deep = is_deep or #symbol.names > 1
			end
		end
		local occurrence = file.by_node[own]
		if not has_name or not occurrence or occurrence.kind ~= "field" then return false end
		-- What another module returns under the name, or a field that an annotation declares
		if named and not named.global and not is_deep or occurrence.in_annotation then return false end
		local keys = {}
		for index = 1, #symbols do keys[index] = symbols[index].key end
		return ask_facts("refers_to " .. table.concat(keys, " "), own, function()
			local found, reason = declarations_of(own)
			if not found then return OPEN, reason end
			local yes, other = 0, nil
			for _, one in ipairs(found) do
				local is_it = false
				for index = 1, #symbols do
					is_it = is_it or symbols[index].path == one.path and table.concat(symbols[index].names, ".") == one.key
				end
				if is_it then yes = yes + 1 else other = one end
			end
			if yes == #found then return YES end
			if yes > 0 then return OPEN, "it can also be " .. other.path .. " " .. other.key end
			if other.why_loose then return OPEN, other.why_loose end
			return NO
		end)
	end
	function M.stands_for(node, symbol)
		return refers_to(node, { symbol })
	end

	function M.names_of(symbol)
		local names = { [symbol.names[#symbol.names] or ""] = true }
		for _, list in ipairs({ file.values, file.modules }) do
			for id in pairs(list) do
				local found = named_symbol(id, 0)
				if found and found.key == symbol.key then names[id.name] = true end
			end
		end
		if file.returned and symbol.path == file.path and #symbol.names == 0 then names[file.returned.name] = true end
		return names
	end

	function M.find_local_modules()
		return file.modules
	end

	local function key_of_type(one)
		one = one.view_of or one
		one = one.bound or one
		one = one.constructor or one
		return one.name and one.file and one.file .. ":" .. one.name or nil
	end
	-- Whether one declared type extends another, whichever file says so
	local function extends(lower, upper, seen)
		if lower == upper then return true end
		if not lower or not upper or seen[lower] then return false end
		seen[lower] = true
		for _, parent in ipairs(world.above[lower] or {}) do
			if extends(parent, upper, seen) then return true end
		end
		return false
	end
	-- The declared types that a type is made of
	local function keys_in(whole)
		local keys, seen, left = {}, {}, { whole }
		while left[1] do
			local one = table.remove(left)
			if not seen[one] then
				seen[one] = true
				keys[#keys + 1] = key_of_type(one)
				for _, argument in ipairs(one.args or one.kind == "union" and one.members or {}) do left[#left + 1] = argument end
				world.check().types.each_part(one, function(part) left[#left + 1] = part end)
			end
		end
		return keys
	end
	-- Whether types inside of these two extend each other. The checker compares only with what the file itself can know.
	local function may_extend_inside(one, other)
		local others = keys_in(other)
		for _, key in ipairs(others[1] and keys_in(one) or {}) do
			for _, other_key in ipairs(others) do
				if key ~= other_key and (extends(key, other_key, {}) or extends(other_key, key, {})) then return true end
			end
		end
		return false
	end

	-- true, false, or nil if that isn't known
	local fits
	function fits(one, wanted)
		if one.kind == "table" then
			one = one.view_of or one
			one = one.bound or one
			local target = wanted.view_of or wanted
			if target.kind == "table" and target.declared and not target.args then
				if one == target or extends(key_of_type(one), key_of_type(target), {}) then return true end
				if one.declared then return false end
				return file.is_typed and false or nil
			end
		end
		if one.kind == "top" and wanted.kind ~= "top" or one.kind == "param" then return nil end
		local good, result = pcall(world.check().types.would_fit, one, wanted)
		if not good then return nil end
		if result == false and may_extend_inside(one, wanted) then
			for _, member in ipairs(wanted.kind == "union" and wanted.members or {}) do
				if fits(one, member) then return true end
			end
			return nil
		end
		return result
	end

	-- A type of a condition: a word, { word, arguments }, a symbol, or a list or record of these. Gives its text, in which the symbols are names of their own, and puts them into `symbols`.
	local function write_type(value, symbols)
		if conditions.is_word(value) then return value.name end
		if is_symbol(value) then
			symbols[#symbols + 1] = value
			return "symbol_" .. #symbols
		end
		if type(value) == "string" then return ("%q"):format(value) end
		if type(value) ~= "table" then error("this is no type: " .. tostring(value), 0) end
		local parts = {}
		for index, one in ipairs(value.word and value.arguments or value) do parts[index] = write_type(one, symbols) end
		if value.word then return value.word.name .. "(" .. table.concat(parts, ", ") .. ")" end
		return "{ " .. table.concat(parts, ", ") .. " }"
	end
	local function question_of(name, value)
		local symbols = {}
		local text = write_type(value, symbols)
		local keys = {}
		for index, symbol in ipairs(symbols) do
			-- What the type is can change without the file that is asked about.
			keys[index] = symbol.key .. "@" .. world.hash_of(symbol.path)
		end
		return name .. " " .. text .. " " .. table.concat(keys, " ") .. " " .. world.extensions_id, text, symbols
	end

	local resolved, resolved_for = {}, nil
	local function resolve_type(question, text, symbols)
		local check = world.check()
		if resolved_for ~= check then resolved, resolved_for = {}, check end
		if resolved[question] then return resolved[question] end
		local function fail(message) error("in the type " .. text .. ": " .. message, 0) end
		local read = assert(syntax.read_pattern(text))
		local resolve = new_annotations(check.types)(function(node, is_constructor)
			local symbol = node.type == "Name" and symbols[tonumber(node.name:match("^symbol_(%d+)$") or "")]
			if is_constructor then return not symbol end
			if not symbol then return check.types.provided[node.name] or fail("there is no type " .. tostring(node.name)) end
			check(symbol.path)
			return check.file(symbol.path).type_named(symbol.names[1]) or fail(symbol.path .. " declares no type " .. tostring(symbol.names[1]))
		end, function(_, message) fail(message) end)
		resolved[question] = resolve(read.node)
		return resolved[question]
	end

	local function type_of(node)
		local occurrence = file.by_node[node]
		if occurrence then
			local found = file.naming.type(occurrence)
			if found then return found end
		end
		if node.type == "Function" then return file.facts.function_type(node) end
		if node.type == "String" then return world.check().types.literal(node.value) end
		return file.facts.type(node)
	end

	local function function_params(whole)
		local found
		for _, one in ipairs(whole and cases_of(whole) or {}) do
			one = one.kind == "poly" and one.body or one
			if one.kind == "function" then
				if found then return nil end
				found = one
			end
		end
		return found and found.params
	end

	-- The type that the place of an expression wants, or nil
	local function wanted_type(node)
		local parent = parent_of(node)
		if not parent then return nil end
		local kind = parent.type
		local function place_in(list)
			for index, one in ipairs(list) do if one == node then return index end end
			return nil
		end
		if kind == "Paren" or kind == "Ternary" and parent.test ~= node or kind == "Binary" and (parent.op == "or" or parent.op == "and" and parent.right == node) then
			return wanted_type(parent)
		elseif kind == "Binary" and (parent.op == "==" or parent.op == "~=") then
			return type_of(parent.left == node and parent.right or parent.left)
		elseif kind == "Call" or kind == "MethodCall" then
			local index = place_in(parent.args)
			local params = index and function_params(type_of(kind == "Call" and parent.callee or parent.method))
			return params and params[index] or nil
		elseif kind == "Item" and parent.value == node then
			local whole = parent_of(parent)
			local key = parent.key and parent.key.type == "String" and parent.key.value
			for _, one in ipairs({ file.facts.wanted(whole) or false, file.facts.type(whole) or false }) do
				for _, case in ipairs(one and cases_of(one) or {}) do
					case = case.view_of or case
					case = case.bound or case
					local entry = case.kind == "table" and (key and case.fields[key] or case.index and case.index.value)
					if entry and (case.declared or case.index) then return entry.set or entry.get end
				end
			end
			return nil
		elseif kind == "Assign" then
			local index = place_in(parent.values)
			return index and parent.targets[index] and type_of(parent.targets[index]) or nil
		elseif kind == "Local" then
			local index = place_in(parent.values)
			return index and parent.names[index] and file.facts.stated(parent.names[index]) or nil
		elseif kind == "Return" then
			local index, around = place_in(parent.values), parent_of(parent)
			while around and around.type ~= "Function" do around = parent_of(around) end
			local found = around and file.facts.signed(around) or around and file.facts.function_type(around)
			found = found and found.kind == "poly" and found.body or found
			return found and found.kind == "function" and found.results[index] or nil
		end
		return nil
	end

	local function without_nil(whole)
		if whole.kind == "union" and whole.base then return whole.base end
		local cases = cases_of(whole)
		if not cases then return nil end
		local left = {}
		for _, one in ipairs(cases) do if one.kind ~= "nil" then left[#left + 1] = one end end
		return #left == 1 and left[1] or #left > 1 and { kind = "union", members = left } or nil
	end

	function M.call_gives_one(node)
		return ask_facts("gives one", node, function()
			local results = file.facts.results(node)
			if not results or results.rest and results.rest.kind ~= "nil" then return OPEN, "how many results a call gives isn't known" end
			return #results == 1 and YES or NO
		end)
	end

	function M.fields_of_type(node, wanted)
		local question, text, symbols = question_of("fields", wanted)
		return ask_facts(question, node, function()
			local target, own_type = resolve_type(question, text, symbols), type_of(node)
			local cases, names = own_type and cases_of(own_type) or {}, {}
			local one = #cases == 1 and cases[1]
			one = one and (one.view_of or one)
			for name, entry in pairs(one and one.kind == "table" and one.declared and one.fields or {}) do
				if type(name) == "string" and entry.get and fits(entry.get, target) then names[#names + 1] = ("%s|%s.%s "):format(name, key_of_type(one) or "", name) end
			end
			table.sort(names)
			return { table.concat(names) }
		end)
	end

	function M.may_be_function(node)
		return ask_facts("may be function", node, function()
			local found = type_of(node)
			local cases = found and cases_of(found)
			for _, one in ipairs(cases or {}) do
				local kind = one.kind == "poly" and one.body.kind or one.kind
				if kind ~= "prim" and kind ~= "nil" and kind ~= "table" and kind ~= "literal" then return YES end
			end
			return (not cases or not cases[1]) and YES or NO
		end)
	end

	function M.has_field(path, type_name, name)
		local found = parts_of(path)
		for _, part in pairs(found and found.by_from or {}) do
			if part.key == type_name .. "." .. name then return true end
		end
		return not found or type_name == ""
	end

	function M.promised_by(key)
		return ask_facts("promised_by", key, function()
			for _, origin in ipairs(file.naming.origins(file.by_node[key])) do
				local parts = origin.path == file.path and file.own or parts_of(origin.path)
				local part = parts and parts.by_from[origin.from]
				if part and part.text ~= "" then return { origin.path .. " " .. part.key } end
			end
			return { "" }
		end)
	end

	M.facts = {
		refers_to = function(node, ...)
			local symbols = { ... }
			for _, symbol in ipairs(symbols) do
				if not is_symbol(symbol) then error("refers_to takes what a module has, such as `results.Gap.size`", 0) end
			end
			return refers_to(node, symbols)
		end,
		uses = function(one, ...)
			local symbols, names = { ... }, {}
			for _, symbol in ipairs(symbols) do
				if not is_symbol(symbol) then error("uses takes what a module has, such as `results.Gap.size`", 0) end
				for name in pairs(M.names_of(symbol)) do names[name] = true end
			end
			local found = {}
			for index = 1, one.type and 1 or one.size do
				patterns.walk(one.type and one or one.list[one.first + index - 1], function(node)
					local _, name = name_node(node)
					if names[name] and (node.type == "Index" or node.type == "MethodCall" or node.type == "Item" or node.type == "Name") then found[#found + 1] = node end
				end)
			end
			for _, node in ipairs(found) do
				if refers_to(node, symbols) then return true end
			end
			return false
		end,
		is = function(node, wanted)
			if not node then return false end
			local question, text, symbols = question_of("is", wanted)
			return ask_facts(question, node, function()
				local target, own_type = resolve_type(question, text, symbols), type_of(node)
				local cases = own_type and (fits(own_type, target) and {} or cases_of(own_type))
				if not cases then return OPEN, "its type isn't known" end
				local yes, no, is_open = 0, 0, false
				for _, one in ipairs(cases) do
					local does_fit = fits(one, target)
					if does_fit then yes = yes + 1 elseif does_fit == false then no = no + 1 else is_open = true end
				end
				if is_open then return OPEN, "its type isn't known" end
				if yes > 0 and no > 0 then return OPEN, "it is of the type only in some cases: " .. describe(own_type) end
				return no == 0 and YES or NO
			end)
		end,
		wants = function(node, wanted)
			-- The name of a field is no value.
			if not node or node.type == "String" and M.facts.role(node) then return false end
			local question, text, symbols = question_of("wants", wanted)
			return ask_facts(question, node, function()
				local target = resolve_type(question, text, symbols)
				-- A value of another type isn't what the place wants if it wants this one.
				local own_type = type_of(node)
				for _, one in ipairs(own_type and cases_of(own_type) or {}) do
					if fits(one, target) == false then return NO end
				end
				local place_type = wanted_type(node)
				place_type = place_type and without_nil(place_type)
				if not place_type then return OPEN, "what its place wants isn't known" end
				local there, back = fits(place_type, target), fits(target, place_type)
				if there == false or back == false then return NO end
				if there == nil or back == nil then return OPEN, "what its place wants isn't known" end
				return YES
			end)
		end,
		declared = function(node)
			local own = node and name_node(node)
			local occurrence = own and file.by_node[own]
			if not occurrence or occurrence.kind ~= "field" and occurrence.kind ~= "type" then return { path = "", type_name = "", name = "", text = "" } end
			local part = file.own.by_from[start_of(own)]
			if part and occurrence.in_annotation then return { path = file.path, type_name = part.type_name, name = part.name, text = part.text } end
			return ask_facts("declared", own, function()
				local found, reason = declarations_of(own)
				if not found then return {}, reason end
				for index, one in ipairs(found) do
					if one.why_loose then return {}, one.why_loose end
					found[index] = { path = one.path, type_name = one.type_name, name = one.name, text = one.text }
				end
				return found, "it can be a field of several types"
			end)
		end,
		type_text = function(node)
			if not node then return "" end
			return ask_facts("type_text", node, function()
				local found = type_of(node)
				local text = found and describe(found)
				if not text or text:find("?", 1, true) then return {}, "its type isn't known" end
				return { text }
			end)
		end,
		role = function(node)
			local own = node and name_node(node)
			if not own then return nil end
			if own.type == "String" then
				local parent = parent_of(own)
				if parent.key == own or parent.method == own then return "field" end
				return file.by_node[own] and file.by_node[own].kind
			end
			local declaration = own.type == "Name" and file.names.declarations[own]
			return type(declaration) == "string" and "global" or declaration and declaration.type == "Name" and "type" or (declaration or own.type == "Id") and "local" or nil
		end,
		local_declaration_line = function(node)
			local own = node and name_node(node)
			local declaration = own and (own.type == "Id" and own or own.type == "Name" and file.names.declarations[own])
			if type(declaration) ~= "table" or declaration.type ~= "Id" then return nil end
			return tonumber(tostring(source_file.place(file.source, declaration.from)):match("^%d+"))
		end,
		in_annotation = function(one)
			local node = one.type and one or one.list[one.first]
			while node do
				if node.type == "Annotation" then return true end
				node = parent_of(node)
			end
			return false
		end,
		path = function()
			return file.path
		end,
	}
	for _, name in ipairs(TYPE_WORDS) do M.facts[name] = conditions.word(name) end
	return M
end
