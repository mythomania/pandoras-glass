-- Changes of a whole codebase as data: what the code looks like, under which conditions, and what it becomes. docs/changing_code.md says how one is written.
--
-- changes(meaning, world) -> M. meaning: of meaning.lua. world: what that has, and
--   outside: { load_text, limited, compile }. compare: of same.lua
-- M.load(text, label) -> change, or nil and problems as in rules.lua
--   change = { asked?, steps = step[], symbols = symbol[], old_names }. symbols: what `find` and refers_to name in it, each once
--     old_names: { [name] = status }: the names that it does away with, as far as it says them. status: of old_names.lua
-- M.may_concern(change, source) -> whether a file with this source can have any place of it
-- M.scan(change, file) -> found, for a file as meaning.lua has it; throws meaning.NEEDS_FACTS
--   found = { places, open, uses, others, renamed }. places: { step, from, to, bound, node?, values }[]: where a step applies
--     open: { from, to, step?, reason }[]: where that can't be decided
--     uses: { from, to, symbol, reason? }[]: what refers to one of change.symbols and that no step looks at. reason: why even that isn't sure
--     others: { [first byte] = true }: names like those of the symbols that surely are something else
--     renamed: { [name] = true }: the old names that only the places tell, also those of `open`
-- M.plan_places, M.carry: for what steps write that functions have to be handed, see carry.lua
-- M.write(change, file, places, carried?) -> source, pieces, refused, written: the new source, with all places for which that gives the same names and a source that can be read
--   carried: { text_of } of carry.lua. Its edits are places as well, with `build` instead of a step
--   refused: { from, to, step, reason, key }[]: the others. written: those of `places`. pieces: of rewrite.lua
local conditions = require("annotated_lua.form.conditions")
local new_carry = require("annotated_lua.form.carry")
local in_order = require("annotated_lua.in_order")
local old_names = require("annotated_lua.form.old_names")
local patterns = require("annotated_lua.form.patterns")
local rewrite = require("annotated_lua.form.rewrite")
local syntax = require("annotated_lua.syntax")
local children = syntax.children

local CHANGE_FIELDS = { asked = "string", modules = "table", handed = "table", steps = "table", moved_files_and_folders = "table", moved_declarations = "table" }
local STEP_FIELDS = { find = "string", where = "string", write = "string", with = "table", same_program = "boolean" }

return function(meaning, world)
	local M = {}
	local outside = world.outside
	local carry = new_carry(meaning, world)
	M.carry = carry.run

	-- The names that a node `results.Gap.size` is written with, or nil
	local function names_in(node)
		local names = {}
		while node.type == "Index" and node.key.type == "String" do
			table.insert(names, 1, node.key.value)
			node = node.object
		end
		if node.type ~= "Name" then return nil end
		table.insert(names, 1, node.name)
		return names
	end

	function M.load(text, label)
		local problems = {}
		local function add(message, where, source, from, to)
			problems[#problems + 1] = { file = where or label, message = message, source = source, from = from, to = to }
		end
		local record
		local chunk, mistake = syntax.parse(text)
		if not chunk then
			add(mistake.message, label, text, mistake.from, mistake.to)
			return nil, problems
		end
		-- It is data: it finds no name, and what it does is little.
		local good, message = outside.limited(1000, function() record = outside.load_text(text, label, {})() end)
		if not good or type(record) ~= "table" then
			add(good and "a change is a file that returns a table" or tostring(message))
			return nil, problems
		end
		local function has_right_fields(one, fields, what, where)
			for name, value in pairs(one) do
				if not fields[name] then add(what .. " has no '" .. tostring(name) .. "'", where)
				elseif type(value) ~= fields[name] then add("'" .. name .. "' is a " .. fields[name] .. ", and this is a " .. type(value), where) end
			end
		end
		has_right_fields(record, CHANGE_FIELDS, "a change", label)
		if record.moved_files_and_folders or record.moved_declarations then
			if record.steps or record.handed or record.moved_files_and_folders and record.moved_declarations then
				add("a change has either 'steps', 'moved_files_and_folders' or 'moved_declarations', as each refers to the code as it is before")
			end
			if problems[1] then return nil, problems end
			return { asked = record.asked, steps = {}, symbols = {}, modules = {}, old_names = {}, moved_files_and_folders = record.moved_files_and_folders, moved_declarations = record.moved_declarations }
		end
		if type(record.steps) ~= "table" or not record.steps[1] then add("'steps' is a list of { find, where, write }, and there is none") end
		if problems[1] then return nil, problems end

		local change = { asked = record.asked, steps = {}, symbols = {}, modules = record.modules or {}, old_names = {} }
		local names_of_modules, module_symbols = {}, {}
		for name, module in pairs(change.modules) do
			local path = type(module) == "string" and (world.resolve(label, module) or world.resolve("lua/", module))
			if meaning.facts[name] or conditions.facts[name] then add("'" .. name .. "' is a condition, so the module needs another name here")
			elseif path then module_symbols[name], names_of_modules[name] = meaning.symbol(path, {}), true
			else add("there is no module '" .. tostring(module) .. "'") end
		end
		if problems[1] then return nil, problems end
		-- What a condition finds besides the facts about nodes
		local own = {}
		for name, value in pairs(meaning.facts) do own[name] = value end
		for name, value in pairs(module_symbols) do own[name] = value end
		change.handed = carry.read(record.handed or {}, { add = add, modules = module_symbols, facts = own, where = label .. ", handed" })
		if problems[1] then return nil, problems end
		local is_listed = {}
		local function symbol_of(names)
			if module_symbols[names[1]] then return meaning.symbol(module_symbols[names[1]].path, { unpack(names, 2) }) end
			if world.globals[names[1]] then return meaning.global(names) end
			return nil
		end
		local function note(symbol, where, source, node)
			if not symbol.global and not is_listed[symbol.key] then
				is_listed[symbol.key], change.symbols[#change.symbols + 1] = true, symbol
				if not meaning.is_known(symbol) then add(symbol.path .. " has no '" .. table.concat(symbol.names, ".") .. "'", where, source, node.from, node.to) end
			end
		end

		for index, one in ipairs(record.steps) do
			local where = label .. ", step " .. index
			if type(one) ~= "table" then
				add("a step is a table", where)
				break
			end
			has_right_fields(one, STEP_FIELDS, "a step", where)
			if not one.find then add("'find' is missing", where) end
			if problems[1] then return nil, problems end
			local write, find, problem
			if one.write then
				write, problem = patterns.read(one.write)
				if not write then add(problem.message, where .. ", write", one.write, problem.from, problem.to) break end
			end
			-- A call can be an expression or a statement. It's a statement if it becomes one that is no expression.
			local becomes_statement = write and (write.is_run or write.kind == nil and one.write:find("^%s*$") ~= nil or write.kind ~= nil and patterns.is_statement[write.kind])
			find, problem = patterns.read(one.find, { symbol_of = symbol_of, is_statement = becomes_statement })
			if not find then add(problem.message, where .. ", find", one.find, problem.from, problem.to) break end
			if find.is_run and not find.node.body[1] then add("there is nothing in 'find'", where) break end
			local step = { index = index, find = find, write = write, finds_only = not one.write, same_program = one.same_program, words = {}, values = {}, with_nodes = {} }

			local computed = {}
			for name, expression in pairs(one.with or {}) do
				local told, why = conditions.read(tostring(expression), find, own, outside, where .. ", with " .. tostring(name))
				for _, wrong in ipairs(told and {} or why) do problems[#problems + 1] = wrong end
				if find.index_of[name] then add("'find' already has " .. name, where .. ", with") end
				step.values[name], computed[name] = told, true
				if told then table.insert(step.with_nodes, why) end
			end
			if one.where then
				local told, node = conditions.read(one.where, find, own, outside, where .. ", where")
				for _, wrong in ipairs(told and {} or node) do problems[#problems + 1] = wrong end
				if told then
					step.where, step.where_node, step.where_symbols = told, node, {}
					patterns.walk(node, function(inner)
						if inner.type ~= "Call" or inner.callee.name ~= "refers_to" then return end
						for place = 2, #inner.args do
							local names = names_in(inner.args[place])
							local symbol = names and symbol_of(names)
							if symbol and symbol.names[1] and not symbol.global then table.insert(step.where_symbols, { argument = inner.args[1], name = symbol.names[#symbol.names] }) end
						end
					end)
					-- What has to be so, whatever the rest of the condition says
					local function visit(inner)
						if inner.type == "Paren" then return visit(inner.expr) end
						if inner.type == "Binary" and inner.op == "and" then
							visit(inner.left)
							visit(inner.right)
						elseif inner.type == "Binary" and inner.op == "==" and inner.left.type == "Call" and inner.left.callee.name == "text" and inner.right.type == "String" then
							step.words[#step.words + 1] = { inner.right.value }
							if find.root.hole and inner.left.args[1] and inner.left.args[1].name == find.names[find.root.hole] then step.root_text = inner.right.value end
						elseif inner.type == "Call" and (inner.callee.name == "refers_to" or inner.callee.name == "uses") then
							local is_use = inner.callee.name == "uses"
							local any, symbols = {}, {}
							for place = 2, #inner.args do
								local names = names_in(inner.args[place])
								local symbol = names and symbol_of(names)
								if symbol and not symbol.global then
									any[#any + 1], symbols[#symbols + 1] = symbol.names[#symbol.names], symbol
									if not is_use then note(symbol, where .. ", where", one.where, inner.args[place])
									elseif not meaning.is_known(symbol) then add(symbol.path .. " has no '" .. table.concat(symbol.names, ".") .. "'", where, one.where, inner.args[place].from, inner.args[place].to) end
								end
							end
							if #any == #inner.args - 1 then
								step.words[#step.words + 1] = any
								if not is_use and find.root.hole and inner.args[1] and inner.args[1].name == find.names[find.root.hole] then step.root_symbols = symbols end
							end
						end
					end
					visit(node)
				end
			end
			for _, symbol in ipairs(find.symbols) do
				if symbol.global then step.words[#step.words + 1] = { symbol.names[#symbol.names] }
				else
					note(symbol, where .. ", find", one.find, find.node)
					if symbol.names[1] then step.words[#step.words + 1] = { symbol.names[#symbol.names] } end
				end
			end
			local function add_words(part)
				if part.type == "Name" or part.type == "Id" or part.type == "String" then
					local word = part.node.name or part.node.value
					if word:find("^[%w_]+$") then step.words[#step.words + 1] = { word } end
				end
				for _, kid in ipairs(part.kids or {}) do
					for _, inner in ipairs(kid and (kid.is_list and kid or { kid }) or {}) do add_words(inner) end
				end
			end
			add_words(find.root)
			if find.root.hole and not step.where then add("'find' is any node, so 'where' has to say which", where) end
			for _, hole in ipairs(write and write.holes or {}) do
				local name = one.write:sub(hole.from, hole.to)
				if not find.index_of[name] and not computed[name] then add("neither 'find' nor 'with' has " .. name, where .. ", write", one.write, hole.from, hole.to) end
			end
			if write and find.is_stated and write.node.body and write.node.body[1] and not write.is_stated or write and find.is_stated and not write.node.body then
				add("'find' is an annotation, so 'write' is one as well, or nothing", where)
			end
			if write and not find.is_run and find.kind and becomes_statement and not patterns.is_statement[find.kind] then
				add("'find' is an expression, and 'write' a statement", where)
			end
			if problems[1] then return nil, problems end
			step.plan = write and rewrite.plan(write, find, names_of_modules, computed, change.handed)
			-- A step that puts a name in the place of a name can rename a local, and then each local is renamed with all that refers to it, or not at all.
			step.writes_single_name = write ~= nil and (one.write:find("^[%a_][%w_]*$") or one.write:find("^%$[%a_][%w_]*$")) ~= nil
			-- One that only renames locals does away with their names only where they are in scope, which the places tell.
			local renames_only_locals = false
			if step.writes_single_name and step.where_node then
				local function visit(inner)
					if inner.type == "Paren" then return visit(inner.expr) end
					if inner.type == "Binary" and inner.op == "and" then
						visit(inner.left)
						visit(inner.right)
					elseif inner.type == "Binary" and inner.op == "==" and inner.left.type == "Call" and inner.left.callee.name == "role" and inner.right.type == "String" and inner.right.value == "local" then
						renames_only_locals = true
					end
				end
				visit(step.where_node)
			end
			step.gone_of = old_names.of_step(step, names_of_modules, function(name, status)
				if not renames_only_locals then change.old_names[name] = old_names.stronger(change.old_names[name], status) end
			end)
			if renames_only_locals then step.gone_of = function() end end
			change.steps[#change.steps + 1] = step
		end
		if problems[1] then return nil, problems end
		return change
	end

	function M.may_concern(change, source)
		for _, symbol in ipairs(change.symbols) do
			if symbol.names[1] and source:find(symbol.names[#symbol.names], 1, true) then return true end
		end
		for _, step in ipairs(change.steps) do
			local has_all = true
			for _, any in ipairs(step.words) do
				local has_one = false
				for _, word in ipairs(any) do has_one = has_one or source:find(word, 1, true) ~= nil end
				has_all = has_all and has_one
			end
			if has_all then return true end
		end
		return false
	end

	local function copy_bound(bound, count)
		local own = {}
		for index = 1, count do
			local one = bound[index]
			own[index] = one.type and one or { list = one.list, first = one.first, size = one.size }
		end
		return own
	end

	function M.scan(change, file)
		meaning.open(file)
		patterns.notes_rest = true
		local found = { places = {}, open = {}, uses = {}, others = {}, renamed = {} }
		-- is_covered[first byte]: a step looked at this name
		local is_covered = {}
		local touched
		local function means(node, symbol)
			local does = meaning.stands_for(node, symbol)
			if does then touched[#touched + 1] = node end
			return does
		end
		local function start_of(node)
			local own = node.key or node.method or node
			return own.from
		end

		-- All ways in which the pattern of a step fits there, whatever its condition says: { bound, last? }[], or nil and why that isn't known. Each is a place of its own: the same table can
		-- have several items that fit.
		local function find_ways(step, node, run_list)
			local ways
			local function accept(bound, after)
				for _, one in ipairs(touched) do is_covered[start_of(one)] = true end
				ways[#ways + 1] = { bound = copy_bound(bound, #step.find.names), last = run_list and after - 1 or nil, has_rest = patterns.has_rest }
				return false
			end
			patterns.has_rest = false
			local function try()
				ways, touched = {}, {}
				if run_list then patterns.match_run(step.find, run_list, node, file.source, accept, means)
				else patterns.match(step.find, node, file.source, accept, means) end
				if not step.find.symbols[1] then return true end
				-- Another answer about a symbol can lead to other ways.
				local parts = {}
				for index, way in ipairs(ways) do
					parts[index] = tostring(way.last)
					for _, one in ipairs(way.bound) do parts[index] = parts[index] .. " " .. (one.type and one.from or one.first .. "+" .. one.size) end
				end
				return table.concat(parts, ";")
			end
			local is_known, reason = conditions.decide(try)
			if is_known == nil then return nil, reason end
			return ways
		end
		local function add_open(range, step, reason) found.open[#found.open + 1] = { from = range.from, to = range.to, step = step, reason = reason } end

		local function note_renamed(name) found.renamed[name] = true end
		-- Whether this way is a place, or may be one
		local function add_way(step, node, run_list, way)
			local first = run_list and run_list[node] or node
			local range = { from = first.from, to = way.last and run_list[way.last].to or first.to }
			if step.where then
				local good, is_place, reason = pcall(conditions.decide, function() return step.where(way.bound) and true or false end)
				-- A name that is only left open is looked at, too.
				for index = 1, good and is_place == false and 0 or #step.find.names do
					local one = way.bound[index]
					if one.type == "Name" or one.type == "Id" or one.type == "String" then is_covered[one.from] = true end
				end
				if not good then
					if is_place == meaning.NEEDS_FACTS then error(is_place, 0) end
					error(("step %d fails in %s, byte %d: %s"):format(step.index, file.path, range.from, tostring(is_place)), 0)
				elseif is_place == false then return false end
				if is_place == nil then
					step.gone_of(way.bound, {}, note_renamed)
					if not run_list then is_covered[start_of(node)] = true end
					add_open(range, step, reason)
					return true
				end
			end
			if way.has_rest then
				step.gone_of(way.bound, {}, note_renamed)
				add_open(range, step, "a function takes `...`, which 'find' doesn't say")
				return true
			end
			if step.find.root.hole then is_covered[start_of(node)] = true end
			local place = { step = step, from = range.from, to = range.to, bound = way.bound, node = not run_list and node or nil, first = first, values = {} }
			-- A hole for a key in quotes: the quotes stay.
			if step.find.root.hole and node.type == "String" and node.to - node.from - 1 == #node.value and conditions.parent_of(node)
				and (conditions.parent_of(node).key == node) and step.plan and step.plan.write.text:find("^[%w_$]+$") then
				place.from, place.to, place.node = node.from + 1, node.to - 1, nil
				place.bound = { { type = "Id", from = place.from, to = place.to, name = node.value } }
			end
			for name, told in pairs(step.values) do
				local told_good, text = pcall(told, way.bound)
				if told_good and type(text) == "string" then place.values[name] = text
				elseif text == meaning.NEEDS_FACTS then error(text, 0)
				else
					step.gone_of(way.bound, {}, note_renamed)
					add_open(range, step, name .. " can't be told: " .. (type(text) == "table" and text.reason or type(text) == "string" and text or "it isn't a text"))
					return true
				end
			end
			step.gone_of(place.bound, place.values, note_renamed)
			place.key = ("%s:%d:%d:%d:%d"):format(file.path, place.from, place.to, step.index, #found.places)
			found.places[#found.places + 1] = place
			return true
		end
		-- Gives the last statement of a run that is a place, or may be one.
		local function look(step, node, run_list)
			local ways, reason = find_ways(step, node, run_list)
			if not ways then
				if not run_list then is_covered[start_of(node)] = true end
				add_open(run_list and run_list[node] or node, step, reason)
				return nil
			end
			local last
			for _, way in ipairs(ways) do
				if add_way(step, node, run_list, way) then last = last or way.last end
			end
			return last
		end

		local by_kind, of_any, of_runs, root_names = {}, {}, {}, {}
		for _, step in ipairs(change.steps) do
			if M.may_concern({ symbols = {}, steps = { step } }, file.source) then
				if step.find.is_run then of_runs[#of_runs + 1] = step
				elseif step.find.kind then
					by_kind[step.find.kind] = by_kind[step.find.kind] or {}
					table.insert(by_kind[step.find.kind], step)
				else
					of_any[#of_any + 1] = step
					local names = step.root_text and { [step.root_text] = true } or nil
					for _, symbol in ipairs(not names and (step.find.root.symbol and { step.find.root.symbol } or step.root_symbols) or {}) do
						names = names or {}
						for name in pairs(meaning.names_of(symbol)) do names[name] = true end
					end
					root_names[step] = names
				end
			end
		end
		local nodes = {}
		patterns.walk(file.chunk, function(node) nodes[#nodes + 1] = node end)
		for _, node in ipairs(nodes) do
			for _, step in ipairs(by_kind[node.type] or {}) do look(step, node) end
			for _, step in ipairs(of_any) do
				local names = root_names[step]
				local own = step.find.root.hole and node or node.key or node
				if (step.find.root.hole or node.type == "Name" or node.type == "Index") and (not names or names[own.name or own.type == "String" and own.value or ""]) then look(step, node) end
			end
			if of_runs[1] and patterns.has_statements[node.type] then
				for _, field in ipairs(children[node.type]) do
					local list = patterns.is_statement_list[field] and node[field]
					for _, step in ipairs(list and of_runs or {}) do
						local first = patterns.has_runs(step.find, field) and 1 or #list + 1
						while first <= #list do first = (look(step, first, list) or first) + 1 end
					end
				end
			end
		end

		if change.symbols[1] then
			local names = {}
			for _, symbol in ipairs(change.symbols) do
				for name in pairs(symbol.names[1] and meaning.names_of(symbol) or {}) do names[name] = true end
			end
			for _, node in ipairs(nodes) do
				-- An Id is a local that is declared as the symbol: what it gets is the use.
				local own = (node.type == "Index" or node.type == "Item" or node.type == "MethodCall") and (node.key or node.method) or node.type == "Name" and node
				if own and names[own.name or own.type == "String" and own.value or ""] and not is_covered[own.from] then
					for _, symbol in ipairs(change.symbols) do
						local does, reason = conditions.decide(function() return meaning.stands_for(node, symbol) end)
						if does ~= false then
							found.uses[#found.uses + 1] = { from = own.from, to = own.to, symbol = symbol, reason = reason }
							found.others[own.from] = nil
							break
						end
						found.others[own.from] = true
					end
				elseif node.type == "Id" and names[node.name] then
					-- A local has the name for itself. One that is declared as the symbol is listed where it gets it.
					found.others[node.from] = true
				end
			end
		end
		return found
	end

	-- The byte after the change for one before it, or nil if it's gone
	local function new_mover(pieces)
		local sorted = { unpack(pieces) }
		table.sort(sorted, function(one, other) return one.old_from < other.old_from end)
		return function(at)
			local low, high = 1, #sorted
			while low < high do
				local middle = math.ceil((low + high) / 2)
				if sorted[middle].old_from <= at then low = middle else high = middle - 1 end
			end
			local piece = sorted[low]
			return piece and piece.old_from <= at and at <= piece.old_to and piece.new_from + at - piece.old_from or nil
		end
	end
	M.new_mover = new_mover

	-- The pieces of two rewrites after each other
	local function join_rewrite_pieces(first_pieces, second_pieces)
		local joined = {}
		for _, first in ipairs(first_pieces) do
			for _, second in ipairs(second_pieces) do
				local from = math.max(first.new_from, second.old_from)
				local to = math.min(first.new_from + first.old_to - first.old_from, second.old_to)
				if from <= to then
					joined[#joined + 1] = { old_from = first.old_from + from - first.new_from, old_to = first.old_from + to - first.new_from, new_from = second.new_from + from - second.old_from }
				end
			end
		end
		return joined
	end
	M.join_rewrite_pieces = join_rewrite_pieces

	-- What carry.lua is to hand down for a constructor of a move out of a function: as `handed` of a change, with the constructor's type, which isn't declared before the change.
	--   constructor: of move_declarations_out_of_function.lua. composition_root_condition: where the implementation can be loaded
	function M.constructor_to_hand_down(constructor, composition_root_condition)
		local facts = {}
		for name, value in pairs(meaning.facts) do facts[name] = value end
		local problems = {}
		local things = carry.read({ [constructor.constructor_name] = { type = "Function({}, {})",
			available = { { write = constructor.implementation_local_name .. "." .. constructor.constructor_name, where = composition_root_condition } } } },
			{ add = function(message) problems[#problems + 1] = message end, modules = { [constructor.implementation_local_name] = true }, facts = facts, where = "the move out of a function" })
		if problems[1] then return nil, table.concat(problems, "; ") end
		local thing = things[constructor.constructor_name]
		thing.type_parts = constructor.constructor_type_parts
		thing.field_of_parts = { { module = constructor.interface_local_name }, "." .. constructor.constructor_dependency_type_name }
		return things
	end

	-- The Id that declares the local variable which the place renames, or nil
	local function local_renamed_by_place(file, place)
		local node = place.step and place.step.writes_single_name and place.node
		if not node then return nil end
		local declaration = node.type == "Id" and node or node.type == "Name" and file.names.declarations[node]
		return type(declaration) == "table" and declaration.type == "Id" and declaration or nil
	end
	-- The bytes in which a local variable can be named: the innermost function that declares it, with the comments above that, or the whole file
	function M.scope_of_local(file, declaration)
		local from, to = 1, #file.source
		patterns.walk(file.chunk, function(node)
			if node.type == "Function" and node.from <= declaration.from and declaration.to <= node.to and node.to - node.from < to - from then from, to = node.from, node.to end
		end)
		local function line_start(at)
			while at > 1 and file.source:byte(at - 1) ~= 10 do at = at - 1 end
			return at
		end
		from = line_start(from)
		while from > 1 and file.source:sub(line_start(from - 1), from - 1):find("^%s*%-%-") do from = line_start(from - 1) end
		return from, to
	end
	M.local_renamed_by_place = local_renamed_by_place

	-- What is thrown for a place whose needs carry.lua can't fill
	local WAITS = {}

	-- The edit that requires a module in this file: after the modules that it requires already
	local function require_edit(file, name, module, is_for_annotations_only)
		local first, last_require = nil, nil
		for _, statement in ipairs(file.chunk.body) do
			local is_require = false
			if statement.type == "Local" and #statement.values == 1 then
				for _, one in ipairs(file.names.requires) do is_require = is_require or one.call == statement.values[1] and one.level == 0 end
			end
			if is_require then last_require = statement elseif statement.type ~= "Annotation" then
				first = first or statement
				if last_require then break end
			end
		end
		local line = ("%slocal %s = require(\"%s\")"):format(is_for_annotations_only and "--: " or "", name, module)
		if last_require then return { from = last_require.to + 1, to = last_require.to, parts = { "\n" .. line } } end
		first = first or file.chunk.body[1]
		return { from = first.from, to = first.from - 1, parts = { line .. "\n" } }
	end

	-- What becomes of the places that are written, before anything is known of what they are handed: for carry.lua, as its places(path) gives it, with needs = { name, at }[] and gone
	function M.plan_places(file, places)
		meaning.open(file)
		local planned = {}
		for _, place in ipairs(places) do
			local own = { key = place.key, from = place.from, to = place.to, needs = {}, names = {} }
			local edits = rewrite.edit(place.step.plan, place, {
				source = file.source, chunk = file.chunk, parent_of = conditions.parent_of, module_name = function(name) return name end, gives_one = function() return true end,
				handed = function(name, at)
					own.names[name] = true
					own.needs[#own.needs + 1] = { name = name, at = at }
					return name
				end,
			})
			function own.keeps(at)
				for _, edit in ipairs(edits) do
					if edit.from <= at and at <= edit.to then
						for _, part in ipairs(edit.parts) do if type(part) == "table" and part.from <= at and at <= part.to then return true end end
						return false
					end
				end
				return true
			end
			function own.is_in_hole(at)
				for _, one in ipairs(place.bound) do
					local first, last = one.type and one or one.list[one.first], one.type and one or one.list[one.first + one.size - 1]
					if (one.type or one.size > 0) and first.from <= at and at <= last.to then return true end
				end
				return false
			end
			own.gone = {}
			local function note_gone(node)
				local key = (node.type == "Index" or node.type == "MethodCall") and (node.key or node.method)
				if not key or key.type ~= "String" or own.keeps(key.from) then return end
				conditions.decide(function()
					local declared = meaning.facts.declared(node)
					own.gone[declared.path .. ":" .. declared.type_name .. "." .. declared.name] = true
					return true
				end)
			end
			if edits and own.needs[1] then
				if place.node then patterns.walk(place.node, note_gone) end
				for index = 1, place.node and 0 or #file.chunk.body do patterns.walk(file.chunk.body[index], function(node) if node.from >= place.from and node.to <= place.to then note_gone(node) end end) end
			end
			if edits then planned[#planned + 1] = own end
		end
		return planned
	end

	-- All of `places` at once, or nil and why not. Gives { source, pieces, lost }
	local function attempt(change, file, places)
		local edits, modules_needed = {}, {}
		for _, place in ipairs(places) do
			for _, edit in ipairs(place.edits) do edits[#edits + 1] = edit end
			for name in pairs(place.modules) do modules_needed[name] = true end
		end
		for name in in_order(modules_needed) do
			local is_for_annotations_only = change.annotation_module_names and change.annotation_module_names[name]
			-- A `--: local` of it isn't a statement of the file, so it isn't in module_names.
			local is_annotated_already = is_for_annotations_only and file.source:find(("\n--: local %s = require(\"%s\")\n"):format(name, change.modules[name]), 1, true)
			if not file.module_names[name] and not is_annotated_already then
				local edit = require_edit(file, name, change.modules[name], is_for_annotations_only)
				edit.place = name
				edits[#edits + 1] = edit
			end
		end
		local source, pieces, lost = rewrite.apply(file.source, edits)
		local chunk, mistake = syntax.parse(source)
		if not chunk then return nil, "the result can't be read: " .. mistake.message end
		local move = new_mover(pieces)
		local names = world.find_names(file.path, chunk)
		local declarations = names.declarations
		local name_at = {}
		patterns.walk(chunk, function(node) if node.type == "Name" then name_at[node.from] = node end end)
		-- Where the byte stood before the change, or nil if it's written by it. What a hole stands for can be written several times.
		local function old_of(new_at)
			local low, high = 1, #pieces
			while low <= high do
				local middle = math.floor((low + high) / 2)
				local piece = pieces[middle]
				if new_at < piece.new_from then high = middle - 1 elseif new_at > piece.new_from + piece.old_to - piece.old_from then low = middle + 1 else return piece.old_from + new_at - piece.new_from end
			end
			return nil
		end
		local problem
		local old_names = {}
		patterns.walk(file.chunk, function(node) if node.type == "Name" then old_names[node.from] = node end end)
		for at, now in pairs(name_at) do
			local node = old_names[old_of(at) or 0]
			local before, after = node and file.names.declarations[node], declarations[now]
			if not node then
				-- A global that the change names has to be that.
				if world.globals[now.name] and type(after) == "table" and old_of(after.from) then problem = now.name end
			elseif type(before) == "string" or type(after) == "string" or before == nil or after == nil then
				if before ~= after then problem = node.name end
			else
				local old = old_of(after.from)
				if old and old ~= before.from or not old and move(before.from) then problem = node.name end
			end
		end
		if problem then return nil, "'" .. problem .. "' would be another variable there" end
		-- What was written for a module has to be that module.
		local module_of = {}
		for _, one in ipairs(names.requires) do module_of[one.call] = one.file end
		local local_modules = {}
		patterns.walk(chunk, function(node)
			if node.type == "Local" then
				for index, id in ipairs(node.names) do local_modules[id] = node.values[index] and module_of[node.values[index]] end
			end
		end)
		for name in in_order(modules_needed) do
			-- A module that the change creates isn't found yet, and is required only by what is written here.
			if change.created_module_names and change.created_module_names[name] then goto next_module end
			local wanted, local_name = world.resolve(file.path, change.modules[name]), file.module_names[name] or name
			if not wanted then return nil, "this file can't get the module '" .. change.modules[name] .. "'" end
			for at, node in pairs(name_at) do
				if node.name == local_name and not old_of(at) and local_modules[declarations[node]] ~= wanted then return nil, "'" .. local_name .. "' is something else there" end
			end
			::next_module::
		end
		for _, place in ipairs(places) do
			if place.step and place.step.same_program and world.compare(file.source, source) ~= "identical" then return nil, "it would be another program" end
		end
		return { source = source, pieces = pieces, lost = lost }
	end

	-- A required module that only the replaced text used isn't required any more.
	local function without_unused_modules(file, result)
		local move = new_mover(result.pieces)
		local chunk = syntax.parse(result.source)
		local declarations = world.find_names(file.path, chunk).declarations
		local used_before, used_after = {}, {}
		for _, declaration in pairs(file.names.declarations) do used_before[declaration] = true end
		for _, declaration in pairs(declarations) do if type(declaration) == "table" then used_after[declaration.from] = true end end
		local edits = {}
		for _, statement in ipairs(chunk.body) do
			if statement.type == "Local" and #statement.names == 1 and not used_after[statement.names[1].from] then
				for id in pairs(file.modules) do
					if used_before[id] and move(id.from) == statement.names[1].from then
						local after = result.source:match("^[ \t]*\n", statement.to + 1)
						if after then edits[#edits + 1] = { from = statement.from, to = statement.to + #after, parts = {}, place = "require" } end
					end
				end
			end
		end
		if not edits[1] then return result end
		local source, pieces = rewrite.apply(result.source, edits)
		return { source = source, pieces = M.join_rewrite_pieces(result.pieces, pieces), lost = result.lost }
	end

	function M.write(change, file, places, carried)
		meaning.open(file)
		local refused, left = {}, {}
		local function refuse(place, reason)
			refused[#refused + 1] = { from = place.from, to = place.to, step = place.step, reason = reason, key = place.key }
		end
		-- module_names[name]: what stands for the module in this file already
		file.module_names = {}
		for name, module in pairs(change.modules) do
			local path = world.resolve(file.path, module)
			for id, own in pairs(file.modules) do
				if own == path then
					for _, statement in ipairs(file.chunk.body) do
						if statement.type == "Local" and statement.names[1] == id and #statement.names == 1 then file.module_names[name] = id.name end
					end
				end
			end
		end
		for _, place in ipairs(places) do
			place.modules, place.module_locals = {}, {}
			local context = {
				source = file.source, chunk = file.chunk, parent_of = conditions.parent_of,
				module_name = function(name)
					place.modules[name] = true
					place.module_locals[file.module_names[name] or name] = true
					return file.module_names[name] or name
				end,
				gives_one = function(call)
					local is_one, why = conditions.decide(function() return meaning.call_gives_one(call) end)
					return is_one == true and why == nil
				end,
			}
			-- Parts as carry.lua has them. In the file of a module, what it declares has no name before it.
			function context.text(parts)
				local texts, is_own = {}, false
				for index, part in ipairs(parts) do
					if type(part) == "table" then
						is_own = world.resolve(file.path, change.modules[part.module]) == file.path
						texts[index] = is_own and "" or context.module_name(part.module)
					else
						texts[index], is_own = is_own and part:gsub("^%.", "") or part, false
					end
				end
				return table.concat(texts)
			end
			function context.handed(name, at)
				local parts = carried.text_of(place.key, name, at)
				if not parts then error(WAITS, 0) end
				local text = context.text(parts)
				place.module_locals[text] = true
				return text
			end
			local good, edits, reason
			if place.build then
				good, edits = pcall(place.build, context)
				for _, edit in ipairs(good and edits or {}) do edit.place = place end
			else good, edits, reason = pcall(rewrite.edit, place.step.plan, place, context) end
			if not good then
				if edits ~= WAITS then error(edits, 0) end
				edits, reason = nil, "it waits until nothing is in the way of what it needs"
			end
			place.edits = edits
			if edits then left[#left + 1] = place else refuse(place, reason) end
		end
		-- Several ways in which a step fits the same place can come to the same.
		do
			local seen, different = {}, {}
			for _, place in ipairs(left) do
				local parts = { place.step and place.step.index or place.key, place.from, place.to }
				for _, edit in ipairs(place.edits) do parts[#parts + 1] = rewrite.key_of(edit) end
				local key = table.concat(parts, "\0")
				if not seen[key] then seen[key], different[#different + 1] = true, place end
			end
			left = different
		end
		-- The most of `list` that works, by halves
		-- The places that rename the same local variable only work together, so each group of them is one item of the list.
		local groups, group_of = {}, {}
		for _, place in ipairs(left) do
			local declaration = local_renamed_by_place(file, place)
			local group = declaration and group_of[declaration]
			if not group then
				group = {}
				groups[#groups + 1] = group
				if declaration then group_of[declaration] = group end
			end
			group[#group + 1] = place
		end
		local function places_in_groups(list)
			local all = {}
			for _, group in ipairs(list) do
				for _, place in ipairs(group) do all[#all + 1] = place end
			end
			return all
		end
		local function refuse_groups(list, reason)
			for _, place in ipairs(places_in_groups(list)) do refuse(place, reason) end
		end
		local function most_of(list)
			if #list == 0 then return {} end
			local result, reason = attempt(change, file, places_in_groups(list))
			if result then return list, result end
			if #list == 1 then
				refuse_groups(list, reason)
				return {}
			end
			local middle = math.floor(#list / 2)
			local first, second = most_of({ unpack(list, 1, middle) }), most_of({ unpack(list, middle + 1) })
			local both = {}
			for _, one in ipairs(first) do both[#both + 1] = one end
			for _, one in ipairs(second) do both[#both + 1] = one end
			if #both == #list or #both == 0 then
				-- Each half works, but not both.
				if #both == #list then refuse_groups(list, reason) end
				return {}
			end
			local joined, why = attempt(change, file, places_in_groups(both))
			if joined then return both, joined end
			refuse_groups(both, why)
			return {}
		end
		local kept_groups, result = most_of(groups)
		local kept = places_in_groups(kept_groups)
		if not kept[1] then return file.source, { { old_from = 1, old_to = #file.source, new_from = 1 } }, refused, {} end
		local written = {}
		for _, place in ipairs(kept) do
			if result.lost[place] then refuse(place, "another place of the change replaces the same text") else written[#written + 1] = place end
		end
		result = without_unused_modules(file, result)
		return result.source, result.pieces, refused, written
	end

	return M
end
