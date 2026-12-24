-- mistakes_test.lua <programs> [number]: puts mistakes into the translation, one at a time (or only this one), and
-- fails unless the random programs, right ones and ones with a fault, notice each within so many programs.
local outside = ...
local both_with = require("tests.both")
local generics = require("tests.generics")
local programs = require("tests.programs")

-- { what is wrong, file, the source it replaces, which has to be there exactly once, what it puts there }
local MISTAKES = {
	{ "a local that is captured and assigned is no variable", "translate.lua",
		"return found and found.captured and #found.assigns > 0", "return false" },
	{ "`x + f()` reads a captured x first", "translate.lua",
		"if binding and binding.ref and binding.func == now.frame.func then\n\t\t\treturn function()",
		"if false then\n\t\t\treturn function()" },
	{ "`x + f()` reads x late even if x belongs to an outer function", "translate.lua",
		"if binding and binding.ref and binding.func == now.frame.func then\n\t\t\treturn function()",
		"if binding and binding.ref then\n\t\t\treturn function()" },
	{ "a Boolean is taken to be true", "translate.lua",
		"if can_be_false(inner) then", "if false then" },
	{ "both branches of a test for truth are the wrong way around", "translate.lua",
		'split({ kind = "If", test = holds }, "yes", "no")', 'split({ kind = "If", test = holds }, "no", "yes")' },
	{ "`??` also replaces false", "translate.lua",
		"local atom, found = value(node.left, hint)\n\t\t\tby_none(atom, found, function()",
		"local atom, found = value(node.left, hint)\n\t\t\tif found.kind == 'Optional' and found.of == BOOLEAN then "
			.. "local whole = tested_value({ type = 'Binary', op = 'or', left = node.left, right = node.right, from = node.from, "
			.. "to = node.to }, hint) jump(label, { atom = whole, type = BOOLEAN }) return start(label, hint) end\n"
			.. "\t\t\tby_none(atom, found, function()" },
	{ "`==` and `~=` with nil are swapped", "translate.lua",
		"local equal, different = flipped(yes, true), flipped(no, false)\n",
		"local different, equal = flipped(yes, true), flipped(no, false)\n" },
	{ "`~=` is `==`", "translate.lua",
		'if op == "~=" then\n\t\t\t\treturn operator("equal"', 'if false then\n\t\t\t\treturn operator("equal"' },
	{ "`not` in a test does nothing", "translate.lua",
		"test(node.operand, flipped(no, false), flipped(yes, true))", "test(node.operand, flipped(yes, true), flipped(no, false))" },
	{ "a test for a tag takes the other case", "translate.lua",
		"arrive(case.parts[key].value == node.right.value and equal or different)",
		"arrive(case.parts[key].value ~= node.right.value and equal or different)" },
	{ "a test leaves the type as it was", "translate.lua",
		"\t\tif declaration then\n\t\t\tnow.env[declaration] = { atom = atom, type = found, origin = now.env[declaration].origin }",
		"\t\tif false then\n\t\t\tnow.env[declaration] = { atom = atom, type = found, origin = now.env[declaration].origin }" },
	{ "where the test fails, the local is there, too", "translate.lua",
		"by_none(atom, found, function()\n\t\t\tarrive(missing)",
		"by_none(atom, found, function()\n\t\t\tnarrow(declaration, { none = NIL }, strip_optional(found))\n\t\t\tarrive(missing)" },
	{ "what a test showed outlives an assignment", "translate.lua",
		"\t\telse\n\t\t\tnow.env[declaration] = { atom = atom, type = found, origin = {} }\n\t\tend\n\tend\n\n\t-- Evaluates the parts",
		"\t\telse\n\t\t\tnow.env[declaration] = { atom = atom, type = strip_optional(found), origin = {} }\n\t\tend\n\tend\n\n"
			.. "\t-- Evaluates the parts" },
	{ "a loop doesn't know which locals it assigns", "translate.lua",
		"if env[declaration] and env[declaration].atom then", "if false then" },
	{ "a loop learns no type from its rounds", "translate.lua",
		"if not learn(loop.node, declaration, binding.type, loop.node) then", "if false then" },
	{ "a local after an `if` has the value of its first branch", "translate.lua",
		"differs = differs or binding.atom ~= before.atom", "differs = false" },
	{ "a branch hands on its locals in another order", "translate.lua",
		"local value = values[index]\n", "local value = values[#edges - index + 1]\n" },
	{ "targets are assigned from the first to the last", "translate.lua",
		"for position = #targets, 1, -1 do", "for position = 1, #targets do" },
	{ "`u[i], i = ...` reads i when it stores", "translate.lua",
		"\t\t\t\t\tbefore.freeze()\n", "" },
	{ "`t[k] = f()` reads k first", "translate.lua",
		"\t\t\tread_key = operand(node.key)\n",
		"\t\t\tlocal early, early_type = value(node.key)\n\t\t\tread_key = function() return early, early_type end\n" },
	{ "assigning nil keeps the key", "translate.lua",
		'call({ library = "map.remove" }, { object_atom, key_atom }, {}, type_args, node)\n', "\n" },
	{ "the loop variable is the same variable in each round", "translate.lua",
		"bind(node.var, round, NUMBER, nil, node.var)", "bind(node.var, first, NUMBER, nil, node.var)" },
	{ "`for` adds 1 whatever the step is", "translate.lua",
		'operator("+", { round, step }, NUMBER)', 'operator("+", { round, { constant = 1 } }, NUMBER)' },
	{ "`continue` leaves the loop", "translate.lua",
		"now.loops[#now.loops].continue()\n", "jump(now.loops[#now.loops].leave)\n" },
	{ "`break` starts the next round", "translate.lua",
		"jump(now.loops[#now.loops].leave)\n\t\tend,\n\t\tContinue", "now.loops[#now.loops].continue()\n\t\tend,\n\t\tContinue" },
	{ "`repeat` tests the opposite", "translate.lua",
		"test(node.test, { label = leave }, { label = again })", "test(node.test, { label = again }, { label = leave })" },
	{ "`ipairs` starts at 2", "translate.lua",
		"{ atom = { constant = 1 }, type = NUMBER })\n\t\t\tlocal got", "{ atom = { constant = 2 }, type = NUMBER })\n\t\t\tlocal got" },
	{ "the first two results of a call are swapped", "translate.lua",
		"\t\tfor index, var in ipairs(vars) do\n\t\t\tresults[index] = { atom = var, type = var.type, node = node }",
		"\t\tif #vars > 1 then vars[1], vars[2] = vars[2], vars[1] end\n"
			.. "\t\tfor index, var in ipairs(vars) do\n\t\t\tresults[index] = { atom = var, type = var.type, node = node }" },
	{ "a call at the end of a list gives one value", "translate.lua",
		"\t\t\t\t\tlist[#list + 1] = result\n", "\t\t\t\t\tlist[index] = list[index] or result\n" },
	{ "a missing result isn't noticed", "translate.lua",
		"local given = list[index] or { atom = { none = NIL }, type = NIL, node = node }\n\t\t\tatoms[index] = convert(",
		"local given = list[index] or { atom = { none = NIL }, type = UNKNOWN, node = node }\n\t\t\tatoms[index] = convert(" },
	{ "an argument that may be missing is let through", "translate.lua",
		'report(node, what .. "this may be missing: expected " .. show(to) .. ", got " .. show(from))', "" },
	{ "a wrong type is let through", "translate.lua",
		'report(node, what .. "expected " .. show(to) .. ", got " .. show(from))\n\t\tend\n\t\treturn atom', "end\n\t\treturn atom" },
	{ "`?.` on a captured local isn't refused", "translate.lua",
		"if binding and binding.ref then\n\t\t\treport(object", "if false then\n\t\t\treport(object" },
	{ "a tag can be assigned", "translate.lua",
		[[report(node, "'" .. key .. "' of " .. show(owner_type) .. " can't be assigned")]], "" },
	{ "`for` counts from its limit to its start", "translate.lua",
		"local first, limit = number(node.start), number(node.limit)", "local limit, first = number(node.start), number(node.limit)" },
	{ "a definition can be used before it is there", "translate.lua",
		"\t\tif definition.var then\n\t\t\treturn true\n\t\tend\n", "\t\tdefinition.var = definition.var or new_var(definition.name, "
			.. "definition_type(definition))\n\t\tif definition.var then\n\t\t\treturn true\n\t\tend\n" },
	{ "a function runs where the file that defines it is required again", "translate.lua",
		"elseif file.export then\n\t\t\treturn file.export\n", "elseif false then\n\t\t\treturn file.export\n" },
	{ "`..=` reads its local late", "translate.lua",
		'elseif node.op == ".." then\n\t\t\t\t\tlocal atom', 'elseif false then\n\t\t\t\t\tlocal atom' },
	{ "`..` reads a captured local late", "translate.lua",
		'elseif op == ".." then\n\t\t\tlocal left, left_type = value(node.left)\n\t\t\tlocal right, right_type = value(node.right)\n',
		'elseif op == ".." then\n\t\t\tlocal late = operand(node.left)\n\t\t\tlocal right, right_type = value(node.right)\n'
			.. '\t\t\tlocal left, left_type = late()\n' },
	{ "a list of children goes where one of parents is wanted", "translate.lua",
		'report(node, what .. "expected " .. show(to) .. ", got " .. show(from))',
		'if not (from.kind == "Map" and to.kind == "Map") then report(node, what .. "expected " .. show(to) .. ", got " .. show(from)) end' },
	{ "locals of functions inside don't count as captured", "locals.lua",
		"found.captured = found.captured or found.func ~= func", "found.captured = false" },
}

local GLOBALS = { assert = assert, error = error, getmetatable = getmetatable, ipairs = ipairs, next = next, pairs = pairs,
	pcall = pcall, select = select, setmetatable = setmetatable, tonumber = tonumber, tostring = tostring, type = type,
	unpack = unpack, math = math, string = string, table = table, bit = bit }

-- The files that no mistake is put into, so that all copies of the translation share them.
local SHARED = { annotations = require("annotations"), core = require("core"), syntax = require("syntax"),
	unwritten = require("unwritten") }

local function broken(mistake)
	local loaded, globals = {}, {}
	for name, value in pairs(GLOBALS) do
		globals[name] = value
	end
	function globals.require(name)
		if SHARED[name] then
			return SHARED[name]
		end
		if not loaded[name] then
			local source = outside.read(outside.directory .. "/" .. name .. ".lua")
			if mistake[2] == name .. ".lua" then
				local from, to = source:find(mistake[3], 1, true)
				assert(from and not source:find(mistake[3], to + 1, true), "not there exactly once: " .. mistake[1])
				source = source:sub(1, from - 1) .. mistake[4] .. source:sub(to + 1)
			end
			loaded[name] = outside.load_text(source, name, globals)()
		end
		return loaded[name]
	end
	return globals.require("typecheck")
end

local function short(text)
	return (text:gsub("%s+", " "):sub(1, 110))
end

-- How the tests notice it, or nothing. refusals: programs that are right without the mistake, and are refused
local function noticed(run, right, count)
	local refusals = 0
	for number = 1, count do
		local random = outside.random(number)
		local sources, _, faults = programs(random)(0, true)
		local outcome = run(sources, generics)
		if outcome.crash then
			return number, "crash: " .. outcome.crash
		elseif outcome.difference then
			return number, "disagrees: " .. outcome.difference
		elseif outcome.core then
			return number, "the core refuses it: " .. outcome.core
		elseif outcome.broken then
			return number, "the translation fails: " .. outcome.broken
		elseif outcome.passed and #faults > 0 then
			local fault = faults[random(#faults)]
			local from, to = sources[fault.name]:find(fault.marker, 1, true)
			sources[fault.name] = sources[fault.name]:sub(1, from - 1) .. fault.text .. sources[fault.name]:sub(to + 1)
			outcome = run(sources, generics)
			if outcome.passed then
				return number, "a fault passes: " .. fault.feature
			elseif outcome.core then
				return number, "the core refuses a fault: " .. outcome.core
			end
		elseif not outcome.passed and refusals < 20 and right(sources, generics).passed then
			refusals = refusals + 1
			if refusals == 20 then
				return number, "refuses 20 right programs, such as: " .. outcome.text
			end
		end
	end
	return nil
end

local count, only = tonumber(outside.arguments[1]), tonumber(outside.arguments[2])
local right = both_with(outside)
local tried, missed = 0, 0
for number, mistake in ipairs(MISTAKES) do
	if not only or only == number then
		tried = tried + 1
		local after, how = noticed(both_with(outside, broken(mistake)), right, count)
		if not after then
			missed = missed + 1
		end
		outside.print(("%s %2d %s: %s"):format(after and "ok  " or "FAIL", number, mistake[1],
			after and "program " .. after .. ", " .. short(how) or "not noticed"))
	end
end
outside.print(("%d mistakes in the translation, %d not noticed"):format(tried, missed))
return missed == 0
