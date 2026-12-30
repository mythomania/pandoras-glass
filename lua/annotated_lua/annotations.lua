-- Types as annotations write them, "Annotations" in docs/types.md.
--
-- annotations(types) -> reader. reader(named, report, text?) -> resolve, declare, function_type, declare_constructor, results_type
--   named(node): the type or the constructor of generics.lua that a Name or an Index stands for, unless it is one of the
--     constructors here; or nil after an error. Asked first, with is_constructor = true, for the name of a constructor: whether it is the built-in one.
--     A third argument, true: it is written with types in parentheses
--   report(node, message, help?). text(node) -> its source, for messages
--   resolve(node) -> a type; after an error a variable, which fits everything
--   declare(name, node, begin) -> the type that `name = { ... }` or `name = OneOf(...)` declares. begin(type) is called
--     before what is in it is read, which can name it already
--   function_type(args, results) -> that of Function(args, results)
--   results_type(calls) -> the pack that the calls of `returns` at the top of one function state, one for each way to return
--   declare_constructor(name, node, begin) -> what the FunctionDecl `function Signal(T) return { ... } end` declares, or nil
--     after an error. begin(constructor) as in declare
local deep = require("annotated_lua.deep")
local in_order = require("annotated_lua.in_order")
local messages = require("annotated_lua.messages")
local new_lines = require("annotated_lua.lines")
local show = require("annotated_lua.errors").show
local readonly = require("annotated_lua.readonly")

return function(types)
	local constants = { Number = types.NUMBER, String = types.STRING, Boolean = types.BOOLEAN, Nil = types.NIL, Top = types.TOP,
		True = types.literal(true), False = types.literal(false) }
	local lines = new_lines(types)

	-- place(node, context) -> the label of readonly.lua for a place that isn't `Mutable`; nil for the library
	return function(named, report, text, place)
		local resolve, declare
		-- What the types being read are for, the outermost first: "field", "item", "callback parameter" and so on.
		local context = {}
		local function within(what, run, ...)
			context[#context + 1] = what
			local result = run(...)
			context[#context] = nil
			return result
		end
		-- A type at a place of its own. is_raw: it isn't one, as with what a name is declared as: the places where that is
		-- written decide.
		local function viewed(node, type, is_raw)
			if is_raw or not readonly.mode or not place or type.is_wrong or type.kind ~= "table" and type.kind ~= "union" then
				return type
			end
			return types.view(type, place(node, table.concat(context, "/")))
		end
		-- depth: how many declarations are being read, each in the one before. unchecked: the calls of OneOf in them, whose
		-- cases have all fields only at the end
		local depth, unchecked = 0, {}
		-- The params that were read since the outermost declaration or annotation began, each once
		local params_read = {}

		local function fail(node, message, help)
			report(node, message, help)
			return types.wrong()
		end

		local function pack_of(nodes, what)
			local list = {}
			for index, value in ipairs(nodes) do
				if value.type == "Call" and value.callee.type == "Name" and value.callee.name == "Rest" then
					if #value.args ~= 1 or index < #nodes then
						fail(value, messages.rest())
						return {}
					end
					list.rest = within(what, resolve, value.args[1])
				else
					list[index] = within(what, resolve, value)
				end
			end
			list.is_stated = true
			return list
		end
		local function pack(node, what)
			if node.type ~= "Table" then
				fail(node, messages.type_list())
				return {}
			end
			local values = {}
			for _, item in ipairs(node.items) do
				if item.key then
					fail(item, messages.type_list())
				else
					values[#values + 1] = item.value
				end
			end
			return pack_of(values, what)
		end

		-- The pack of several ways to return. nodes: where each of them is written
		local function several(list, nodes)
			for index, line in ipairs(list) do
				if line.rest or #line == 0 or #line ~= #list[1] then
					fail(nodes[index], messages.other_count(#line, #list[1], line.rest ~= nil))
					return { rest = types.wrong() }
				end
				line.is_exact = text ~= nil or nil
			end
			-- A letter of the library is never nil, which can't be seen from its type. A line that nothing tells from another is only never ruled out.
			local first, second = nil, nil
			if text then
				first, second = lines.find_same(list)
			end
			if first then
				fail(nodes[second], messages.same_lines(text(nodes[first]), text(nodes[second])))
			end
			local results = lines.together(list)
			results.is_stated, results.is_exact, results.lines = true, text ~= nil or nil, list
			return results
		end
		local function results_type(calls)
			local list = {}
			for index, call in ipairs(calls) do
				list[index] = pack_of(call.args, "result")
			end
			if #list > 1 then
				return several(list, calls)
			end
			local results = list[1]
			results.is_exact, results.rest = #results > 0, results.rest or #results == 0 and types.UNKNOWN or nil
			return results
		end

		-- At least one field has to tell the cases apart: a string literal in each, and never the same.
		local function check_cases(node, union)
			local cases, has, plain = {}, {}, {}
			for _, member in ipairs(union.members or {}) do
				local stored = member.plain or member.base and member.base.plain
				local other = plain[stored or union]
				if other and (other.declared or member.declared) then
					return fail(node, messages.same_plain(show(other), show(member), stored))
				end
				plain[stored or union] = stored and (other or member)
				local kind = member.kind == "function" and "Function" or member.kind == "table" and member.index and not member.open
					and "List or Map"
				if member.kind == "param" then
					return fail(node, messages.any_case(member.name))
				elseif member.kind == "table" and member.declared then
					cases[#cases + 1] = member
				elseif has[kind] then
					return fail(node, messages.same_kind(kind))
				end
				has[kind or union] = true
			end
			if #cases < 2 then
				return union
			end
			for key, entry in in_order(cases[1].fields) do
				local seen, count = {}, 0
				for _, case in ipairs(cases) do
					local tag = case.fields[key] and case.fields[key].tag
					if tag and not seen[tag] then
						seen[tag] = true
						count = count + 1
					end
				end
				if entry.tag and count == #cases then
					return union
				end
			end
			return fail(node, messages.same_cases(show(cases[1]), show(cases[2])))
		end

		-- With results, a function gives those and no more, as in Luau. Without, what it gives isn't known, as with `void` in
		-- TypeScript. It can always get more arguments than its type states. Of the library all is known.
		-- ...: a list of results for each way to return
		local function function_type(args, ...)
			local func = { kind = "function", params = pack(args, "parameter") }
			local nodes = { ... }
			if #nodes > 1 then
				local list = {}
				for index, node in ipairs(nodes) do
					list[index] = pack(node, "result")
				end
				func.params.is_partial, func.results = text ~= nil or nil, several(list, nodes)
				return func
			end
			func.results = pack(nodes[1], "result")
			if text then
				func.params.is_partial, func.results.is_exact = true, #func.results > 0
				func.results.rest = func.results.rest or #func.results == 0 and types.UNKNOWN or nil
			end
			return func
		end

		-- shape: "list", "map" or "set", what it was written as
		local function map_of(shape, key, value)
			local map = types.map(key, value, types.optional(value))
			map.shape = shape
			return map
		end

		-- Constructors: the number of arguments, and what makes the type.
		local constructors = {
			Optional = { 1, function(node, is_raw) return types.optional(resolve(node.args[1], is_raw)) end },
			Mutable = { 1, function(node) return resolve(node.args[1], true) end },
			List = { 1, function(node, is_raw)
				return viewed(node, map_of("list", types.NUMBER, within("item", resolve, node.args[1])), is_raw)
			end },
			Map = { 2, function(node, is_raw)
				return viewed(node, map_of("map", within("key", resolve, node.args[1]), within("item", resolve, node.args[2])), is_raw)
			end },
			Set = { 1, function(node, is_raw)
				return viewed(node, map_of("set", within("key", resolve, node.args[1]), types.literal(true)), is_raw)
			end },
			Reads = { 2, function(node)
				local result, key = nil, resolve(node.args[1])
				result = types.map(key, resolve(node.args[2]), false)
				result.shape = key == types.NUMBER and "list" or nil
				return result
			end },
			Items = { 1, function(node)
				local result = types.map(types.NUMBER, resolve(node.args[1]))
				result.shape = "list"
				return result
			end },
			Function = { 2, function(node) return function_type(unpack(node.args)) end, is_least = true },
			OneOf = { nil, function(node, is_raw)
				local members = {}
				for index, argument in ipairs(node.args) do
					members[index] = resolve(argument, is_raw)
				end
				for index, member in ipairs(members) do
					if member.unfinished then
						return fail(node.args[index], messages.circular_type(member.of))
					elseif member == types.NIL then
						return fail(node.args[index], messages.nil_case())
					end
				end
				local union = types.union(members)
				if depth == 0 then
					return check_cases(node, union)
				end
				unchecked[#unchecked + 1] = { node, union }
				return union
			end },
		}

		local function applied(node, constructor, is_raw)
			local args = {}
			for index, argument in ipairs(node.args) do
				args[index] = within("argument", resolve, argument)
			end
			if #args ~= #constructor.params then
				return fail(node, messages.type_arguments(constructor.name, #constructor.params,
					"(" .. ("Number, "):rep(#constructor.params):sub(1, -3) .. ")"))
			end
			return viewed(node, types.apply(constructor, args), is_raw)
		end

		-- What a name stands for that is written without types in parentheses.
		local function whole(node, type)
			if type and type.kind == "constructor" then
				return fail(node, messages.type_arguments(type.name, #type.params,
					"(" .. ("Number, "):rep(#type.params):sub(1, -3) .. ")"))
			elseif type and type.kind == "param" and not params_read[type] then
				params_read[type] = true
				params_read[#params_read + 1] = type
			end
			return type or types.wrong()
		end

		local examples = { Map = "(String, Number)", Function = "({ String }, { Number })", OneOf = "(String, Number)" }
		local function wrong_arguments(node, name)
			return fail(node, messages.type_arguments(name, constructors[name][1] or 2, examples[name] or "(String)"))
		end

		resolve = deep(function(node, is_raw)
			if node.type == "String" then
				return types.literal(node.value)
			elseif node.type == "Table" then
				return viewed(node, declare("record", node, function() end), is_raw)
			elseif node.type == "Name" then
				if named(node, true) and constructors[node.name] then
					return wrong_arguments(node, node.name)
				end
				return named(node, true) and (constants[node.name] or types.provided[node.name]) or viewed(node, whole(node, named(node)), is_raw)
			elseif node.type == "Index" then
				return viewed(node, whole(node, named(node)), is_raw)
			elseif node.type ~= "Call" or node.callee.type ~= "Name" and node.callee.type ~= "Index" then
				return fail(node, messages.value_as_type(text(node)))
			end
			local constructor = named(node.callee, true) and constructors[node.callee.name]
			if not constructor then
				local type = named(node.callee, false, true)
				if type and type.kind == "constructor" then
					return applied(node, type, is_raw)
				elseif type then
					fail(node.callee, messages.value_as_type(text(node.callee)))
				end
				return types.wrong()
			elseif constructor[1] and #node.args ~= constructor[1] and not (constructor.is_least and #node.args > constructor[1]) then
				return wrong_arguments(node, node.callee.name)
			end
			return constructor[2](node, is_raw)
		end)

		local function read_union(name, node, begin)
			local union = types.new_union(name, name)
			begin(union)
			local type = resolve(node, true)
			if type.unfinished then
				type = fail(node, messages.circular_type(name))
			end
			if type.kind == "prim" then
				type = { kind = "prim", name = name, plain = type.plain, declared = true }
				begin(type)
				return type
			elseif node.type ~= "Call" and not type.is_wrong then
				type = fail(node, messages.type_declaration(name))
			end
			types.adjust(type, 0)
			types.finish_union(union, type)
			if type.kind == "function" and not type.declared then
				type.name, type.declared = name, true
				begin(type)
			end
			return type.kind == "union" and union or type
		end

		-- One that is written out in a type with parameters, or in the annotation of a function that has some, depends on
		-- them, so it is a constructor, too, of those that are in it.
		local function depends_on(type, params)
			local constructor = types.constructor(type.name, params, true)
			constructor.is_record = true
			types.finish(constructor, type)
			return types.apply(constructor, params)
		end

		local function read_table(name, node, begin)
			local result = {}
			begin(result)
			result.kind, result.declared, result.name = "table", true, name
			result.fields, result.order, result.node = {}, {}, node
			local position = 0
			for index, item in ipairs(node.items) do
				local key = item.key and item.key.value
				if not item.key then
					position = position + 1
					key = position
				end
				if key == nil or item.key and item.key.type ~= "String" then
					report(item, messages.type_fields())
				end
				local value, entry, changes = item.value, nil, false
				if value.type == "Call" and value.callee.name == "Mutable" and value.args[1] and value.args[1].type == "Call"
					and value.args[1].callee.name == "Method" then
					value, changes = value.args[1], true
				end
				if value.type == "Call" and value.callee.name == "Method" then
					local method = #value.args >= 2 and function_type(unpack(value.args)) or { kind = "function", params = {}, results = {} }
					if #value.args < 2 then
						fail(value, messages.type_arguments("Method", 2, "({ String }, { Number })"))
					end
					local label = readonly.mode and not changes and place and place(value, "method self") or nil
					local self = readonly.mode and place and (not label and types.CHANGED or label ~= readonly.ALWAYS and { kind = "changed", readonly_by = label }) or types.TOP
					table.insert(method.params, 1, self)
					entry = { get = method, is_method = true, self_label = label }
				else
					local type = within("field", resolve, value)
					local tag = type.kind == "literal" and type.value or nil
					entry = { get = type, set = not tag and type or nil, tag = tag }
				end
				if #params_read == 0 then
					types.adjust(entry.get, 0)
				end
				if key ~= nil then
					result.fields[key], result.order[index] = entry, key
				end
			end
			return result
		end

		function declare(name, node, begin)
			local outer = params_read
			params_read = {}
			depth = depth + 1
			local outside = context
			context = name == "record" and context or {}
			local type = (node.type == "Table" and read_table or read_union)(name, node, begin)
			context = outside
			if #params_read > 0 then
				-- Only a part of another type can have some.
				type = depends_on(type, params_read)
				for _, param in ipairs(params_read) do
					if not outer[param] then
						outer[param], outer[#outer + 1] = true, param
					end
				end
			end
			depth, params_read = depth - 1, outer
			while depth == 0 and #unchecked > 0 do
				check_cases(unpack(table.remove(unchecked)))
			end
			return type
		end

		local function declare_constructor(name, node, begin)
			local func = node.func
			local last = func.body[1]
			if #func.params == 0 or func.vararg or #func.body ~= 1 or last.type ~= "Return" or #last.values ~= 1 then
				fail(node, messages.type_function(name))
				return nil
			end
			local params, value = {}, last.values[1]
			local is_there = {}
			for index, param in ipairs(func.params) do
				params[index] = types.param(param.name)
				if is_there[param.name] then
					fail(param, messages.parameter_twice(param.name))
				end
				is_there[param.name] = true
			end
			local outer = params_read
			params_read = {}
			depth = depth + 1
			local constructor = types.constructor(name, params, value.type == "Table")
			begin(constructor)
			local outside = context
			context = {}
			local body = value.type == "Table" and read_table(name, value, function() end) or resolve(value, true)
			context = outside
			if body.unfinished then
				body = fail(value, messages.circular_type(name))
			end
			local is_finite, use = types.finish(constructor, body)
			if not is_finite then
				fail(node.target, messages.growing_type(name, show(use)))
			end
			depth, params_read = depth - 1, outer
			while depth == 0 and #unchecked > 0 do
				check_cases(unpack(table.remove(unchecked)))
			end
			return constructor
		end

		return resolve, declare, function_type, declare_constructor, results_type
	end
end
