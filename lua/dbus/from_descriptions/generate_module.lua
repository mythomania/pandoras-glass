-- Makes the module of an interface of D-Bus from its description: functions with the names, the arguments and the types that the description
-- has, which the checker checks like all other code.
--
--   module: { write(interface, from) -> the text of the module, or nil and why; description(interface) -> the
--     interface as XML again, without what isn't used. from: the file it is made from, to be named in it }
--
-- Everything is named after what it's for, so that another version of a description changes no more than it has to: a struct
-- (ss) is Struct_ss, and what reads an array of them is reading.aSssE.
local types = require("dbus.signature_types")

local KEYWORDS = {}
for word in ([[and break continue do else elseif end false for function goto if in local nil not or repeat return then true until while
	object options done heard tell to from calls values wire services live libc problems reading writing Struct type]]):gmatch("%S+") do KEYWORDS[word] = true end

local NUMBERS = { y = true, n = true, q = true, i = true, u = true, d = true }
local TEXTS = { s = true, o = true, g = true }

-- A name of Lua for a name of D-Bus, which is no other in `used`.
local function name_for(name, place, used)
	name = name:gsub("[^%w_]", "_")
	if name == "" then name = "item" .. place end
	if name:find("^%d") then name = "_" .. name end
	if KEYWORDS[name] then name = name .. "_" end
	while used[name] do name = name .. "_" end
	used[name] = true
	return name
end

-- A signature as part of a name.
local function word(signature) return (signature:gsub("[(){}]", { ["("] = "S", [")"] = "E", ["{"] = "D", ["}"] = "E" })) end

local function has_simple_keys(array)
	local key = array.of[1].of[1].code
	return (NUMBERS[key] and key ~= "d") or TEXTS[key]
end

local function module(interface, from)
	local declared, readers, writers = {}, {}, {}
	local declarations, reading, writing = {}, {}, {}
	local uses = {}

	local lua_type
	local function declare(one)
		local name = "Struct_" .. word(one.text:sub(2, -2))
		if not declared[name] then
			declared[name] = true
			local fields = {}
			for place, field in ipairs(one.of) do
				fields[place] = (one.code == "{" and (place == 1 and "key" or "value") or "item" .. place) .. " = " .. lua_type(field)
			end
			declarations[#declarations + 1] = "--: " .. name .. " = { " .. table.concat(fields, ", ") .. " }"
		end
		return name
	end
	function lua_type(one)
		local code = one.code
		if NUMBERS[code] then return "Number" end
		if TEXTS[code] then return "String" end
		if code == "x" or code == "t" then return "wire.Integer64" end
		if code == "b" then return "Boolean" end
		if code == "h" then
			uses.libc = true
			return "libc.Descriptor"
		end
		if code == "v" then
			uses.values = true
			return "values.Variant"
		end
		if code == "(" then return declare(one) end
		local item = one.of[1]
		if item.code == "y" then return "String" end
		if item.code == "{" and has_simple_keys(one) then return "Map(" .. lua_type(item.of[1]) .. ", " .. lua_type(item.of[2]) .. ")" end
		return "List(" .. (item.code == "{" and declare(item) or lua_type(item)) .. ")"
	end

	local function size_of(one)
		local code = one.code
		return (code == "(" or code == "{" or code == "x" or code == "t" or code == "d") and 8 or (code == "n" or code == "q") and 2
			or (code == "y" or code == "g" or code == "v") and 1 or 4
	end

	-- What reads a value of a type from `from`, as an expression.
	local read_function
	local function read_expression(one)
		if one.code == "v" then
			uses.values = true
			return "values.read_variant(from)"
		end
		if one.text == "ay" then return "from:ay()" end
		if #one.of == 0 then return "from:" .. one.code .. "()" end
		return read_function(one) .. "(from)"
	end
	function read_function(one)
		if one.code == "v" then
			uses.values = true
			return "values.read_variant"
		end
		if #one.of == 0 or one.text == "ay" then return "calls.readers." .. one.text end
		local name = word(one.text)
		if not readers[name] then
			readers[name] = true
			local lines = { "function reading." .. name .. "(from)", "\t--: is(from, wire.Reader)", "\t--: returns(" .. (one.code == "{" and declare(one) or lua_type(one)) .. ")" }
			if one.code == "a" and one.of[1].code == "{" and has_simple_keys(one) then
				lines[#lines + 1] = "\tlocal map = wire.map(from, " .. read_function(one.of[1].of[1]) .. ", " .. read_function(one.of[1].of[2]) .. ")"
				lines[#lines + 1] = "\t--: is(map, " .. lua_type(one) .. ")"
				lines[#lines + 1] = "\treturn map"
			elseif one.code == "a" then
				lines[#lines + 1] = "\tlocal list = wire.items(from, " .. size_of(one.of[1]) .. ", " .. read_function(one.of[1]) .. ")"
				lines[#lines + 1] = "\t--: is(list, " .. lua_type(one) .. ")"
				lines[#lines + 1] = "\treturn list"
			else
				lines[#lines + 1] = "\tfrom:struct()"
				local fields = {}
				for place, field in ipairs(one.of) do
					fields[place] = (one.code == "{" and (place == 1 and "key" or "value") or "item" .. place) .. " = " .. read_expression(field)
				end
				-- The fields of a table are worked out in the order in which they are written.
				lines[#lines + 1] = "\tlocal struct = { " .. table.concat(fields, ", ") .. " }"
				lines[#lines + 1] = "\t--: is(struct, " .. declare(one) .. ")"
				lines[#lines + 1] = "\treturn struct"
			end
			lines[#lines + 1] = "end"
			reading[#reading + 1] = table.concat(lines, "\n")
		end
		return "reading." .. name
	end

	local write_function
	local function write_statement(one, value)
		if one.code == "v" then
			uses.values = true
			return "values.write_variant(to, " .. value .. ")"
		end
		if #one.of == 0 or one.text == "ay" then return "to:" .. one.text .. "(" .. value .. ")" end
		return write_function(one) .. "(to, " .. value .. ")"
	end
	function write_function(one)
		if one.code == "v" then
			uses.values = true
			return "values.write_variant"
		end
		if #one.of == 0 or one.text == "ay" then return "calls.writing." .. one.text end
		local name = word(one.text)
		if not writers[name] then
			writers[name] = true
			local lines = { "function writing." .. name .. "(to, value)", "\t--: is(to, wire.Writer)",
				"\t--: is(value, " .. (one.code == "{" and declare(one) or lua_type(one)) .. ")", "\t--: returns()" }
			if one.code == "a" and one.of[1].code == "{" and has_simple_keys(one) then
				lines[#lines + 1] = "\twire.write_map(to, value, " .. write_function(one.of[1].of[1]) .. ", " .. write_function(one.of[1].of[2]) .. ")"
			elseif one.code == "a" then
				lines[#lines + 1] = "\twire.write_items(to, " .. size_of(one.of[1]) .. ", value, " .. write_function(one.of[1]) .. ")"
			else
				lines[#lines + 1] = "\tto:struct()"
				for place, field in ipairs(one.of) do
					lines[#lines + 1] = "\t" .. write_statement(field, "value." .. (one.code == "{" and (place == 1 and "key" or "value") or "item" .. place))
				end
			end
			lines[#lines + 1] = "end"
			writing[#writing + 1] = table.concat(lines, "\n")
		end
		return "writing." .. name
	end

	-- What reads several values into a table with their names, and the type of that.
	local function record(args, type_name)
		if #args == 0 then return "calls.read_empty_reply", "calls.EmptyReply" end
		local used, fields, told = {}, {}, {}
		for place, arg in ipairs(args) do
			local one = assert(types.parse_single_type(arg.signature))
			local name = name_for(arg.name, place, used)
			fields[place] = name .. " = " .. read_expression(one)
			told[place] = name .. " = " .. lua_type(one)
		end
		declarations[#declarations + 1] = "--: " .. type_name .. " = { " .. table.concat(told, ", ") .. " }"
		return "function(from)\n\t\t--: is(from, wire.Reader)\n\t\tlocal all = { " .. table.concat(fields, ", ") .. " }\n\t\t--: is(all, " .. type_name
			.. ")\n\t\treturn all\n\tend", type_name
	end

	local function signature_of(args)
		local parts = {}
		for place, arg in ipairs(args) do parts[place] = arg.signature end
		return table.concat(parts)
	end

	local body = {}
	local function add(text) body[#body + 1] = text end
	local taken = {}
	-- Two members with one name would be the same function here; D-Bus tells them apart by their signature, which nobody does any more.
	local function is_new(kind, name)
		local is_first = not taken[kind .. name]
		taken[kind .. name] = true
		return is_first
	end

	local tables = {}
	for _, method in ipairs(interface.methods) do
		if is_new("call ", method.name) then
			tables.call = true
			local used, names, told, statements = {}, {}, {}, {}
			for place, arg in ipairs(method.inputs) do
				local one = assert(types.parse_single_type(arg.signature))
				local name = name_for(arg.name, place, used)
				names[place] = ", " .. name
				told[place] = "\n\t--: is(" .. name .. ", " .. lua_type(one) .. ")"
				statements[place] = "\n\t\t" .. write_statement(one, name)
			end
			local read, result = record(method.outputs, method.name .. "Answer")
			local fields = method.is_silent and ", silent = true" or ""
			add((method.is_old and "-- Only for programs that still use it.\n" or "") .. "function call." .. method.name .. "(object" .. table.concat(names) .. ", options, done)\n\t--: is(object, services.ObjectProxy)"
				.. table.concat(told) .. "\n\t--: is(options, services.CallOptions)\n\t--: is(done, Function({ Optional(" .. result .. "), Optional(problems.Problem) }, {}))\n\t--: returns(Function({}, {}))\n"
				.. '\treturn calls.call(object, { interface = NAME, member = "' .. method.name .. '", signature = "' .. signature_of(method.inputs) .. '", timeout_ms = options.timeout_ms, no_start = options.no_start,\n'
				.. "\t\tmay_ask = options.may_ask" .. fields .. ", write = " .. (#statements == 0 and "calls.write_nothing" or "function(to)\n\t\t--: is(to, wire.Writer)" .. table.concat(statements) .. "\n\tend")
				.. ' }, "' .. (method.is_silent and "" or signature_of(method.outputs)) .. '", ' .. (method.is_silent and "calls.read_empty_reply" or read) .. ", done)\nend")
		end
	end
	for _, signal in ipairs(interface.signals) do
		if is_new("hear ", signal.name) then
			tables.hear = true
			local read, result = record(signal.args, signal.name .. "Signal")
			add("function hear." .. signal.name .. "(object, heard)\n\t--: is(object, services.ObjectProxy)\n\t--: is(heard, Function({ Optional(" .. result .. "), Optional(problems.Problem) }, {}))\n\t--: returns(Function({}, {}))\n"
				.. '\treturn calls.subscribe_to_signal(object, NAME, "' .. signal.name .. '", "' .. signature_of(signal.args) .. '", ' .. read .. ", heard)\nend")
		end
	end
	local fields, rows, seldom = {}, {}, {}
	for _, property in ipairs(interface.properties) do
		if is_new("property ", property.name) then
			local one = assert(types.parse_single_type(property.signature))
			local kind = lua_type(one)
			local options = "object, options, done)\n\t--: is(object, services.ObjectProxy)\n\t--: is(options, services.CallOptions)\n"
			if property.can_read then
				tables.read = true
				-- Whoever makes the names of properties is less strict than Lua: some have a "-".
				fields[#fields + 1] = property.name:gsub("[^%w_]", "_") .. " = Optional(" .. kind .. ")"
				rows[#rows + 1] = '\t["' .. property.name .. '"] = { signature = "' .. property.signature .. '", read = function(from, all)\n\t\t--: is(from, wire.Reader)\n\t\t--: is(all, Properties)\n\t\tall.'
					.. property.name:gsub("[^%w_]", "_") .. " = " .. read_expression(one) .. "\n\tend },"
				if property.tells == "never" then seldom[#seldom + 1] = property.name end
				add("function read." .. property.name:gsub("[^%w_]", "_") .. "(" .. options .. "\t--: is(done, Function({ Optional(" .. kind .. "), Optional(problems.Problem) }, {}))\n\t--: returns(Function({}, {}))\n"
					.. '\treturn calls.read(object, NAME, "' .. property.name .. '", "' .. property.signature .. '", ' .. read_function(one) .. ", options, done)\nend")
			end
			if property.can_write then
				tables.write = true
				add("function write." .. property.name:gsub("[^%w_]", "_") .. "(object, value, options, done)\n\t--: is(object, services.ObjectProxy)\n\t--: is(value, " .. kind
					.. ")\n\t--: is(options, services.CallOptions)\n\t--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))\n\t--: returns(Function({}, {}))\n"
					.. '\treturn calls.write(object, NAME, "' .. property.name .. '", "' .. property.signature .. '", function(to)\n\t\t--: is(to, wire.Writer)\n\t\t' .. write_statement(one, "value") .. "\n\tend, options, done)\nend")
			end
		end
	end

	local text = table.concat(body, "\n\n")
	local head = { "-- " .. interface.name .. ", made by lua/dbus/from_descriptions/write_modules.lua from " .. from .. ". Changes belong there.", "-- lua/dbus/calls.lua says how it is used." }
	local kinds = {}
	for _, kind in ipairs({ "call", "read", "write", "hear" }) do
		if tables[kind] then kinds[#kinds + 1] = kind end
	end
	local returned = {}
	for place, kind in ipairs(kinds) do returned[place] = kind .. " = " .. kind end
	returned[#returned + 1] = "NAME = NAME"
	if tables.read then
		if #seldom > 0 then head[#head + 1] = "-- Nobody is told when these properties change: " .. table.concat(seldom, " ") end
		declarations[#declarations + 1] = "-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.\n--: Properties = { " .. table.concat(fields, ",\n--:     ") .. " }"
		declarations[#declarations + 1] = "--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }"
		returned[#returned + 1] = "follow = follow"
		text = text .. "\n\nlocal ROWS = {\n" .. table.concat(rows, "\n") .. [[

}
--: is(ROWS, Map(String, Row))

local function read_onto(old, from)
	--: is(old, Properties)
	--: is(from, wire.Reader)
	--: returns(Properties)
	local all = {}
	--: is(all, Properties)
	calls.each_property(from, function(name, signature)
		local row = ROWS[name]
		if not row or row.signature ~= signature then return false end
		row.read(from, all)
		return true
	end)
]] .. "\treturn {\n\t\t" .. table.concat((function()
			local copies = {}
			for place, field in ipairs(fields) do
				local name = field:match("^%S+")
				copies[place] = name .. " = calls.newer(all." .. name .. ", old." .. name .. ")"
			end
			return copies
		end)(), ",\n\t\t") .. "\n\t}" .. [[

end

-- All of its properties, now and whenever some change (dbus.mirrored_objects).
local function follow(object, options, tell)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(tell, Function({ Optional(Properties), Optional(problems.Problem) }, {}))
	--: returns(live.MirrorSubscription)
	local none = {}
	--: is(none, Properties)
	return live.mirror_typed_properties(object, NAME, options, none, read_onto, tell)
end]]
	end
	local locals = {}
	for _, kind in ipairs(kinds) do locals[#locals + 1] = "local " .. kind .. " = {}" end
	if #reading > 0 then locals[#locals + 1] = "local reading = {}" end
	if #writing > 0 then locals[#locals + 1] = "local writing = {}" end
	local parts = { table.concat(head, "\n") }
	local requires = { 'local calls = require("dbus.calls")' }
	if uses.libc then requires[#requires + 1] = 'local libc = require("c.libc")' end
	if tables.read then requires[#requires + 1] = 'local live = require("dbus.mirrored_objects")' end
	requires[#requires + 1] = 'local problems = require("dbus.call_errors")\nlocal services = require("dbus.service")'
	if uses.values then requires[#requires + 1] = 'local values = require("dbus.variant_values")' end
	requires[#requires + 1] = 'local wire = require("dbus.marshaling")\n\nlocal NAME = "' .. interface.name .. '"'
	parts[1] = parts[1] .. "\n" .. table.concat(requires, "\n")
	if #declarations > 0 then parts[#parts + 1] = table.concat(declarations, "\n") end
	parts[#parts + 1] = table.concat(locals, "\n")
	for _, each in ipairs(reading) do parts[#parts + 1] = each end
	for _, each in ipairs(writing) do parts[#parts + 1] = each end
	parts[#parts + 1] = text
	parts[#parts + 1] = "return { " .. table.concat(returned, ", ") .. " }"
	return table.concat(parts, "\n\n") .. "\n"
end

-- What isn't used, such as documentation, stays out: that belongs to who wrote it, and is in the original.
local function description(interface, from)
	local function escaped(text) return (text:gsub('[&<>"]', { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;" })) end
	local lines = { '<node>\n <!-- ' .. from:gsub("%-%-+", "-") .. ' -->\n <interface name="' .. escaped(interface.name) .. '">' }
	local function add(space, kind, name, attributes, notes, args)
		local open = space .. "<" .. kind .. (name ~= "" and ' name="' .. escaped(name) .. '"' or "") .. attributes
		local inner = {}
		for _, arg in ipairs(args or {}) do
			inner[#inner + 1] = space .. " <arg" .. (arg[1].name ~= "" and ' name="' .. escaped(arg[1].name) .. '"' or "") .. ' type="' .. arg[1].signature .. '"'
				.. (arg[2] and ' direction="' .. arg[2] .. '"' or "") .. "/>"
		end
		local names = {}
		for note in pairs(notes) do
			if note:find("^org%.freedesktop%.DBus%.") then names[#names + 1] = note end
		end
		table.sort(names)
		for _, note in ipairs(names) do inner[#inner + 1] = space .. ' <annotation name="' .. escaped(note) .. '" value="' .. escaped(notes[note]) .. '"/>' end
		lines[#lines + 1] = open .. (#inner == 0 and "/>" or ">\n" .. table.concat(inner, "\n") .. "\n" .. space .. "</" .. kind .. ">")
	end
	for _, method in ipairs(interface.methods) do
		local args = {}
		for _, arg in ipairs(method.inputs) do args[#args + 1] = { arg, "in" } end
		for _, arg in ipairs(method.outputs) do args[#args + 1] = { arg, "out" } end
		add("  ", "method", method.name, "", method.notes, args)
	end
	for _, signal in ipairs(interface.signals) do
		local args = {}
		for _, arg in ipairs(signal.args) do args[#args + 1] = { arg } end
		add("  ", "signal", signal.name, "", signal.notes, args)
	end
	for _, property in ipairs(interface.properties) do
		local notes = {}
		for key, value in pairs(property.notes) do notes[key] = value end
		-- An annotation of the whole interface holds for each.
		if property.is_said then
			notes["org.freedesktop.DBus.Property.EmitsChangedSignal"] = ({ value = "true", name = "invalidates", never = "false", constant = "const" })[property.tells]
		end
		add("  ", "property", property.name, ' type="' .. property.signature .. '" access="' .. (property.can_read and "read" or "") .. (property.can_write and "write" or "") .. '"', notes)
	end
	lines[#lines + 1] = " </interface>\n</node>\n"
	return table.concat(lines, "\n")
end

return { write = module, description = description }
