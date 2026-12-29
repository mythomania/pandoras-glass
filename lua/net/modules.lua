-- A service as a Lua module, for programs that are written for it: a function for each operation, whose arguments and answer the typechecker knows. It's made
-- once and kept with the program, by lua/net/from_specifications/module.lua.
--
--   modules.write(service, names, about) -> the text of the module. names: of the operations wanted, or nil for all. about: where it's from, for its first line
--
-- In the module, M.OPERATION(connection, arguments, done, hearing) -> a Call. arguments: a record as a program would write it: a list is a table with its items, what
-- may be missing is nil. done(answer, outcome): answer: likewise, or nil if there is none, or it isn't as the description says; outcome (net.service)
-- has it as it came. hearing: { part, progress }, or nil.
-- Values of web.json stay where the description leaves open what it is. Which words a text can be is only in the type of the arguments
-- themselves; for all others it's checked when it's sent, and what a server says may have new ones.
local services = require("net.service")
local types = require("net.types")

local M = {}

--: local Type = types.Type
-- How a type is written, and the ends of the names of the functions that read and write it.
--: Known = { text = String, name = String }

-- A function has at most 200 locals (LuaJIT's lj_def.h), and types with more fields than this aren't for people anyway.
local MOST_FIELDS = 180
local MOST_CHOICES = 60
local RESERVED = {}
--: is(RESERVED, Set(String))
for word in ("and break continue do else elseif end false for function goto if in local nil not or repeat return then true until while"):gmatch("%a+") do RESERVED[word] = true end
-- What the types of the module's own names could hide.
local TAKEN = { Function = true, Optional = true, String = true, Natural = true, List = true, Number = true, Boolean = true, Map = true, Set = true, OneOf = true, Method = true, Distinct = true, Rest = true, Json = true, Done = true, Hearing = true, M = true }
--: is(TAKEN, Set(String))

local function word_of(name)
	--: is(name, String)
	local own = name:gsub("[^%w_]+", "_"):gsub("^_+", ""):gsub("_+$", "")
	if own == "" or own:find("^%d") or RESERVED[own] then own = "_" .. own end
	return own
end
local function key(name)
	--: is(name, String)
	if name:find("^[%a_][%w_]*$") and not RESERVED[name] then return name, "." .. name end
	local own = "[" .. ("%q"):format(name):gsub("\\\n", "\\n"):gsub("[%z\1-\31\127]", "?") .. "]"
	return own, own
end
--: is_function(key, { String }, { String, String })

function M.write(service, wanted, about)
	--: is(service, services.Service)
	--: is(wanted, Optional(List(String)))
	--: is(about, String)
	local names = service.names
	local declared, functions, bodies = {}, {}, {}
	--: is(declared, List(String)); is(functions, List(String)); is(bodies, List(String))
	local taken, by_name, by_text = {}, {}, {}
	--: is(taken, Set(String)); is(by_name, Map(String, Known)); is(by_text, Map(String, Known))
	for word in pairs(TAKEN) do taken[word:lower()] = true end
	local function free(name)
		--: is(name, String)
		local own, count = word_of(name), 1
		own = own:sub(1, 1):upper() .. own:sub(2)
		if own:sub(1, 1) == "_" then own = "T" .. own end
		local whole = own
		while taken[whole:lower()] do
			count = count + 1
			whole = own .. "_" .. count
		end
		taken[whole:lower()] = true
		return whole
	end
	local TEXT, NUMBER, BOOLEAN, ANY = { text = "String", name = "text" }, { text = "Number", name = "number" }, { text = "Boolean", name = "boolean" }, { text = "Json", name = "any" }
	--: is(TEXT, Known); is(NUMBER, Known); is(BOOLEAN, Known); is(ANY, Known)

	local known
	local function put(name, text, writing, reading)
		--: is(name, String)
		--: is(text, String)
		--: is(writing, String)
		--: is(reading, String)
		functions[#functions + 1] = ("function M.write_%s(value)\n\t--: is(value, %s)\n%send\n--: is_function(M.write_%s, { %s }, { Json })\nfunction M.read_%s(value)\n\t--: is(value, Optional(Json))\n%send\n--: is_function(M.read_%s, { Optional(Json) }, { Optional(%s) })\n")
			:format(name, text, writing, name, text, name, reading, name, text)
	end
	-- One of several types that isn't null, or nil if there are more.
	local function real_one(own)
		--: is(own, types.Either)
		local real, has_null = {}, false
		--: is(real, List(Type))
		for _, one in ipairs(own.types) do
			local is_null = types.flat(one, names).is == "null"
			if is_null then has_null = true else real[#real + 1] = one end
		end
		return #real == 1 and real[1] or nil, has_null
	end
	--: is_function(real_one, { types.Either }, { Optional(Type), Boolean })
	-- May be null, which is nil then.
	local function can_be_null(type_)
		--: is(type_, Type)
		local either = types.as_either(types.flat(type_, names))
		if not either then return false end
		local one, has_null = real_one(either)
		return one ~= nil and has_null
	end

	local function record(name, own)
		--: is(name, String)
		--: is(own, types.Record)
		local parts, writes, reads, gives = {}, { "\tlocal fields = {}\n\t--: is(fields, schema.Fields)\n" }, { "\tlocal fields = schema.fields(value)\n\tif not fields then return nil end\n" }, {}
		--: is(parts, List(String)); is(writes, List(String)); is(reads, List(String)); is(gives, List(String))
		for i, field in ipairs(own.fields) do
			local one, called, at = known(field.type, name .. "_" .. field.name), key(field.name)
			local is_required = field.is_required and not can_be_null(field.type) and not field.is_answer_only
			parts[#parts + 1] = called .. " = " .. (is_required and one.text or "Optional(" .. one.text .. ")")
			if is_required then writes[#writes + 1] = ("\tfields%s = M.write_%s(value%s)\n"):format(at, one.name, at)
			else writes[#writes + 1] = ("\tlocal v%d = value%s\n\tif v%d ~= nil then fields%s = M.write_%s(v%d) end\n"):format(i, at, i, at, one.name, i) end
			reads[#reads + 1] = ("\tlocal v%d = M.read_%s(fields%s)\n"):format(i, one.name, at)
			reads[#reads + 1] = is_required and ("\tif v%d == nil then return nil end\n"):format(i) or ("\tif v%d == nil and M.is_something(fields%s) then return nil end\n"):format(i, at)
			gives[#gives + 1] = ("%s = v%d"):format(called, i)
		end
		writes[#writes + 1] = "\treturn { is = \"object\", fields = fields }\n"
		reads[#reads + 1] = "\treturn { " .. table.concat(gives, ", ") .. " }\n"
		declared[#declared + 1] = "--: " .. name .. " = { " .. table.concat(parts, ", ") .. " }"
		put(name, name, table.concat(writes), table.concat(reads))
	end
	--: is_function(record, { String, types.Record }, {})

	local function list_of(one)
		--: is(one, Known)
		local text = "List(" .. one.text .. ")"
		local before = by_text[text]
		if before then return before end
		local own = { text = text, name = free("list_of_" .. one.name) }
		--: is(own, Known)
		by_text[text] = own
		put(own.name, text, ("\tlocal items = {}\n\t--: is(items, List(Json))\n\tfor i, one in ipairs(value) do items[i] = M.write_%s(one) end\n\treturn { is = \"list\", items = items }\n"):format(one.name),
			("\tlocal items, own = schema.items(value), {}\n\t--: is(own, %s)\n\tif not items then return nil end\n\tfor i, each in ipairs(items) do\n\t\tlocal one = M.read_%s(each)\n\t\tif one == nil then return nil end\n\t\town[i] = one\n\tend\n\treturn own\n"):format(text, one.name))
		return own
	end
	--: is_function(list_of, { Known }, { Known })
	local function map_of(one)
		--: is(one, Known)
		local text = "Map(String, " .. one.text .. ")"
		local before = by_text[text]
		if before then return before end
		local own = { text = text, name = free("map_of_" .. one.name) }
		--: is(own, Known)
		by_text[text] = own
		put(own.name, text, ("\tlocal fields = {}\n\t--: is(fields, schema.Fields)\n\tfor name, one in pairs(value) do fields[name] = M.write_%s(one) end\n\treturn { is = \"object\", fields = fields }\n"):format(one.name),
			("\tlocal fields, own = schema.fields(value), {}\n\t--: is(own, %s)\n\tif not fields then return nil end\n\tfor name, each in pairs(fields) do\n\t\tlocal one = M.read_%s(each)\n\t\tif one == nil then return nil end\n\t\town[name] = one\n\tend\n\treturn own\n"):format(text, one.name))
		return own
	end
	--: is_function(map_of, { Known }, { Known })

	-- hint: what to call it if it has no name.
	function known(type_, hint)
		--: is(type_, Type)
		--: is(hint, String)
		local called = type_.is == "named" and type_.name or nil
		local before = called and by_name[called]
		if before then return before end
		local own = types.flat(type_, names)
		local result = ANY
		if own.is == "text" or own.is == "bytes" then result = TEXT
		elseif own.is == "number" then result = NUMBER
		elseif own.is == "boolean" then result = BOOLEAN
		elseif own.is == "list" then
			-- A list of itself, of which there is no end.
			if called then by_name[called] = ANY end
			result = list_of(known(own.of, hint .. "_item"))
		elseif own.is == "either" then
			local one = real_one(own)
			if called then by_name[called] = ANY end
			if one then result = known(one, hint) end
		elseif own.is == "record" then
			local others = own.others
			if #own.fields > 0 and #own.fields <= MOST_FIELDS then
				local name = free(called or hint)
				local made = { text = name, name = name }
				--: is(made, Known)
				result = made
				if called then by_name[called] = made end
				record(name, own)
			elseif #own.fields == 0 and others then
				if called then by_name[called] = ANY end
				result = map_of(known(others, hint .. "_value"))
			else result = ANY end
		else result = ANY end
		if called then by_name[called] = result end
		return result
	end
	--: is_function(known, { Type, String }, { Known })

	local is_wanted = {}
	--: is(is_wanted, Set(String))
	for _, name in ipairs(wanted or {}) do is_wanted[name] = true end
	local used = { is_something = true }
	--: is(used, Set(String))
	for _, operation in ipairs(service.operations) do
		if not wanted or is_wanted[operation.name] then
			local called = word_of(operation.name)
			while used[called] or called:find("^read_") or called:find("^write_") do called = called .. "_" end
			used[called] = true
			local takes = free(called .. "_takes")
			local parts, writes = {}, {}
			--: is(parts, List(String)); is(writes, List(String))
			local fields = operation.takes.fields
			for i, field in ipairs(#fields <= MOST_FIELDS and fields or {}) do
				local one, name, at = known(field.type, called .. "_" .. field.name), key(field.name)
				local text, flat = one.text, types.flat(field.type, names)
				local either = types.as_either(flat)
				if either then
					local real = real_one(either)
					if real then flat = types.flat(real, names) end
				end
				if flat.is == "text" and one == TEXT then
					local choices = flat.choices
					if choices and #choices > 1 and #choices <= MOST_CHOICES then
						local words, seen = {}, {}
						--: is(words, List(String)); is(seen, Set(String))
						for _, choice in ipairs(choices) do
							if not seen[choice] and not choice:find("[%c\"\\]") then words[#words + 1] = '"' .. choice .. '"' end
							seen[choice] = true
						end
						if #words > 1 then text = "OneOf(" .. table.concat(words, ", ") .. ")" end
					end
				else text = one.text end
				local is_required = field.is_required and not can_be_null(field.type)
				parts[i] = name .. " = " .. (is_required and text or "Optional(" .. text .. ")")
				writes[i] = is_required and ("\town%s = M.write_%s(arguments%s)\n"):format(at, one.name, at) or ("\tlocal v%d = arguments%s\n\tif v%d ~= nil then own%s = M.write_%s(v%d) end\n"):format(i, at, i, at, one.name, i)
			end
			declared[#declared + 1] = "--: " .. takes .. " = { " .. table.concat(parts, ", ") .. " }"
			local gives = known(operation.gives, called .. "_gives")
			local first = operation.about:match("^%s*([^\n]*)") or ""
			bodies[#bodies + 1] = (first ~= "" and "-- " .. first:sub(1, 200):gsub("%s+$", "") .. "\n" or "") .. ("function M.%s(connection, arguments, done, hearing)\n\t--: is(connection, services.Connection)\n\t--: is(arguments, %s)\n\t--: is(done, Function({ Optional(%s), services.Outcome }, {}))\n\t--: is(hearing, Optional(Hearing))\n\tlocal own = {}\n\t--: is(own, services.Arguments)\n%s\treturn connection.call(%s, own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)\n\t\tif outcome.is == \"answer\" then done(M.read_%s(outcome.value), outcome) else done(nil, outcome) end\n\tend })\nend\n--: is_function(M.%s, { services.Connection, %s, Function({ Optional(%s), services.Outcome }, {}), Optional(Hearing) }, { services.Call })\n")
				:format(called, takes, gives.text, table.concat(writes), ("%q"):format(operation.name), gives.name, called, takes, gives.text)
		end
	end
	return "-- " .. about .. " Made by lua/net/from_specifications/module.lua: don't change it here.\n" .. [[
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Hearing = { part = Optional(Function({ Json }, {})), progress = Optional(Function({ Number, Optional(Number) }, {})) }
]] .. table.concat(declared, "\n") .. [[


function M.is_something(value)
	--: is(value, Optional(Json))
	return value ~= nil and not (type(value) == "table" and value.is == "null")
end
function M.write_any(value)
	--: is(value, Json)
	return value
end
--: is_function(M.write_any, { Json }, { Json })
function M.read_any(value)
	--: is(value, Optional(Json))
	return value
end
--: is_function(M.read_any, { Optional(Json) }, { Optional(Json) })
function M.write_text(value)
	--: is(value, String)
	return value
end
--: is_function(M.write_text, { String }, { Json })
M.read_text = schema.text
function M.write_number(value)
	--: is(value, Number)
	return value
end
--: is_function(M.write_number, { Number }, { Json })
M.read_number = schema.number
function M.write_boolean(value)
	--: is(value, Boolean)
	return value
end
--: is_function(M.write_boolean, { Boolean }, { Json })
function M.read_boolean(value)
	--: is(value, Optional(Json))
	if type(value) == "boolean" then return value end
	return nil
end
--: is_function(M.read_boolean, { Optional(Json) }, { Optional(Boolean) })

]] .. table.concat(functions, "\n") .. "\n" .. table.concat(bodies, "\n") .. "\nreturn M\n"
end
--: is_function(M.write, { services.Service, Optional(List(String)), String }, { String })

return M
