-- Makes the wrapper of an interface (lua/watching.lua, which says what is in it) from its annotations, for the checker to check like all other code.
--
--   module.write(parse, name, source, find) -> the text of the module, and what a wrapper has to know of it that has its types in it. parse: that of check/syntax.lua. name: what the interface is required as, such as
--     "folders.folder", and source: the text of that file. find(name) -> that of another interface, whose types this one has. In it is a function for each type with functions that no other type of the file has in it,
--     named as the type: folder_watched.Folder(folder, watcher). An error if the interface has something that can't be watched yet
--
-- What an interface is made of is a table with functions, each { Told(T) }, { some value, Told(T) } or { Follower(T) } -> { Running }, or { some value } -> { Boolean }
-- for one that only compares, or {} -> {} for one that ends something; texts, numbers, booleans; and such tables again, with List, Optional, WithLosses and OneOf. Those of a OneOf are told apart by a
-- field that is a text for each. results.Content(String) and results.Password(String) are texts that a watcher doesn't get, unless it wants the first.
-- results.Unwatched(T) is passed on as it is, and nobody is told of it. A case of a OneOf can be that, too, where it is what a Follower hears.
-- Types of another interface, as in plans.Plan with plans = require("plans.plan"), are wrapped by its wrapper: its calls and places are among this one's, and a
-- Visitor has the other's under the name of that local.
local M = {}

-- "results.Told" of results.Told(T), and T.
local function call_of(node, aliases)
	if node.type ~= "Call" then return nil end
	local callee = node.callee
	if callee.type == "Name" and aliases[callee.name] then callee = aliases[callee.name] end
	if callee.type == "Name" then return callee.name, node.args end
	return callee.object.name .. "." .. callee.key.value, node.args
end

function M.write(parse, name, source, find)
	local chunk = assert(parse(source))
	local types, aliases, order, used, extended = {}, {}, {}, {}, {}
	-- others: by the local that has it: { name, info }. info: what this function gives as its second result, only made if it's needed
	local others, others_used = {}, {}
	for _, annotation in ipairs(chunk.body) do
		if annotation.type == "Local" then
			for i, value in ipairs(annotation.values) do
				if value.type == "Call" and value.callee.name == "require" and value.args[1].value ~= "results" then others[annotation.names[i].name] = { name = value.args[1].value } end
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

	-- What is known of the interface that a type is from, and what the local is called, or nil if it is one of this file.
	local function other_of(node)
		local own = node.type == "Index" and others[node.object.name]
		if not own then return nil end
		if not own.info then
			own.info = select(2, M.write(parse, own.name, find(own.name), find))
			others_used[#others_used + 1] = node.object.name
			table.sort(others_used)
		end
		if own.info.functions[node.key.value] == nil then fail(node, "this type") end
		return own.info, node.object.name
	end

	-- Whether a type has functions in it, however deep.
	local function has_functions(node, seen)
		local other = other_of(node)
		if other then return other.functions[node.key.value] end
		if node.type == "Name" then
			local own = types[node.name]
			if not own or seen[node.name] then return false end
			seen[node.name] = true
			return has_functions(own, seen)
		elseif node.type == "Table" then
			for _, item in ipairs(node.items) do if has_functions(item.value, seen) then return true end end
		elseif node.type == "Call" then
			local called, args = call_of(node, aliases)
			if called == "Function" then return true elseif called == "results.Unwatched" then return false end
			for _, one in ipairs(args) do if has_functions(one, seen) then return true end end
		end
		return false
	end
	local function named(node) return node.type == "Name" and aliases[node.name] or node end
	-- "Content" of results.Content(String), or "Nothing" of results.Nothing, or nil
	local function of_results(node)
		node = named(node)
		if node.type == "Call" then
			local called, args = call_of(node, aliases)
			local special = called == "results.Content" and "Content" or called == "results.Password" and "Password" or nil
			if special and not (args[1].type == "Name" and args[1].name == "String") then fail(node, "this content") end
			return special
		end
		return node.type == "Index" and node.object.name == "results" and node.key.value or nil
	end
	-- What is in results.Unwatched(T), or in an Optional one, or nil
	local function unwatched(node)
		if node.type ~= "Call" then return nil end
		local called, args = call_of(node, aliases)
		return called == "results.Unwatched" and args[1] or called == "Optional" and unwatched(args[1]) or nil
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
	-- Where content or a password is that comes with a value, and isn't behind a function: { ["Message.text"] = true }
	local function places_in(node, where, found, seen)
		node = named(node)
		if unwatched(node) then return found end
		local special, other = of_results(node), other_of(node)
		if other then
			if other.content[node.key.value] then found[""] = true end
		elseif special == "Content" or special == "Password" or special == "Login" then found[special == "Content" and where or ""] = true
		elseif node.type == "Name" and types[node.name] and not seen[node.name] then
			seen[node.name] = true
			places_in(types[node.name], node.name, found, seen)
		elseif node.type == "Table" then for _, item in ipairs(node.items) do if item.key then places_in(item.value, where .. "." .. item.key.value, found, seen) end end
		elseif node.type == "Call" and not function_of(node) then for _, one in ipairs((select(2, call_of(node, aliases)))) do places_in(one, where, found, seen) end end
		return found
	end
	local function has_content(own) return next(places_in(types[own], own, {}, { [own] = true })) ~= nil end

	-- A type as this module writes it, unchanged.
	local function full(node)
		if node.type == "Name" then
			if aliases[node.name] then return full(aliases[node.name]) end
			return types[node.name] and short .. "." .. node.name or node.name
		elseif node.type == "Index" then return node.object.name .. "." .. node.key.value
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
	-- And as a watcher gets it.
	local function noted(node)
		local special = of_results(node)
		if special == "Content" then return "watching.Content" elseif special == "Login" then return "watching.SeenLogin" end
		node = named(node)
		local other, other_name = other_of(node)
		if other then return other.content[node.key.value] and other_name .. "_watched." .. node.key.value or full(node) end
		if node.type == "Name" then return types[node.name] and has_content(node.name) and node.name or full(node) end
		if node.type == "Call" and not function_of(node) then
			local called, args = call_of(node, aliases)
			local all = {}
			for i, one in ipairs(args) do all[i] = noted(one) end
			return called .. "(" .. table.concat(all, ", ") .. ")"
		end
		return full(node)
	end

	-- For each kind of type what lua/watching.lua has for it: `by`: "kind", "text" or "walk"
	local OWN = { kind = "kinds.%s(watcher)", text = "texts.%s", walk = "walks.%s" }
	local GIVEN = { kind = { String = "watching.text", Number = "watching.number", Boolean = "watching.boolean", Nothing = "watching.nothing", Login = "watching.login" },
		text = { String = "watching.quoted", Number = "watching.number_text", Boolean = "watching.boolean_text", Nothing = "watching.nothing_text", Login = "watching.login_text", Content = "watching.content_text" }, walk = {} }
	local AROUND = { kind = { List = "watching.list", Optional = "watching.optional", ["results.WithLosses"] = "watching.with_losses" },
		text = { List = "watching.list_text", Optional = "watching.optional_text", ["results.WithLosses"] = "watching.losses_text" },
		walk = { List = "watching.walk_list", Optional = "watching.walk_optional", ["results.WithLosses"] = "watching.walk_losses" } }
	-- where: of content. For "walk", nil if there can be no thing in it.
	local other_walks = {}
	local function what_for(by, node, where)
		if by == "walk" and not has_functions(node, {}) then return nil end
		local special = of_results(node)
		if special == "Content" and by == "kind" then return ("watching.content(keeps(watcher, %q))"):format(where) end
		if special and GIVEN[by][special] then return GIVEN[by][special] end
		node = named(node)
		local other, other_name = other_of(node)
		if other then
			if by == "kind" then return ("%s_watched.kinds.%s(watcher_of_%s(watcher))"):format(other_name, node.key.value, other_name) elseif by == "text" then return ("%s_watched.texts.%s"):format(other_name, node.key.value) end
			other_walks[other_name .. "_" .. node.key.value] = { local_name = other_name, type = node.key.value, noted = noted(node) }
			return ("walks.%s_%s"):format(other_name, node.key.value)
		end
		if node.type == "Name" then
			if GIVEN[by][node.name] then return GIVEN[by][node.name] end
			if types[node.name] then return OWN[by]:format(node.name) end
		elseif node.type == "Call" then
			local called, args = call_of(node, aliases)
			if AROUND[by][called] then return ("%s(%s)"):format(AROUND[by][called], what_for(by, args[1], where)) end
		end
		fail(node, "this type")
	end

	-- What a function is: { does, type, given = node, gives = node, way = "called", "listed", "followed" or "compared", takes = node }
	local calls = {}
	local function describe(own, field, node)
		local _, args = call_of(node, aliases)
		local takes = args[1].items
		if #takes == 0 and #args[2].items == 0 then
			return { way = "ended", does = short .. "." .. own .. "." .. field, type = own .. "_" .. field, own = own, field = field, where = own .. "." .. field,
				gives = { type = "Index", object = { type = "Name", name = "results" }, key = { value = "Nothing" } } }
		elseif #takes == 0 then fail(node, "this function") end
		local last = takes[#takes].value
		local result = args[2].items[1]
		if #takes == 1 and result and result.value.type == "Name" and result.value.name == "Boolean" then return { way = "compared", takes = last } end
		local called, inner = call_of(last, aliases)
		local call = { does = short .. "." .. own .. "." .. field, type = own .. "_" .. field, own = own, field = field, where = own .. "." .. field, given = #takes == 2 and takes[1].value or nil }
		if called == "results.Follower" and #takes == 1 then call.way, call.gives = "followed", inner[1]
		elseif called ~= "results.Told" or #takes > 2 then fail(node, "this function")
		else
			local part, of = call_of(inner[1], aliases)
			if part == "results.Part" then call.way, call.gives = "listed", of[1] else call.way, call.gives = "called", inner[1] end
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
		places_in(call.gives, call.where, places, {})
	end
	places[""] = nil
	for _, own in ipairs(others_used) do for _, place in ipairs(others[own].info.places) do places[place] = true end end
	local all_places = {}
	for place in pairs(places) do all_places[#all_places + 1] = place end
	table.sort(all_places)

	put("-- From lua/%s.lua. Made by tools/watched/write.lua: don't change it here.", (name:gsub("%.", "/")))
	put("local %s = require(%q)", short, name)
	for _, own in ipairs(others_used) do
		put("local %s = require(%q)", own, others[own].name)
		put("local %s_watched = require(%q)", own, others[own].name .. "_watched")
	end
	put('local results = require("results")')
	put('local watching = require("watching")')
	put("")
	local place_type = types.Place and "ContentPlace" or "Place"
	if #all_places > 0 then
		local quoted = {}
		for i, place in ipairs(all_places) do quoted[i] = ("%q"):format(place) end
		-- Only a table or a choice can have a name.
		if #quoted > 1 then put("--: %s = OneOf(%s)", place_type, table.concat(quoted, ", ")) else place_type = quoted[1] end
	end
	-- What has content, as a watcher gets it.
	for _, own in ipairs(order) do
		local node = types[own]
		if has_content(own) then
			if node.type == "Table" then
				local fields = {}
				for _, item in ipairs(node.items) do
					if of_results(item.value) ~= "Password" then fields[#fields + 1] = item.key.value .. " = " .. noted(item.value) end
				end
				put("--: %s = { %s }", own, table.concat(fields, ", "))
			else put("--: %s = %s", own, noted(node)) end
		end
	end
	local union = {}
	for i, call in ipairs(calls) do
		local own = has_content(call.own) and call.own or short .. "." .. call.own
		local gives = noted(call.gives)
		put("--: %s = { does = %q, on = %s%s%s }", call.type, call.does, own, call.given and ", given = " .. noted(call.given) or "",
			call.way == "followed" and (", heard = Optional(watching.Heard(%s))"):format(gives) or call.way == "listed" and (", part = Number, result = Optional(results.Result(watching.SomeOf(%s)))"):format(gives)
				or (", result = Optional(results.Result(%s))"):format(gives))
		union[i] = call.type
	end
	for _, own in ipairs(others_used) do if #others[own].info.calls > 0 then union[#union + 1] = own .. "_watched.Call" end end
	put("--: Call = %s", #union > 1 and "OneOf(" .. table.concat(union, ", ") .. ")" or union[1])
	put("--: Watcher = { began = Function({ Call }, { Function({ Call }, {}) })%s }", #all_places > 0 and (", keeps_content = Optional(Function({ %s }, { Boolean }))"):format(place_type) or "")
	local things = {}
	for _, own in ipairs(order) do if is_thing(types[own]) then things[#things + 1] = ("%s = Optional(Function({ %s }, {}))"):format(own, has_content(own) and own or short .. "." .. own) end end
	for _, own in ipairs(others_used) do if #others[own].info.calls > 0 then things[#things + 1] = ("%s = Optional(%s_watched.Visitor)"):format(own, own) end end
	put("--: Visitor = { %s }", table.concat(things, ", "))
	put("")
	put("local kinds, texts, walks, M = {}, {}, {}, {}")
	local place_of_walks = #out + 1
	put("-- What each wrapped one was, for when it's given back.")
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
		put("\tlocal keeps_content = watcher.keeps_content")
		put("\treturn keeps_content ~= nil and keeps_content(place)")
		put("end")
	end

	for _, own in ipairs(others_used) do
		local info = others[own].info
		put("")
		put("local function watcher_of_%s(%s)", own, (#info.calls > 0 or #info.places > 0) and "watcher" or "_")
		put("\t--: is(%s, Watcher)", (#info.calls > 0 or #info.places > 0) and "watcher" or "_")
		if #info.calls > 0 then
			put("\treturn { began = function(call)")
			put("\t\tlocal went_on = watcher.began(call)")
			put("\t\treturn function(now) went_on(now) end")
			put("\tend%s }", #info.places > 0 and ", keeps_content = function(place) return keeps(watcher, place) end" or "")
		else put("\treturn { began = function() return function() end end%s }", #info.places > 0 and ", keeps_content = function(place) return keeps(watcher, place) end" or "") end
		put("end")
		put("--: is_function(watcher_of_%s, { Watcher }, { %s_watched.Watcher })", own, own)
	end

	-- The type that a case of a OneOf has, the field that tells it apart, and what is in that.
	local function case_of(node)
		local inner = unwatched(node) or node
		for _, item in ipairs(inner.type == "Name" and types[inner.name] and types[inner.name].items or fail(node, "this type")) do
			if item.value.type == "String" then return inner, item.key.value, item.value.value end
		end
		fail(node, "this type")
	end
	-- What says of a value that a watcher is told of it, or nil if it's told of all.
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

	-- The function of the wrapper. `value`: the wrapped one; on(): the wrapper itself, as the watcher gets it
	local function wrapped(call, field)
		if call.way == "compared" then return ("watching.compared(value.%s, %s)"):format(field, what_for("kind", call.takes, "")) end
		local lines = {}
		local function add(text, ...) lines[#lines + 1] = text:format(...) end
		local gives, original = what_for("kind", call.gives, call.where), "own_" .. field
		local made = ("{ does = %q, on = on()%s%s }"):format(call.does, call.given and ", given = given_noted" or "",
			call.way == "followed" and ", heard = heard" or call.way == "listed" and ", part = part, result = result" or ", result = result")
		local parameters = call.way == "followed" and "heard" or call.way == "listed" and "part, result" or "result"
		local function finish(prefix, asked, suffix)
			local only = call.way == "followed" and watched_ones(call.gives) or nil
			if call.way == "ended" then add("%swatching.ended(%s, watcher.began, function(%s)", prefix, asked, parameters)
			else add("%swatching.%s(%s, %s, watcher.began, function(%s)", prefix, only and "followed_in_part" or call.way, asked, gives, parameters) end
			add("\t\t\t\tlocal call = %s --: is(call, %s)", made, call.type)
			add("\t\t\t\treturn call")
			add("\t\t\tend%s)%s", call.way == "listed" and ", 1" or only and ", " .. only or "", suffix)
		end
		if call.given then
			local takes = what_for("kind", call.given, call.where)
			add("function(given, told)")
			add("\t\t\tlocal given_noted = %s.note(given)", takes)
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
		if has or content then put("\t--: is(watcher, Watcher)") end
		-- What each of the three does with a value.
		local function finish(what)
			put("\tend")
			put("\t--: is_function(%s, { %s.%s }, { %s })", what, short, own, what == "note" and seen or short .. "." .. own)
		end
		local function begin(what) put("\tlocal function %s(value)", what) put("\t\t--: is(value, %s.%s)", short, own) end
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
				elseif of_results(value) == "Password" then wraps[#wraps + 1], unwraps[#unwraps + 1] = plain, plain
				else
					local how, inner = what_for("kind", value, own .. "." .. field), has_functions(value, {})
					wraps[#wraps + 1] = inner and ("%s = %s.wrap(value.%s)"):format(field, how, field) or plain
					unwraps[#unwraps + 1] = inner and ("%s = %s.unwrap(value.%s)"):format(field, how, field) or plain
					notes[#notes + 1] = next(places_in(value, "", {}, {})) and ("%s = %s.note(value.%s)"):format(field, how, field) or plain
				end
			end
			if content then
				begin("note")
				put("\t\tlocal own = { %s } --: is(own, %s)", table.concat(notes, ", "), own)
				if thing then
					local all = {}
					for place in pairs(places_in(node, own, {}, { [own] = true })) do all[#all + 1] = place ~= "" and ("keeps(watcher, %q)"):format(place) or "false" end
					table.sort(all)
					put("\t\tif %s then %s_whole[own] = value end", table.concat(all, " and "), own)
				end
				put("\t\treturn own")
				finish("note")
			end
			if has then
				begin("unwrap")
				if thing then put("\t\treturn %s_originals[value] or value", own) else put("\t\treturn { %s }", table.concat(unwraps, ", ")) end
				finish("unwrap")
				begin("wrap")
				if thing then
					for _, one in ipairs(originals) do put("\t\t%s", one) end
					put("\t\tlocal kept = {} --: is(kept, List(%s.%s))", short, own)
					put("\t\tlocal function on() return %s end", content and "note(kept[1] or value)" or "kept[1] or value")
				end
				put(thing and "\t\tlocal wrapped = {" or "\t\treturn {")
				for _, one in ipairs(wraps) do put("\t\t\t%s,", (one:gsub("%%", "%%%%"))) end
				if thing then
					put("\t\t} --: is(wrapped, %s.%s)", short, own)
					put("\t\tkept[1] = wrapped")
					put("\t\t%s_originals[wrapped] = value", own)
					-- It can be given back as what it extends, too.
					for _, more in ipairs(extended[own] or {}) do put("\t\t%s_originals[wrapped] = value", more) end
					put("\t\treturn wrapped")
				else put("\t\t}") end
				finish("wrap")
			end
		else
			local called, args = call_of(node, aliases)
			if called ~= "OneOf" then fail(node, "this type") end
			local is_choice = true
			for _, one in ipairs(args) do is_choice = is_choice and one.type == "String" end
			local function branches(way)
				for i, one in ipairs(args) do
					local inner, field, text = case_of(one)
					one = inner
					if i == #args then put("\t\telse %s end", way(one.name)) else put("\t\t%s value.%s == %q then %s", i == 1 and "if" or "elseif", field, text, way(one.name)) end
				end
			end
			for _, what in ipairs({ content and "note" or "", has and "unwrap" or "", has and "wrap" or "" }) do
				if what ~= "" then
					begin(what)
					branches(function(one) return ("return kinds.%s(watcher).%s(value)"):format(one, what) end)
					put("\tend")
				end
			end
			put("\treturn { wrap = %s, unwrap = %s, note = %s }", has and "wrap" or "function(value) return value end", has and "unwrap" or "function(value) return value end", content and "note" or "function(value) return value end")
			put("end")
			put("--: is_function(kinds.%s, { Watcher }, { watching.Kind(%s.%s, %s) })", own, short, own, seen)
			put("function texts.%s(value)", own)
			put("\t--: is(value, %s)", seen)
			if is_choice then put("\treturn watching.quoted(value)") else
				branches(function(one) return ("return texts.%s(value)"):format(one) end)
			end
			put("end")
			if has then
				put("function walks.%s(value, visitor)", own)
				put("\t--: is(value, %s)", seen)
				put("\t--: is(visitor, Visitor)")
				branches(function(one) return has_functions(types[one], {}) and ("walks.%s(value, visitor)"):format(one) or "return" end)
				put("end")
			end
		end
		if node.type == "Table" then
			put("\treturn { wrap = %s, unwrap = %s, note = %s }", has and "wrap" or "function(value) return value end", has and "unwrap" or "function(value) return value end", content and "note" or "function(value) return value end")
			put("end")
			put("--: is_function(kinds.%s, { Watcher }, { watching.Kind(%s.%s, %s) })", own, short, own, seen)
			local shown, walked = {}, {}
			for _, item in ipairs(node.items) do
				local field, value = item.key.value, item.value
				if not function_of(value) and not unwatched(value) and value.type ~= "String" and of_results(value) ~= "Password" then
					shown[#shown + 1] = ('"%s%s = " .. %s(value.%s)'):format(#shown > 0 and ", " or "", field, what_for("text", value), field)
					local walk = what_for("walk", value)
					if walk then walked[#walked + 1] = ("\t%s(value.%s, visitor)"):format(walk, field) end
				end
			end
			put("function texts.%s(%s)", own, #shown > 0 and "value" or "_")
			put("\t--: is(%s, %s)", #shown > 0 and "value" or "_", seen)
			local text = #shown > 0 and ('"%s { " .. %s .. " }"'):format(own, table.concat(shown, " .. ")) or ("%q"):format(own)
			put("\treturn %s", (text:gsub('" %.%. "', ""):gsub("%%", "%%%%")))
			put("end")
			if has then
				put("function walks.%s(value, visitor)", own)
				put("\t--: is(value, %s)", seen)
				put("\t--: is(visitor, Visitor)")
				if thing then
					put("\tlocal take = visitor.%s", own)
					put("\tif take then take(value) end")
				end
				for _, one in ipairs(walked) do put(one) end
				put("end")
			end
		end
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
	for _, own in ipairs(order) do
		if is_thing(types[own]) and has_content(own) then
			put("")
			put("function M.whole_%s(value)", own)
			put("\t--: is(value, %s)", own)
			put("\treturn %s_whole[value]", own)
			put("end")
			put("--: is_function(M.whole_%s, { %s }, { Optional(%s.%s) })", own, own, short, own)
		end
	end
	-- One branch for each function, and for each interface whose calls are among these; the last is what is left. way_of_other(local, tabs)
	local function each_call(way, way_of_other)
		local with_calls = {}
		for _, own in ipairs(others_used) do if #others[own].info.calls > 0 then with_calls[#with_calls + 1] = own end end
		if #calls == 1 and #with_calls == 0 then return way(calls[1], "\t") end
		for i, call in ipairs(calls) do
			if i == #calls and #with_calls == 0 then put("\telse") else put("\t%s call.does == %q then", i == 1 and "if" or "elseif", call.does) end
			way(call, "\t\t")
		end
		for i, own in ipairs(with_calls) do
			if i == #with_calls then put("\telse") else
				local all = {}
				for k, does in ipairs(others[own].info.calls) do all[k] = ("call.does == %q"):format(does) end
				put("\telseif %s then", table.concat(all, " or "))
			end
			way_of_other(own, "\t\t")
		end
		put("\tend")
	end
	put("")
	put("function M.visit(call, visitor)")
	put("\t--: is(call, Call)")
	put("\t--: is(visitor, Visitor)")
	each_call(function(call, tabs)
		put("%swalks.%s(call.on, visitor)", tabs, call.own)
		local given, gives = call.given and what_for("walk", call.given), what_for("walk", call.gives)
		if given then put("%s%s(call.given, visitor)", tabs, given) end
		if gives then
			if call.way == "followed" then put("%swatching.walk_heard(%s)(call.heard, visitor)", tabs, gives)
			else put("%swatching.walk_result(%s)(call.result, visitor)", tabs, call.way == "listed" and "watching.walk_some(" .. gives .. ")" or gives) end
		end
	end, function(own, tabs)
		put("%slocal its = visitor.%s", tabs, own)
		put("%sif its then %s_watched.visit(call, its) end", tabs, own)
	end)
	put("end")
	put("")
	put("function M.to_text(call)")
	put("\t--: is(call, Call)")
	each_call(function(call, tabs)
		local gives = what_for("text", call.gives)
		put('%sreturn texts.%s(call.on) .. ": %s(" .. %s%s", part " .. call.part .. ")" .. %s', tabs, call.own, call.field, call.given and what_for("text", call.given) .. "(call.given) .. " or "", "\1",
			call.way == "followed" and ("watching.heard_text(%s)(call.heard)"):format(gives) or ("watching.result_text(%s)(call.result)"):format(call.way == "listed" and "watching.some_text(" .. gives .. ")" or gives))
		if call.way ~= "listed" then out[#out] = out[#out]:gsub('\1", part " %.%. call%.part %.%. "%)"', '")"')
		else out[#out] = out[#out]:gsub('\1", part "', call.given and '", part "' or '"part "') end
		out[#out] = out[#out]:gsub('%("" %.%. ', '("'):gsub('" %.%. "', "")
	end, function(own, tabs) put("%sreturn %s_watched.to_text(call)", tabs, own) end)
	put("end")
	put("--: is_function(M.to_text, { Call }, { String })")
	put("")
	put("-- For the wrappers of interfaces that have these types in them.")
	put("M.kinds, M.texts, M.walks = kinds, texts, walks")
	put("return M")
	local walked = {}
	for own in pairs(other_walks) do walked[#walked + 1] = own end
	table.sort(walked, function(a, b) return a > b end)
	for _, own in ipairs(walked) do
		local walk = other_walks[own]
		table.insert(out, place_of_walks, ("function walks.%s(value, visitor)\n\t--: is(value, %s)\n\t--: is(visitor, Visitor)\n\tlocal its = visitor.%s\n\tif its then %s_watched.walks.%s(value, its) end\nend"):format(own, walk.noted, walk.local_name, walk.local_name, walk.type))
	end
	local info = { calls = {}, places = all_places, functions = {}, content = {} }
	for _, call in ipairs(calls) do info.calls[#info.calls + 1] = call.does end
	for _, own in ipairs(others_used) do for _, does in ipairs(others[own].info.calls) do info.calls[#info.calls + 1] = does end end
	for _, own in ipairs(order) do info.functions[own], info.content[own] = has_functions(types[own], {}), has_content(own) end
	return table.concat(out, "\n") .. "\n", info
end

return M
