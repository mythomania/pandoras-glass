-- Makes what carries an interface to a page (lua/web/carried.lua) from its annotations, for the checker to check like all other code.
--
--   module.write(watched, parse, name, read) -> the text of the module. watched: lua/watching_from_annotations/module.lua, which knows what is in an interface; the rest as it takes it.
--     In it is, for each type of the interface, File(side) -> a Carried(file.File). An error if the interface has something that can't be carried
--     hash(text) -> 8 characters: what is written says by one what the annotations of the interface and of all that it uses were
--
-- A type is written as a thing with an address if it has functions, or if a `find_one(key)` of its interface tells it: the way "…/list/KEY" then leads to it, whether
-- or not anything can be done with it. Everything else is a value and is copied.
--
-- What is asked for from afar can't be there at once. So a function that gives something at once is only possible if it compares (results.Key says how).
local M = {}

-- Another one whenever something is written as JSON in another way, as pages keep what they got.
local FORMAT = "3"

local GIVEN = { String = "carried.text", Number = "carried.number", Boolean = "carried.boolean" }
local OF_RESULTS = { Nothing = "carried.nothing", Login = "carried.login", Loss = "carried.loss", Content = "carried.content", Password = "carried.password" }
local AROUND = { List = "carried.list(%s, side)", Optional = "carried.optional(%s)", ["results.WithLosses"] = "carried.with_losses(%s, side)" }

function M.write(watched, parse, name, read, hash)
	local own = watched.analyze(parse, name, read)
	local types, short, fail = own.types, own.declared.short, own.fail
	local out, needed = {}, {}
	local function put(text, ...) out[#out + 1] = select("#", ...) > 0 and text:format(...) or text end

	local function kind(node)
		local special = own.of_results(node)
		if special and OF_RESULTS[special] then return OF_RESULTS[special] end
		node = own.named(node)
		local other, other_name = own.other_of(node)
		if other then
			needed[other.declared.short] = other.declared.name
			return ("%s_carried.%s(side)"):format(other.declared.short, other_name)
		end
		if node.type == "Name" then
			if types[node.name] then return ("M.%s(side)"):format(node.name) end
			if GIVEN[node.name] then return GIVEN[node.name] end
		elseif node.type == "Call" then
			local called, args = own.call_of(node)
			if AROUND[called] then return AROUND[called]:format(kind(args[1])) end
		end
		fail(node, "this type")
	end
	-- The function of the same thing that tells one of those that this one lists, by its key.
	local function one_of(own_name, call, gives)
		local calls = own.by_field[own_name]
		local other = calls.find_one
		if not other or other == call or other.way ~= "called" or not other.given or kind(other.given) ~= "carried.text" then return "" end
		local around, args = own.call_of(other.gives)
		if around ~= "Optional" then return "" end
		local one = kind(args[1])
		local list = AROUND.List:format(one)
		if call.way == "listed" and gives == one or gives == list or gives == AROUND["results.WithLosses"]:format(list) then return ' one = "find_one",' end
		return ""
	end
	local function does(marks)
		marks = marks or {}
		return marks.ReadOnly and "reads" or marks.Idempotent and "can repeat" or "changes"
	end
	local function has_side(text) return text:find("side", 1, true) and "side" or "_" end

	-- What has an address (above).
	local function has_functions(name) return own.is_thing(types[name]) end
	local found_by_key = {}
	for _, own_name in ipairs(own.declared.order) do
		local call = types[own_name].type == "Table" and has_functions(own_name) and own.by_field[own_name].find_one
		if call and call.way == "called" and call.given and kind(call.given) == "carried.text" then
			local around, args = own.call_of(call.gives)
			local one = around == "Optional" and own.named(args[1])
			if one and one.type == "Name" and types[one.name] and types[one.name].type == "Table" then found_by_key[one.name] = true end
		end
	end
	local function is_addressed(own_name) return has_functions(own_name) or found_by_key[own_name] == true end
	-- What each part of the module is made of, so that what it needs is known before it's written.
	local function table_of(own_name, node)
		local thing, body = is_addressed(own_name), {}
		local function add(text, ...) body[#body + 1] = select("#", ...) > 0 and text:format(...) or text end
		local written, reads, calls, literals, key = {}, {}, {}, {}, nil
		for _, item in ipairs(node.items) do
			local field, value = item.key.value, item.value
			local called, is_optional = own.function_of(value)
			if called then
				local call = own.by_field[own_name][field]
				if call.way == "compared" then reads[#reads + 1] = ("%s = function(other) return carried.is_same(at, %s_at.get(other)) end"):format(field, call.takes.name)
				elseif call.way == "followed" then
					local gives, how, tabs = kind(call.gives), does(called.marks), is_optional and "\t\t\t" or "\t\t"
					local lines = { ("\t\tlocal own_%s = value.%s"):format(field, field) }
					if is_optional then lines[2] = ("\t\tif own_%s then"):format(field) end
					lines[#lines + 1] = ('%scalls["%s"] = { does = "%s", call = carried.only_followed, follow = function(own_way, hear) return carried.give_followed(own_%s, %s, own_way, hear) end }'):format(tabs, field, how, field, gives)
					if is_optional then lines[#lines + 1] = "\t\tend" end
					calls[#calls + 1] = table.concat(lines, "\n")
					local followed = ('function(follower) return carried.follow(side, at, "%s", %s, follower) end'):format(field, gives)
					reads[#reads + 1] = is_optional and ('%s = can["%s"] and side.follow and %s or nil'):format(field, field, followed) or ("%s = %s"):format(field, followed)
				elseif call.way == "answered" or call.way == "begun" then fail(value, "a function that can't say how it went")
				else
					local gives, how = kind(call.gives), does(called.marks)
					local one = one_of(own_name, call, gives)
					if call.way == "listed" then gives = ("carried.part(%s, side)"):format(gives) end
					local tabs = is_optional and "\t\t\t" or "\t\t"
					local lines = { ("\t\tlocal own_%s = value.%s"):format(field, field) }
					if is_optional then lines[2] = ("\t\tif own_%s then"):format(field) end
					lines[#lines + 1] = ('%scalls["%s"] = { does = "%s",%s%s%s call = function(%s, own_way, hear)'):format(tabs, field, how, one, called.marks and called.marks.Destructive and " destroys = true," or "",
						called.marks and called.marks.Lasting and " lasts = true," or "", call.given and "given" or "_")
					if call.given then
						lines[#lines + 1] = ("%s\tlocal own_given = %s.read(given)"):format(tabs, kind(call.given))
						lines[#lines + 1] = ("%s\treturn carried.give(function(told) return own_%s(own_given, told) end, %s, own_way, hear)"):format(tabs, field, gives)
					else lines[#lines + 1] = ("%s\treturn carried.give(own_%s, %s, own_way, hear)"):format(tabs, field, gives) end
					lines[#lines + 1] = tabs .. "end }"
					if is_optional then lines[#lines + 1] = "\t\tend" end
					calls[#calls + 1] = table.concat(lines, "\n")
					local asked = ('function(%s) return carried.ask(side, at, "%s", "%s", %s, %s, told) end'):format(call.given and "given, told" or "told", field, how,
						call.given and kind(call.given) .. '.write(given, "")' or "nil", gives)
					reads[#reads + 1] = is_optional and ('%s = can["%s"] and %s or nil'):format(field, field, asked) or ("%s = %s"):format(field, asked)
				end
			elseif value.type == "String" then
				literals[#literals + 1] = ('carried.field("%s", %q)'):format(field, '"' .. value.value .. '"')
				written[#written + 1] = literals[#literals]
				reads[#reads + 1] = ("%s = %q"):format(field, value.value)
			else
				local around, inner = own.call_of(value)
				local marks = value.marks or around == "Optional" and inner[1].marks
				if marks and marks.Key then key = field end
				local how = kind(value)
				written[#written + 1] = ('carried.field("%s", %s.write(value.%s, way .. "/%s"))'):format(field, how, field, field)
				reads[#reads + 1] = ("%s = %s.read(f.%s)"):format(field, how, field)
			end
		end
		add("\tlocal function write(%s, %s)", (#written > #literals or thing) and "value" or "_", (#written > #literals or thing) and "way" or "_")
		if #written > #literals or thing then
			add("\t\t--: is(value, %s.%s)", short, own_name)
			add("\t\t--: is(way, String)")
		end
		if thing then
			add("\t\tlocal at = %s_at.get(value)", own_name)
			add("\t\tif at then return carried.reference(at, { %s }) end", table.concat(literals, ", "))
			add("\t\tlocal calls = {} --: is(calls, Map(String, carried.Callable))")
			for _, one in ipairs(calls) do add("%s", one) end
			add("\t\tlocal entry = side.add(way, \"%s\", carried.join({ %s }), calls)", name .. "." .. own_name, table.concat(written, ", "))
			for _, one in ipairs({ own_name, unpack(own.declared.extended[own_name] or {}) }) do add("\t\t%s_of.set(entry, value)", one) end
			add("\t\treturn entry.text")
		else add('\t\treturn "{" .. carried.join({ %s }) .. "}"', table.concat(written, ", ")) end
		add("\tend")
		add("\t--: is_function(write, { %s.%s, String }, { String })", short, own_name)
		add("\tlocal function read(value)")
		add("\t\t--: is(value, Optional(json.Json))")
		add(#reads == #literals and not thing and "\t\tvalues.fields(value)" or "\t\tlocal f = values.fields(value)")
		if thing then
			add("\t\tlocal at = values.text(f.at)")
			add("\t\tif values.is_nil(f.can) then")
			add("\t\t\tlocal entry = side.find(at)")
			add("\t\t\treturn entry and %s_of.get(entry) or values.wrong(\"%s\")", own_name, own_name)
			add("\t\tend")
			if table.concat(reads):find('can["', 1, true) then add("\t\tlocal can = carried.names(f.can)") end
			add("\t\tlocal own = {")
			for _, one in ipairs(reads) do add("\t\t\t%s,", one) end
			add("\t\t} --: is(own, %s.%s)", short, own_name)
			for _, one in ipairs({ own_name, unpack(own.declared.extended[own_name] or {}) }) do add("\t\t%s_at.set(own, at)", one) end
			add("\t\treturn own")
		else add("\t\treturn { %s }", table.concat(reads, ", ")) end
		add("\tend")
		add("\t--: is_function(read, { Optional(json.Json) }, { %s.%s })", short, own_name)
		if key then
			add("\tlocal function key(value)")
			add("\t\t--: is(value, %s.%s)", short, own_name)
			add("\t\treturn value.%s", key)
			add("\tend")
			add("\t--: is_function(key, { %s.%s }, { Optional(String) })", short, own_name)
		else
			add("\tlocal function key() return nil end")
			add("\t--: is_function(key, { %s.%s }, { Optional(String) })", short, own_name)
		end
		return table.concat(body, "\n")
	end

	local function union_of(own_name, node)
		local called, args = own.call_of(node)
		if called ~= "OneOf" then fail(node, "this type") end
		local body, is_choice = {}, true
		local function add(text, ...) body[#body + 1] = select("#", ...) > 0 and text:format(...) or text end
		for _, one in ipairs(args) do is_choice = is_choice and one.type == "String" end
		local cases = {}
		for i, one in ipairs(args) do
			if not is_choice then
				for _, item in ipairs(one.type == "Name" and types[one.name] and types[one.name].items or fail(one, "this type")) do
					if item.value.type == "String" then cases[i] = { name = one.name, field = item.key.value, text = item.value.value } break end
				end
				if not cases[i] then fail(one, "this type") end
			end
		end
		local function branches(what, more)
			for i, one in ipairs(cases) do
				if i == #cases then add("\t\treturn M.%s(side).%s(value%s)", one.name, what, more)
				else add("\t\tif value.%s == %q then return M.%s(side).%s(value%s) end", one.field, one.text, one.name, what, more) end
			end
		end
		add("\tlocal function write(value%s)", is_choice and "" or ", way")
		add("\t\t--: is(value, %s.%s)", short, own_name)
		if is_choice then add("\t\treturn json.any_text(value)") else
			add("\t\t--: is(way, String)")
			branches("write", ", way")
		end
		add("\tend")
		add("\t--: is_function(write, { %s.%s, String }, { String })", short, own_name)
		add("\tlocal function read(value)")
		add("\t\t--: is(value, Optional(json.Json))")
		if is_choice then
			add("\t\tlocal text = values.text(value)")
			for _, one in ipairs(args) do add("\t\tif text == %q then return %q end", one.value, one.value) end
		else
			add("\t\tlocal which = values.text(values.fields(value).%s)", cases[1].field)
			for _, one in ipairs(cases) do add("\t\tif which == %q then return M.%s(side).read(value) end", one.text, one.name) end
		end
		add("\t\treturn values.wrong(\"%s\")", own_name)
		add("\tend")
		add("\t--: is_function(read, { Optional(json.Json) }, { %s.%s })", short, own_name)
		add("\tlocal function key(%s)", is_choice and "_" or "value")
		if is_choice then add("\t\treturn nil") else
			add("\t\t--: is(value, %s.%s)", short, own_name)
			branches("key", "")
		end
		add("\tend")
		add("\t--: is_function(key, { %s.%s }, { Optional(String) })", short, own_name)
		return table.concat(body, "\n")
	end

	local bodies = {}
	for i, own_name in ipairs(own.declared.order) do
		local node = types[own_name]
		bodies[i] = node.type == "Table" and table_of(own_name, node) or union_of(own_name, node)
	end
	put("-- From lua/%s.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.", (name:gsub("%.", "/")))
	put('local carried = require("web.carried")')
	put("local %s = require(%q)", short, name)
	put('local json = require("web.json")')
	put('local values = require("web.values")')
	local has_things = false
	for _, own_name in ipairs(own.declared.order) do has_things = has_things or is_addressed(own_name) end
	if has_things then put('local weak = require("web.weak")') end
	local others = {}
	for other in pairs(needed) do others[#others + 1] = other end
	table.sort(others)
	for _, other in ipairs(others) do put("local %s_carried = require(\"%s_carried\")", other, needed[other]) end
	put("")
	local annotations, seen = {}, {}
	local function add_annotations(one)
		if seen[one.name] then return end
		seen[one.name] = true
		for line in one.source:gmatch("[^\n]+") do if line:find("^%-%-: ") then annotations[#annotations + 1] = line end end
		local used = {}
		for _, other in pairs(one.others) do used[#used + 1] = other end
		table.sort(used, function(a, b) return a.name < b.name end)
		for _, other in ipairs(used) do add_annotations(other) end
	end
	add_annotations(own.declared)
	put("-- Another one if the types are others, so that nothing old is read as something new.")
	put("local VERSION = %q", hash(FORMAT .. table.concat(annotations, "\n")))
	put("local M = {}")
	put("-- What each thing is that was given out, by its Entry; and in the page, where each came from.")
	for _, own_name in ipairs(own.declared.order) do
		if is_addressed(own_name) then
			put("local %s_of = weak.create() --: is(%s_of, weak.Weak(carried.Entry, %s.%s))", own_name, own_name, short, own_name)
			put("local %s_at = weak.create() --: is(%s_at, weak.Weak(%s.%s, String))", own_name, own_name, short, own_name)
		end
	end
	for i, own_name in ipairs(own.declared.order) do
		local side = has_side(bodies[i])
		put("")
		put("function M.%s(%s)", own_name, side)
		if side == "side" then put("\t--: is(side, carried.Side)") end
		put("%s", bodies[i])
		put("\treturn { write = write, read = read, key = key, version = VERSION }")
		put("end")
		put("--: is_function(M.%s, { carried.Side }, { carried.Carried(%s.%s) })", own_name, short, own_name)
	end
	put("")
	put("return M")
	return table.concat(out, "\n") .. "\n"
end

return M
