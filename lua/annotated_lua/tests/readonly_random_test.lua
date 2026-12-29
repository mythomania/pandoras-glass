-- readonly_random_test.lua <seed> <programs> [show]: random programs whose annotations say `Mutable` in some places and not in others. Those that the checker accepts are run, with
-- every stated place watched: whoever changes something that they have through a readonly one, or finds a List(Leaf) in what should be a List(Wide), shows a hole.
-- Each is checked as it is, and with the `Mutable` that find_mutable.lua would write into it, which has to be enough.
-- show: prints the programs with a hole or where that isn't enough
local outside = ...
local readonly = require("annotated_lua.readonly")
local run = require("annotated_lua.tests.runner")(outside)
local seed, count, shows = tonumber(outside.arguments[1]) or 1, tonumber(outside.arguments[2]) or 300, outside.arguments[3] == "show"
local RUNS = 40

-- A type at a place: { kind, item?, params?, result?, is_mutable }. kind: "Leaf", "Wide", "Node", "Class", "List", "Box" or "Function"
-- prefix: what a constructor of the other file is called with
local function text_of(type, add, prefix)
	if type.is_mutable then add("Mutable(") end
	type.from = add()
	if type.item then
		add((type.kind == "Box" and prefix or "") .. type.kind .. "(")
		text_of(type.item, add, prefix)
		add(")")
	elseif type.kind == "Function" then
		add("Function({ ")
		for index, param in ipairs(type.params) do
			if index > 1 then add(", ") end
			text_of(param, add, prefix)
		end
		add(type.result and " }, { " or " }, {")
		if type.result then text_of(type.result, add, prefix) end
		add(type.result and " })" or "})")
	else
		add(type.kind == "Class" and "C" or type.kind)
	end
	type.to = add() - 1
	if type.is_mutable then add(")") end
end

-- What runs in place of a table that is somewhere: it checks what that place says. fields: what Node declares
local function watcher(fields)
	local behind = setmetatable({}, { __mode = "k" })
	local watch
	local function part_of(type, key)
		if type.kind == "List" and tonumber(key) or type.kind == "Box" and key == "value" then return type.item end
		return type.kind == "Node" and fields[key] or nil
	end
	function watch(type, value, is_readonly)
		if value == nil then
			return nil
		elseif type.kind == "Function" then
			return function(...)
				local given = { ... }
				for index, param in ipairs(type.params) do given[index] = watch(param, given[index]) end
				local result = value(unpack(given, 1, #type.params))
				return type.result and watch(type.result, result)
			end
		end
		is_readonly = is_readonly or not type.is_mutable
		local proxy = setmetatable({}, { __index = function(_, key)
			local part, found = part_of(type, key), value[key]
			if part and part.kind == "Function" then return watch(part, found) end
			if part then return watch(part, found, is_readonly) end
			-- The class says nothing of its fields.
			return (tostring(found):find("^table") and is_readonly) and watch({ kind = "?", is_mutable = true }, found, true) or found
		end, __newindex = function(_, key, new)
			if is_readonly then error("HOLE: changes what is readonly", 0) end
			local part = part_of(type, key)
			value[key] = part and watch(part, new) or new
		end })
		behind[proxy] = value
		return proxy
	end
	local function plain(value)
		while behind[value] do value = behind[value] end
		return value
	end
	return watch, plain
end

local function program(random)
	local function chance(percent) return random(100) <= percent end
	local function pick(list) return list[random(#list)] end
	local usual = pick({ 30, 60, 85 })
	local function type_of(kind, item)
		local type = { kind = kind, is_mutable = chance(usual) }
		if kind == "List" or kind == "Box" then type.item = type_of(item or (kind == "List" and chance(25) and "Wide" or "Leaf")) end
		return type
	end
	local function function_type(params, result) return { kind = "Function", params = params, result = result, is_mutable = false } end
	local function any_type()
		return type_of(pick({ "Leaf", "Leaf", "Wide", "List", "List", "Node", "Box", "Class" }))
	end
	local fields = { leaf = type_of("Leaf"), list = type_of("List"), on = function_type({ type_of("Leaf") }), get = function_type({}, type_of("Leaf")) }
	local has_files = chance(40)
	-- Pieces: texts and types. Of the checked file, and what runs: W[n] is the n-th type.
	local files, watched = { main = { checked = {}, running = {} }, other = { checked = {}, running = {} } }, {}
	local at, depth, fresh, budget = files.other, 0, 0, 14 + random(22)
	local function add(...)
		for _, piece in ipairs({ ... }) do at.checked[#at.checked + 1] = piece end
		at.checked[#at.checked + 1] = "\n"
	end
	local function runs(text) at.running[#at.running + 1] = text end
	local function both(text) add(text) runs(text) end
	local function through(type, name)
		watched[#watched + 1] = type
		return ("W(%d, %s)"):format(#watched, name)
	end
	local function name_of(prefix)
		fresh = fresh + 1
		return prefix .. fresh
	end
	add("--: Leaf = { at = Number }")
	add("--: Wide = { at = Number, extra = Number }")
	add("--: extends(Wide, Leaf)")
	add("--: Node = { leaf = ", fields.leaf, ", list = ", fields.list, ", on = ", fields.on, ", get = ", fields.get, " }")
	add("--: function Box(T) return { value = T } end")
	-- What each file has. of: where Box is declared
	local function helpers(of)
	add("local function any() return tonumber('1') == 1 end")
	add("local function same(x) return x end")
	add("local function boxed(x) return { value = x } end\n--: is_function(boxed, { T }, { Mutable(" .. of .. "Box(T)) })")
	add("local function opened(b) return b.value end\n--: is_function(opened, { " .. of .. "Box(T) }, { T })")
	add("local function fill(b, x) b.value = x end\n--: is_function(fill, { Mutable(" .. of .. "Box(T)), T }, {})")
	add("local function first(l) return l[1] end\n--: is_function(first, { List(T) }, { Optional(T) })")
	add("local function push(l, x) l[#l + 1] = x end\n--: is_function(push, { Mutable(List(T)), T }, {})")
	runs("local function same(x) return x end local function boxed(x) return { value = x } end local function opened(b) return b.value end local function fill(b, x) b.value = x end local function first(l) return l[1] end")
	end
	helpers("")
	both("local C = {}")
	both("C.__index = C")
	both("function C.new(leaf, list) return setmetatable({ leaf = leaf, list = list, n = 0 }, C) end")
	local way = random(4)
	both(way == 1 and "function C:hit() self.n = 1 end" or way == 2 and "function C:hit() self.leaf.at = 2 end" or way == 3 and "function C:hit() self:other() end" or "function C:hit() local own = self own.n = 3 end")
	both(chance(50) and "function C:other() self.n = 2 end" or "function C:other() return self.n end")
	both("function C:give() return self.leaf end")
	both("function C:me() return self end")
	both("function C:put(leaf) self.leaf = leaf end")

	local statements
	-- names: { name, type }[], of which only the kind of the type and of its items is used
	local function of_kind(names, kind, item)
		local found = {}
		for _, one in ipairs(names) do
			if one.kind == kind and (not item or one.item == item) then found[#found + 1] = one.name end
			if kind == "Leaf" then
				if one.kind == "Wide" and chance(30) then found[#found + 1] = one.name end
				if one.kind == "Node" then found[#found + 1] = one.name .. (chance(50) and ".leaf" or ".get()") end
				if one.kind == "Class" then found[#found + 1] = one.name .. (chance(50) and ".leaf" or ":give()") end
				if one.kind == "Box" then found[#found + 1] = chance(50) and one.name .. ".value" or ("opened(%s)"):format(one.name) end
			elseif kind == "List" and one.kind == "Node" and item == fields.list.item.kind then
				found[#found + 1] = one.name .. ".list"
			elseif kind == "List" and item == "Leaf" and one.kind == "List" and one.item == "Wide" and chance(15) then
				found[#found + 1] = one.name
			elseif kind == "Class" and one.kind == "Class" then
				found[#found + 1] = one.name .. ":me()"
			end
		end
		local name = #found > 0 and pick(found)
		if name and chance(12) then name = ("same(%s)"):format(name) end
		if name and #found > 1 and chance(10) then name = ("(any() ? same(%s) : same(%s))"):format(name, pick(found)) end
		return name
	end
	local function new(names, kind, item, says)
		local name = name_of("v")
		local leaf = (kind == "Node" or kind == "Class" or kind == "Box" or kind == "List") and (of_kind(names, item == "Wide" and "Wide" or "Leaf") or new(names, item == "Wide" and "Wide" or "Leaf"))
		if kind == "Leaf" then both(("local %s = { at = 1 }"):format(name))
		elseif kind == "Wide" then both(("local %s = { at = 1, extra = 2 }"):format(name))
		elseif kind == "List" then both(("local %s = { %s }"):format(name, chance(75) and leaf or ""))
		elseif kind == "Box" then both(("local %s = %s"):format(name, chance(50) and ("boxed(%s)"):format(leaf) or ("{ value = %s }"):format(leaf)))
		elseif kind == "Class" then both(("local %s = %s(%s%s)"):format(name, at == files.main and has_files and "other.made" or "C.new", leaf, at == files.main and has_files and "" or ", {}"))
		else
			local list = of_kind(names, "List", fields.list.item.kind) or new(names, "List", fields.list.item.kind)
			both(("local %s = { leaf = %s, list = %s, on = function(x) %s end, get = function() return %s end }"):format(name, leaf, list,
				chance(40) and "x.at = 5" or "return", of_kind(names, "Leaf") or leaf))
		end
		if says ~= false and kind ~= "Class" then
			local type = type_of(kind, item)
			add(("--: is(%s, "):format(name), type, ")")
			-- Leaf is a table of Node's.
		end
		names[#names + 1] = { name = name, kind = kind, item = item }
		return name
	end
	local functions = {}
	local function item_of(kind) return (kind == "List" or kind == "Box") and (kind == "List" and chance(25) and "Wide" or "Leaf") or nil end
	local function some(names, kind, item) return of_kind(names, kind, item) or new(names, kind, item) end
	local function block(names, budget_of)
		local inner = { unpack(names) }
		depth = depth + 1
		statements(inner, budget_of)
		depth = depth - 1
	end
	local function statement(names)
		local what = random(26)
		budget = budget - 1
		if what <= 4 then
			both(some(names, "Leaf"):gsub("^%(.*%)$", function(whole) return "same" .. whole end) .. ".at = 3")
		elseif what == 5 then
			local wide = some(names, "Wide")
			both(("local %s = %s.extra + 1"):format(name_of("z"), wide:sub(1, 1) == "(" and "same" .. wide or wide))
		elseif what == 6 then
			local node = new(names, "Node")
			names[#names].item = nil
			both(("%s.leaf = %s"):format(node, some(names, "Leaf")))
		elseif what == 7 or what == 8 then
			local nodes = {}
			for _, one in ipairs(names) do if one.kind == "Node" or one.kind == "Class" or one.kind == "Box" then nodes[#nodes + 1] = one end end
			local one = #nodes > 0 and pick(nodes)
			if not one then return end
			if one.kind == "Class" then both(chance(50) and ("%s:put(%s)"):format(one.name, some(names, "Leaf")) or one.name .. ":hit()")
			elseif one.kind == "Box" then both(chance(50) and ("%s.value = %s"):format(one.name, some(names, "Leaf")) or ("fill(%s, %s)"):format(one.name, some(names, "Leaf")))
			elseif chance(40) then both(("%s.list = %s"):format(one.name, some(names, "List", fields.list.item.kind)))
			elseif chance(50) then both(("%s.on(%s)"):format(one.name, some(names, "Leaf")))
			else both(("%s.leaf = %s"):format(one.name, some(names, "Leaf"))) end
		elseif what <= 11 then
			local item = item_of("List")
			local list = some(names, "List", item)
			both(chance(50) and ("push(%s, %s)"):format(list, some(names, item)) or ("%s[1] = %s"):format(list:sub(1, 1) == "(" and "same" .. list or list, some(names, item)))
		elseif what <= 14 then
			local kind = pick({ "Leaf", "Leaf", "Wide", "List", "Box", "Class", "Node" })
			local item = item_of(kind)
			local from, name = some(names, kind, item), name_of("v")
			both(("local %s = %s"):format(name, from))
			if chance(60) and not (kind == "Class" and at == files.main and has_files) then add(("--: is(%s, "):format(name), type_of(kind, item), ")") end
			names[#names + 1] = { name = name, kind = kind, item = item }
		elseif what <= 16 then
			local one = pick(names)
			if one and one.name:find("^v") then
				both(("%s = %s"):format(one.name, some(names, one.kind, one.item)))
			end
		elseif what <= 19 and #functions > 0 then
			local func, given = pick(functions), {}
			for _, param in ipairs(func.params) do given[#given + 1] = some(names, param.kind, param.item) end
			local call = ("%s(%s)"):format(at == files.main and func.outer or func.name, table.concat(given, ", "))
			if func.result then
				local name = name_of("v")
				both(("local %s = %s"):format(name, call))
				names[#names + 1] = { name = name, kind = func.result.kind, item = func.result.item }
			else both(call) end
		elseif what == 20 then
			new(names, pick({ "Leaf", "Wide", "Node", "Box", "Class" }))
		elseif depth < 3 then
			if what <= 22 then
				local item, name = item_of("List"), name_of("i")
				local list = some(names, "List", item)
				if chance(50) then both(("for _, %s in ipairs(%s) do"):format(name, list))
				else both(("local %s = first(%s) if %s then"):format(name, list, name)) end
				local inner = { unpack(names) }
				inner[#inner + 1] = { name = name, kind = item }
				both("do")
				block(inner, 1 + random(2))
				both("end end")
			elseif what <= 24 then
				both(pick({ "if any() then", "for _ = 1, 2 do" }))
				block(names, 1 + random(3))
				both("end")
			else
				local name = name_of("g")
				both(("local function %s()"):format(name))
				block(names, 1 + random(3))
				both("end")
				both(name .. "()")
			end
		end
	end
	function statements(names, most)
		for _ = 1, most do
			if budget > 0 then statement(names) end
		end
	end

	both("local M = {}")
	for _ = 1, 1 + random(3) do
		local func = { name = name_of("f"), params = {}, result = chance(50) and any_type() or nil, how = pick({ "signature", "signature", "both", "is", "none" }) }
		local names = {}
		for index = 1, random(3) do
			local type = any_type()
			func.params[index] = { type = type, kind = type.kind, item = type.item and type.item.kind }
			names[index] = { name = name_of("v"), kind = type.kind, item = type.item and type.item.kind }
		end
		if func.result then func.result = { type = func.result, kind = func.result.kind, item = func.result.item and func.result.item.kind } end
		local heads = {}
		for index, one in ipairs(names) do heads[index] = one.name end
		func.outer = has_files and "other." .. func.name or func.name
		both(("local function %s(%s)"):format(func.name, table.concat(heads, ", ")))
		for index, one in ipairs(names) do
			local type = func.params[index].type
			-- What `both` says inside is only as good as the signature below.
			if func.how == "is" or func.how == "both" then add(("--: is(%s, "):format(one.name), func.how == "both" and type_of(type.kind, one.item) or type, ")") end
			if func.how ~= "none" then runs(("%s = %s"):format(one.name, through(type, one.name))) end
		end
		for _, one in ipairs(func.how == "none" and names or {}) do
			both(one.kind == "Leaf" and ("%s.at = 4"):format(one.name) or one.kind == "Wide" and ("local %s = %s.at + %s.extra"):format(name_of("z"), one.name, one.name)
				or one.kind == "Class" and one.name .. ":hit()" or one.kind == "List" and ("first(%s)"):format(one.name) or one.kind == "Box" and ("opened(%s)"):format(one.name) or one.name .. ".get()")
		end
		statements(names, 3 + random(4))
		if func.result then
			local value = some(names, func.result.kind, func.result.item)
			add("return " .. value)
			runs("return " .. ((func.how == "signature" or func.how == "both") and through(func.result.type, value) or value))
		end
		both("end")
		if func.how == "signature" or func.how == "both" then
			local pieces = { "--: is_function(" .. func.name .. ", { " }
			for index, param in ipairs(func.params) do
				if index > 1 then pieces[#pieces + 1] = ", " end
				pieces[#pieces + 1] = param.type
			end
			pieces[#pieces + 1] = " }, {"
			if func.result then pieces[#pieces + 1] = func.result.type end
			pieces[#pieces + 1] = "})"
			add(unpack(pieces))
		end
		functions[#functions + 1] = func
		if has_files then both(("M.%s = %s"):format(func.name, func.name)) end
	end
	if has_files then
		both("function M.made(leaf) return C.new(leaf, {}) end\n")
		both("return M")
		at = files.main
		both("local other = require('other')")
		add("--: local Leaf = other.Leaf\n--: local Wide = other.Wide\n--: local Node = other.Node")
		helpers("other.")
	end
	budget = 6 + random(12)
	statements({}, 6 + random(12))
	return { files = files, watched = watched, fields = fields, has_files = has_files }
end

-- The program's files, and where each type is in them
local function sources_of(made)
	local sources, places = {}, {}
	for name, file in pairs(made.files) do
		if #file.checked > 0 then
			local parts, length = {}, 0
			local function add(text)
				if text then parts[#parts + 1], length = text, length + #text end
				return length + 1
			end
			for _, piece in ipairs(file.checked) do
				if piece.kind then
					text_of(piece, add, made.has_files and name == "main" and "other." or "")
				else add(piece) end
			end
			sources[name] = table.concat(parts)
		end
	end
	if not made.has_files then sources = { main = sources.other .. (sources.main or "") } end
	local function note(name, type)
		places[name .. ":" .. type.from .. ":" .. type.to] = type
		for _, part in ipairs({ type.item or false, type.result or false, unpack(type.params or {}) }) do
			if part then note(name, part) end
		end
	end
	for name, file in pairs(made.files) do
		for _, piece in ipairs(file.checked) do
			if piece.kind then note(made.has_files and name or "main", piece) end
		end
	end
	return sources, places
end

-- -> what went wrong when it ran, or nil
local function problem_of(made, random)
	for _ = 1, RUNS do
		local watch, plain = watcher(made.fields)
		local loaded, steps = {}, 0
		local function load_file(name)
			local found = outside.globals()
			found.W = function(number, value) return watch(made.watched[number], value) end
			found.any = function()
				steps = steps + 1
				if steps > 200 then error("endless", 0) end
				return random(2) == 1
			end
			found.ipairs = function(list)
				local index, last = 0, #plain(list)
				return function()
					index = index + 1
					if index <= math.min(last, 5) then return index, list[index] end
				end
			end
			found.push = function(list, value) list[#plain(list) + 1] = value end
			found.require = function(other)
				loaded[other] = loaded[other] or load_file(other)()
				return loaded[other]
			end
			local file = made.files[name].running
			return outside.load_text(table.concat(not made.has_files and made.files.other.running or file, "\n"), name, found)
		end
		local good, message = outside.limited(100, function() return load_file("main")() end)
		if not good then
			message = tostring(message)
			if message:find("^HOLE") or message:find("extra") or message:find("arithmetic") then return message end
			if not (message:find("endless") or message:find("stack overflow") or message:find("too long")) then return "BROKEN: " .. message end
		end
	end
end

local holes, accepted, enough, others, plain_bad, wrong_without = 0, 0, 0, 0, 0, 0
for number = seed, seed + count - 1 do
	local made = program(outside.random(number))
	local sources, places = sources_of(made)
	local function look(what)
		readonly.mode = "check"
		local outcome = run(sources, true)
		readonly.mode = nil
		if outcome.broken then
			holes = holes + 1
			outside.print(("%d, %s: the checker failed: %s"):format(number, what, outcome.broken))
		elseif #outcome.errors == 0 then
			accepted = accepted + 1
			local problem = problem_of(made, outside.random(number))
			if problem then
				holes = holes + 1
				outside.print(("%d, %s: %s"):format(number, what, problem))
				if shows then outside.print((sources.other or "") .. "\n-- main\n" .. sources.main) end
			end
			return true
		elseif problem_of(made, outside.random(number)) then
			wrong_without = wrong_without + 1
		end
		return false, outcome
	end
	if run(sources, true).errors[1] then
		-- Not about what can't be changed.
		plain_bad = plain_bad + 1
	elseif not look("as it is") then
		readonly.mode = "infer"
		local first = #readonly.needed()
		run(sources, true)
		local needed = readonly.needed()
		readonly.mode = nil
		for index = first + 1, #needed do
			local place = needed[index].place
			local type = places[place.path:gsub("%.lua$", "") .. ":" .. place.from .. ":" .. place.to]
			if type then type.is_mutable = true end
		end
		sources, places = sources_of(made)
		local is_good, outcome = look("completed")
		if is_good then
			enough = enough + 1
		else
			local is_ours = false
			for _, one in ipairs(outcome and outcome.errors or {}) do is_ours = is_ours or one.message:find("readonly", 1, true) ~= nil end
			others = others + (is_ours and 1 or 0)
			if is_ours and shows then outside.print(("%d, not enough: %s\n%s\n-- main\n%s"):format(number, outcome.text, sources.other or "", sources.main)) end
		end
	end
end
outside.print(("%d programs: %d wrong in other ways, %d accepted and run, %d of them once completed; %d refused that do go wrong; %d that couldn't be completed; %d holes"):format(
	count, plain_bad, accepted, enough, wrong_without, others, holes))
return holes == 0
