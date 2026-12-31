-- Generates the wrapper module of an interface from its annotations. lua/call_observer.lua describes what is in one. The type checker
-- checks the generated code like all other code.
--
--   module.write(parse, name, read) -> the text of the module
--     parse: that of lua/annotated_lua/syntax.lua
--     name: the module of the interface, such as "folders.folder"
--     read(name): the text of that module, and of each interface whose types it uses; those have wrapper modules of their own
--
-- The module has a function for each type with functions that no other type of the file contains, named as the type:
-- folder_observer.Folder(folder, watcher). Raises an error if the interface contains something that can't be wrapped yet.
--
-- An interface consists of tables whose functions have one of these forms:
--   { ResultCallback(T) } or { value, ResultCallback(T) } -> { Operation }
--   { EventListener(T) } -> { Operation }
--   { value } -> { Boolean }, for a comparison
--   any other function with at most one parameter and one result
-- Values are texts, numbers, booleans and such tables, also in List, Map(String, ...), Optional, WithDataLosses and OneOf. The cases of a
-- OneOf are told apart by a field that has a different text in each; numbers, texts and booleans can be cases, too. A type with a parameter
-- of another module is wrapped only under a name for the type with its argument, as Shelf = marks.Shelf(Thing).
--
-- The watcher never gets results.Confidential(String), and gets results.Content(T) only if it asks for it. T is String or a type of
-- bind.memory. results.Unobserved(T) is passed on unchanged, and the watcher is not told of it. A case of a OneOf that an EventListener
-- receives can be Unobserved, too. Types that are `local` to the file belong to its own functions, not to the interface, and can contain
-- anything.
local M = {}

-- Returns the name of the generic type or function type that a node uses, such as "results.ResultCallback", and the nodes of its arguments.
-- Returns nil for other nodes. aliases: The definitions of the type names that are local to the file, by name.
local function call_of(node, aliases)
	if node.type ~= "Call" then return nil end
	local callee = node.callee
	if callee.type == "Name" and aliases[callee.name] then callee = aliases[callee.name] end
	if callee.type == "Name" then return callee.name, node.args end
	return callee.object.name .. "." .. callee.key.value, node.args
end

-- results.ContentWriter(T), written out. Each use of it becomes a type of its own.
local CONTENT_WRITER = "{ write = Function({ results.Content(String), results.ResultCallback(results.NoValue) }, { results.Operation }), finish = Function({ results.ResultCallback(T) }, { results.Operation }), cancel = Function({ results.ResultCallback(results.NoValue) }, { results.Operation }) }"

local MARKS = { ReadOnly = true, ImmutableResult = true, Idempotent = true, Destructive = true, Key = true }
-- Returns the type without results.ReadOnly and the other marks. They are stored in `marks` of the node that they mark: { ReadOnly = true }
local function unmarked(node)
	if node.type == "Table" then for _, item in ipairs(node.items) do item.value = unmarked(item.value) end
	elseif node.type == "Call" then
		for i, one in ipairs(node.args) do node.args[i] = unmarked(one) end
		local callee = node.callee
		if callee.type == "Index" and callee.object.name == "results" and MARKS[callee.key.value] then
			local inner = node.args[1]
			inner.marks = inner.marks or {}
			inner.marks[callee.key.value] = true
			if inner.marks.ImmutableResult then inner.marks.ReadOnly = true end
			if inner.marks.ReadOnly and inner.marks.Destructive then error("both ReadOnly and Destructive", 0) end
			return inner
		end
	end
	return node
end

-- Returns an annotation that declares a type with a parameter, such as marks.Shelf(Thing) from another module or Shelf(Thing) from this one, written out as X: the
-- definition of Shelf(T) in other_source, with Thing instead of T. If that uses another type with a parameter, such as Mark(T), this file
-- has to have a name for Mark(Thing), too.
-- names: As in `declared`. others: Receives the modules that the definition uses.
local function written_out(parse, source, value, names, other_source, others)
	local module, wanted, its = nil, value.callee.name, source:sub(value.args[1].from, value.args[1].to)
	if value.callee.type == "Index" then module, wanted = value.callee.object.name, value.callee.key.value end
	local text, parameter, aliases = nil, nil, {}
	for _, statement in ipairs(assert(parse(other_source)).body) do
		if statement.type == "Local" then
			for i, one in ipairs(statement.values) do
				if one.type == "Call" and one.callee.name == "require" and one.args[1].value ~= "results" then aliases[statement.names[i].name] = one.args[1].value end
			end
		end
		for _, one in ipairs(statement.type == "Annotation" and statement.statements or {}) do
			if one.type == "FunctionDecl" and one.target.name == wanted then
				local body = one.func.body[1].values[1]
				text, parameter = other_source:sub(body.from, body.to), one.func.params[1].name
			end
		end
	end
	assert(text, (module and module .. "." or "") .. wanted .. " isn't there")
	text = text:gsub("%f[%w_.]" .. parameter .. "%f[^%w_]", function() return its end)
	-- The name of what is inside of a type comes first, as names have that by its name: ParagraphOf(AddressedMark(Text)), ParagraphOf(Mark), Paragraph.
	local before = nil
	while before ~= text do
		before = text
		for full, name in pairs(names) do
			local there = module and full:match("^" .. module .. "%.(.*)$") or not module and full:match("^%w+%(.*$")
			if there then text = text:gsub("%f[%w_.]" .. there:gsub("%p", "%%%0"), name) end
		end
	end
	-- Names of results that the other module has as its own.
	for short, full in other_source:gmatch("%-%-: local (%w+) = (results%.%w+)") do text = text:gsub("%f[%w_.]" .. short .. "%f[^%w_]", full) end
	for name, required in pairs(aliases) do if text:find("%f[%w_]" .. name .. "%.") then others[name] = required end end
	return "--: X = " .. text .. "\n"
end

-- Returns what an interface declares, and in `others` the same for the interfaces that its types use, by the name of the local that has
-- the module. seen: The results so far, by module name.
local function declared(parse, name, read, seen)
	if seen[name] then return seen[name] end
	local source = read(name)
	local chunk = assert(parse(source))
	local types, aliases, order, extended, others, memories, required = {}, {}, {}, {}, {}, {}, {}
	seen[name] = { name = name, short = name:match("[^.]*$"), source = source, types = types, aliases = aliases, order = order, extended = extended, others = others, memories = memories }
	-- By type with a parameter from another module, its name in this file: names["marks.Mark(Thing)"] = "Mark"
	local names = {}
	for own, text in source:gmatch("%-%-: (%w+) = (%w+%.%w+%b())\n") do names[text] = own end
	-- The same with one of this file: names["Mark(Thing)"] = "ThingMark"
	local has_parameter = {}
	for _, annotation in ipairs(chunk.body) do
		for _, one in ipairs(annotation.type == "Annotation" and annotation.statements or {}) do
			if one.type == "FunctionDecl" and one.target.type == "Name" then has_parameter[one.target.name] = true end
		end
	end
	for _, annotation in ipairs(chunk.body) do
		for _, one in ipairs(annotation.type == "Annotation" and annotation.statements or {}) do
			local value = one.type == "Assign" and one.targets[1].type == "Name" and one.values[1]
			if value and value.type == "Call" and value.callee.type == "Name" and has_parameter[value.callee.name] then names[source:sub(value.from, value.to)] = one.targets[1].name end
		end
	end
	for _, annotation in ipairs(chunk.body) do
		if annotation.type == "Local" then
			for i, value in ipairs(annotation.values) do
				if value.type == "Call" and value.callee.name == "require" then
					local own, wanted = annotation.names[i].name, value.args[1].value
					if wanted == "bind.memory" then memories[own] = true elseif wanted ~= "results" then required[own] = wanted end
				end
			end
		end
		for _, one in ipairs(annotation.type == "Annotation" and annotation.statements or {}) do
			if one.type == "Local" then aliases[one.names[1].name] = one.values[1]
			elseif one.type == "Assign" and one.targets[1].type == "Name" then
				local value = one.values[1]
				if value.type == "Call" and value.callee.type == "Index" and value.callee.object.name == "results" and value.callee.key.value == "ContentWriter" then
					value = assert(parse("--: W = " .. CONTENT_WRITER:gsub("%(T%)", function() return "(" .. source:sub(value.args[1].from, value.args[1].to) .. ")" end) .. "\n")).body[1].statements[1].values[1]
				end
				if value.type == "Call" and names[source:sub(value.from, value.to)] then
					value = assert(parse(written_out(parse, source, value, names, value.callee.type == "Index" and read(required[value.callee.object.name]) or source, required))).body[1].statements[1].values[1]
				end
				types[one.targets[1].name] = unmarked(value)
				order[#order + 1] = one.targets[1].name
			elseif one.type == "CallStatement" and one.call.callee.name == "extends" and one.call.args[1].type == "Name" and one.call.args[2].type == "Name" then
				local own = one.call.args[1].name
				extended[own] = extended[own] or {}
				table.insert(extended[own], one.call.args[2].name)
			end
		end
	end
	-- Adds the interfaces that the declared types use. Those that are only used in extends() or by the file's own functions don't matter,
	-- because no value of the interface contains them.
	local function look(node)
		if node.type == "Name" then if aliases[node.name] then look(aliases[node.name]) end
		elseif node.type == "Index" then
			local own = node.object.name
			if required[own] and not others[own] then others[own] = declared(parse, required[own], read, seen) end
		elseif node.type == "Table" then for _, item in ipairs(node.items) do look(item.value) end
		elseif node.type == "Call" and call_of(node, aliases) ~= "results.Unobserved" then
			look(node.callee)
			for _, one in ipairs(node.args) do look(one) end
		end
	end
	for _, own in ipairs(order) do look(types[own]) end
	return seen[name]
end

local analyzed
-- Returns what the generators need to know about the types of an interface: the functions below, and
--   types, declared: From `declared`.
--   others: The analyses of the interfaces that it uses, directly or not. Each comes before those that use it.
--   calls: The functions of the interface, as `describe` returns them, without comparisons.
--   by_field: The same with comparisons: by_field[type name][field name].
--   all_places: Where the interface and the others have content, sorted, such as "Message.text".
function analyzed(own_declared)
	if own_declared.analysis then return own_declared.analysis end
	local types, aliases, source, name = own_declared.types, own_declared.aliases, own_declared.source, own_declared.name
	local self = { types = types, declared = own_declared }
	own_declared.analysis = self
	local function fail(node, what) error(("%s: %s can't be watched yet: %s"):format(name, what, source:sub(node.from, node.to)), 0) end
	-- If the type is declared in another interface, returns the analysis of that and the name of the type there.
	local function other_of(node)
		if node.type == "Name" and aliases[node.name] then node = aliases[node.name] end
		local other = node.type == "Index" and node.object.type == "Name" and own_declared.others[node.object.name]
		if not other then return nil end
		if not other.types[node.key.value] then fail(node, "this type") end
		return analyzed(other), node.key.value
	end
	local has_functions, places_in
	-- Returns whether a type contains functions, at any depth. seen: The names of the types that were already checked.
	function has_functions(node, seen)
		local other, other_name = other_of(node)
		if other then return other.has_functions(other.types[other_name], { [other_name] = true }) end
		if node.type == "Name" then
			local own = types[node.name]
			if not own or seen[node.name] then return false end
			seen[node.name] = true
			return has_functions(own, seen)
		elseif node.type == "Table" then
			for _, item in ipairs(node.items) do if has_functions(item.value, seen) then return true end end
		elseif node.type == "Call" then
			local called, args = call_of(node, aliases)
			if called == "Function" then return true elseif called == "results.Unobserved" then return false end
			for _, one in ipairs(args) do if has_functions(one, seen) then return true end end
		end
		return false
	end
	local function named(node) return node.type == "Name" and aliases[node.name] or node end
	-- Returns the name of a type of results.lua, such as "Content" for results.Content(String) or "NoValue" for results.NoValue, or nil for
	-- other types. For results.Content(memories.Floats), also returns "Floats".
	local function of_results(node)
		node = named(node)
		if node.type == "Call" then
			local called, args = call_of(node, aliases)
			local special = called == "results.Content" and "Content" or called == "results.Confidential" and "Confidential" or nil
			if not special then return nil end
			local of = named(args[1])
			if special == "Content" and of.type == "Index" and own_declared.memories[of.object.name] then return special, of.key.value end
			if not (of.type == "Name" and of.name == "String") then fail(node, "this content") end
			return special
		end
		return node.type == "Index" and node.object.name == "results" and node.key.value or nil
	end
	-- Returns T for results.Unobserved(T) and Optional(results.Unobserved(T)), otherwise nil.
	local function unwatched(node)
		if node.type ~= "Call" then return nil end
		local called, args = call_of(node, aliases)
		return called == "results.Unobserved" and args[1] or called == "Optional" and unwatched(args[1]) or nil
	end
	-- Returns the function type in Function(...) or Optional(Function(...)), and whether it is optional. Returns nil for other types.
	local function function_of(node)
		if node.type ~= "Call" then return nil end
		local called, args = call_of(node, aliases)
		if called == "Function" then return node, false end
		if called == "Optional" and args[1].type == "Call" and call_of(args[1], aliases) == "Function" then return args[1], true end
		return nil
	end
	-- Returns whether a type is an object, which means a table with functions.
	local function is_thing(node)
		if node.type ~= "Table" then return false end
		for _, item in ipairs(node.items) do if function_of(item.value) then return true end end
		return false
	end
	-- Returns whether each function of an object takes one value and returns nothing. The implementation calls the functions of such an
	-- object to report events.
	local function is_listener(node)
		if not is_thing(node) then return false end
		for _, item in ipairs(node.items) do
			local called = function_of(item.value)
			if not called or #called.args[1].items ~= 1 or #called.args[2].items > 0 then return false end
		end
		return true
	end
	-- Adds to `found` where a value of this type contains content, such as { ["Message.text"] = true }, and "" if it contains a password.
	-- Ignores what only a function of the value returns. where: The place of the value itself.
	function places_in(node, where, found, seen)
		node = named(node)
		if unwatched(node) then return found end
		local special = of_results(node)
		local other, other_name = other_of(node)
		if other then other.places_in(other.types[other_name], other_name, found, { [other_name] = true })
		elseif special == "Content" or special == "Confidential" or special == "Credentials" then found[special == "Content" and where or ""] = true
		elseif node.type == "Name" and types[node.name] and not seen[node.name] then
			seen[node.name] = true
			places_in(types[node.name], node.name, found, seen)
		elseif node.type == "Table" then for _, item in ipairs(node.items) do if item.key then places_in(item.value, where .. "." .. item.key.value, found, seen) end end
		elseif node.type == "Call" and not function_of(node) then for _, one in ipairs((select(2, call_of(node, aliases)))) do places_in(one, where, found, seen) end end
		return found
	end
	-- Returns whether the watcher receives a changed value for this type, because it contains content or a password.
	local function has_content(own) return next(places_in(types[own], own, {}, { [own] = true })) ~= nil end

	self.fail, self.other_of, self.has_functions, self.named, self.of_results, self.function_of, self.is_thing, self.places_in, self.has_content, self.unwatched = fail, other_of, has_functions, named, of_results, function_of, is_thing, places_in, has_content, unwatched
	self.is_listener = is_listener
	function self.call_of(node) return call_of(node, aliases) end
	local order = own_declared.order
	-- Describes a function of a type:
	--   way: "called": calls back with a Result. "listed": calls back with a ListPage. "followed": reports events. "answered": returns a
	--     value. "begun": returns nothing. "compared": a comparison, which only has the field `takes`, the type of its parameter.
	--   does: Its name in calls, such as "file.File.replace". type: The name of the type of its calls.
	--   own, field: The names of the type and of the field. where: Both, joined with ".".
	--   given, gives: The types of the parameter and of the result, nil if there is none.
	local calls = {}
	local function describe(own, field, node)
		local _, args = call_of(node, aliases)
		if args[3] then fail(node, "a function with several ways to return") end
		local takes = args[1].items
		local last, result = #takes > 0 and takes[#takes].value or nil, args[2].items[1]
		local ends_with = last and call_of(last, aliases)
		if #takes <= 1 and ends_with ~= "results.ResultCallback" and ends_with ~= "results.EventListener" and not (last and result and result.value.type == "Name" and result.value.name == "Boolean") then
			if #args[2].items > 1 then fail(node, "this function") end
			return { does = own_declared.short .. "." .. own .. "." .. field, type = own .. "_" .. field, own = own, field = field, where = own .. "." .. field, given = last, gives = result and result.value or nil, way = result and "answered" or "begun" }
		end
		if #takes == 1 and result and result.value.type == "Name" and result.value.name == "Boolean" then return { way = "compared", takes = last } end
		local called, inner = call_of(last, aliases)
		local call = { does = own_declared.short .. "." .. own .. "." .. field, type = own .. "_" .. field, own = own, field = field, where = own .. "." .. field, given = #takes == 2 and takes[1].value or nil }
		if called == "results.EventListener" and #takes == 1 then call.way, call.gives = "followed", inner[1]
		elseif called ~= "results.ResultCallback" or #takes > 2 then fail(node, "this function")
		else
			local part, of = call_of(inner[1], aliases)
			if part == "results.ListPage" then call.way, call.gives = "listed", of[1] else call.way, call.gives = "called", inner[1] end
		end
		return call
	end
	local by_field = {}
	for _, own in ipairs(order) do
		by_field[own] = {}
		if is_thing(types[own]) then
			for _, item in ipairs(types[own].items) do
				local called = function_of(item.value)
				if called then
					local call = describe(own, item.key.value, called)
					by_field[own][item.key.value] = call
					if call.does then calls[#calls + 1] = call end
				end
			end
		end
	end
	local places = {}
	for _, own in ipairs(order) do places_in(types[own], own, places, { [own] = true }) end
	for _, call in ipairs(calls) do
		if call.given then places_in(call.given, call.where, places, {}) end
		if call.gives then places_in(call.gives, call.where, places, {}) end
	end
	places[""] = nil
	-- Collect the interfaces that this one uses, directly or not, each before those that use it.
	local seen, transitive = {}, {}
	local direct = {}
	for _, other in pairs(own_declared.others) do direct[#direct + 1] = analyzed(other) end
	table.sort(direct, function(a, b) return a.declared.short < b.declared.short end)
	for _, other in ipairs(direct) do
		for _, one in ipairs(other.others) do
			if not seen[one] then
				seen[one] = true
				transitive[#transitive + 1] = one
			end
		end
		if not seen[other] then
			seen[other] = true
			transitive[#transitive + 1] = other
		end
		for _, place in ipairs(other.all_places) do places[place] = true end
	end
	self.others = transitive
	local count = #calls
	for _, other in ipairs(transitive) do count = count + #other.calls end
	-- An annotation can't declare a type as only another name for a second one, so the only type of calls is named Call itself.
	if count == 1 and calls[1] then calls[1].type = "Call" end
	local all_places = {}
	for place in pairs(places) do all_places[#all_places + 1] = place end
	table.sort(all_places)
	self.calls, self.by_field, self.all_places = calls, by_field, all_places
	return self
end

-- Returns the analysis of an interface, for the generators in lua/web/codecs_from_annotations. The parameters are those of M.write.
function M.analyze(parse, name, read) return analyzed(declared(parse, name, read, {})) end

function M.write(parse, name, read)
	local all_of_it = declared(parse, name, read, {})
	local types, aliases, order, extended, short = all_of_it.types, all_of_it.aliases, all_of_it.order, all_of_it.extended, all_of_it.short
	local out = {}
	local function put(text, ...) out[#out + 1] = select("#", ...) > 0 and text:format(...) or text end
	local own_analysis = analyzed(all_of_it)
	local fail, other_of, has_functions, named, of_results, function_of, is_thing, places_in, has_content, unwatched = own_analysis.fail, own_analysis.other_of, own_analysis.has_functions, own_analysis.named, own_analysis.of_results, own_analysis.function_of, own_analysis.is_thing,
		own_analysis.places_in, own_analysis.has_content, own_analysis.unwatched
	local is_listener, memory_used = own_analysis.is_listener, {}

	-- Returns how the generated module writes a type.
	local function full(node)
		if node.type == "Name" then
			if aliases[node.name] then return full(aliases[node.name]) end
			return types[node.name] and short .. "." .. node.name or node.name
		elseif node.type == "Index" then
			local other, other_name = other_of(node)
			return (other and other.declared.short or node.object.name) .. "." .. (other_name or node.key.value)
		elseif node.type == "String" then return ("%q"):format(node.value)
		elseif node.type == "Table" then
			local all = {}
			for i, item in ipairs(node.items) do all[i] = (item.key and item.key.value .. " = " or "") .. full(item.value) end
			return "{ " .. table.concat(all, ", ") .. " }"
		end
		local all = {}
		for i, one in ipairs(node.args) do all[i] = full(one) end
		return full(node.callee) .. "(" .. table.concat(all, ", ") .. ")"
	end
	-- Returns how it writes the type of the value that the watcher receives.
	local function noted(node)
		local special = of_results(node)
		if special == "Content" then return "call_observer.ObservedContent" elseif special == "Credentials" then return "call_observer.RedactedCredentials" end
		node = named(node)
		local other, other_name = other_of(node)
		if other and other.has_content(other_name) then return other.declared.short .. "_observer." .. other_name end
		if node.type == "Name" then return types[node.name] and has_content(node.name) and node.name or full(node) end
		if node.type == "Call" and not function_of(node) then
			local called, args = call_of(node, aliases)
			local all = {}
			for i, one in ipairs(args) do all[i] = noted(one) end
			return (called == "results.WithDataLosses" and "call_observer.ObservedWithDataLosses" or called) .. "(" .. table.concat(all, ", ") .. ")"
		end
		return full(node)
	end

	-- What the generated code uses for a type: a ValueWrapper ("kind"), a function that returns a text ("text"), or one that passes the
	-- objects in a value to a visitor ("walk"). OWN is for types of the interface, GIVEN for simple types, AROUND for generic types.
	local OWN = { kind = "kinds.%s(watcher)", text = "texts.%s", walk = "walks.%s" }
	local GIVEN = { kind = { String = "call_observer.text_wrapper", Number = "call_observer.number_wrapper", Boolean = "call_observer.boolean_wrapper", NoValue = "call_observer.no_value_wrapper", Credentials = "call_observer.credentials_wrapper", DataLoss = "call_observer.data_loss_wrapper" },
		text = { String = "call_observer.quote_text", Number = "call_observer.text_from_number", Boolean = "call_observer.text_from_boolean", NoValue = "call_observer.text_from_no_value", Credentials = "call_observer.text_from_credentials", Content = "call_observer.text_from_content", DataLoss = "call_observer.text_from_data_loss" }, walk = {} }
	local AROUND = { kind = { List = "call_observer.create_list_wrapper", Map = "call_observer.create_map_wrapper", Optional = "call_observer.create_optional_wrapper", ["results.WithDataLosses"] = "call_observer.create_with_data_losses_wrapper" },
		text = { List = "call_observer.create_list_formatter", Map = "call_observer.create_map_formatter", Optional = "call_observer.create_optional_formatter", ["results.WithDataLosses"] = "call_observer.create_with_data_losses_formatter" },
		walk = { List = "call_observer.walk_list", Map = "call_observer.walk_map", Optional = "call_observer.walk_optional", ["results.WithDataLosses"] = "call_observer.walk_with_data_losses" } }
	-- For types of other interfaces. The generated module has local functions with the names of "kind" and "walk".
	local OF_OTHERS = { kind = "kind_%s_%s(watcher)", text = "%s_observer.texts.%s", walk = "walk_%s_%s" }
	-- Returns the expression for a type. by: "kind", "text" or "walk". where: The place of its content, for keeps_content. For "walk", returns
	-- nil if the type can't contain objects.
	local function what_for(by, node, where)
		if by == "walk" and not has_functions(node, {}) then return nil end
		local special, memory_type = of_results(node)
		if special == "Content" and by == "kind" then
			if not memory_type then return ("call_observer.create_content_wrapper(keeps(watcher, %q))"):format(where) end
			memory_used[memory_type] = true
			return ("call_observer.create_binary_content_wrapper(keeps(watcher, %q), bytes_of_%s)"):format(where, memory_type)
		end
		if special and GIVEN[by][special] then return GIVEN[by][special] end
		node = named(node)
		local other, other_name = other_of(node)
		if other then return OF_OTHERS[by]:format(other.declared.short, other_name) end
		if node.type == "Name" then
			if GIVEN[by][node.name] then return GIVEN[by][node.name] end
			if types[node.name] then return OWN[by]:format(node.name) end
		elseif node.type == "Call" then
			local called, args = call_of(node, aliases)
			if called == "Map" and not (args[1].type == "Name" and args[1].name == "String") then fail(node, "this type") end
			if AROUND[by][called] then return ("%s(%s)"):format(AROUND[by][called], what_for(by, called == "Map" and args[2] or args[1], where)) end
			if called == "OneOf" and by ~= "walk" then
				for _, one in ipairs(args) do if one.type ~= "String" then fail(node, "this type") end end
				return by == "text" and "call_observer.quote_text" or "call_observer.create_identity_wrapper()"
			end
		end
		fail(node, "this type")
	end

	-- The types of other interfaces that the types of this one use, such as "file.File".
	local used_ones = {}
	local function find_used(node)
		local other, other_name = other_of(node)
		if other then used_ones[other.declared.short .. "." .. other_name] = true end
		if node.type == "Table" then for _, item in ipairs(node.items) do find_used(item.value) end
		elseif node.type == "Call" then for _, one in ipairs(node.args) do find_used(one) end end
	end
	for _, own in ipairs(order) do find_used(types[own]) end
	local function uses(other, own) return used_ones[other.declared.short .. "." .. own] end
	local calls, by_field, all_places, others_used = own_analysis.calls, own_analysis.by_field, own_analysis.all_places, own_analysis.others

	put("-- From lua/%s.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.", (name:gsub("%.", "/")))
	put("local %s = require(%q)", short, name)
	put('local results = require("results")')
	put('local call_observer = require("call_observer")')
	for _, other in ipairs(others_used) do
		put("local %s = require(%q)", other.declared.short, other.declared.name)
		put('local %s_observer = require("%s_observer")', other.declared.short, other.declared.name)
	end
	put("")
	local place_of_memory = #out
	local place_type = types.Place and "ContentPlace" or "Place"
	if #all_places > 0 then
		local quoted = {}
		for i, place in ipairs(all_places) do quoted[i] = ("%q"):format(place) end
		-- An annotation can't declare a name for a single string literal, so it is written out.
		if #quoted > 1 then put("--: %s = OneOf(%s)", place_type, table.concat(quoted, ", ")) else place_type = quoted[1] end
	end
	-- The types with content or passwords, as the watcher receives them.
	for _, own in ipairs(order) do
		local node = types[own]
		if has_content(own) then
			if node.type == "Table" then
				local fields = {}
				for _, item in ipairs(node.items) do
					if of_results(item.value) ~= "Confidential" then fields[#fields + 1] = item.key.value .. " = " .. noted(item.value) end
				end
				put("--: %s = { %s }", own, table.concat(fields, ", "))
			else put("--: %s = %s", own, noted(node)) end
		end
	end
	local union = {}
	for i, call in ipairs(calls) do
		local own = has_content(call.own) and call.own or short .. "." .. call.own
		local gives = call.gives and noted(call.gives) or ""
		put("--: %s = { does = %q, on = %s%s%s }", call.type, call.does, own, call.given and ", given = " .. noted(call.given) or "",
			call.way == "begun" and "" or call.way == "answered" and (", answer = Optional(call_observer.ReturnValue(%s))"):format(gives) or call.way == "followed" and (", heard = Optional(call_observer.SubscriptionEvent(%s))"):format(gives) or call.way == "listed" and (", part = Number, result = Optional(results.Result(call_observer.ObservedListPage(%s)))"):format(gives)
				or (", result = Optional(results.Result(%s))"):format(gives))
		union[i] = call.type
	end
	for _, other in ipairs(others_used) do for _, call in ipairs(other.calls) do union[#union + 1] = other.declared.short .. "_observer." .. call.type end end
	-- Without functions, the watcher only decides which content it receives when functions of other interfaces use these types.
	local has_calls = #union > 0
	if has_calls and union[1] ~= "Call" then put("--: Call = OneOf(%s)", table.concat(union, ", ")) end
	put("--: Watcher = { %s%s }", has_calls and "began = call_observer.CallStartedCallback(Call)" .. (#all_places > 0 and ", " or "") or "", #all_places > 0 and ("keeps_content = Optional(Function({ %s }, { Boolean }))"):format(place_type) or "")
	local things = {}
	for _, own in ipairs(order) do if is_thing(types[own]) then things[#things + 1] = ("%s = Optional(Function({ %s }, {}))"):format(own, has_content(own) and own or short .. "." .. own) end end
	local function things_of(other)
		local all = {}
		for _, own in ipairs(other.declared.order) do
			if other.is_thing(other.types[own]) then all[#all + 1] = { name = own, type = other.declared.short .. (other.has_content(own) and "_observer." or ".") .. own } end
		end
		return all
	end
	-- Returns a function that returns the field of a module's Visitor for an object type of another module. It has the name of the type, or
	-- MODULE_TYPE if two of the modules have a type with this name.
	local function visited_as(analysis)
		local counts, all = {}, {}
		for _, own in ipairs(analysis.declared.order) do if analysis.is_thing(analysis.types[own]) then counts[own] = 1 end end
		for _, other in ipairs(analysis.others) do for _, one in ipairs(things_of(other)) do counts[one.name] = (counts[one.name] or 0) + 1 end end
		for _, other in ipairs(analysis.others) do
			for _, one in ipairs(things_of(other)) do all[other.declared.short .. "." .. one.name] = counts[one.name] > 1 and other.declared.short .. "_" .. one.name or one.name end
		end
		return function(other, one) return all[other.declared.short .. "." .. one.name] or one.name end
	end
	local own_name = visited_as(own_analysis)
	for _, other in ipairs(others_used) do for _, one in ipairs(things_of(other)) do things[#things + 1] = ("%s = Optional(Function({ %s }, {}))"):format(own_name(other, one), one.type) end end
	if #things > 0 then put("--: Visitor = { %s }", table.concat(things, ", ")) end
	put("")
	put("local kinds, texts, walks, M = {}, {}, {}, {}")
	put("-- By wrapper, the original object, which unwrap() returns.")
	for _, own in ipairs(order) do
		if is_thing(types[own]) then put("local %s_originals = weak_map() --: is(%s_originals, Map(%s.%s, %s.%s))", own, own, short, own, short, own) end
	end
	for _, own in ipairs(order) do
		if is_thing(types[own]) and has_content(own) then put("local %s_whole = weak_map() --: is(%s_whole, Map(%s, %s.%s))", own, own, own, short, own) end
	end
	if #all_places > 0 then
		put("")
		put("local function keeps(watcher, place)")
		put("\t--: is(watcher, Watcher)")
		put("\t--: is(place, %s)", place_type)
		put("\t--: returns(Boolean)")
		put("\tlocal keeps_content = watcher.keeps_content")
		put("\treturn keeps_content ~= nil and keeps_content(place)")
		put("end")
	end

	local function has_any_calls(other)
		if #other.calls > 0 then return true end
		for _, one in ipairs(other.others) do if has_any_calls(one) then return true end end
		return false
	end
	-- The wrapper modules of other interfaces need their own Watcher and Visitor. They only have the fields that are declared there.
	for _, other in ipairs(others_used) do
		local own, visited = other.declared.short, {}
		local other_name = visited_as(other)
		for _, more in ipairs(other.others) do for _, one in ipairs(things_of(more)) do visited[#visited + 1] = ("%s = visitor.%s"):format(other_name(more, one), own_name(more, one)) end end
		for _, one in ipairs(things_of(other)) do visited[#visited + 1] = ("%s = visitor.%s"):format(one.name, own_name(other, one)) end
		put("")
		put("local function %s_watcher(watcher)", own)
		put("\t--: is(watcher, Watcher)")
		put("\t--: returns(%s_observer.Watcher)", own)
		local handed = {}
		if has_any_calls(other) then handed[1] = "began = watcher.began" end
		if #other.all_places > 0 then handed[#handed + 1] = "keeps_content = watcher.keeps_content" end
		put("\treturn { %s }", table.concat(handed, ", "))
		put("end")
		if #visited > 0 then
			put("local function %s_visitor(visitor)", own)
			put("\t--: is(visitor, Visitor)")
			put("\t--: returns(%s_observer.Visitor)", own)
			put("\treturn { %s }", table.concat(visited, ", "))
			put("end")
		end
		for _, name_there in ipairs(other.declared.order) do
			if uses(other, name_there) then
				local noted_type = own .. (other.has_content(name_there) and "_observer." or ".") .. name_there
				if other.has_functions(other.types[name_there], { [name_there] = true }) then
					put("local function walk_%s_%s(value, visitor)", own, name_there)
					put("\t--: is(value, %s)", noted_type)
					put("\t--: is(visitor, Visitor)")
					put("\t--: returns()")
					put("\t%s_observer.walks.%s(value, %s_visitor(visitor))", own, name_there, own)
					put("end")
				end
				put("local function kind_%s_%s(watcher)", own, name_there)
				put("\t--: is(watcher, Watcher)")
				put("\t--: returns(call_observer.ValueWrapper(%s.%s, %s))", own, name_there, noted_type)
				put("\treturn %s_observer.kinds.%s(%s_watcher(watcher))", own, name_there, own)
				put("end")
			end
		end
	end

	-- Returns the type of a case of a OneOf without Unobserved, the name of the field that distinguishes it, and the text in this field.
	local function case_of(node)
		local inner = unwatched(node) or node
		for _, item in ipairs(inner.type == "Name" and types[inner.name] and types[inner.name].items or fail(node, "this type")) do
			if item.value.type == "String" then return inner, item.key.value, item.value.value end
		end
		fail(node, "this type")
	end
	-- Returns the source of a function that returns whether an event is reported to the watcher, or nil if all are.
	local function watched_ones(node)
		local own = node.type == "Name" and types[node.name]
		if not own or own.type ~= "Call" or call_of(own, aliases) ~= "OneOf" then return nil end
		local all = {}
		for _, one in ipairs(own.args) do
			if unwatched(one) then
				local _, field, text = case_of(one)
				all[#all + 1] = ("value.%s ~= %q"):format(field, text)
			end
		end
		return all[1] and ("function(value) return %s end"):format(table.concat(all, " and ")) or nil
	end

	-- Returns the source of the function that wraps a function. In the generated code, `value` is the original object, and on() returns its
	-- wrapper as the watcher receives it.
	local function wrapped(call, field)
		if call.way == "compared" then return ("call_observer.wrap_comparison(value.%s, %s)"):format(field, what_for("kind", call.takes, "")) end
		local lines = {}
		local function add(text, ...) lines[#lines + 1] = text:format(...) end
		local gives, original = call.gives and what_for("kind", call.gives, call.where), "own_" .. field
		if call.way == "begun" or call.way == "answered" then
			local takes = call.given and what_for("kind", call.given, call.where)
			add("function(%s)", takes and "given" or "")
			if takes then add("\t\t\tlocal given_noted = %s.create_observed_value(given)", takes) end
			local handed = ("%s(%s)"):format(original, takes and takes .. ".unwrap(given)" or "")
			local call_made = ("{ does = %q, on = on()%s%s }"):format(call.does, takes and ", given = given_noted" or "", gives and ", answer = answer" or "")
			if not gives then
				add("\t\t\tlocal call = %s --: is(call, %s)", call_made, call.type)
				add("\t\t\twatcher.began(call)")
				add("\t\t\t%s", handed)
			else
				add("\t\t\treturn call_observer.wrap_sync_function(function() return %s end, %s, watcher.began, function(answer)", handed, gives)
				add("\t\t\t\tlocal call = %s --: is(call, %s)", call_made, call.type)
				add("\t\t\t\treturn call")
				add("\t\t\tend)()")
			end
			add("\t\tend")
			return table.concat(lines, "\n")
		end
		local made = ("{ does = %q, on = on()%s%s }"):format(call.does, call.given and ", given = given_noted" or "",
			call.way == "followed" and ", heard = heard" or call.way == "listed" and ", part = part, result = result" or ", result = result")
		local parameters = call.way == "followed" and "heard" or call.way == "listed" and "part, result" or "result"
		local function finish(prefix, asked, suffix)
			local only = call.way == "followed" and watched_ones(call.gives) or nil
			add("%scall_observer.%s(%s, %s, watcher.began, function(%s)", prefix, only and "wrap_subscription_selectively" or call.way == "called" and "wrap_async_function" or call.way == "listed" and "wrap_list_function" or "wrap_subscription", asked, gives, parameters)
			add("\t\t\t\tlocal call = %s --: is(call, %s)", made, call.type)
			add("\t\t\t\treturn call")
			add("\t\t\tend%s)%s", call.way == "listed" and ", 1" or only and ", " .. only or "", suffix)
		end
		if call.given then
			local takes = what_for("kind", call.given, call.where)
			add("function(given, told)")
			add("\t\t\tlocal given_noted = %s.create_observed_value(given)", takes)
			finish("\t\t\treturn ", ("function(own_told) return %s(%s.unwrap(given), own_told) end"):format(original, takes), "(told)")
			add("\t\tend")
		else finish("", original, "") end
		return table.concat(lines, "\n")
	end

	for _, own in ipairs(order) do
		local node = types[own]
		local thing, has, content = is_thing(node), has_functions(node, {}), has_content(own)
		local seen = content and own or short .. "." .. own
		put("")
		put("function kinds.%s(%s)", own, (has or content) and "watcher" or "_")
		put("\t--: is(%s, Watcher)", (has or content) and "watcher" or "_")
		put("\t--: returns(call_observer.ValueWrapper(%s.%s, %s))", short, own, seen)
		-- Write the start of create_observed_value, wrap or unwrap.
		local function begin(what) put("\tlocal function %s(value)", what) put("\t\t--: is(value, %s.%s)", short, own) end
		local function returns(what) put("\t\t--: returns(%s)", what == "create_observed_value" and seen or short .. "." .. own) end
		if node.type == "Table" then
			local wraps, unwraps, notes, originals = {}, {}, {}, {}
			for _, item in ipairs(node.items) do
				local field, value = item.key.value, item.value
				local called, is_optional = function_of(value)
				local plain = ("%s = value.%s"):format(field, field)
				if called then
					local call = by_field[own][field]
					if call.does then originals[#originals + 1] = ("local own_%s = value.%s"):format(field, field) end
					wraps[#wraps + 1] = ("%s = %s%s%s"):format(field, is_optional and (call.does and "own_%s and " or "value.%s and "):format(field) or "", wrapped(call, field), is_optional and " or nil" or "")
					notes[#notes + 1] = plain
				elseif value.type == "String" then
					local same = ("%s = %q"):format(field, value.value)
					wraps[#wraps + 1], unwraps[#unwraps + 1], notes[#notes + 1] = same, same, same
				elseif unwatched(value) then wraps[#wraps + 1], unwraps[#unwraps + 1], notes[#notes + 1] = plain, plain, plain
				elseif of_results(value) == "Confidential" then wraps[#wraps + 1], unwraps[#unwraps + 1] = plain, plain
				else
					local how, inner = what_for("kind", value, own .. "." .. field), has_functions(value, {})
					wraps[#wraps + 1] = inner and ("%s = %s.wrap(value.%s)"):format(field, how, field) or plain
					unwraps[#unwraps + 1] = inner and ("%s = %s.unwrap(value.%s)"):format(field, how, field) or plain
					notes[#notes + 1] = next(places_in(value, "", {}, {})) and ("%s = %s.create_observed_value(value.%s)"):format(field, how, field) or plain
				end
			end
			if content then
				begin("create_observed_value")
				returns("create_observed_value")
				put("\t\tlocal own = { %s } --: is(own, %s)", table.concat(notes, ", "), own)
				if thing then
					local all = {}
					for place in pairs(places_in(node, own, {}, { [own] = true })) do all[#all + 1] = place ~= "" and ("keeps(watcher, %q)"):format(place) or "false" end
					table.sort(all)
					put("\t\tif %s then %s_whole[own] = value end", table.concat(all, " and "), own)
				end
				put("\t\treturn own")
				put("\tend")
			end
			if has then
				if not is_listener(node) then
					begin("unwrap")
					returns("unwrap")
				end
				if is_listener(node) then -- The functions of a listener that a caller passes are observed, too, so its unwrap is the same as wrap.
				elseif thing then put("\t\treturn %s_originals[value] or value", own) else put("\t\treturn { %s }", table.concat(unwraps, ", ")) end
				if not is_listener(node) then put("\tend") end
				begin("wrap")
				returns("wrap")
				if thing then
					for _, one in ipairs(originals) do put("\t\t%s", one) end
					put("\t\tlocal kept = {} --: is(kept, List(%s.%s))", short, own)
					put("\t\tlocal function on() return %s end", content and "create_observed_value(kept[1] or value)" or "kept[1] or value")
				end
				put(thing and "\t\tlocal wrapped = {" or "\t\treturn {")
				for _, one in ipairs(wraps) do put("\t\t\t%s,", (one:gsub("%%", "%%%%"))) end
				if thing then
					put("\t\t} --: is(wrapped, %s.%s)", short, own)
					put("\t\tkept[1] = wrapped")
					put("\t\t%s_originals[wrapped] = value", own)
					-- The wrapper can also be passed where a type that this one extends is expected.
					for _, more in ipairs(extended[own] or {}) do put("\t\t%s_originals[wrapped] = value", more) end
					put("\t\treturn wrapped")
				else put("\t\t}") end
				put("\tend")
			end
		elseif call_of(node, aliases) ~= "OneOf" then
			-- A name for a List, a Map or another generic type
			put("\treturn %s", what_for("kind", node, own))
			put("end")
			put("function texts.%s(value)", own)
			put("\t--: is(value, %s)", seen)
			put("\t--: returns(String)")
			put("\treturn %s(value)", what_for("text", node))
			put("end")
			if has then
				put("function walks.%s(value, visitor)", own)
				put("\t--: is(value, %s)", seen)
				put("\t--: is(visitor, Visitor)")
				put("\t--: returns()")
				put("\t%s(value, visitor)", what_for("walk", node))
				put("end")
			end
		else
			local _, args = call_of(node, aliases)
			local is_choice = true
			for _, one in ipairs(args) do is_choice = is_choice and one.type == "String" end
			local PLAIN = { Number = "number", String = "string", Boolean = "boolean" }
			local function branches(way)
				for i, one in ipairs(args) do
					local field, text
					one = unwatched(one) or one
					local other, other_name = other_of(one)
					local plain = one.type == "Name" and PLAIN[one.name]
					local inside = other and other.types[other_name] or one.type == "Name" and types[one.name] or nil
					if not plain and not (inside and inside.items) then fail(one, "this type") end
					for _, item in ipairs(inside and inside.items or {}) do
						if item.value.type == "String" then field, text = item.key.value, item.value.value break end
					end
					if not plain and not field then fail(one, "this type") end
					local test = plain and ("type(value) == %q"):format(plain) or ("value.%s == %q"):format(field, text)
					if i == #args then put("\t\telse %s end", way(one, plain)) else put("\t\t%s %s then %s", i == 1 and "if" or "elseif", test, way(one, plain)) end
				end
			end
			for _, what in ipairs({ content and "create_observed_value" or "", has and "unwrap" or "", has and "wrap" or "" }) do
				if what ~= "" then
					begin(what)
					returns(what)
					branches(function(one, plain) return plain and "return value" or ("return %s.%s(value)"):format(what_for("kind", one, own), what) end)
					put("\tend")
				end
			end
			put("\treturn { wrap = %s, unwrap = %s, create_observed_value = %s }", has and "wrap" or "function(value) return value end", has and "unwrap" or "function(value) return value end", content and "create_observed_value" or "function(value) return value end")
			put("end")
			put("function texts.%s(value)", own)
			put("\t--: is(value, %s)", seen)
			put("\t--: returns(String)")
			if is_choice then put("\treturn call_observer.quote_text(value)") else
				branches(function(one) return ("return %s(value)"):format(what_for("text", one)) end)
			end
			put("end")
			if has then
				put("function walks.%s(value, visitor)", own)
				put("\t--: is(value, %s)", seen)
				put("\t--: is(visitor, Visitor)")
				put("\t--: returns()")
				branches(function(one)
					local walk = what_for("walk", one)
					return walk and ("%s(value, visitor)"):format(walk) or "return"
				end)
				put("end")
			end
		end
		if node.type == "Table" then
			put("\treturn { wrap = %s, unwrap = %s, create_observed_value = %s }", has and "wrap" or "function(value) return value end", is_listener(node) and "wrap" or has and "unwrap" or "function(value) return value end", content and "create_observed_value" or "function(value) return value end")
			put("end")
			local shown, walked = {}, {}
			for _, item in ipairs(node.items) do
				local field, value = item.key.value, item.value
				if not function_of(value) and not unwatched(value) and value.type ~= "String" and of_results(value) ~= "Confidential" then
					shown[#shown + 1] = ('"%s", %s(value.%s)'):format(field, what_for("text", value), field)
					local walk = what_for("walk", value)
					if walk then walked[#walked + 1] = ("\t%s(value.%s, visitor)"):format(walk, field) end
				end
			end
			put("function texts.%s(%s)", own, #shown > 0 and "value" or "_")
			put("\t--: is(%s, %s)", #shown > 0 and "value" or "_", seen)
			put("\t--: returns(String)")
			local text = {}
			for i, one in ipairs(shown) do text[i] = "call_observer.format_field(" .. one .. ")" end
			put("\treturn %s", #text > 0 and ('call_observer.format_record("%s", %s)'):format(own, table.concat(text, " .. ")) or ("%q"):format(own))
			put("end")
			if has then
				put("function walks.%s(value, visitor)", own)
				put("\t--: is(value, %s)", seen)
				put("\t--: is(visitor, Visitor)")
				put("\t--: returns()")
				if thing then
					put("\tlocal take = visitor.%s", own)
					put("\tif take then take(value) end")
				end
				for _, one in ipairs(walked) do put(one) end
				put("end")
			end
		end
	end

	for _, own in ipairs(order) do
		if is_thing(types[own]) then
			put("")
			put("function M.%s(value, watcher)", own)
			put("\t--: is(value, %s.%s)", short, own)
			put("\t--: is(watcher, Watcher)")
			put("\t--: returns(%s.%s)", short, own)
			put("\treturn kinds.%s(watcher).wrap(value)", own)
			put("end")
		end
	end
	for _, own in ipairs(order) do
		if is_thing(types[own]) and has_content(own) then
			put("")
			put("function M.whole_%s(value)", own)
			put("\t--: is(value, %s)", own)
			put("\t--: returns(Optional(%s.%s))", short, own)
			put("\treturn %s_whole[value]", own)
			put("end")
		end
	end
	-- Writes a branch for each function, with `of_other` as the line for those of other interfaces and way(call, tabs) for the others. The
	-- last branch has no condition.
	local function each_call(of_other, way)
		local all = {}
		for _, other in ipairs(others_used) do for _, call in ipairs(other.calls) do all[#all + 1] = { does = call.does, other = other } end end
		for _, call in ipairs(calls) do all[#all + 1] = { does = call.does, own = call } end
		if #all == 1 then
			local only = all[1]
			if only.other then return put(of_other:gsub("^\t", "", 1), only.other.declared.short, only.other.declared.short) end
			return way(only.own, "\t")
		end
		for i, one in ipairs(all) do
			if i == #all then put("\telse") else put("\t%s call.does == %q then", i == 1 and "if" or "elseif", one.does) end
			if one.other then put(of_other, one.other.declared.short, one.other.declared.short) else way(one.own, "\t\t") end
		end
		put("\tend")
	end
	if has_calls then
		put("")
		put("function M.visit(call, visitor)")
		put("\t--: is(call, Call)")
		put("\t--: is(visitor, Visitor)")
		put("\t--: returns()")
		each_call("\t\t%s_observer.visit(call, %s_visitor(visitor))", function(call, tabs)
			put("%swalks.%s(call.on, visitor)", tabs, call.own)
			local given, gives = call.given and what_for("walk", call.given), call.gives and what_for("walk", call.gives)
			if given then put("%s%s(call.given, visitor)", tabs, given) end
			if gives then
				if call.way == "answered" then put("%scall_observer.walk_return_value(%s)(call.answer, visitor)", tabs, gives)
				elseif call.way == "followed" then put("%scall_observer.walk_subscription_event(%s)(call.heard, visitor)", tabs, gives)
				else put("%scall_observer.walk_result(%s)(call.result, visitor)", tabs, call.way == "listed" and "call_observer.walk_list_page(" .. gives .. ")" or gives) end
			end
		end)
		put("end")
		put("")
		put("function M.to_text(call)")
		put("\t--: is(call, Call)")
		put("\t--: returns(String)")
		each_call("\t\treturn %s_observer.to_text(call)", function(call, tabs)
			local gives = call.gives and what_for("text", call.gives)
			if call.way == "begun" or call.way == "answered" then
				local given = call.given and ('"(" .. %s(call.given) .. ")"'):format(what_for("text", call.given)) or '"()"'
				return put('%sreturn texts.%s(call.on) .. ": %s" .. %s%s', tabs, call.own, call.field, given, gives and (" .. call_observer.create_return_value_formatter(%s)(call.answer)"):format(gives) or "")
			end
			put('%sreturn texts.%s(call.on) .. ": %s(" .. %s%s", part " .. call.part .. ")" .. %s', tabs, call.own, call.field, call.given and what_for("text", call.given) .. "(call.given) .. " or "", "\1",
				call.way == "followed" and ("call_observer.create_subscription_event_formatter(%s)(call.heard)"):format(gives) or ("call_observer.create_result_formatter(%s)(call.result)"):format(call.way == "listed" and "call_observer.create_list_page_formatter(" .. gives .. ")" or gives))
			if call.way ~= "listed" then out[#out] = out[#out]:gsub('\1", part " %.%. call%.part %.%. "%)"', '")"')
			else out[#out] = out[#out]:gsub('\1", part "', call.given and '", part "' or '"part "') end
			out[#out] = out[#out]:gsub('%("" %.%. ', '("'):gsub('" %.%. "', "")
		end)
		put("end")
	end
	put("")
	put("-- For the wrapper modules of interfaces that use these types.")
	put("M.kinds, M.texts, M.walks = kinds, texts, walks")
	put("return M")
	local memory_types = {}
	for one in pairs(memory_used) do memory_types[#memory_types + 1] = one end
	table.sort(memory_types)
	for _, one in ipairs(memory_types) do
		table.insert(out, place_of_memory, ("local function bytes_of_%s(values)\n\t--: is(values, memories.%s)\n\t--: returns(memories.Bytes)\n\treturn values:bytes()\nend"):format(one, one))
	end
	if #memory_types > 0 then table.insert(out, place_of_memory, 'local memories = require("bind.memory")') end
	return table.concat(out, "\n") .. "\n"
end

return M
