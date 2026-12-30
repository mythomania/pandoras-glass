-- Reads C source code that checks what it's given, such as that of Box2D: a function that says `ASSERT( hertz >= 0.0f )` before
-- it does anything says which numbers are safe. Also what becomes of an address that it gets, as far as that can be followed
-- through the functions of the same source. What it doesn't understand is left out, and told to note(place, text).
--
-- checks(files, header, options, add, note)
--   files: { { path, text } }, .c and .h. header: of the library, from lua/bind. add: see claim_extractors.lua, with one claim each time
--   options: { macros = { [name] = true }: those whose first argument has to be true
--     copying = { [name] = true }: macros that only look at what they get during the call
--     finite = { [function] = true }: those that say that all floats in a value are finite, which holds for all of the library
--     ids = { [type] = true }, type_of(fn, path) -> the type of a parameter or of a field in one, and whether it's in an id,
--       and the name of the struct whose field it is. Its `label` is its name
--     kinds = { { from, call, question }, ... }: `call(x, CONSTANT)` checks that question(x) is that constant. from: the type of x
--     fields = { { field, from, question }, ... }: likewise if `field` is compared with a constant, and there's one parameter of the type
--     impossible = { text, ... }: an `if` with one of these is only for what lua/bind doesn't let happen }
local function line_of(text, at)
	return select(2, text:sub(1, at):gsub("\n", "")) + 1
end

local function escape(text)
	return (text:gsub("%p", "%%%0"))
end

-- The parts between commas, or another separator, that aren't in brackets.
local function split(text, separator)
	local parts, depth, from = {}, 0, 1
	local at = 1
	while at <= #text do
		local one = text:sub(at, at)
		if one:find("[%(%[{]") then
			depth = depth + 1
		elseif one:find("[%)%]}]") then
			depth = depth - 1
		elseif depth == 0 and text:sub(at, at + #separator - 1) == separator then
			parts[#parts + 1] = text:sub(from, at - 1)
			at = at + #separator - 1
			from = at + 1
		end
		at = at + 1
	end
	parts[#parts + 1] = text:sub(from)
	for index, part in ipairs(parts) do
		parts[index] = part:match("^%s*(.-)%s*$")
	end
	return parts
end

-- All functions with a body: { name, path, line, params = { { name, type } }, body, from }.
local function functions_in(files)
	local list, by_name = {}, {}
	for _, file in ipairs(files) do
		-- Comments become blanks, so that every place stays where it is.
		local text = file.text:gsub("/%*.-%*/", function(all) return (all:gsub("[^\n]", " ")) end)
			:gsub("//[^\n]*", function(all) return (" "):rep(#all) end)
		for from, name, params, at, body in text:gmatch("\n()[%a_][%w_ %*]-%f[%w_]([%w_]+)(%b())%s*\n{()(.-)\n}") do
			local own = { name = name, path = file.path, line = line_of(text, from), params = {}, body = body, from = at, text = text }
			for _, param in ipairs(split(params:sub(2, -2), ",")) do
				if param ~= "void" and param ~= "" then
					own.params[#own.params + 1] = { name = param:match("([%w_]+)%s*[%[%]]*$"), type = param:match("^(.-)%s*[%w_]+[%[%]]*$") }
				end
			end
			list[#list + 1] = own
			by_name[name] = by_name[name] or own
		end
	end
	return list, by_name
end

-- What these do with an address is known.
local OUTSIDE = { memset = "nothing", printf = "nothing", snprintf = "bytes", fopen = "bytes", fopen_s = "bytes", fwrite = "bytes",
	strncpy_s = "bytes", memcpy = "bytes", memcmp = "bytes", memmove = "bytes", strncpy = "bytes", strlen = "bytes", sizeof = "nothing" }

-- What a function does with one of its parameters, or with something else that it calls so: { stays, is_array, writes, whole,
-- reads }, each true if it may be. stays: the address may still be known after the call. whole: it only writes all of it.
local function follow(by_name, options, fn, name, seen)
	local result = {}
	local key = fn.name .. " " .. name
	if seen[key] then
		-- Through itself: the other uses say it.
		return seen[key]
	end
	seen[key] = result
	local body = fn.body
	local function take(other)
		for what, value in pairs(other) do
			result[what] = result[what] or value
		end
	end
	for at, stop in body:gmatch("()%f[%w_]" .. escape(name) .. "%f[^%w_]()") do
		local before, after = body:sub(1, at - 1):match("([^\n]*\n?[^\n]*)$"), body:sub(stop)
		local previous = before:match("(%S)%s*$") or ""
		if before:find("%->%s*$") or before:find("%.%s*$") then
			-- A field that is called the same.
			continue
		end
		local is_address = previous == "&" and not before:find("&&%s*$")
		local field = after:match("^%->([%w_%.%[%]]+)")
		if field and not is_address or after:find("^%[") and not is_address then
			local rest = field and after:sub(3 + #field) or after:gsub("^%b[]", "", 1)
			rest = rest:gsub("^[%w_%.]*", "", 1)
			result.is_array = result.is_array or not field
			if rest:find("^%s*[%+%-%*/|&]?=[^=]") then
				result.writes = true
			else
				result.reads = true
			end
		elseif previous == "*" and after:find("^%s*=[^=]") and before:find("[%w_]%s*%*%s*$") then
			-- Where it's declared.
		elseif before:find("%*%(%s*[%w_ ]+%*%s*%)%s*$") then
			-- *(const Capsule*)geometry
			result.reads = true
		elseif previous == "*" and before:find("[%(,;{}=&|%?:%s]%s*%*%s*$") and not before:find("[%w_]%s*%*%s*$") then
			if after:find("^%s*=[^=]") then
				result.writes, result.whole = true, true
			else
				result.reads = true
			end
		elseif after:find("^%s*[!=]=") or before:find("[!=]=%s*$") or before:find("if %( !?%s*$") and after:find("^%s*%)")
			or after:find("^%s*%?") or after:find("^%s*&&") or before:find("&&%s*$") and after:find("^%s*%)") then
			-- Only whether there is one.
		else
			-- The call that it's an argument of, if it's all of one.
			local alias = before:match("%*%s*([%w_]+)%s*=%s*&?$")
			if alias and (after:find("^[%w_%.>-]*;") or after:find("^ %+ [%w_]+;")) then
				result.is_array = result.is_array or after:find("^ %+") ~= nil
				take(follow(by_name, options, fn, alias, seen))
				continue
			end
			local depth, from = 0, #before
			while from > 0 do
				local one = before:sub(from, from)
				if one == ")" then
					depth = depth + 1
				elseif one == "(" then
					if depth == 0 then
						break
					end
					depth = depth - 1
				elseif one == ";" or one == "{" or one == "}" then
					from = 0
				end
				from = from - 1
			end
			local called = from > 0 and before:sub(1, from - 1):match("([%w_]+)%s*$")
			local whole = from > 0 and body:sub(at - #before + from - 1):match("^%b()")
			local callee = called and by_name[called]
			local position
			for index, argument in ipairs(whole and split(whole:sub(2, -2), ",") or {}) do
				if argument:gsub("^&%s*", ""):match("^([%w_]+)") == name and argument:find("^&?%s*[%w_]+[%w_%.%[%]>-]*$") then
					position = position and 0 or index
				end
			end
			if called and (options.macros[called] or options.copying[called] or OUTSIDE[called] == "nothing") then
				-- Nothing happens to it.
			elseif OUTSIDE[called] and position and position > 0 then
				result.is_array = true
				result[position == 1 and called:find("^mem[cm][po][yv]") and "writes" or "reads"] = true
			elseif callee and position and position > 0 and callee.params[position] then
				take(follow(by_name, options, callee, callee.params[position].name, seen))
			else
				result.stays = result.stays or (called or before:match("(%S*%s*%S*)%s*$") .. name .. after:sub(1, 20)):gsub("%s+", " ")
			end
		end
	end
	return result
end

-- -FLT_MAX: claims have no minus before a name.
local LOWEST = "-3.40282346638528860e38"

local function read_number(text)
	return tonumber((text:gsub("f$", ""))) and text:gsub("f$", "") or nil
end

-- The numbers that the source has names for: `#define NAME 24` or `#define NAME ( 24 )`.
local function names_of_numbers(files)
	local list = {}
	for _, file in ipairs(files) do
		for name, value in file.text:gmatch("\n#define ([%w_]+) %(?%s*(%-?[%d%.]+f?)%s*%)?%s*%f[\n/]") do
			list[name] = read_number(value)
		end
	end
	return list
end

return function(files, header, options, add, note)
	local list, by_name = functions_in(files)
	local numbers = names_of_numbers(files)
	-- The number that a constant, one after a minus, or a product of two of them stands for, as text for a claim.
	local function calculated(text)
		local product = 1
		local minus, rest = text:match("^%(?%s*(%-?)%s*(.-)%s*%)?$")
		for _, factor in ipairs(split(rest, "*")) do
			factor = factor:match("^%s*(.-)%s*$")
			local value = read_number(factor) or numbers[factor] or header:constant(factor)
			value = tonumber(value) or tonumber(type(value) == "table" and value.number)
			if not value then
				return nil
			end
			product = product * value
		end
		-- C rounds each step to a `float`, so not all of it is safe.
		return ("%.6f"):format((minus == "-" and -product or product) * (1 - 1e-6))
	end
	local largest = header:constant("FLT_MAX") and "FLT_MAX" or "3.40282346638528860e38"
	local smallest = header:constant("FLT_MIN") and "FLT_MIN" or "1.17549435082228751e-38"
	-- What holds for a type or one of its fields, wherever it's used: { low, high, place } by field, and claims that were told.
	local fields, field_order, told = {}, {}, {}
	for _, fn in ipairs(list) do
		local known = header.functions[fn.name]
		local params = known and not known.is_inline and known.type.params or nil
		if not params or #params ~= #fn.params or by_name[fn.name] ~= fn then
			continue
		end
		local place = fn.path .. ":" .. fn.line
		local names, by_param = {}, {}
		for index, param in ipairs(fn.params) do
			names[index], by_param[param.name] = param.name, param
		end
		local function tell(claim, at)
			add(fn.name, { unpack(names) }, fn.path .. ":" .. (at and line_of(fn.text, fn.from + at) or fn.line), { claim })
		end
		-- `def->base.hertz` as claims write it, if it begins with a parameter.
		local function path_of(text)
			local own = text:gsub("%->", "."):match("^[%w_%.]+$")
			-- What is in an id is only for the library.
			local type, is_in_id = options.type_of(fn, own or "")
			return own and type and not is_in_id and by_param[own:match("^[^.]+")] and own or nil
		end

		-- Which numbers -------------------------------------------------------------------------------------------------
		local ranges, order, asked = {}, {}, {}
		local function bound(path, side, value, at)
			local range = ranges[path]
			if not range then
				range = { at = at }
				ranges[path], order[#order + 1] = range, path
			end
			range[side] = value
		end
		local atom
		function atom(text, at)
			text = text:gsub("%->", ".")
			local called, argument = text:match("^([%w_]+)(%b())$")
			local inner = called and by_name[called]
			local alone = inner and #inner.params == 1 and inner.body:match("^%s*return ([^;]*);%s*$")
			if alone and not options.finite[called] and not header.functions[called] and not alone:find("||", 1, true) then
				-- What it says is a condition for the parameter too.
				local own = argument:sub(2, -2):match("^%s*&?%s*(.-)%s*$")
				for _, one in ipairs(split(alone:gsub("%f[%w_]" .. inner.params[1].name .. "%f[^%w_]", own), "&&")) do
					atom(one, at)
				end
				return
			end
			local path = argument and path_of(argument:sub(2, -2):match("^%s*&?%s*(.-)%s*$"))
			if called and options.finite[called] then
				return
			elseif called and path and header.functions[called] and not header.functions[called].is_inline then
				local claim = "is_checked_by(" .. options.type_of(fn, path).label .. ", " .. called .. ")"
				if not told[claim] then
					told[claim] = true
					add("", {}, fn.path .. ":" .. line_of(fn.text, fn.from + at), { claim })
				end
				return
			end
			local left, sign, right = text:match("^(.-)%s*([<>!=]=?)%s*(.-)$")
			for _, one in ipairs(options.fields) do
				if left == one.field and (sign == "==" or sign == "!=") and header:constant(right) then
					for _, param in ipairs(fn.params) do
						if param.type == one.from then
							local values = { right }
							if sign == "!=" then
								values = {}
								for _, name in ipairs(one.all) do
									values[#values + 1] = name ~= right and name or nil
								end
							end
							tell("is_only_for(" .. param.name .. ", " .. one.question .. ", " .. table.concat(values, ", ") .. ")", at)
							return
						end
					end
				end
			end
			if left and (read_number(left) or header:constant(left)) then
				left, right = right, left
				sign = sign:gsub("[<>]", { ["<"] = ">", [">"] = "<" })
			end
			path = left and path_of(left)
			if left and not path_of(left) and path_of(right) then
				left, right = right, left
				sign = sign:gsub("[<>]", { ["<"] = ">", [">"] = "<" })
				path = path_of(left)
			end
			local value = right and (read_number(right) or header:constant(right) and right or numbers[right] or calculated(right))
			if path and value and sign ~= "==" and sign ~= "!=" and sign ~= "" then
				local is_whole = options.type_of(fn, path).kind ~= "float"
				if sign == ">" then
					value = is_whole and tostring(tonumber(value) + 1) or tonumber(value) == 0 and smallest or nil
				elseif sign == "<" then
					value = is_whole and tonumber(value) and tostring(tonumber(value) - 1) or nil
				end
				if value then
					bound(path, sign:find(">") and "low" or "high", value, at)
					return
				end
			elseif path and right and path_of(right) and (sign == "<=" or sign == ">=") then
				local other = path_of(right)
				tell("is_at_most(" .. (sign == "<=" and path .. ", " .. other or other .. ", " .. path) .. ")", at)
				return
			end
			local about = false
			for word in text:gmatch("[%a_][%w_]*") do
				about = about or by_param[word] ~= nil
			end
			if about then
				note(fn.path .. ":" .. line_of(fn.text, fn.from + at), fn.name .. ": " .. text)
			end
		end
		-- Also of the functions that it passes its parameters on to, as long as nothing decides whether it does.
		local function conditions(from, renamed, at, depth)
			for own, macro, inside in from.body:gmatch("\n\t()([%w_]+)(%b())") do
				if options.macros[macro] then
					local condition = split(inside:sub(2, -2), ",")[1]
					local is_ours = from == fn
					condition = condition:gsub("[%w_%.]*>?[%w_]+", function(word)
						if from ~= fn and not word:find("^[%.>]") and renamed[word:match("^[%w_]+")] then
							is_ours = true
							return (word:gsub("^[%w_]+", renamed[word:match("^[%w_]+")]))
						end
					end)
					if is_ours then
						asked[#asked + 1] = { at = at or own, condition = condition }
					end
				end
			end
			for own, called, inside in from.body:gmatch("\n\t()[^\t\n{}#]-([%w_]+)(%b())") do
				local callee = by_name[called]
				if callee and callee ~= from and depth < 3 and not options.macros[called] and not options.finite[called] then
					local names_there, any = {}, false
					for index, argument in ipairs(split(inside:sub(2, -2), ",")) do
						local word = argument:match("^&?([%w_]+)$")
						local ours = word and (from == fn and by_param[word] and word or from ~= fn and renamed[word])
						if ours and callee.params[index] then
							names_there[callee.params[index].name], any = ours, true
						end
					end
					if any then
						conditions(callee, names_there, at or own, depth + 1)
					end
				end
			end
		end
		conditions(fn, {}, nil, 0)
		for _, one in ipairs(asked) do
			local at, condition = one.at, one.condition
			do
				if condition:find("||", 1, true) then
					note(fn.path .. ":" .. line_of(fn.text, fn.from + at), fn.name .. ": " .. condition)
				else
					for _, one in ipairs(split(condition, "&&")) do
						atom(one, at)
					end
				end
			end
		end
		for _, path in ipairs(order) do
			local range = ranges[path]
			local type, _, owner = options.type_of(fn, path)
			local is_float = type.kind == "float"
			if not is_float and not (range.low and range.high) then
				-- How far it may go in the other direction isn't said.
				note(place, fn.name .. ": " .. path .. " has one limit: " .. (range.low or range.high))
				continue
			end
			if owner then
				local field = owner .. "." .. path:match("[^.]+$")
				local all = fields[field]
				if not all then
					all = { place = fn.path .. ":" .. line_of(fn.text, fn.from + range.at) }
					fields[field], field_order[#field_order + 1] = all, field
				end
				-- The narrowest that any function asks for.
				if range.low and (not all.low or tonumber(range.low) and tonumber(range.low) > (tonumber(all.low) or -math.huge)
					or all.low == "0.0" and range.low == smallest) then
					all.low = range.low
				end
				if range.high and (not all.high or tonumber(range.high) and tonumber(range.high) < (tonumber(all.high) or math.huge)) then
					all.high = range.high
				end
				continue
			end
			tell("is_between(" .. path .. ", " .. (range.low or LOWEST) .. ", "
				.. (range.high or largest) .. ")", range.at)
		end
		for _, kind in ipairs(options.kinds) do
			for at, inside in fn.body:gmatch("()%f[%w_]" .. kind.call .. "(%b())") do
				local arguments = split(inside:sub(2, -2), ",")
				if by_param[arguments[1]] and header:constant(arguments[2] or "") then
					tell("is_only_for(" .. arguments[1] .. ", " .. kind.question .. ", " .. arguments[2] .. ")", at)
				end
			end
		end

		-- Addresses ----------------------------------------------------------------------------------------------------
		for index, param in ipairs(fn.params) do
			local target = options.resolve(params[index].type)
			local to = target.kind == "pointer" and target.to and options.resolve(target.to)
			if to and to.kind ~= "function" then
				local use = follow(by_name, options, fn, param.name, {})
				if use.stays then
					note(place, fn.name .. ": " .. param.name .. " may stay: " .. use.stays)
				else
					tell("keeps_nothing(" .. param.name .. ")")
				end
				if to.kind == "record" and not to.record.is_complete or to.kind == "void" then
					-- An object, or anything.
				elseif use.is_array or use.stays then
					note(place, fn.name .. ": " .. param.name .. " may be an array")
				else
					tell("is_one(" .. param.name .. ")")
				end
				if not params[index].type.to.const and use.whole and not use.reads and not use.stays then
					tell("only_writes(" .. param.name .. ")")
				end
			end
		end

		-- Failures -----------------------------------------------------------------------------------------------------
		local result = options.resolve(known.type.to)
		if options.ids[known.type.to.name] then
			-- None is one that is zero.
		elseif result.kind == "integer" or result.kind == "float" or result.kind == "record" then
			local returns, first = 0, ""
			local function count(from, depth)
				local possible = from.body
				for _, text in ipairs(options.impossible) do
					possible = possible:gsub("if %( " .. escape(text) .. " %)%s*(%b{})", "")
				end
				for one in possible:gmatch("%f[%w_]return%f[^%w_]([^;]*);") do
					local callee = by_name[one:match("^%s*([%w_]+)%(") or ""]
					if callee and callee ~= from and depth < 3 then
						count(callee, depth + 1)
					else
						returns, first = returns + 1, first .. " " .. one:gsub("%s+", " ")
					end
				end
			end
			count(fn, 0)
			-- Several with the same variable: what came out is in it.
			local variable = first:match("^ +([%a_][%w_]*)")
			for one in first:gmatch("%S+") do
				variable = one == variable and variable or nil
			end
			if returns == 1 or variable then
				tell("never_fails()")
			else
				note(place, fn.name .. ": returns" .. first)
			end
		end
	end
	for _, field in ipairs(field_order) do
		local all = fields[field]
		add("", {}, all.place, { "is_between(" .. field .. ", " .. (all.low or LOWEST) .. ", "
			.. (all.high or largest) .. ")" })
	end
end
