-- mistakes_test.lua <programs> [number]: puts mistakes into the type checker, one at a time (or only this one), and
-- fails unless each is noticed: one in the translation by the random programs, right ones and ones with a fault, within
-- so many programs; one in what finds types that aren't written, or in what is kept, by the other tests. Number 0 is a
-- copy without a mistake, in which nothing may be noticed.
local outside = ...
local both_with = require("tests.both")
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
		"\t\tif declaration then\n\t\t\tlocal before", "\t\tif false then\n\t\t\tlocal before" },
	{ "where the test fails, the local is there, too", "translate.lua",
		"by_none(atom, found, function()\n\t\t\tarrive(missing)",
		"by_none(atom, found, function()\n\t\t\tnarrow(declaration, { none = NIL }, strip_optional(found))\n\t\t\tarrive(missing)" },
	{ "what a test showed outlives an assignment", "translate.lua",
		"set_binding(declaration, { atom = atom, type = found, origin = {}, node = given or node,",
		"set_binding(declaration, { atom = atom, type = strip_optional(found), origin = {}, node = given or node," },
	{ "a loop doesn't know which locals it assigns", "translate.lua",
		"if env[declaration] and env[declaration].atom then", "if false then" },
	{ "a loop learns no type from its rounds", "translate.lua",
		"if not learn(loop.node, declaration, binding.type, loop.node, binding) then", "if false then" },
	{ "a local after an `if` has the value of its first branch", "translate.lua",
		"if before and before.atom and binding.atom ~= before.atom then", "if false then" },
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
		"\t\tfor index, var in ipairs(vars) do\n\t\t\tresults[index] = {",
		"\t\tif #vars > 1 then vars[1], vars[2] = vars[2], vars[1] end\n"
			.. "\t\tfor index, var in ipairs(vars) do\n\t\t\tresults[index] = {" },
	{ "a call at the end of a list gives one value", "translate.lua",
		"count and math.max(count - #list, 1))) do\n\t\t\t\t\tlist[#list + 1] = result\n",
		"count and math.max(count - #list, 1))) do\n\t\t\t\t\tlist[index] = list[index] or result\n" },
	{ "a missing result isn't noticed", "translate.lua",
		"type = last and (last.any_number or last.type == UNKNOWN) and UNKNOWN\n\t\t\tor NIL", "type = UNKNOWN" },
	{ "an argument that may be missing is let through", "translate.lua",
		"report_wrong(from, to, node, wants, a, b, c)\n\t\treturn atom",
		'if from.kind ~= "Optional" then report_wrong(from, to, node, wants, a, b, c) end\n\t\treturn atom' },
	{ "a wrong type is let through", "translate.lua",
		"report_wrong(from, to, node, wants, a, b, c)\n\t\treturn atom",
		'if from.kind == "Optional" then report_wrong(from, to, node, wants, a, b, c) end\n\t\treturn atom' },
	{ "`?.` on a captured local isn't refused", "translate.lua",
		"if binding and binding.ref then\n\t\t\treport(object", "if false then\n\t\t\treport(object" },
	{ "a tag can be assigned", "translate.lua",
		'elseif written and (written.how == "tag" or written.how == "entry") then',
		'elseif written and written.how == "tag" then\n\t\t\t\telseif written and written.how == "entry" then' },
	{ "`for` counts from its limit to its start", "translate.lua",
		"local first, limit = number(node.start), number(node.limit)", "local limit, first = number(node.start), number(node.limit)" },
	{ "a definition can be used before it is there", "translate.lua",
		"\t\tif definition.var and is_there(definition) then\n\t\t\treturn true\n\t\tend\n", "\t\tdefinition.var = definition.var or "
			.. "new_var(definition.name, definition_type(definition))\n\t\tif definition.var then\n\t\t\treturn true\n\t\tend\n" },
	{ "a file doesn't run where it is required", "translate.lua",
		"emit({ kind = \"File\", file = file.path })\n", "\n" },
	{ "`..=` reads its local late", "translate.lua",
		'elseif node.op == ".." then\n\t\t\t\t\tlocal atom', 'elseif false then\n\t\t\t\t\tlocal atom' },
	{ "`..` reads a captured local late", "translate.lua",
		'elseif op == ".." then\n\t\t\tlocal left, left_type = value(node.left)\n\t\t\tlocal right, right_type = value(node.right)\n',
		'elseif op == ".." then\n\t\t\tlocal late = operand(node.left)\n\t\t\tlocal right, right_type = value(node.right)\n'
			.. '\t\t\tlocal left, left_type = late()\n' },
	{ "a list of children goes where one of parents is wanted", "translate.lua",
		"report_wrong(from, to, node, wants, a, b, c)\n\t\treturn atom",
		'if not (from.kind == "Map" and to.kind == "Map") then report_wrong(from, to, node, wants, a, b, c) end\n\t\treturn atom' },
	{ "`local a, b = x?.f()` gives one value", "translate.lua",
		"jump(label, given[1], { unpack(given, 2) })", "jump(label, given[1])" },
	{ "a chain of tests needs no `else` even if a case is left", "translate.lua",
		"elseif unhandled and not is_dead_within(now.here, done.dead) then", "elseif false then" },
	{ "a constant key after a computed one is stored after it", "translate.lua",
		"if item.key and computed and (key", "if false and (key" },
	{ "locals of functions inside don't count as captured", "locals.lua",
		"found.captured = found.captured or found.func ~= func", "found.captured = false" },
}

-- The same for what finds types that aren't written, for what decides that something needn't be looked at again, and for
-- wrappers, which the random programs don't have. The
-- tests in SHAPE_TESTS notice these.
local SHAPE_MISTAKES = {
	{ "what is used of a record doesn't matter", "solve.lua",
		"if not part_fits(name, key, how) then\n\t\t\t\treturn false\n\t\t\tend\n\t\tend\n\t\tfor _, wanted",
		"if false then\n\t\t\t\treturn false\n\t\t\tend\n\t\tend\n\t\tfor _, wanted" },
	{ "where a record goes doesn't matter", "solve.lua", "if not converts(name, wanted) then", "if false then" },
	{ "where a record comes from doesn't matter", "solve.lua", "if not converts(from, name) then", "if false then" },
	{ "a literal may lack fields", "solve.lua", 'if not has[key] and (part.how ~= "field"', 'if false and (part.how ~= "field"' },
	{ "a literal may have any tag", "solve.lua", 'part.how == "tag" and part.value ~= item.tag', "false" },
	{ "the first name that is said wins", "solve.lua", "if least then", "if true then" },
	{ "the first of several names in scope wins", "solve.lua",
		"if #fitting == 1 then\n\t\t\treturn fitting[1]", "if #fitting >= 1 then\n\t\t\treturn fitting[1]" },
	{ "names are only seen directly beside", "solve.lua",
		"add_names(further.names)\n", "\n" },
	{ "a record doesn't wait for what flows into it", "solve.lua",
		"for _, from in ipairs(one.ins) do\n\t\t\tflows_in(from)", "for _, from in ipairs({}) do\n\t\t\tflows_in(from)" },
	{ "a field doesn't wait for its record", "solve.lua",
		"for _, one in ipairs(op.gives or {}) do\n\t\t\twait_for_owner(one, owner)", "for _, one in ipairs({}) do\n\t\t\twait_for_owner(one, owner)" },
	{ "a place waits for what only says where it goes", "solve.lua", "return see(one.blank).value == \"yes\"", "return false" },
	{ "records in a circle are decided one by one", "solve.lua", "if from ~= one and edges[from] then", "if false then" },
	{ "nothing waits", "solve.lua", "local function wait(item, other)\n", "local function wait(item, other)\n\t\tif true then return end\n" },
	{ "what an operation waits for may be generic", "solve.lua", "and not blocked[shape] then", "then" },
	{ "what belongs to a function around may be generic", "solve.lua",
		"if not shape.kind and shape.level > solver.level then\n\t\t\t\t\t\tvisit(shape)",
		"if not shape.kind then\n\t\t\t\t\t\tvisit(shape)" },
	{ "every use of a generic function has the same types", "solve.lua", "given[made] = new()",
		"made.shared = made.shared or new() given[made] = made.shared" },
	{ "what tests leave doesn't matter", "solve.lua", "if left and not step_fits(left, item) then", "if false then" },
	{ "names beside a literal don't matter", "solve.lua", 'append(facts.beside, along(to, "ins").names)', "local _ = to" },
	{ "a type fits if nothing is said", "solve.lua", "not says_anything(facts)", "false" },
	{ "importers change the types of a file", "solve.lua",
		"elseif not a.is_exported and (b.is_exported or b.is_written and not a.is_written) then", "elseif false then" },
	{ "the last of two names stays", "solve.lua",
		"(not is_known or b.is_written and not a.is_written)", "true" },
	{ "a parameter that gets nil isn't marked", "solve.lua",
		"elseif not slot.optional and not only_ask then", "elseif false then" },
	{ "a function gives as many results as its first return", "solve.lua",
		"count = math.max(count, one.count + (tail or 0))", "count = count > 0 and count or one.count + (tail or 0)" },
	{ "a tag test leaves the other case", "find.lua", "case.parts[key].value == tag\n", "case.parts[key].value ~= tag\n" },
	{ "a loop forgets what its body assigns", "find.lua",
		"flow(now.env[declaration].one, loop.ones[index])", "local _ = loop.ones[index]" },
	{ "a captured local forgets what is assigned to it", "find.lua",
		"if binding and binding.ref then\n\t\t\t\t\tflow(one, binding.one)", "if binding and binding.ref then" },
	{ "arguments don't reach the parameters", "find.lua",
		"local one, param = value(node), param_of(place)\n\t\t\t\tif param then", "local one, param = value(node), param_of(place)\n\t\t\t\tif false then" },
	{ "what `return` gives is lost", "find.lua",
		"flow(value(one), solver.result(solver.root(shape), index))", "value(one)" },

	{ "a field of a class and what is assigned to it differ", "find.lua",
		'return field, "field"\n', 'return solver.new(), "field"\n' },

	{ "what a change concerns isn't looked at again", "solve.lua", "if not source.is_stale then", "if false then" },
	{ "a group that leads to one that waits is ready", "groups.lua", "elseif is_ready then\n\t\t\treturn stop()\n", "" },
	{ "a definition isn't told that what it read has changed", "learned.lua", "\t\t\tunit.is_current = false\n\t\tend\n\t\tcell",
		"\t\tend\n\t\tcell" },
	{ "what a definition says isn't said again", "learned.lua", "said.what(unpack(said, 1, said.count))", "" },
	{ "a definition says what it said, whatever it reads", "learned.lua", "if is_same_again(one) then", "if true then" },
	{ "a type is kept when a slot in it is raised", "solve.lua", "\t\t\tforget_types(slot)\n", "" },

	{ "a file that has looked inside another stays whatever that is", "typecheck.lua",
		"return not entry.has_looked or is_up_to_date(entry, found)", "return true" },
	{ "a file always shows the same", "typecheck.lua",
		"if not entry.shows and seal.same(before.file, entry.file) then", "if not entry.shows then" },
	{ "a file is checked with old versions of others", "typecheck.lua",
		"if not is_up_to_date(found[path], found) then", "if false then" },
	{ "what others show doesn't matter", "typecheck.lua",
		"(before.entry and before.entry.shows) ~= (one.entry and one.entry.shows)", "false" },
	{ "whether a `require` is refused doesn't matter", "typecheck.lua", " or entry.refused_key ~= refused_key", "" },
	{ "a file that comes later in a circle is there already", "typecheck.lua", "place[one.file] < place[path]", "true" },
	{ "only the last version of a file is kept", "typecheck.lua", "local MOST_ENTRIES = 2", "local MOST_ENTRIES = 1" },
	{ "where a file is found is only looked up once", "typecheck.lua", "before.check_names == check_names", "true" },

	{ "a membrane lets any list through", "wrapping.lua", 'kind == "Map" and given and', 'kind == "Map" and' },
	{ "an object without a function that is always there can be wrapped", "wrapping.lua",
		'if part.how ~= "tag" and part.type.kind == "Function" then', 'if part.how ~= "tag" then' },
	{ "a record of objects is data", "wrapping.lua",
		'if part.how == "method" or part.how ~= "tag" and not is_data(part.type, seen) then', 'if part.how == "method" then' },
	{ "a membrane doesn't look at what functions take", "wrapping.lua", "ipairs({ found.params, found.results })",
		"ipairs({ found.results })" },
	{ "a list that a closure keeps is given away", "made_here.lua", "if id and (depth > 0 or not place) then",
		"if id and not place then" },
	{ "a list that is returned twice is given away", "made_here.lua", " and not seen[id]", "" },
	{ "a list from anywhere is given away", "made_here.lua", "id and literal[id] and", "id and" },
	{ "one `return` that gives a list away is enough", "made_here.lua", "(place == 1 or before[index])", "true" },
	{ "nobody knows what a class gives away", "parts.lua",
		"type = tools.method_type(entry), given = tools.given(entry) }", "type = tools.method_type(entry) }" },
	{ "a class may keep what its parent gives away", "translate.lua",
		"if not (part.given and part.given.results[index]) then", "if false then" },
	{ "a caller may keep what it gives away", "translate.lua", 'if one and one.type ~= "Table" then\n\t\t\t\t\t\treport(one, "\'" .. name',
		'if false then\n\t\t\t\t\t\treport(one, "\'" .. name' },
	{ "`return self` hands it on", "same_object.lua", 'local is_back = node.type == "Return"', "local is_back = false" },
	{ "a closure doesn't hand on `self`", "same_object.lua", ' and one.type == "Name" and not is_inner', ' and one.type == "Name"' },
	{ "an object is only wrapped as its own type", "same_object.lua", "extends(object.type, wrapped.type) and file.compared",
		"object.type == wrapped.type and file.compared" },
	{ "an object is only compared as its own type", "same_object.lua", "if extends(object.type, compared.type) then",
		"if object.type == compared.type then" },
	{ "what other files compare doesn't matter", "same_object.lua", "in ipairs(file.required) do", "in ipairs({}) do" },
	{ "what generic functions compare doesn't matter", "translate_wrappers.lua", "if param.is_compared then", "if false then" },
	{ "keys aren't compared", "translate.lua", "\t\t\twrappers.compared(found.key, node)\n", "" },
	{ "a generic function that wraps can be in a caretaker's table", "translate_wrappers.lua",
		" and refuse_half(node, name) then", " then" },
	{ "nobody is told that a type parameter is wrapped", "translate_wrappers.lua", "\t\t\t\tfound.needs = way\n", "" },
	{ "`call` takes any object as `self`", "translate_wrappers.lua",
		"is_method and wrapping.self_type(now().file.self_types, node, named)", "is_method and named" },
	{ "`finally` hands `after` something else than it takes", "translate_wrappers.lua",
		"if not (wanted and settle(after_type, wanted, nodes[1])) then", "if false then" },
	{ "what stands for a function doesn't get its types", "solve.lua",
		"equal(param(shape, place), from.params[other])\n", "\n" },
	{ "`around` may return anything", "translate.lua",
		"if #list ~= 1 or not (last.type == wanted[1] or last.type == UNKNOWN) then", "if #list ~= 1 then" },
	{ "nobody knows that a function returns its `...`", "any_number.lua", "\t\t\tis_returned = true\n", "\n" },
	{ "`...` can be used in any way", "any_number.lua", "\t\t\tis_used = true\n", "\n" },
	{ "what a file says about wrappers is no part of what it shows", "seal.lua", "if not is_same(value, rawget(b, key)) then",
		"if not (key == 'given' or key == 'needs' or key == 'is_compared' or key == 'wrapped' or key == 'compared' "
			.. "or key == 'handed_on') and not is_same(value, rawget(b, key)) then" },
	{ "the core doesn't look at `around`", "core.lua", "if #both ~= 2 or takes == gives", "if false and takes == gives" },
	{ "the core doesn't look at what stands for a function", "core.lua", "or not same(own_type, core.func({ given,",
		"or false and not same(own_type, core.func({ given," },
	{ "for the core anything can be `self`", "core.lua", "if value.type.stands_for then", "if false then" },
	{ "for the core anything can be wrapped", "core.lua", "or wrapping.problem(made, value.way)\n", "\n" },
	{ "for the core a generic function can wrap anything", "core.lua",
		"if parameter.needs and wrapping.problem(given, parameter.needs) then", "if false then" },
}

-- { test, first number, how many }, the quick ones first
local SHAPE_TESTS = {
	{ "types_test" }, { "wrappers_test" }, { "corrupt_test" }, { "growth_test" }, { "rule_test", 1, 1500 }, { "removal_test", 10000, 150 }, { "order_test", 150, 120 },
	{ "rule_test", 538489, 20 }, { "edit_test", 1, 60 },
}

local GLOBALS = { assert = assert, error = error, getmetatable = getmetatable, ipairs = ipairs, next = next, pairs = pairs,
	pcall = pcall, rawequal = rawequal, rawget = rawget, rawset = rawset, select = select, setmetatable = setmetatable,
	tonumber = tonumber, tostring = tostring, type = type,
	unpack = unpack, math = math, string = string, table = table, bit = bit }

-- All copies of the translation share these, except one with a mistake there.
local SHARED = { annotations = require("annotations"), core = require("core"), syntax = require("syntax") }

-- mistake: one of the lists above, or nothing for a copy without any
local function broken(mistake)
	local loaded, globals = {}, {}
	for name, value in pairs(GLOBALS) do
		globals[name] = value
	end
	local file = mistake and mistake[2]
	function globals.require(name)
		if SHARED[name] and file ~= name .. ".lua" and not (file == "core.lua" and name == "annotations") then
			return SHARED[name]
		end
		if not loaded[name] then
			local source = outside.read(outside.directory .. "/" .. name .. ".lua")
			if mistake and mistake[2] == name .. ".lua" then
				local from, to = source:find(mistake[3], 1, true)
				assert(from and not source:find(mistake[3], to + 1, true), "not there exactly once: " .. mistake[1])
				source = source:sub(1, from - 1) .. mistake[4] .. source:sub(to + 1)
			end
			loaded[name] = outside.load_text(source, name, globals)()
		end
		return loaded[name]
	end
	return globals.require("typecheck"), globals.require("core")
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
		local outcome = run(sources)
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
			outcome = run(sources)
			if outcome.passed then
				return number, "a fault passes: " .. fault.feature
			elseif outcome.core then
				return number, "the core refuses a fault: " .. outcome.core
			end
		elseif not outcome.passed and refusals < 20 and right(sources).passed then
			refusals = refusals + 1
			if refusals == 20 then
				return number, "refuses 20 right programs, such as: " .. outcome.text
			end
		end
	end
	return nil
end

-- The same for the types that aren't written: the first test that fails, and what it prints.
local function noticed_by_tests(typecheck, core)
	for _, test in ipairs(SHAPE_TESTS) do
		local printed
		local handed = setmetatable({ typecheck = typecheck, core = core, arguments = { test[2], test[3] }, print = function(text)
			printed = printed or text
		end }, { __index = outside })
		local ran, good = pcall(outside.load(outside.directory .. "/tests/" .. test[1] .. ".lua"), handed)
		if not ran or not good then
			return test[1], ran and printed or "crash: " .. tostring(good)
		end
	end
	return nil
end

local count, only = tonumber(outside.arguments[1]), tonumber(outside.arguments[2])
local right = both_with(outside)
local tried, missed = 0, 0
if not only or only == 0 then
	local after, how = noticed(both_with(outside, (broken())), right, count)
	local test, printed = noticed_by_tests(broken())
	if after or test then
		missed = missed + 1
	end
	outside.print((after or test) and "FAIL  0 without a mistake: " .. short(how or printed) or "ok    0 without a mistake")
end
for number, mistake in ipairs(MISTAKES) do
	if not only or only == number then
		tried = tried + 1
		local after, how = noticed(both_with(outside, (broken(mistake))), right, count)
		if not after then
			missed = missed + 1
		end
		outside.print(("%s %2d %s: %s"):format(after and "ok  " or "FAIL", number, mistake[1],
			after and "program " .. after .. ", " .. short(how) or "not noticed"))
	end
end
for index, mistake in ipairs(SHAPE_MISTAKES) do
	local number = #MISTAKES + index
	if not only or only == number then
		tried = tried + 1
		local test, how = noticed_by_tests(broken(mistake))
		if not test then
			missed = missed + 1
		end
		outside.print(("%s %2d %s: %s"):format(test and "ok  " or "FAIL", number, mistake[1],
			test and test .. ", " .. short(how) or "not noticed"))
	end
end
outside.print(("%d mistakes, %d not noticed"):format(tried, missed))
return missed == 0
