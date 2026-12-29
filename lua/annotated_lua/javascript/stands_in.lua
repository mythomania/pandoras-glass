-- Holds a module of JavaScript that is written by hand to the Lua module that it replaces in a page. Whoever requires the Lua
-- module is checked against that one and compiled by its plan (plan.lua); the page then runs the other. So the other one
-- has to have what a use can reach:
--   of the module, each field that compiled code reads. Nothing else can reach one: a module is no value (refusals.lua)
--   of a class of the module, every member, as an object can get anywhere
--   of an object that it puts where the Lua has one of a class that the page has no code for, the members that compiled
--     code uses of that class. This is less than that class has: see `members` below
--   each type of the module that compiled code names, for TypeScript
-- What both have has to be the same kind of thing, and a function has to name as many parameters. What can't be seen in
-- the text (by_hand.lua) isn't compared: what a function does and returns, and the types of values.
--
-- stands_in(o) -> problems, in the form of source_file.lua, each at a place of the JavaScript. `used`: { field } or
--   { file, class, names }, of one that is about something that is used: whoever knows the places adds them
--   o.facts: of the Lua module (facts.lua). o.facts_of(path): of another file. o.by_hand: what by_hand.lua made of the
--   other one, o.path: where that is. o.has_code(path): whether the page has that Lua file compiled
--   o.fields: { [name] = true }: what compiled code reads of the module. o.types: the same of the types that it names
--   o.members: { [path] = { [class] = { [name] = true } } }: of asked.lua, of all compiled files. An object that reaches a
--     use through a declared type that isn't its class isn't in it
local new_plan = require("annotated_lua.javascript.plan")
local shapes = require("annotated_lua.javascript.shapes")

-- The one function that a type is, or nil.
local function function_of(type)
	local list, any = shapes.members(type)
	local found = nil
	for _, one in ipairs(list) do
		if one.kind == "function" then
			if found then return nil end
			found = one
		elseif one.kind ~= "nil" then
			return nil
		end
	end
	return not any and found or nil
end
local function type_of(entry) return entry.get or entry.value or entry.definition and entry.definition.scheme end
local function sorted(set)
	local list = {}
	for key in pairs(set) do
		if type(key) == "string" then list[#list + 1] = key end
	end
	table.sort(list)
	return list
end
local function plural(count) return count == 1 and "1 parameter" or count .. " parameters" end

return function(o)
	local facts, by_hand, js_path = o.facts, o.by_hand, o.path
	local lua_path = facts.path
	local problems = {}
	local function wrong(thing, message, text, used)
		problems[#problems + 1] = { file = js_path, from = thing and thing.from or 1, to = thing and thing.to or 1, message = message, text = text, used = used }
	end
	local plans = {}
	local function plan_of(path)
		local of = path == lua_path and facts or o.facts_of(path)
		if of and not plans[path] then plans[path] = { plan = new_plan(of, function() end), facts = of } end
		return plans[path]
	end

	-- name: as a caller writes it. wanted: how many parameters the Lua has. thing: what the JavaScript has there.
	local function compare_function(name, wanted, thing, from)
		local has = thing.kind == "class" and thing.new or thing.params
		if thing.kind == "value" then
			return
		elseif not has then
			wrong(thing, ("`%s` is a function in %s"):format(name, from))
		elseif not has.has_rest and has.count ~= wanted then
			wrong(thing, ("`%s` takes %s in %s, and %s here"):format(name, plural(wanted), from, plural(has.count)),
				has.count < wanted and "what a caller gives beyond that is dropped" or "no caller that is checked gives the others")
		end
	end

	local hold
	local held = {}
	-- thing: what stands for an object of that class. names: the members that it has to have, or nil for all.
	local function hold_object(thing, path, class_name, label, names)
		local of = plan_of(path)
		local class = nil
		for _, one in pairs(of and of.plan.classes or {}) do
			class = one.name == class_name and one or class
		end
		if not class or held[thing] then return end
		held[thing] = true
		local instance = of.facts.class(class.id)
		local missing, methods = {}, {}
		for _, node in ipairs(class.methods) do
			local name = node.type == "FunctionDecl" and node.target.key.value
			if name then
				methods[name] = true
				local member = node.method and thing.members[name] or not node.method and (thing.statics or {})[name]
				if names and not names[name] then
					-- Nothing that is compiled uses it.
				elseif not member then
					missing[#missing + 1] = name .. "()"
				else
					compare_function(label .. (node.method and ":" or ".") .. name, #node.func.params, member, path)
				end
			end
		end
		for _, key in ipairs(sorted(instance and instance.fields or {})) do
			local member = thing.members[key]
			if methods[key] or names and not names[key] then
				-- A method, or unused.
			elseif not member then
				missing[#missing + 1] = key
			else
				hold(member, type_of(instance.fields[key]), label .. "." .. key)
			end
		end
		if #missing > 0 and not thing.is_open then
			table.sort(missing)
			wrong(thing, ("`%s` has no %s"):format(label, table.concat(missing, ", ")), names and ("code that a page gets uses that of the %s of %s, which this stands for there"):format(class_name, path)
				or ("the %s of %s has it, and an object can get anywhere"):format(class_name, path), names and { file = path, class = class_name, names = missing } or nil)
		end
	end
	-- thing: what the JavaScript puts where the Lua has a value of that type.
	function hold(thing, type, label)
		if not type then return end
		if thing.kind == "nothing" or thing.can_be_nothing then
			if not shapes.kinds(type)["nil"] then
				wrong(thing, ("`%s` can be nothing here, and never is in %s"):format(label, lua_path))
			end
			if thing.kind == "nothing" then return end
		end
		for _, one in ipairs(shapes.members(type)) do
			if one.kind == "function" and (thing.kind == "function" or thing.kind == "class") then
				compare_function(label, #one.params, thing, lua_path)
			elseif one.kind == "table" and one.class and one.file and one.name and not o.has_code(one.file) then
				local names = one.file ~= lua_path and (o.members[one.file] and o.members[one.file][one.name] or {}) or nil
				if thing.kind == "object" or thing.kind == "class" then
					hold_object(thing, one.file, one.name, label, names)
				elseif names and next(names) then
					wrong(thing, ("`%s` is a %s of %s there, which a page has no code for; what it has can't be seen here"):format(label, one.name, one.file),
						"an object that is written here, or one of a class of this file, can be read", { file = one.file, class = one.name, names = sorted(names) })
				end
			end
		end
	end

	local last = nil
	for _, node in ipairs(facts.chunk.body) do
		last = node.type ~= "Annotation" and node or last
	end
	local value = last and last.type == "Return" and last.values[1]
	if not value then return problems end
	local own = plan_of(lua_path).plan
	local module_type = facts.type(value)
	local returned = own.classes[own.module or false]
	if (own.module and not returned) or (own.value and own.value.type == "Table") then
		local fields = {}
		for _, one in ipairs(shapes.members(module_type)) do
			fields = one.kind == "table" and one.fields or fields
		end
		local missing = {}
		for _, name in ipairs(sorted(fields)) do
			local export = own.exports[name]
			local class = own.makers[name] or export and export.id and own.classes[export.id]
			local thing = by_hand.exports[name]
			if class then
				-- A caller writes the class for it: `new` of it, or its name.
			elseif not thing then
				missing[#missing + 1] = o.fields[name] and name or nil
			else
				local func = function_of(type_of(fields[name]))
				if func then compare_function(name, #func.params, thing, lua_path) end
			end
		end
		if #missing > 0 then
			wrong(nil, ("doesn't give out %s"):format(table.concat(missing, ", ")), ("code that a page gets uses that of %s, which this replaces there"):format(lua_path), { fields = missing })
		end
	else
		local thing = by_hand.exports.default
		local func = function_of(module_type)
		if not thing then
			wrong(nil, ("gives out no default, which is what %s returns"):format(lua_path))
		elseif returned then
			if thing.kind == "class" then
				hold_object(thing, lua_path, returned.name, returned.name, nil)
			elseif thing.kind ~= "value" then
				wrong(thing, ("%s returns a class"):format(lua_path))
			end
		elseif func then
			compare_function("what it gives out", #func.params, thing, lua_path)
		end
	end
	local classes = {}
	for _, class in pairs(own.classes) do
		classes[#classes + 1] = class ~= returned and class or nil
	end
	table.sort(classes, function(a, b) return a.name < b.name end)
	for _, class in ipairs(classes) do
		local thing = by_hand.exports[class.exported]
		local is_used = o.members[lua_path] and o.members[lua_path][class.name] ~= nil
		for name, made in pairs(own.makers) do
			is_used = is_used or made == class and o.fields[name]
		end
		if thing and thing.kind == "class" then
			if class.maker then compare_function("new " .. class.exported, #class.maker.func.params, thing, lua_path) end
			hold_object(thing, lua_path, class.name, class.exported, nil)
		elseif thing then
			wrong(thing, ("`%s` is a class in %s"):format(class.exported, lua_path))
		elseif is_used then
			wrong(nil, ("gives out no class `%s`"):format(class.exported), ("code that a page gets uses that of %s, which this replaces there"):format(lua_path))
		end
	end
	local unnamed = {}
	for _, name in ipairs(sorted(o.types)) do
		unnamed[#unnamed + 1] = not by_hand.types[name] and name or nil
	end
	if #unnamed > 0 then
		wrong(nil, ("declares no type %s"):format(table.concat(unnamed, ", ")), ("code that a page gets names that of %s; a @typedef in a comment declares one"):format(lua_path))
	end
	return problems
end
