-- Types as annotations write them, section 1 of docs/types.md.
--
-- annotations(types) -> reader. reader(named, report, text?) -> resolve, declare, function_type
--   named(node): the type that a Name or an Index stands for, unless it is one of the constructors here; or nil after an
--     error. Asked first, with is_constructor = true, for the name of a constructor: whether it is the built-in one.
--     A third argument, true: it is written with types in parentheses
--   report(node, message, help?). text(node) -> its source, for messages
--   resolve(node) -> a type; after an error a variable, which fits everything
--   declare(name, node, begin) -> the type that `name = { ... }` or `name = OneOf(...)` declares. begin(type) is called
--     before what is in it is read, which can name it already
--   function_type(args, results) -> that of Function(args, results)
local in_order = require("in_order")
local messages = require("messages")

return function(types)
	local constants = { Number = types.NUMBER, String = types.STRING, Boolean = types.BOOLEAN, Top = types.TOP }

	return function(named, report, text)
		local resolve, declare
		-- depth: how many declarations are being read, each in the one before. unchecked: the calls of OneOf in them, whose
		-- cases have all fields only at the end
		local depth, unchecked = 0, {}

		local function fail(node, message, help)
			report(node, message, help)
			return types.var()
		end

		local function pack(node)
			if node.type ~= "Table" then
				fail(node, messages.type_list())
				return {}
			end
			local list = {}
			for index, item in ipairs(node.items) do
				local value = item.value
				if item.key then
					fail(item, messages.type_list())
				elseif value.type == "Call" and value.callee.type == "Name" and value.callee.name == "Rest" then
					if #value.args ~= 1 or index < #node.items then
						fail(value, messages.rest())
						return {}
					end
					list.rest = resolve(value.args[1])
				else
					list[index] = resolve(value)
				end
			end
			list.is_stated = true
			return list
		end

		-- At least one field has to tell the cases apart: a string literal in each, and never the same.
		local function check_cases(node, union)
			local cases, has = {}, {}
			for _, member in ipairs(union.members or {}) do
				local kind = member.kind == "function" and "Function" or member.kind == "table" and member.index and not member.open
					and "List or Map"
				if member.kind == "table" and member.declared then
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
			return fail(node, messages.same_cases(cases[1].name, cases[2].name))
		end

		-- With results, a function gives those and no more, as in Luau. Without, what it gives isn't known, as with `void` in
		-- TypeScript. It can always get more arguments than its type states. Of the library all is known.
		local function function_type(args, results)
			local func = { kind = "function", params = pack(args), results = pack(results) }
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
			Optional = { 1, function(node) return types.optional(resolve(node.args[1])) end },
			List = { 1, function(node) return map_of("list", types.NUMBER, resolve(node.args[1])) end },
			Map = { 2, function(node) return map_of("map", resolve(node.args[1]), resolve(node.args[2])) end },
			Set = { 1, function(node) return map_of("set", resolve(node.args[1]), types.literal(true)) end },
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
			Function = { 2, function(node) return function_type(node.args[1], node.args[2]) end },
			OneOf = { nil, function(node)
				local members = {}
				for index, argument in ipairs(node.args) do
					members[index] = resolve(argument)
				end
				for index, member in ipairs(members) do
					if member.unfinished then
						return fail(node.args[index], messages.circular_type(member.of))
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

		local examples = { Map = "(String, Number)", Function = "({ String }, { Number })", OneOf = "(String, Number)" }
		local function wrong_arguments(node, name)
			return fail(node, messages.type_arguments(name, constructors[name][1] or 2, examples[name] or "(String)"))
		end

		function resolve(node)
			if node.type == "String" then
				return types.literal(node.value)
			elseif node.type == "Table" then
				return declare("record", node, function() end)
			elseif node.type == "Name" then
				if named(node, true) and constructors[node.name] then
					return wrong_arguments(node, node.name)
				end
				return named(node, true) and constants[node.name] or named(node) or types.var()
			elseif node.type == "Index" then
				return named(node) or types.var()
			elseif node.type ~= "Call" or node.callee.type ~= "Name" then
				return fail(node, messages.value_as_type(text(node)))
			end
			local constructor = named(node.callee, true) and constructors[node.callee.name]
			if not constructor then
				if named(node.callee, false, true) then
					fail(node.callee, messages.value_as_type(node.callee.name))
				end
				return types.var()
			elseif constructor[1] and #node.args ~= constructor[1] then
				return wrong_arguments(node, node.callee.name)
			end
			return constructor[2](node)
		end

		local function read_union(name, node, begin)
			local union = types.new_union(name, name)
			begin(union)
			local type = resolve(node)
			if type.unfinished then
				type = fail(node, messages.circular_type(name))
			end
			types.adjust(type, 0)
			types.finish_union(union, type)
			return type.kind == "union" and union or type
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
				local value, entry = item.value, nil
				if value.type == "Call" and value.callee.name == "Method" then
					local method = function_type(value.args[1], value.args[2])
					table.insert(method.params, 1, types.TOP)
					entry = { get = method, is_method = true }
				else
					local type = resolve(value)
					local tag = type.kind == "literal" and type.value or nil
					entry = { get = type, set = not tag and type or nil, tag = tag }
				end
				types.adjust(entry.get, 0)
				if key ~= nil then
					result.fields[key], result.order[index] = entry, key
				end
			end
			return result
		end

		function declare(name, node, begin)
			depth = depth + 1
			local type = (node.type == "Table" and read_table or read_union)(name, node, begin)
			depth = depth - 1
			while depth == 0 and #unchecked > 0 do
				check_cases(unpack(table.remove(unchecked)))
			end
			return type
		end

		return resolve, declare, function_type
	end
end
