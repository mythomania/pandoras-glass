-- Calls of the library in JavaScript.
--
-- library(c) -> call(name, node, mode) -> an expression. c: what lower.lua hands to it. mode as there
local regular = require("annotated_lua.javascript.regular")
local strip = require("annotated_lua.javascript.tree").strip
local shapes = require("annotated_lua.javascript.shapes")

local MATH = {}
for name in ("abs acos asin atan atan2 ceil cos cosh exp floor max min sin sinh sqrt tan tanh"):gmatch("%S+") do
	MATH["math." .. name] = name
end

return function(c)
	local refuse = c.refuse
	local function value(node)
		return c.value(node)
	end

	local function method(object, name, ...)
		return { k = "call", f = { k = "member", object = object, name = name }, args = { ... } }
	end
	local function string_of(text)
		return { k = "string", value = text }
	end
	local function list_of(node)
		return c.shape_of(node) == "list" and value(node) or refuse(node, "unknown_table")
	end

	local function pattern_of(node, use)
		local pattern = strip(node)
		if pattern.type ~= "String" then
			return nil, refuse(node, "computed_pattern")
		end
		local source, captures = regular(pattern.value, use)
		if not source then
			return nil, refuse(node, "pattern", captures)
		end
		return source, captures
	end

	local calls = {}
	calls["string.find"] = function(node, args, mode)
		if mode ~= "test" then
			return refuse(node, "text_position")
		elseif args[4] and strip(args[4]).type == "True" and strip(args[3]).type == "Number" and strip(args[3]).value == 1 then
			return method(value(args[1]), "includes", value(args[2]))
		elseif args[3] then
			return refuse(args[3], "text_position")
		end
		local source, failed = pattern_of(args[2], "test")
		return source and method({ k = "regular", source = source, flags = "su" }, "test", value(args[1])) or failed
	end
	calls["string.match"] = function(node, args, mode)
		if args[3] then
			return refuse(args[3], "text_position")
		end
		local source, captures = pattern_of(args[2], mode == "test" and "test" or "text")
		if not source then
			return captures
		end
		local pattern = { k = "regular", source = source, flags = "su" }
		if mode == "test" then
			return method(pattern, "test", value(args[1]))
		end
		local found = method(pattern, "exec", value(args[1]))
		if mode == "all" then
			-- The first is the whole match, which counts only if there are no captures.
			return { k = "logical", op = "??", left = found, right = { k = "array", items = {} } }, captures > 0 and 1 or 0
		end
		return { k = "index", object = found, key = { k = "number", value = captures > 0 and 1 or 0 }, optional = true }
	end
	calls["string.gsub"] = function(node, args, mode)
		if mode == "all" then
			return refuse(node, "count_of_gsub")
		end
		local with = strip(args[3])
		if with.type ~= "String" or args[4] then
			return refuse(args[4] or args[3], "replacement")
		end
		-- With ^ there is only one match.
		local pattern = strip(args[2])
		local is_first = pattern.type == "String" and pattern.value:sub(1, 1) == "^"
		local source, captures = pattern_of(args[2], is_first and "text" or "all")
		if not source then
			return captures
		end
		local text = with.value:gsub("%$", "$$"):gsub("%%(.)", function(char)
			return (char == "0" or char == "1" and captures == 0) and "$&" or char:find("%d") and "$" .. char or char
		end)
		return method(value(args[1]), "replace", { k = "regular", source = source, flags = is_first and "su" or "gsu" }, string_of(text))
	end
	-- Each match, or its captures, as an array.
	calls["string.gmatch"] = function(node, args)
		local source, captures = pattern_of(args[2], "all")
		if not source then
			return captures
		end
		return method(value(args[1]), "matchAll", { k = "regular", source = source, flags = "gsu" }), captures
	end
	calls["string.rep"] = function(node, args)
		if strip(args[2]).type ~= "Number" or args[3] then
			return refuse(node, "text_function", "rep")
		end
		return method(value(args[1]), "repeat", value(args[2]))
	end
	calls["string.format"] = function(node, args)
		local form = strip(args[1])
		if form.type ~= "String" then
			return refuse(node, "format", "text")
		end
		local parts, rest, at = {}, form.value, 2
		while rest ~= "" do
			local plain, flags, kind = rest:match("^([^%%]*)%%([^%a%%]*)(.)")
			if not plain then
				parts[#parts + 1] = rest
				break
			end
			parts[#parts + 1] = plain ~= "" and plain or nil
			rest = rest:sub(#plain + #flags + 3)
			local argument = args[at]
			if kind == "%" then
				parts[#parts + 1] = "%"
			elseif not argument then
				return refuse(node, "format", "%" .. flags .. kind)
			else
				at = at + 1
				if kind == "d" and (flags == "" or flags:find("^0[1-9]$")) then
					local written = strip(argument)
					local is_text = flags == "" and written.type == "Number" and c.size_of(written)
					local number = is_text and ("%d"):format(written.value) or value(argument)
					if not is_text and not c.is_whole(argument) then
						number = { k = "call", f = { k = "member", object = { k = "global", name = "Math" }, name = "trunc" }, args = { number } }
					end
					if flags ~= "" then
						if not c.is_positive(argument) then
							return refuse(argument, "format", "%" .. flags .. "d of what can be negative")
						end
						number = method({ k = "call", f = { k = "global", name = "String" }, args = { number } }, "padStart",
							{ k = "number", value = tonumber(flags:sub(2)) }, string_of("0"))
					end
					parts[#parts + 1] = number
				elseif kind == "s" and flags == "" then
					local kinds = c.kinds_of(argument)
					if kinds.any or kinds.table or kinds["function"] then
						return refuse(argument, "to_text")
					end
					parts[#parts + 1] = c.text(argument)
				else
					return refuse(node, "format", "%" .. flags .. kind)
				end
			end
		end
		return c.template(parts)
	end
	for _, name in ipairs({ "byte", "char", "len", "lower", "reverse", "sub", "upper" }) do
		calls["string." .. name] = function(node)
			if name == "len" then
				return refuse(node, "text_length")
			end
			return refuse(node, "text_function", name)
		end
	end

	-- What is in a list: { [kind] = true }. any: that isn't proven.
	local function items_in(node)
		local found = {}
		for _, one in ipairs(c.proven_item(node) or { { kind = "top" } }) do
			for kind in pairs(shapes.kinds(one)) do
				found[kind] = true
			end
		end
		found["nil"] = nil
		return found
	end
	-- "string" or "number"; nil if it's both or something else.
	local function item_of(node)
		local found = items_in(node)
		local kind = next(found)
		return next(found, kind) == nil and (kind == "string" or kind == "number") and kind or nil
	end
	calls["table.concat"] = function(node, args)
		if args[3] then
			return refuse(node, "part_of_list")
		end
		local kinds = items_in(args[1])
		for kind in pairs(kinds) do
			if kind ~= "string" and kind ~= "number" then
				return refuse(node, "to_text")
			end
		end
		local list = list_of(args[1])
		if kinds.number then
			list = method(list, "map", c.helper("text"))
		end
		return method(list, "join", args[2] and value(args[2]) or string_of(""))
	end
	calls["table.insert"] = function(_, args)
		local item = args[3] or args[2]
		if c.kinds_of(item)["nil"] then
			return refuse(item, "maybe_gap")
		elseif not args[3] then
			return method(list_of(args[1]), "push", value(item))
		end
		return method(list_of(args[1]), "splice", c.position(args[2]), { k = "number", value = 0 }, value(item))
	end
	calls["table.remove"] = function(_, args, mode)
		local list = list_of(args[1])
		if not args[2] then
			return method(list, "pop")
		elseif mode ~= "none" or not c.is_positive(args[2], true) then
			return { k = "call", f = c.helper("take_out"), args = { list, c.position(args[2]) } }
		end
		return method(list, "splice", c.position(args[2]), { k = "number", value = 1 })
	end
	calls["table.sort"] = function(node, args)
		local list = list_of(args[1])
		if not args[2] then
			local item = item_of(args[1])
			if item == "string" then
				return method(list, "sort", c.helper("compare"))
			elseif item == "number" then
				return method(list, "sort", c.by_number())
			end
			return refuse(node, "unknown_order")
		end
		if not c.gives_one(args[2]) then
			return refuse(args[2], "unknown_results")
		end
		return method(list, "sort", c.order(args[2]))
	end

	calls.attempt = function(_, args, mode)
		local given = value(args[1])
		if not c.gives_one(args[1]) then
			local list = c.proven(args[1])
			for _, one in ipairs(list or { {} }) do
				if one.kind ~= "function" or c.is_demanded[one] or #one.results < 2 then
					return refuse(args[1], "unknown_results")
				end
			end
			-- Only the first is given on.
			given = { k = "arrow", params = {}, value = { k = "index", object = { k = "call", f = given, args = {} }, key = { k = "number", value = 0 } } }
		end
		local call = { k = "call", f = c.helper("attempt"), args = { given } }
		return mode == "all" and call or { k = "index", object = call, key = { k = "number", value = 0 } }
	end
	calls.error = function(node, args, mode)
		if not args[2] or strip(args[2]).value ~= 0 then
			return refuse(node, "error_level")
		end
		if mode == "none" then
			return { k = "throw", value = value(args[1]) }
		end
		return { k = "call", f = c.helper("fail"), args = { value(args[1]) } }
	end
	calls.assert = function(node, args, mode)
		local message = args[2] and value(args[2]) or string_of("assertion failed!")
		if args[2] and c.has_call(args[2]) then
			return refuse(args[2], "assert_message")
		elseif mode == "none" then
			return { k = "unless", test = c.test(args[1]), value = message }
		end
		local kinds = c.kinds_of(args[1])
		if kinds["false"] or kinds.any then
			return refuse(node, "twice", "assert")
		end
		return { k = "logical", op = "??", left = value(args[1]), right = { k = "call", f = c.helper("fail"), args = { message } } }
	end
	calls.tostring = function(node, args)
		local kinds = c.kinds_of(args[1])
		if kinds.any or kinds.table or kinds["function"] then
			return refuse(node, "to_text")
		elseif kinds.string and not (kinds["nil"] or kinds.number or kinds["true"] or kinds["false"]) then
			return value(args[1])
		elseif kinds["nil"] or kinds.number and not c.size_of(args[1]) then
			return c.text(args[1])
		end
		return { k = "call", f = { k = "global", name = "String" }, args = { value(args[1]) } }
	end
	calls["math.fmod"] = function(_, args)
		return { k = "binary", op = "%", left = value(args[1]), right = value(args[2]) }
	end
	calls["math.pow"] = function(_, args)
		return { k = "binary", op = "**", left = value(args[1]), right = value(args[2]) }
	end
	calls["math.log"] = function(node, args)
		if args[2] then
			return refuse(node, "library", "math.log with a base")
		end
		return method({ k = "global", name = "Math" }, "log", value(args[1]))
	end

	return function(name, node, mode)
		local args = node.type == "MethodCall" and { node.object, unpack(node.args) } or node.args
		if MATH[name] then
			return { k = "call", f = { k = "member", object = { k = "global", name = "Math" }, name = MATH[name] }, args = c.argument_list(args) }
		elseif calls[name] then
			return calls[name](node, args, mode)
		end
		return refuse(node, "library", name)
	end
end
