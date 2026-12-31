-- What the two sides of the line are made of for one program, from the type of what it is handed. docs/javascript.md, "The
-- line", says what may cross and how it's written.
--
-- handed(facts_of, path, name) -> { lua, js, needs }, problems
--   name: a type that this file declares: a record of things, which are records of functions or of further things
--   lua: the source of a module things(handed) -> web.shared_object_server's SharedObjects
--   js: that of a module for the page, handed.js, whose default export gives stand-ins of the same type from a page/line.js
--   needs: { [path] = { [name] = true } }: the types that js names
--   problems: what can't cross, in the form of source_file.lua. There are no sources then
--
-- A type that crosses is known here by one of these, `annotation` being how an annotation writes it:
-- And type: the checker's.
--   { is = "text", only? }: only: the texts that it can be        { is = "number" }  { is = "boolean" }  { is = "nil" }
--   { is = "list", of }  { is = "set", of }  { is = "map", key, of }
--   { is = "record", fields = { name, type }[], tags = { [name] = text } }: sorted. annotation: nil if it has no name
--   { is = "one", of = types, tag? }: at most one of each kind, but any number of records, which the field `tag` tells apart
local names = require("annotated_lua.javascript.names")
local paths = require("annotated_lua.javascript.paths")
local shapes = require("annotated_lua.javascript.shapes")
local new_types = require("annotated_lua.javascript.types")

local function quoted(text)
	return '"' .. text:gsub('[%c"\\]', function(char)
		return char:find('["\\]') and "\\" .. char or ("\\x%02x"):format(char:byte())
	end) .. '"'
end

-- A path like those of the Lua files, for what is written for the page.
local HERE = "lua/handed.lua"

local ORDER = { ["nil"] = 1, boolean = 2, number = 3, text = 4, list = 5, set = 5, map = 5, record = 6 }

local function sorted_keys(map)
	local list = {}
	for key in pairs(map) do
		list[#list + 1] = key
	end
	table.sort(list)
	return list
end

-- Ends the attempt to write something down, and says why; other errors are mistakes in here.
local refused
local function refuse(why, help)
	refused = { why = why, help = help }
	error(why, 0)
end

local function own_type(entry)
	return entry.get or entry.value or entry.set
end

-- The field that is another text in each of these records.
local function tag_of(records)
	for _, name in ipairs(sorted_keys(records[1].tags)) do
		local seen, is_good = {}, true
		for _, one in ipairs(records) do
			local text = one.tags[name]
			is_good = is_good and text ~= nil and not seen[text or ""]
			seen[text or ""] = true
		end
		if is_good then
			return name
		end
	end
	return refuse("the records in this OneOf have no field that distinguishes them", "add a field with a different string literal to each, such as discriminator = \"here\"")
end

-- What is read and written has a function of its own, whose types are written down.
local function named(one)
	if one.is == "record" and not one.annotation then
		refuse("a record type has no name of its own", "declare the record, or the OneOf that contains it, as a named type: --: Name = ...")
	end
	return one
end

-- How types are written in an annotation, and what they are. module_name(path): what a file is called there.
local function new_reader(module_name)
	local known = {}
	local describe

	local function annotation_of(kind, types)
		local parts = {}
		for index, one in ipairs(types) do
			parts[index] = named(one).annotation
		end
		return kind .. "(" .. table.concat(parts, ", ") .. ")"
	end

	-- What a declared type is called there.
	local function name_of(type)
		if not (type.file and type.name) then
			return nil
		end
		local args = {}
		for index, one in ipairs(type.args or {}) do
			args[index] = describe(one)
		end
		return module_name(type.file) .. (type.args and annotation_of(type.name, args) or type.name)
	end

	local function describe_table(type)
		local shape = shapes.shape(type)
		if shape == "class" or type.instances then
			refuse("it contains an instance of a class", "pass a record with the values that the page needs")
		elseif shape == "list" and type.index then
			local of = describe(own_type(type.index.value))
			if of.is == "nil" or of.is == "one" and of.of[1].is == "nil" then
				refuse("a list can't contain nil", "leave the item out, or use a value such as \"\" or false")
			end
			return { is = "list", of = of, annotation = annotation_of("List", { of }) }
		elseif shape == "set" then
			local of = describe(own_type(type.index.key))
			if of.is ~= "text" and of.is ~= "number" then
				refuse("a set can only contain strings or numbers")
			end
			return { is = "set", of = of, annotation = annotation_of("Set", { of }) }
		elseif shape == "map" then
			local key, of = describe(own_type(type.index.key)), describe(own_type(type.index.value))
			if key.is ~= "text" and key.is ~= "number" then
				refuse("map keys must be strings or numbers")
			end
			return { is = "map", key = key, of = of, annotation = annotation_of("Map", { key, of }) }
		elseif shape == "record" then
			local record = { is = "record", fields = {}, tags = {}, annotation = type.declared and name_of(type) or nil }
			known[type] = record
			for _, name in ipairs(sorted_keys(type.fields)) do
				if not name:find("^[%a_][%w_]*$") then
					refuse("field names must be valid identifiers")
				end
				local one = named(describe(own_type(type.fields[name])))
				record.fields[#record.fields + 1] = { name = name, type = one }
				record.tags[name] = one.only and #one.only == 1 and one.only[1] or nil
			end
			return record
		end
		return refuse("the kind of this table is unknown, or it's a tuple", "use a List, a Map, a Set or a record")
	end

	local function describe_one(type)
		if type.kind == "prim" then
			return { is = type.plain == "String" and "text" or (type.plain or type.name):lower(), annotation = type.plain or type.name }
		elseif type.kind == "nil" then
			return { is = "nil" }
		elseif type.kind == "literal" and type.base.name == "String" then
			return { is = "text", only = { type.value } }
		elseif type.kind == "table" then
			return describe_table(type)
		elseif type.kind == "function" then
			return refuse("it contains a function", "put the function directly into the object that is handed to the page")
		end
		return refuse("this type can't be represented in JSON")
	end

	function describe(type)
		if known[type] then
			return known[type]
		end
		local list, any = shapes.members(type)
		if any or #list == 0 then
			refuse("the type is unknown", "declare it: --: is(name, String)")
		end
		local name = type.kind == "union" and name_of(type) or nil
		if #list == 1 and not name then
			local one = known[list[1]] or describe_one(list[1])
			if one.only then
				one.annotation = ("OneOf(%q)"):format(one.only[1])
			end
			one.type = one.type or type
			known[type], known[list[1]] = one, one
			return one
		end
		-- It can contain itself.
		local result = { is = "one", annotation = name, type = type }
		known[type] = result
		local texts, of, records, others = nil, {}, {}, 0
		for _, member in ipairs(list) do
			local one = known[member] or describe_one(member)
			one.type = one.type or member
			if one.only and texts then
				texts.only[#texts.only + 1] = one.only[1]
				texts.type = { kind = "union", members = { texts.type, member } }
			elseif one.is == "text" then
				texts = one
				of[#of + 1] = one
			else
				of[#of + 1] = one
				records[#records + 1] = one.is == "record" and one or nil
				others = others + (ORDER[one.is] == ORDER.list and 1 or 0)
			end
		end
		if others > 1 or others == 1 and #records > 0 then
			refuse("Lua can't distinguish the list, set or map in this OneOf from the other table",
				"wrap it in a record with a distinguishing string: { discriminator = \"here\", ids = List(String) }")
		end
		if texts and texts.only then
			table.sort(texts.only)
			local parts = {}
			for index, text in ipairs(texts.only) do
				parts[index] = ("%q"):format(text)
			end
			texts.annotation = "OneOf(" .. table.concat(parts, ", ") .. ")"
		end
		table.sort(of, function(a, b)
			if ORDER[a.is] ~= ORDER[b.is] then
				return ORDER[a.is] < ORDER[b.is]
			end
			return (a.annotation or "") < (b.annotation or "")
		end)
		if #of == 1 then
			of[1].annotation = name or of[1].annotation
			known[type] = of[1]
			return of[1]
		end
		result.of, result.tag = of, #records > 1 and tag_of(records) or nil
		if not name then
			local rest = {}
			for _, one in ipairs(of) do
				rest[#rest + 1] = one.is ~= "nil" and one or nil
			end
			local text = #rest == 1 and annotation_of("Optional", rest) or annotation_of("OneOf", rest)
			result.annotation = (#rest == 1 or of[1].is ~= "nil") and text or "Optional(" .. text .. ")"
		end
		return result
	end

	return describe
end

-- What a list of cases is without one of them.
local function without(one, dropped)
	local of, records = {}, {}
	for _, case in ipairs(one.of) do
		if case ~= dropped then
			of[#of + 1] = case
			records[#records + 1] = case.is == "record" and case or nil
		end
	end
	return { is = "one", of = of, tag = one.tag, annotation = one.annotation, type = one.type }
end

local function case_of(one, text)
	for _, case in ipairs(one and one.is == "one" and one.of or {}) do
		if case.is == "record" and case.tags.discriminator == text then
			return case
		end
	end
end

-- Whether it's how a change ends: OneOf({ discriminator = "done" }, { discriminator = "refused", why = String }, { discriminator = "unknown" }).
local function is_end(one)
	local done, refused, unknown = case_of(one, "done"), case_of(one, "refused"), case_of(one, "unknown")
	local why = refused and #refused.fields == 2 and refused.fields[2]
	return done and unknown and why and #one.of == 3 and #done.fields == 1 and #unknown.fields == 1
		and why.name == "why" and why.type.is == "text" and not why.type.only or false
end

-- Lua -----------------------------------------------------------------------------------------------------------------------

local PLAIN = { text = "json_validation.expect_text(%s)", number = "json_validation.expect_number(%s)", boolean = "json_validation.expect_boolean(%s)" }

-- Functions that read and write each type, made when they are asked for. add(name, lines): keeps one.
local function new_lua(add)
	local readers, writers, count = {}, {}, 0
	local read, write

	-- An expression that reads `from`, or that writes it.
	local function function_for(made, prefix, one, body)
		if not made[one] then
			count = count + 1
			made[one] = prefix .. "." .. one.is .. count
			body(one, made[one])
		end
		return made[one]
	end

	local function read_record(lines, tabs, one)
		local wanted, given = {}, {}
		for index, field in ipairs(one.fields) do
			wanted[index] = field.name .. " = true"
			given[index] = field.name .. " = " .. (one.tags[field.name] and ("%q"):format(one.tags[field.name]) or read(field.type, "f." .. field.name))
		end
		for _, name in ipairs(sorted_keys(one.tags)) do
			lines[#lines + 1] = tabs .. ("if json_validation.expect_text(f.%s) ~= %q then return json_validation.reject(\"another text\") end"):format(name, one.tags[name])
		end
		lines[#lines + 1] = tabs .. "json_validation.reject_unknown_fields(f, { " .. table.concat(wanted, ", ") .. " })"
		lines[#lines + 1] = tabs .. "return { " .. table.concat(given, ", ") .. " }"
	end

	local function read_text(lines, tabs, one)
		lines[#lines + 1] = tabs .. "local text = json_validation.expect_text(v)"
		for _, text in ipairs(one.only) do
			lines[#lines + 1] = tabs .. ("if text == %q then return %q end"):format(text, text)
		end
		lines[#lines + 1] = tabs .. "return json_validation.reject(\"one of its texts\")"
	end

	local function read_body(one, name)
		local lines = { "function " .. name .. "(v)", "\t--: is(v, Optional(json.Json))", "\t--: returns(" .. one.annotation .. ")" }
		if one.is == "text" then
			read_text(lines, "\t", one)
		elseif one.is == "list" then
			lines[#lines + 1] = "\tlocal list = {}"
			lines[#lines + 1] = "\t--: is(list, " .. one.annotation .. ")"
			lines[#lines + 1] = "\tfor i, one in ipairs(json_validation.expect_items(v)) do list[i] = " .. read(one.of, "one") .. " end"
			lines[#lines + 1] = "\treturn list"
		elseif one.is == "set" then
			lines[#lines + 1] = "\tlocal set = {}"
			lines[#lines + 1] = "\t--: is(set, " .. one.annotation .. ")"
			lines[#lines + 1] = "\tfor _, one in ipairs(json_validation.expect_items(v)) do set[" .. read(one.of, "one") .. "] = true end"
			lines[#lines + 1] = "\treturn set"
		elseif one.is == "map" then
			lines[#lines + 1] = "\tlocal map = {}"
			lines[#lines + 1] = "\t--: is(map, " .. one.annotation .. ")"
			lines[#lines + 1] = "\tfor _, one in ipairs(json_validation.expect_items(v)) do"
			lines[#lines + 1] = "\t\tlocal pair = json_validation.expect_items(one)"
			lines[#lines + 1] = "\t\tjson_validation.expect_count(pair, 2)"
			lines[#lines + 1] = "\t\tmap[" .. read(one.key, "pair[1]") .. "] = " .. read(one.of, "pair[2]")
			lines[#lines + 1] = "\tend"
			lines[#lines + 1] = "\treturn map"
		elseif one.is == "record" then
			lines[#lines + 1] = "\tlocal f = json_validation.expect_fields(v)"
			read_record(lines, "\t", one)
		else
			local TESTS = { ["nil"] = "json_validation.is_null_or_missing(v)", boolean = 'type(v) == "boolean"', number = 'type(v) == "number"',
				text = 'type(v) == "string"', list = "json_validation.is_list(v)", set = "json_validation.is_list(v)", map = "json_validation.is_list(v)" }
			local is_open = true
			for index, case in ipairs(one.of) do
				local is_last = index == #one.of and not one.tag
				if case.is == "record" and one.tag then
					if is_open then
						lines[#lines + 1] = "\tlocal f = json_validation.expect_fields(v)"
						lines[#lines + 1] = "\tlocal tag = json_validation.expect_text(f." .. one.tag .. ")"
						is_open = false
					end
					lines[#lines + 1] = ("\tif tag == %q then"):format(case.tags[one.tag])
					if case.annotation then
						lines[#lines + 1] = "\t\treturn " .. read(case, "v")
					else
						read_record(lines, "\t\t", case)
					end
					lines[#lines + 1] = "\tend"
				elseif case.is == "record" and not case.annotation then
					lines[#lines + 1] = "\tlocal f = json_validation.expect_fields(v)"
					read_record(lines, "\t", case)
				elseif is_last then
					lines[#lines + 1] = "\treturn " .. read(case, "v")
				else
					lines[#lines + 1] = "\tif " .. TESTS[case.is] .. " then return " .. (case.is == "nil" and "nil" or read(case, "v")) .. " end"
				end
			end
			if one.tag then
				lines[#lines + 1] = "\treturn json_validation.reject(\"one of its cases\")"
			end
		end
		lines[#lines + 1] = "end"
		add(lines)
	end
	function read(one, from)
		if PLAIN[one.is] and not one.only then
			return PLAIN[one.is]:format(from)
		end
		return function_for(readers, "read", one, read_body) .. "(" .. from .. ")"
	end

	local function write_record(lines, tabs, one)
		lines[#lines + 1] = tabs .. "local parts = {}"
		lines[#lines + 1] = tabs .. "--: is(parts, List(String))"
		for _, field in ipairs(one.fields) do
			local is_optional = field.type.is == "one" and field.type.of[1].is == "nil"
			local from = "v." .. field.name
			local put = ("parts[#parts + 1] = '%q:' .. %s"):format(field.name, write(field.type, is_optional and "one" or from))
			if is_optional then
				put = "local one = " .. from .. " if one ~= nil then " .. put .. " end"
				lines[#lines + 1] = tabs .. "do " .. put .. " end"
			else
				lines[#lines + 1] = tabs .. put
			end
		end
		lines[#lines + 1] = tabs .. "return \"{\" .. table.concat(parts, \",\") .. \"}\""
	end

	-- With each key once, in order, so that the same is written the same way: what was sent is compared with it.
	local function write_keys(lines, one, key, from)
		lines[#lines + 1] = "\tlocal keys = {}"
		lines[#lines + 1] = "\t--: is(keys, List(" .. (key.is == "text" and "String" or "Number") .. "))"
		lines[#lines + 1] = "\tfor key" .. (one.is == "set" and ", is_in" or "") .. " in pairs(v) do " .. (one.is == "set" and "if is_in then " or "")
			.. "keys[#keys + 1] = key end" .. (one.is == "set" and " end" or "")
		lines[#lines + 1] = "\ttable.sort(keys)"
		lines[#lines + 1] = "\tlocal parts = {}"
		lines[#lines + 1] = "\t--: is(parts, List(String))"
		lines[#lines + 1] = "\tfor _, key in ipairs(keys) do " .. from .. " end"
		lines[#lines + 1] = "\treturn \"[\" .. table.concat(parts, \",\") .. \"]\""
	end

	local function write_body(one, name)
		local lines = { "function " .. name .. "(v)", "\t--: is(v, " .. one.annotation .. ")", "\t--: returns(String)" }
		if one.is == "list" then
			lines[#lines + 1] = "\tlocal parts = {}"
			lines[#lines + 1] = "\t--: is(parts, List(String))"
			lines[#lines + 1] = "\tfor i, one in ipairs(v) do parts[i] = " .. write(one.of, "one") .. " end"
			lines[#lines + 1] = "\treturn \"[\" .. table.concat(parts, \",\") .. \"]\""
		elseif one.is == "set" then
			write_keys(lines, one, one.of, "parts[#parts + 1] = " .. (one.of.is == "text" and "json.serialize_text(key)" or "json.serialize_number(key)"))
		elseif one.is == "map" then
			write_keys(lines, one, one.key, "local one = v[key] if one ~= nil then parts[#parts + 1] = \"[\" .. "
				.. (one.key.is == "text" and "json.serialize_text(key)" or "json.serialize_number(key)") .. " .. \",\" .. " .. write(one.of, "one") .. " .. \"]\" end")
		elseif one.is == "record" then
			write_record(lines, "\t", one)
		else
			local TESTS = { ["nil"] = "v == nil", boolean = 'type(v) == "boolean"', number = 'type(v) == "number"', text = 'type(v) == "string"' }
			for index, case in ipairs(one.of) do
				local is_last = index == #one.of
				local test = case.is == "record" and one.tag and ("v.%s == %q"):format(one.tag, case.tags[one.tag]) or TESTS[case.is]
				if case.is == "record" and not case.annotation then
					if not is_last then
						lines[#lines + 1] = "\tif " .. test .. " then"
					end
					write_record(lines, is_last and "\t" or "\t\t", case)
					if not is_last then
						lines[#lines + 1] = "\tend"
					end
				else
					local text = "return " .. (case.is == "nil" and '"null"' or write(case, "v"))
					lines[#lines + 1] = "\t" .. (is_last and text or "if " .. test .. " then " .. text .. " end")
				end
			end
		end
		lines[#lines + 1] = "end"
		add(lines)
	end
	function write(one, from)
		if one.is == "text" or one.is == "number" then
			return "json.serialize_" .. one.is .. "(" .. from .. ")"
		elseif one.is == "boolean" then
			return "tostring(" .. from .. ")"
		end
		return function_for(writers, "write", one, write_body) .. "(" .. from .. ")"
	end
	return read, write
end

-- JavaScript ------------------------------------------------------------------------------------------------------------------

-- The same for the page. type_text(one): the type in JSDoc.
local function new_js(add, type_text)
	local readers, writers, count = {}, {}, 0
	local read, write

	local function function_for(made, prefix, one, body)
		if not made[one] then
			count = count + 1
			made[one] = prefix .. "_" .. one.is .. count
			body(one, made[one])
		end
		return made[one]
	end
	-- What a function has to be given to apply it to each: its name, or an arrow for what is written in place.
	local function each_with(make, one)
		local text = make(one, "one")
		return text:match("^([%w_%.]+)%(one%)$") or "(one) => " .. text
	end

	local function record_text(one, make, from)
		local parts = {}
		for index, field in ipairs(one.fields) do
			local tag = one.tags[field.name]
			parts[index] = names.field(field.name) .. ": " .. (tag and quoted(tag) or make(field.type, from .. '["' .. field.name .. '"]'))
		end
		return "{ " .. table.concat(parts, ", ") .. " }"
	end
	local function names_text(one)
		local parts = {}
		for index, field in ipairs(one.fields) do
			parts[index] = quoted(field.name)
		end
		return "[" .. table.concat(parts, ", ") .. "]"
	end

	local TESTS = { ["nil"] = "v === undefined", boolean = 'typeof v === "boolean"', number = 'typeof v === "number"', text = 'typeof v === "string"',
		list = "Array.isArray(v)", set = "Array.isArray(v)", map = "Array.isArray(v)" }
	-- cases(case) -> what is returned for it.
	local function union_body(lines, one, of_case, is_read)
		for index, case in ipairs(one.of) do
			local test = TESTS[case.is]
			if case.is == "record" and one.tag then
				test = (is_read and "tag" or "v." .. one.tag) .. " === " .. quoted(case.tags[one.tag])
				if is_read and one.of[index - 1] ~= nil and one.of[index - 1].is ~= "record" or is_read and index == 1 then
					lines[#lines + 1] = "\tconst tag = values.tag(v, " .. quoted(one.tag) .. ");"
				end
			elseif not is_read and case.is == "set" then
				test = "v instanceof Set"
			elseif not is_read and case.is == "map" then
				test = "v instanceof Map"
			elseif is_read and case.is == "nil" then
				test = "v === null || v === undefined"
			end
			local is_last = index == #one.of and not (is_read and one.tag)
			lines[#lines + 1] = "\t" .. (is_last and "" or "if (" .. test .. ") ") .. "return " .. of_case(case) .. ";"
		end
		if is_read and one.tag then
			lines[#lines + 1] = "\treturn values.wrong();"
		end
	end

	local function read_body(one, name)
		local lines = { "/**", " * @param {unknown} v", " * @returns {" .. type_text(one) .. "}", " */", "function " .. name .. "(v) {" }
		local function record(case)
			lines.needs_fields = true
			return record_text(case, read, "values.fields(v, " .. names_text(case) .. ")")
		end
		if one.is == "text" then
			local tests = {}
			for index, text in ipairs(one.only) do
				tests[index] = "v === " .. quoted(text)
			end
			lines[#lines + 1] = "\treturn " .. table.concat(tests, " || ") .. " ? v : values.wrong();"
		elseif one.is == "list" then
			lines[#lines + 1] = "\treturn values.items(v).map(" .. each_with(read, one.of) .. ");"
		elseif one.is == "set" then
			lines[#lines + 1] = "\treturn new Set(values.items(v).map(" .. each_with(read, one.of) .. "));"
		elseif one.is == "map" then
			lines[#lines + 1] = "\treturn new Map(values.items(v).map((pair) => {"
			lines[#lines + 1] = "\t\tconst [key, one] = values.pair(pair);"
			lines[#lines + 1] = "\t\treturn [" .. read(one.key, "key") .. ", " .. read(one.of, "one") .. "];"
			lines[#lines + 1] = "\t}));"
		elseif one.is == "record" then
			local is_read = false
			for _, field in ipairs(one.fields) do
				is_read = is_read or not one.tags[field.name]
			end
			lines[#lines + 1] = (is_read and "\tconst f = " or "\t") .. "values.fields(v, " .. names_text(one) .. ");"
			lines[#lines + 1] = "\treturn " .. record_text(one, read, "f") .. ";"
		else
			union_body(lines, one, function(case)
				if case.is == "nil" then
					return "undefined"
				elseif case.is == "record" and not case.annotation then
					return function_for(readers, "read", case, read_body) .. "(v)"
				end
				return read(case, "v")
			end, true)
		end
		lines[#lines + 1] = "}"
		add(lines)
	end
	function read(one, from)
		if PLAIN[one.is] and not one.only then
			return "values." .. one.is .. "(" .. from .. ")"
		end
		return function_for(readers, "read", one, read_body) .. "(" .. from .. ")"
	end

	local function write_body(one, name)
		local lines = { "/**", " * @param {" .. type_text(one) .. "} v", " * @returns {Json}", " */", "function " .. name .. "(v) {" }
		if one.is == "list" then
			lines[#lines + 1] = "\treturn v.map(" .. each_with(write, one.of) .. ");"
		elseif one.is == "set" then
			lines[#lines + 1] = "\treturn [...v].map(" .. each_with(write, one.of) .. ");"
		elseif one.is == "map" then
			lines[#lines + 1] = "\treturn [...v].map(([key, one]) => [" .. write(one.key, "key") .. ", " .. write(one.of, "one") .. "]);"
		elseif one.is == "record" then
			lines[#lines + 1] = "\treturn " .. record_text(one, write, "v") .. ";"
		else
			union_body(lines, one, function(case)
				return case.is == "nil" and "undefined" or case.is == "record" and not case.annotation and record_text(case, write, "v") or write(case, "v")
			end, false)
		end
		lines[#lines + 1] = "}"
		add(lines)
	end
	function write(one, from)
		if PLAIN[one.is] then
			return "values." .. one.is .. "(" .. from .. ")"
		end
		return function_for(writers, "write", one, write_body) .. "(" .. from .. ")"
	end
	return read, write
end

-- What is handed out ------------------------------------------------------------------------------------------------------------

local LETTERS = { "a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m", "n", "o", "p" }

-- One function of a thing: { name, kind, takes, gives?, sent?, ends? }. gives: what a reading or question gives; sent: that
-- without `waiting`. ends: the annotation of how a change ends, if it tells that.
local function function_of(name, type, describe)
	local takes = {}
	-- What nothing is said of, isn't there.
	local function has_more(pack)
		return pack.rest and not pack.rest.unstated
	end
	if has_more(type.params) or has_more(type.results) then
		refuse("functions with a variable number of parameters or results aren't supported", "use a List")
	elseif #type.params > #LETTERS then
		refuse("a function can have at most " .. #LETTERS .. " parameters", "combine them in a record")
	end
	local then_type = #type.params > 0 and shapes.members(type.params[#type.params])[1]
	then_type = then_type and then_type.kind == "function" and then_type or nil
	for index = 1, #type.params - (then_type and 1 or 0) do
		takes[index] = named(describe(type.params[index]))
	end
	if then_type then
		if #type.results > 0 then
			refuse("a function with a callback can't also return a value", "pass the value to the callback")
		elseif #then_type.params ~= 1 or has_more(then_type.params) or #then_type.results > 0 then
			refuse("the callback must take exactly one value and return nothing", "declare it as Function({ Answer }, {})")
		end
		local gives = named(describe(then_type.params[1]))
		if is_end(gives) then
			return { name = name, kind = "change", takes = takes, ends = gives.annotation }
		end
		return { name = name, kind = "ask", takes = takes, gives = gives }
	elseif #type.results == 0 then
		return { name = name, kind = "change", takes = takes }
	elseif #type.results > 1 then
		refuse("a function can only return one value", "combine them in a record")
	end
	local gives = describe(type.results[1])
	local waiting = case_of(gives, "waiting")
	if not waiting or #waiting.fields > 1 then
		refuse("the return type has no case { discriminator = \"waiting\" }",
			"the value arrives later in a page, so the caller must handle that case: OneOf(..., { discriminator = \"waiting\" })")
	end
	return { name = name, kind = "read", takes = takes, gives = gives, sent = without(gives, waiting) }
end

-- The things in a record of them: { path, functions }[].
local function things_of(type, describe, problem)
	local things = {}
	-- What run gives, or nil after a problem.
	local function trying(way, run)
		refused = nil
		local worked, result_or_why = pcall(run)
		if worked then
			return result_or_why
		elseif not refused then
			error(result_or_why, 0)
		end
		problem(way, refused.why, refused.help)
		return nil
	end
	local function add(record, thing_path)
		local functions = {}
		for _, name in ipairs(sorted_keys(record.fields)) do
			local way = (thing_path == "" and "" or thing_path .. ".") .. name
			local list, any = shapes.members(own_type(record.fields[name]))
			local one = #list == 1 and not any and list[1]
			if one and one.kind == "function" and thing_path ~= "" then
				functions[#functions + 1] = trying(way, function() return function_of(name, one, describe) end)
			elseif one and one.kind == "table" and shapes.shape(one) == "record" then
				add(one, way)
			else
				problem(way, "it's neither a function nor a record of functions")
			end
		end
		if #functions > 0 then
			things[#things + 1] = { path = thing_path, functions = functions }
		end
	end
	add(type, "")
	table.sort(things, function(a, b) return a.path < b.path end)
	return things
end

-- lua/ui/list.lua -> ui.list
local function module_of(path)
	return (path:gsub("^%a+/", ""):gsub("%.lua$", ""):gsub("/", "."))
end

local function access(thing)
	return "handed." .. thing.path
end

-- What names is called with, from the letters of its arguments.
local function letters(functions, more)
	local list = { unpack(LETTERS, 1, #functions.takes) }
	list[#list + 1] = more
	return table.concat(list, ", ")
end

local function lua_source(things_type, module_name, modules)
	local describe = new_reader(module_name)
	local problems, made = {}, {}
	local read, write = new_lua(function(lines)
		made[#made + 1] = table.concat(lines, "\n")
	end)
	local handed_as
	local things = things_of(things_type, describe, function(way, why, help)
		problems[#problems + 1] = { way = way, why = why, help = help }
	end)
	local crossings, names_of = {}, {}
	for _, thing in ipairs(#problems == 0 and things or {}) do
		local of = {}
		for index, one in ipairs(thing.functions) do
			local name = "call.of" .. #crossings + 1
			local reads = {}
			for at, type in ipairs(one.takes) do
				reads[at] = read(type, "given[" .. at .. "]")
			end
			local lines = { "function " .. name .. "(handed)", "\t--: is(handed, HANDED)", "\t--: returns(shared_object_server." .. ({ read = "ReadMethod", ask = "QueryMethod", change = "ChangeMethod" })[one.kind] .. ")",
				"\treturn { discriminator = \"" .. one.kind .. "\", prepare = function(given)", "\t\tjson_validation.expect_count(given, " .. #one.takes .. ")",
				#reads > 0 and "\t\tlocal " .. letters(one) .. " = " .. table.concat(reads, ", ") or nil }
			local call = access(thing) .. "." .. one.name
			if one.kind == "read" then
				lines[#lines + 1] = "\t\treturn function()"
				lines[#lines + 1] = "\t\t\tlocal got = " .. call .. "(" .. letters(one) .. ")"
				lines[#lines + 1] = "\t\t\tif " .. (one.gives.of[1].is ~= "record" and "type(got) == \"table\" and " or "") .. "got.discriminator == \"waiting\" then return nil end"
				lines[#lines + 1] = "\t\t\treturn " .. write(one.gives, "got")
				lines[#lines + 1] = "\t\tend"
			elseif one.kind == "ask" then
				lines[#lines + 1] = "\t\treturn function(answer)"
				lines[#lines + 1] = "\t\t\t" .. call .. "(" .. letters(one, "function(got) answer(function() return " .. write(one.gives, "got") .. " end) end") .. ")"
				lines[#lines + 1] = "\t\tend"
			else
				lines[#lines + 1] = "\t\treturn function(ended)"
				if one.ends then
					lines[#lines + 1] = "\t\t\t" .. call .. "(" .. letters(one, "function(how)")
					lines[#lines + 1] = "\t\t\t\t--: is(how, " .. one.ends .. ")"
					lines[#lines + 1] = "\t\t\t\tif how.discriminator == \"refused\" then ended(how.why) elseif how.discriminator == \"unknown\" then ended(\"\") else ended(nil) end"
					lines[#lines + 1] = "\t\t\tend)"
				else
					lines[#lines + 1] = "\t\t\t" .. call .. "(" .. letters(one) .. ")"
					lines[#lines + 1] = "\t\t\tended(nil)"
				end
				lines[#lines + 1] = "\t\tend"
			end
			lines[#lines + 1] = "\tend }"
			lines[#lines + 1] = "end"
			crossings[#crossings + 1] = table.concat(lines, "\n")
			of[index] = one.name .. " = " .. name .. "(handed)"
		end
		names_of[#names_of + 1] = ("[%q] = { %s }"):format(thing.path, table.concat(of, ", "))
	end
	return things, problems, function(name)
		handed_as = module_name(modules.path) .. name
		local list = { "-- Made by lua/annotated_lua/javascript/handed.lua from the type " .. name .. " of " .. modules.path .. ".",
			'local json = require("web.json")', 'local shared_object_server = require("web.shared_object_server")', 'local json_validation = require("web.json_validation")' }
		for _, path in ipairs(sorted_keys(modules.names)) do
			list[#list + 1] = ("local %s = require(%q)"):format(modules.names[path], module_of(path))
		end
		list[#list + 1] = "local read, write, call = {}, {}, {}\n"
		list[#list + 1] = table.concat(made, "\n\n") .. "\n"
		list[#list + 1] = (table.concat(crossings, "\n\n"):gsub("HANDED", handed_as)) .. "\n"
		list[#list + 1] = "return function(handed)\n\t--: is(handed, " .. handed_as .. ")\n\tlocal things = { " .. table.concat(names_of, ",\n\t\t") .. " }"
		list[#list + 1] = "\t--: is(things, shared_object_server.SharedObjects)\n\treturn things\nend\n"
		return table.concat(list, "\n")
	end
end

-- things: as things_of gives them
local function js_source(things, things_type, writer, imports)
	local made, body, readings = {}, {}, {}
	local read, write = new_js(function(lines)
		made[#made + 1] = table.concat(lines, "\n")
	end, function(one) return writer.text(one.type) end)
	-- Things in things: { [name] = text or the same again }.
	local root = {}
	for _, thing in ipairs(things) do
		local at = root
		for name in thing.path:gmatch("[^%.]+") do
			at[name] = at[name] or {}
			at = at[name]
		end
		for _, one in ipairs(thing.functions) do
			local given = {}
			for index, type in ipairs(one.takes) do
				given[index] = write(type, LETTERS[index])
			end
			local args = "[" .. table.concat(given, ", ") .. "]"
			local from = ("%s, %s, %s"):format(quoted(thing.path), quoted(one.name), args)
			local call
			if one.kind == "read" then
				local reading = (thing.path .. "." .. one.name):gsub("%.", "__")
				readings[#readings + 1] = ("\tconst %s = line.reading(%s, %s, %s);\n"):format(reading, quoted(thing.path), quoted(one.name),
					read(one.sent, ""):match("^[%w_%.]+"))
				call = reading .. "(" .. args .. ")"
			elseif one.kind == "ask" then
				call = "line.ask(" .. from .. ", " .. read(one.gives, ""):match("^[%w_%.]+") .. ", go_on)"
			else
				call = "line.change(" .. from .. (one.ends and ", ended" or "") .. ")"
			end
			at[one.name] = "(" .. letters(one, one.kind == "ask" and "go_on" or one.ends and "ended" or nil) .. ") => " .. call
		end
	end
	local function add(of, tabs)
		for _, name in ipairs(sorted_keys(of)) do
			if type(of[name]) == "table" then
				body[#body + 1] = tabs .. name .. ": {"
				add(of[name], tabs .. "\t")
				body[#body + 1] = tabs .. "},"
			else
				body[#body + 1] = tabs .. name .. ": " .. of[name] .. ","
			end
		end
	end
	add(root, "\t\t")
	local head = { "// Made by lua/annotated_lua/javascript/handed.lua: stand-ins for what is on the computer.", 'import * as values from "./values.js";',
		'/** @import { Line } from "./line.js" */', '/** @import { Json } from "./values.js" */' }
	local result = "/**\n * @param {Line} line\n * @returns {" .. writer.text(things_type) .. "}\n */\nexport default (line) => {\n"
		.. table.concat(readings) .. "\treturn {\n" .. table.concat(body, "\n") .. "\n\t};\n};\n"
	for _, path in ipairs(sorted_keys(imports)) do
		head[#head + 1] = "/** @import * as " .. imports[path] .. " from \"" .. paths.relative(HERE, path) .. "\" */"
	end
	return table.concat(head, "\n") .. "\n\n" .. table.concat(made, "\n\n") .. "\n\n" .. result
end

return function(facts_of, path, name)
	local problems = {}
	local type = facts_of(path) and facts_of(path).declared(name)
	local list = type and shapes.members(type) or {}
	if #list ~= 1 or list[1].kind ~= "table" or shapes.shape(list[1]) ~= "record" then
		return nil, { { file = path, from = 1, to = 1, message = "there is no record type " .. name .. " in this file, which would be handed to a page" } }
	end
	local modules = { path = path, names = {} }
	local function module_name(other)
		modules.names[other] = modules.names[other] or paths.name(other)
		return modules.names[other] .. "."
	end
	local things, wrong, source = lua_source(list[1], module_name, modules)
	for _, one in ipairs(wrong) do
		problems[#problems + 1] = { file = path, from = 1, to = 1, message = one.way .. " can't be handed to a page: " .. one.why, help = one.help }
	end
	if #problems > 0 then
		return nil, problems
	end
	local needs, imports = {}, {}
	local writer = new_types(HERE, function(other, wanted)
		needs[other] = needs[other] or {}
		needs[other][wanted] = true
		imports[other] = paths.name(other)
		return imports[other]
	end)
	local lua = source(name)
	return { lua = lua, js = js_source(things, type, writer, imports), needs = needs }, problems
end
