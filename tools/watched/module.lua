-- Makes the wrapper of an interface (lua/watching.lua) from its annotations, for the checker to check like all other code.
--
--   module.write(parse, name, source) -> the text of the module. parse: that of check/syntax.lua. name: what the interface is required as, such as
--     "folders.folder", and source: the text of that file. In it is a function for each type with functions that no other type of the file has in it,
--     named as the type: folder_watched.Folder(folder, watcher). An error if the interface has something that can't be watched yet
--
-- What an interface is made of is a table with functions, each { Told(T) }, { some value, Told(T) } or { Follower(T) } -> { Running }, or { some value } -> { Boolean }
-- for one that only compares; texts, numbers, booleans; and such tables again, with List, Optional, WithLosses and OneOf. Those of a OneOf are told apart by a
-- field that is a text for each. A field that is called `password` is never shown.
local M = {}

-- "results.Told" of results.Told(T), and T.
local function call_of(node, aliases)
	if node.type ~= "Call" then return nil end
	local callee = node.callee
	if callee.type == "Name" and aliases[callee.name] then callee = aliases[callee.name] end
	if callee.type == "Name" then return callee.name, node.args end
	return callee.object.name .. "." .. callee.key.value, node.args
end

function M.write(parse, name, source)
	local chunk = assert(parse(source))
	-- others: the interfaces that this one takes types from, by the locals that have them.
	local types, aliases, order, used, extended = {}, {}, {}, {}, {}
	local others, wanted = {}, {}
	for _, annotation in ipairs(chunk.body) do
		if annotation.type == "Local" then
			for i, value in ipairs(annotation.values) do
				if value.type == "Call" and value.callee.name == "require" and value.args[1].value ~= "results" then others[annotation.names[i].name] = value.args[1].value end
			end
		end
		for _, one in ipairs(annotation.type == "Annotation" and annotation.statements or {}) do
			if one.type == "Local" then aliases[one.names[1].name] = one.values[1]
			elseif one.type == "Assign" and one.targets[1].type == "Name" then
				types[one.targets[1].name] = one.values[1]
				order[#order + 1] = one.targets[1].name
			elseif one.type == "CallStatement" and one.call.callee.name == "extends" and one.call.args[1].type == "Name" and one.call.args[2].type == "Name" then
				local own = one.call.args[1].name
				extended[own] = extended[own] or {}
				table.insert(extended[own], one.call.args[2].name)
			end
		end
	end
	local short = name:match("[^.]*$")
	local out = {}
	local function put(text, ...) out[#out + 1] = select("#", ...) > 0 and text:format(...) or text end
	local function fail(node, what) error(("%s: %s can't be watched yet: %s"):format(name, what, source:sub(node.from, node.to)), 0) end

	-- Whether a type has functions in it, however deep.
	local function has_functions(node, seen)
		-- Of another file: it's wrapped there, and costs nothing if there is nothing in it.
		if node.type == "Index" then return others[node.object.name] ~= nil end
		if node.type == "Name" then
			local own = types[node.name]
			if not own or seen[node.name] then return false end
			seen[node.name] = true
			return has_functions(own, seen)
		elseif node.type == "Table" then
			for _, item in ipairs(node.items) do if has_functions(item.value, seen) then return true end end
		elseif node.type == "Call" then
			local called, args = call_of(node, aliases)
			if called == "Function" then return true end
			for _, one in ipairs(args) do if has_functions(one, seen) then return true end end
		end
		return false
	end
	-- What gives the Kind of a type. where: for whoever decides which texts are shown.
	local function kind(node, where)
		if node.type == "Name" and aliases[node.name] then node = aliases[node.name] end
		if node.type == "Name" then
			if node.name == "String" then return where:find("%.password$") and "watching.secret" or ("watching.text(watcher, %q)"):format(where) end
			local simple = ({ Number = "watching.number", Boolean = "watching.boolean" })[node.name]
			if simple then return simple end
			if types[node.name] then return ("kinds.%s(watcher)"):format(node.name) end
		elseif node.type == "Index" then
			if node.object.name == "results" and node.key.value == "Nothing" then return "watching.nothing" end
			if node.object.name == "results" and node.key.value == "Login" then return "watching.login(watcher)" end
			local other = others[node.object.name]
			if other then
				wanted[node.object.name] = other
				return ("%s_watched.kinds.%s(watcher)"):format(node.object.name, node.key.value)
			end
		else
			local called, args = call_of(node, aliases)
			if called == "List" then return ("watching.list(%s)"):format(kind(args[1], where)) end
			if called == "Optional" then return ("watching.optional(%s)"):format(kind(args[1], where)) end
			if called == "results.WithLosses" then return ("watching.with_losses(watcher, %s)"):format(kind(args[1], where)) end
		end
		fail(node, "this type")
	end
	-- The function of a type, or of an Optional one, and whether it is that.
	local function function_of(node)
		if node.type ~= "Call" then return nil end
		local called, args = call_of(node, aliases)
		if called == "Function" then return node, false end
		if called == "Optional" and args[1].type == "Call" and call_of(args[1], aliases) == "Function" then return args[1], true end
		return nil
	end
	local function is_thing(node)
		if node.type ~= "Table" then return false end
		for _, item in ipairs(node.items) do if function_of(item.value) then return true end end
		return false
	end
	local function watched(own, field, node)
		local _, args = call_of(node, aliases)
		local where = own .. "." .. field
		local takes = args[1].items
		local last = takes[#takes].value
		local result = args[2].items[1]
		if #takes == 1 and result and result.value.type == "Name" and result.value.name == "Boolean" then return ("watching.same(value.%s, %s)"):format(field, kind(last, where)) end
		local called, inner = call_of(last, aliases)
		local gives
		if called == "results.Follower" and #takes == 1 then return ("watching.following(watcher, on, %q, value.%s, %s)"):format(field, field, kind(inner[1], where)) end
		if called ~= "results.Told" or #takes > 2 then fail(node, "this function") end
		local part, of = call_of(inner[1], aliases)
		if part == "results.Part" then gives = ("watching.part(watcher, on, %q, %s)"):format(field .. "'s list_more", kind(of[1], where)) else gives = kind(inner[1], where) end
		if #takes == 2 then return ("watching.called_with(watcher, on, %q, value.%s, %s, %s)"):format(field, field, kind(takes[1].value, where), gives) end
		return ("watching.called(watcher, on, %q, value.%s, %s)"):format(field, field, gives)
	end

	put("-- From lua/%s.lua. Made by tools/watched/write.lua: don't change it here.", (name:gsub("%.", "/")))
	put("local %s = require(%q)", short, name)
	local place_of_others = #out + 1
	put('local watching = require("watching")')
	put("")
	put("--: local Watcher = watching.Watcher")
	put("-- What each wrapped one was, for when it's given back.")
	put("local kinds, M = {}, {}")
	for _, own in ipairs(order) do
		if is_thing(types[own]) then put("local %s_originals = weak_map() --: is(%s_originals, Map(%s.%s, %s.%s))", own, own, short, own, short, own) end
	end
	for _, own in ipairs(order) do
		local node = types[own]
		local thing = is_thing(node)
		put("")
		put("function kinds.%s(watcher)", own)
		put("\t--: is(watcher, Watcher)")
		if node.type == "Table" then
			local shown, copied, back, has = {}, {}, {}, has_functions(node, {})
			for _, item in ipairs(node.items) do
				local field, value = item.key.value, item.value
				local called, is_optional = function_of(value)
				if called then
					local how = watched(own, field, called)
					if is_optional then
						copied[#copied + 1] = ("%s = value.%s and %s or nil"):format(field, field, how)
					else copied[#copied + 1] = ("%s = %s"):format(field, how) end
				elseif value.type == "String" then
					copied[#copied + 1] = ("%s = %q"):format(field, value.value)
					back[#back + 1] = copied[#copied]
				else
					local how = kind(value, own .. "." .. field)
					shown[#shown + 1] = ('"%s%s = " .. %s.describe(value.%s)'):format(#shown > 0 and ", " or "", field, how, field)
					copied[#copied + 1] = has_functions(value, {}) and ("%s = %s.wrap(value.%s)"):format(field, how, field) or ("%s = value.%s"):format(field, field)
					back[#back + 1] = has_functions(value, {}) and ("%s = %s.unwrap(value.%s)"):format(field, how, field) or ("%s = value.%s"):format(field, field)
				end
			end
			local text = #shown > 0 and ('"%s { " .. %s .. " }"'):format(own, table.concat(shown, " .. ")) or ("%q"):format(own)
			put("\tlocal function describe(%s)", #shown > 0 and "value" or "")
			if #shown > 0 then put("\t\t--: is(value, %s.%s)", short, own) end
			put("\t\treturn %s", text:gsub('" %.%. "', ""))
			put("\tend")
			if not has then
				put("\treturn { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }")
			else
				put("\treturn { describe = describe, unwrap = function(value)")
				put("\t\t--: is(value, %s.%s)", short, own)
				if thing then put("\t\treturn %s_originals[value] or value", own) else put("\t\treturn { %s }", table.concat(back, ", ")) end
				put("\tend, wrap = function(value)")
				put("\t\t--: is(value, %s.%s)", short, own)
				if thing then
					put("\t\tlocal function on() return describe(%s) end", #shown > 0 and "value" or "")
					put("\t\tlocal wrapped = {")
				else put("\t\treturn {") end
				for _, one in ipairs(copied) do put("\t\t\t%s,", one) end
				if thing then
					put("\t\t} --: is(wrapped, %s.%s)", short, own)
					put("\t\t%s_originals[wrapped] = value", own)
					-- It can be given back as what it extends, too.
					for _, more in ipairs(extended[own] or {}) do put("\t\t%s_originals[wrapped] = value", more) end
					put("\t\treturn wrapped")
				else put("\t\t}") end
				put("\tend }")
			end
		else
			local called, args = call_of(node, aliases)
			if called ~= "OneOf" then fail(node, "this type") end
			local is_choice = true
			for _, one in ipairs(args) do is_choice = is_choice and one.type == "String" end
			local function branches(what)
				-- What can be chosen is part of the interface, and nothing that anybody wrote.
				if is_choice then return put("\t\treturn %s", what == "describe" and "('%q'):format(value)" or "value") end
				for i, one in ipairs(args) do
					local field, text
					for _, item in ipairs(one.type == "Name" and types[one.name] and types[one.name].items or fail(one, "this type")) do
						if item.value.type == "String" then field, text = item.key.value, item.value.value break end
					end
					if not field then fail(one, "this type") end
					if i == #args then put("\t\telse return kinds.%s(watcher).%s(value) end", one.name, what)
					else put("\t\t%s value.%s == %q then return kinds.%s(watcher).%s(value)", i == 1 and "if" or "elseif", field, text, one.name, what) end
				end
			end
			put("\treturn { describe = function(value)")
			put("\t\t--: is(value, %s.%s)", short, own)
			branches("describe")
			put("\tend, wrap = function(value)")
			put("\t\t--: is(value, %s.%s)", short, own)
			branches("wrap")
			put("\tend, unwrap = function(value)")
			put("\t\t--: is(value, %s.%s)", short, own)
			branches("unwrap")
			put("\tend }")
		end
		put("end")
		put("--: is_function(kinds.%s, { Watcher }, { watching.Kind(%s.%s) })", own, short, own)
	end
	-- What another has in it is wrapped where it comes from.
	local function mark(node)
		if node.type == "Name" then used[node.name] = true
		elseif node.type == "Table" then for _, item in ipairs(node.items) do mark(item.value) end
		elseif node.type == "Call" then for _, one in ipairs(node.args) do mark(one) end end
	end
	for _, own in ipairs(order) do mark(types[own]) end
	-- What others extend can also come by itself, though it's a part of something, such as the Folder that a File is moved to.
	for _, list in pairs(extended) do for _, more in ipairs(list) do used[more] = nil end end
	for _, own in ipairs(order) do
		if not used[own] and has_functions(types[own], {}) then
			put("")
			put("function M.%s(value, watcher)", own)
			put("\t--: is(value, %s.%s)", short, own)
			put("\t--: is(watcher, Watcher)")
			put("\treturn kinds.%s(watcher).wrap(value)", own)
			put("end")
			put("--: is_function(M.%s, { %s.%s, Watcher }, { %s.%s })", own, short, own, short, own)
		end
	end
	put("")
	put("-- For the wrappers of interfaces that have these types in them.")
	put("M.kinds = kinds")
	local locals = {}
	for own in pairs(wanted) do locals[#locals + 1] = own end
	table.sort(locals, function(a, b) return a > b end)
	for _, own in ipairs(locals) do table.insert(out, place_of_others, ('local %s_watched = require("%s_watched")'):format(own, wanted[own])) end
	put("")
	put("return M")
	return table.concat(out, "\n") .. "\n"
end

return M
