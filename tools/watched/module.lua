-- Makes the wrapper of an interface (lua/watching.lua) from its annotations, for the checker to check like all other code.
--
--   module.write(parse, name, source) -> the text of the module. parse: that of check/syntax.lua. name: what the interface is required as, such as
--     "folders.folder", and source: the text of that file. In it is a function for each type with functions that no other type of the file has in it,
--     named as the type: folder_watched.Folder(folder, watcher). An error if the interface has something that can't be watched yet
--
-- What an interface is made of is a table with functions, each { Told(T) }, { some value, Told(T) } or { Follower(T) } -> { Running }, texts, numbers, booleans,
-- and such tables again, with List, Optional and OneOf. Those of a OneOf are told apart by a field that is a text for each.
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
	local types, aliases, order, used = {}, {}, {}, {}
	for _, annotation in ipairs(chunk.body) do
		for _, one in ipairs(annotation.type == "Annotation" and annotation.statements or {}) do
			if one.type == "Local" then aliases[one.names[1].name] = one.values[1]
			elseif one.type == "Assign" and one.targets[1].type == "Name" then
				types[one.targets[1].name] = one.values[1]
				order[#order + 1] = one.targets[1].name
			end
		end
	end
	local short = name:match("[^.]*$")
	local out = {}
	local function put(text, ...) out[#out + 1] = select("#", ...) > 0 and text:format(...) or text end
	local function fail(node, what) error(("%s: %s can't be watched yet: %s"):format(name, what, source:sub(node.from, node.to)), 0) end

	-- Whether a type has functions in it, however deep.
	local function has_functions(node, seen)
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
	-- What gives the Kind of a type.
	local function kind(node)
		if node.type == "Name" and aliases[node.name] then node = aliases[node.name] end
		if node.type == "Name" then
			local simple = ({ String = "watching.text", Number = "watching.number", Boolean = "watching.boolean" })[node.name]
			if simple then return simple end
			if types[node.name] then return ("kinds.%s(watcher)"):format(node.name) end
		elseif node.type == "Index" then
			if node.object.name == "results" and node.key.value == "Nothing" then return "watching.nothing" end
		else
			local called, args = call_of(node, aliases)
			if called == "List" then return ("watching.list(%s)"):format(kind(args[1])) end
			if called == "Optional" then return ("watching.optional(%s)"):format(kind(args[1])) end
		end
		fail(node, "this type")
	end
	local function watched(field, node)
		local _, args = call_of(node, aliases)
		local takes = args[1].items
		local last = takes[#takes].value
		local called, inner = call_of(last, aliases)
		local gives
		if called == "results.Follower" and #takes == 1 then return ("watching.following(watcher, on, %q, value.%s, %s)"):format(field, field, kind(inner[1])) end
		if called ~= "results.Told" or #takes > 2 then fail(node, "this function") end
		local part, of = call_of(inner[1], aliases)
		if part == "results.Part" then gives = ("watching.part(watcher, on, %q, %s)"):format(field .. "'s list_more", kind(of[1])) else gives = kind(inner[1]) end
		if #takes == 2 then return ("watching.called_with(watcher, on, %q, value.%s, %s, %s)"):format(field, field, kind(takes[1].value), gives) end
		return ("watching.called(watcher, on, %q, value.%s, %s)"):format(field, field, gives)
	end

	put("-- From lua/%s.lua. Made by tools/watched/write.lua: don't change it here.", (name:gsub("%.", "/")))
	put("local %s = require(%q)", short, name)
	put('local watching = require("watching")')
	put("")
	put("--: local Watcher = watching.Watcher")
	put("local kinds, M = {}, {}")
	for _, own in ipairs(order) do
		local node = types[own]
		put("")
		put("function kinds.%s(watcher)", own)
		put("\t--: is(watcher, Watcher)")
		if node.type == "Table" then
			local shown, copied, has = {}, {}, has_functions(node, {})
			for _, item in ipairs(node.items) do
				local field, value = item.key.value, item.value
				local is_function = value.type == "Call" and call_of(value, aliases) == "Function"
				if is_function then copied[#copied + 1] = ("%s = %s"):format(field, watched(field, value))
				elseif value.type == "String" then copied[#copied + 1] = ("%s = %q"):format(field, value.value)
				else
					shown[#shown + 1] = ('"%s%s = " .. %s.describe(value.%s)'):format(#shown > 0 and ", " or "", field, kind(value), field)
					copied[#copied + 1] = has_functions(value, {}) and ("%s = %s.wrap(value.%s)"):format(field, kind(value), field) or ("%s = value.%s"):format(field, field)
				end
			end
			put("\tlocal function describe(%s)", #shown > 0 and "value" or "")
			if #shown > 0 then put("\t\t--: is(value, %s.%s)", short, own) end
			put(#shown > 0 and '\t\treturn "%s { " .. %s .. " }"' or '\t\treturn "%s"%s', own, table.concat(shown, " .. "))
			put("\tend")
			put("\treturn { describe = describe, wrap = function(value)")
			if has then
				put("\t\t--: is(value, %s.%s)", short, own)
				put("\t\tlocal function on() return describe(%s) end", #shown > 0 and "value" or "")
				put("\t\treturn {")
				for _, one in ipairs(copied) do put("\t\t\t%s,", one) end
				put("\t\t}")
			else put("\t\treturn value") end
			put("\tend }")
		else
			local called, args = call_of(node, aliases)
			if called ~= "OneOf" then fail(node, "this type") end
			local function branches(what)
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
	put("return M")
	return table.concat(out, "\n") .. "\n"
end

return M
