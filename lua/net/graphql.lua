-- GraphQL (the specification of October 2021): a service from what a server says of itself, or from its schema as text.
--
--   graphql.QUESTION: the question to send for introspection; its answer's "data" goes into read
--   graphql.read(data) -> a Schema, or nil and why not. data: { __schema }, as web.json read it
--   graphql.parse(text) -> the same from the schema language (SDL), or nil and why not, with the line
--   graphql.connect(tools, reach, path, own, options) -> a Connection (net.service). own: a Schema; options: { headers, depth }: headers: what
--     proves who is asking; depth: how deep what is asked for goes if the caller doesn't say it (DEPTH)
--
-- Each field of Query, Mutation and Subscription is an operation. All of them also take "{}": what of the answer is wanted, in
-- GraphQL's own words, such as "id name owner { login }". Without it that is all that is plain, and of records as deep as `depth`.
-- Subscriptions are asked for as server-sent events (graphql-sse, "distinct connections"). Those that only go over a WebSocket can't be heard.
local http = require("net.http")
local json = require("web.json")
local routes = require("net.routes")
local schema = require("net.schema")
local services = require("net.service")
local streams = require("net.streams")
local types = require("net.types")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: local Type = types.Type
-- What is asked: written: how GraphQL writes the type of each argument, by name. kind: "query", "mutation" or "subscription".
--: Asked = { kind = String, field = String, written = Map(String, String), gives = String }
--: Output = { String, String }
-- outputs: for each type that has fields: those that can be asked for without arguments, { name, the type as GraphQL writes it }.
--: Schema = { about = services.Service, asked = Map(String, Asked), outputs = Map(String, List(Output)), unions = Map(String, List(String)) }
--: Options = { headers = List(http.Header), depth = Optional(Number) }

local DEPTH = 2
local SUBSCRIPTION_MS = 24 * 3600 * 1000
local WHAT = "{}"

local fields_of, items_of, text_of = schema.fields, schema.items, schema.text
local NONE = {}
--: is(NONE, Fields)

M.QUESTION = [[query { __schema { queryType { name } mutationType { name } subscriptionType { name } types { kind name description
fields(includeDeprecated: true) { name description isDeprecated args { ...value } type { ...type } } inputFields { ...value } enumValues(includeDeprecated: true) { name } possibleTypes { name } } } }
fragment value on __InputValue { name description defaultValue type { ...type } }
fragment type on __Type { kind name ofType { kind name ofType { kind name ofType { kind name ofType { kind name ofType { kind name ofType { kind name } } } } } } }]]

-- { kind, name, ofType } as GraphQL writes it.
local function written(value)
	--: is(value, Optional(Json))
	local own = fields_of(value) or NONE
	local kind = text_of(own.kind)
	if kind == "NON_NULL" then return written(own.ofType) .. "!" end
	if kind == "LIST" then return "[" .. written(own.ofType) .. "]" end
	return text_of(own.name) or "?"
end
--: is_function(written, { Optional(Json) }, { String })

local function or_null(inner)
	--: is(inner, Type)
	return { is = "either", types = { inner, { is = "null" } } }
end
--: is_function(or_null, { Type }, { Type })

local function type_of(value)
	--: is(value, Optional(Json))
	local own = fields_of(value) or NONE
	local kind = text_of(own.kind)
	if kind == "NON_NULL" then
		local inner = types.as_either(type_of(own.ofType))
		return inner and inner.types[1] or types.anything("a type without a name")
	end
	if kind == "LIST" then return or_null({ is = "list", of = type_of(own.ofType) }) end
	return or_null({ is = "named", name = text_of(own.name) or "?" })
end
--: is_function(type_of, { Optional(Json) }, { Type })

local SCALARS = { String = { is = "text" }, ID = { is = "either", types = { { is = "text" }, { is = "number", is_whole = true } } }, Boolean = { is = "boolean" }, Float = { is = "number", is_whole = false },
	-- 32 bits, whatever the server could do (section 3.5.1).
	Int = { is = "number", is_whole = true, least = -2 ^ 31, most = 2 ^ 31 - 1 } }
--: is(SCALARS, types.Names)

function M.read(data)
	--: is(data, Json)
	local top = fields_of((fields_of(data) or NONE).__schema)
	if not top then return nil, "no __schema" end
	local names, outputs, unions, gaps, by_name = {}, {}, {}, {}, {}
	--: is(names, types.Names); is(outputs, Map(String, List(Output))); is(unions, Map(String, List(String)))
	--: is(gaps, List(schema.Gap)); is(by_name, Map(String, Fields))
	local function takes(list)
		--: is(list, Optional(Json))
		local fields = {}
		--: is(fields, List(types.Field))
		for _, one in ipairs(items_of(list) or {}) do
			local own = fields_of(one) or NONE
			local type_ = type_of(own.type)
			local usual = text_of(own.defaultValue)
			fields[#fields + 1] = { name = text_of(own.name) or "?", type = type_, is_required = types.as_either(type_) == nil and usual == nil, about = text_of(own.description), usual = usual }
		end
		return fields
	end
	--: is_function(takes, { Optional(Json) }, { List(types.Field) })
	for _, one in ipairs(items_of(top.types) or {}) do
		local own = fields_of(one) or NONE
		local name, kind = text_of(own.name) or "?", text_of(own.kind)
		by_name[name] = own
		if name:sub(1, 2) == "__" then continue end
		if kind == "SCALAR" then
			names[name] = SCALARS[name] or types.anything("the scalar " .. name .. ", which only the server knows")
			if not SCALARS[name] then gaps[#gaps + 1] = { place = name, what = "a scalar of its own" } end
		elseif kind == "ENUM" then
			local choices = {}
			--: is(choices, List(String))
			for _, each in ipairs(items_of(own.enumValues) or {}) do choices[#choices + 1] = text_of((fields_of(each) or NONE).name) end
			names[name] = { is = "text", choices = choices }
		elseif kind == "INPUT_OBJECT" then names[name] = { is = "record", fields = takes(own.inputFields), others = nil }
		elseif kind == "UNION" then
			local each, plain = {}, {}
			--: is(each, List(Type)); is(plain, List(String))
			for _, possible in ipairs(items_of(own.possibleTypes) or {}) do
				local called = text_of((fields_of(possible) or NONE).name) or "?"
				each[#each + 1] = { is = "named", name = called }
				plain[#plain + 1] = called
			end
			names[name] = { is = "either", types = each }
			unions[name] = plain
		else
			-- Nothing is required, as only what was asked for comes.
			local fields, simple = {}, {}
			--: is(fields, List(types.Field)); is(simple, List(Output))
			for _, each in ipairs(items_of(own.fields) or {}) do
				local field = fields_of(each) or NONE
				local called = text_of(field.name) or "?"
				fields[#fields + 1] = { name = called, type = type_of(field.type), is_required = false, about = text_of(field.description) }
				local is_free = true
				for _, argument in ipairs(items_of(field.args) or {}) do
					local of = fields_of(argument) or NONE
					if written(of.type):sub(-1) == "!" and text_of(of.defaultValue) == nil then is_free = false end
				end
				if is_free then simple[#simple + 1] = { called, written(field.type) } end
			end
			names[name] = { is = "record", fields = fields, others = types.anything("") }
			outputs[name] = simple
		end
	end
	local operations, asked = {}, {}
	--: is(operations, List(services.Operation)); is(asked, Map(String, Asked))
	for _, root in ipairs({ { "queryType", "query" }, { "mutationType", "mutation" }, { "subscriptionType", "subscription" } }) do
		local called = text_of((fields_of(top[root[1]]) or NONE).name)
		local own = called and by_name[called]
		for _, one in ipairs(own and items_of(own.fields) or {}) do
			local field = fields_of(one) or NONE
			local name = text_of(field.name) or "?"
			local wanted, how = takes(field.args), {}
			--: is(how, Map(String, String))
			for _, argument in ipairs(items_of(field.args) or {}) do
				local of = fields_of(argument) or NONE
				how[text_of(of.name) or "?"] = written(of.type)
			end
			wanted[#wanted + 1] = { name = WHAT, type = types.text(), is_required = false, about = "what of the answer is wanted, such as \"id name owner { login }\"" }
			-- The three can have fields of the same name.
			local label = asked[name] and root[2] .. " " .. name or name
			asked[label] = { kind = root[2], field = name, written = how, gives = (written(field.type):gsub("[%[%]!]", "")) }
			operations[#operations + 1] = { name = label, about = text_of(field.description) or "", takes = { is = "record", fields = wanted, others = nil }, gives = type_of(field.type),
				-- Queries have no side effects (section 6.2.1). What a mutation does twice nobody says.
				effect = root[2] == "mutation" and "each" or "none", is_in_parts = root[2] == "subscription", is_old = field.isDeprecated == true }
		end
	end
	return { about = { name = "", about = "", operations = operations, names = names, gaps = gaps }, asked = asked, outputs = outputs, unions = unions }
end
--: is_function(M.read, { Json }, { Optional(Schema), Optional(String) })

-- The schema language, section 3, as what introspection would have said.
function M.parse(source)
	--: is(source, String)
	local at, line = 1, 1
	local token, kind = "", ""
	local function advance()
		while true do
			local from, stop = source:find("^[%s,\239\187\191]+", at)
			if from and stop then
				local _, breaks = source:sub(from, stop):gsub("\n", "")
				line, at = line + breaks, stop + 1
			end
			if source:sub(at, at) ~= "#" then break end
			at = source:find("\n", at, true) or #source + 1
		end
		if at > #source then token, kind = "", "end" return end
		if source:sub(at, at + 2) == '"""' then
			local stop = at + 3
			while true do
				stop = source:find('"""', stop, true) or error("a text without an end", 0)
				if source:sub(stop - 1, stop - 1) ~= "\\" then break end
				stop = stop + 3
			end
			token, kind = source:sub(at + 3, stop - 1):gsub('\\"""', '"""'):gsub("\n[ \t]+", "\n"):gsub("^%s+", ""):gsub("%s+$", ""), "text"
			local _, breaks = source:sub(at, stop):gsub("\n", "")
			line, at = line + breaks, stop + 3
			return
		end
		if source:sub(at, at) == '"' then
			local stop = at + 1
			while source:sub(stop, stop) ~= '"' do
				if stop > #source then error("a text without an end", 0) end
				stop = stop + (source:sub(stop, stop) == "\\" and 2 or 1)
			end
			local value = json.read(source:sub(at, stop))
			token, kind, at = type(value) == "string" and value or "", "text", stop + 1
			return
		end
		local word = source:match("^[%a_][%w_]*", at) or source:match("^%-?%d[%w.+-]*", at)
		if word then token, kind = word, "word" else token, kind = source:match("^%.%.%.", at) or source:sub(at, at), "mark" end
		at = at + #token
	end
	local function take(wanted)
		--: is(wanted, String)
		if token ~= wanted or kind == "text" then error("'" .. wanted .. "' was expected, not '" .. token .. "'", 0) end
		advance()
	end
	local function has(wanted)
		--: is(wanted, String)
		if kind ~= "text" and token == wanted then advance() return true end
		return false
	end
	local function word()
		if kind ~= "word" then error("a name was expected, not '" .. token .. "'", 0) end
		local own = token
		advance()
		return own
	end
	local function record(fields)
		--: is(fields, Fields)
		return { is = "object", fields = fields }
	end
	--: is_function(record, { Fields }, { Json })
	local function list(items)
		--: is(items, List(Json))
		return { is = "list", items = items }
	end
	--: is_function(list, { List(Json) }, { Json })
	local kinds = {}
	--: is(kinds, Map(String, String))
	-- The kind of a name is only known at the end; it isn't needed but for being neither of these two.
	local function read_type()
		local own
		--: is(own, Optional(Json))
		if has("[") then
			own = record({ kind = "LIST", ofType = read_type() })
			take("]")
		else own = record({ kind = "NAMED", name = word() }) end
		if has("!") then return record({ kind = "NON_NULL", ofType = own or false }) end
		return own or false
	end
	--: is_function(read_type, {}, { Json })
	-- A value as it is written, for defaults and directives.
	local function value()
		local from = at - #token
		if kind == "text" then local own = json.text(token) advance() return own end
		local depth = 0
		repeat
			if kind == "end" then error("a value without an end", 0) end
			if kind == "mark" and (token == "[" or token == "{") then depth = depth + 1 elseif kind == "mark" and (token == "]" or token == "}") then depth = depth - 1 end
			local is_variable = token == "$"
			advance()
		until depth == 0 and not is_variable
		return (source:sub(from, at - 1 - #token):gsub("%s+$", ""))
	end
	local function directives()
		local is_old = false
		while has("@") do
			if word() == "deprecated" then is_old = true end
			if has("(") then
				while not has(")") do
					word()
					take(":")
					value()
				end
			end
		end
		return is_old
	end
	local function about()
		if kind ~= "text" then return "" end
		local own = token
		advance()
		return own
	end
	local function inputs(closing)
		--: is(closing, String)
		local items = {}
		--: is(items, List(Json))
		while not has(closing) do
			local said = about()
			local name = word()
			take(":")
			local fields = { name = name, description = said, type = read_type() }
			--: is(fields, Fields)
			if has("=") then fields.defaultValue = value() end
			directives()
			items[#items + 1] = record(fields)
		end
		return items
	end
	-- lists: what is in lists of each of `all`, which get them at the end.
	local order, all, lists = {}, {}, {}
	--: is(order, List(String)); is(all, Map(String, Fields)); is(lists, Map(String, Map(String, List(Json))))
	-- That of an extension goes to what is there.
	local function add(name, key, items)
		--: is(name, String)
		--: is(key, String)
		--: is(items, List(Json))
		local own = lists[name]
		if not own then
			lists[name] = { [key] = items }
			return
		end
		local before = own[key]
		if not before then own[key] = items return end
		for _, one in ipairs(items) do before[#before + 1] = one end
	end
	local roots = { query = "Query", mutation = "Mutation", subscription = "Subscription" }
	--: is(roots, Map(String, String))
	local KINDS = { type = "OBJECT", interface = "INTERFACE", input = "INPUT_OBJECT", enum = "ENUM", union = "UNION", scalar = "SCALAR" }
	--: is(KINDS, Map(String, String))
	local result, why = attempt(function()
		advance()
		while kind ~= "end" do
			local said = about()
			has("extend")
			local what = word()
			if what == "schema" then
				directives()
				if has("{") then
					while not has("}") do
						local root = word()
						take(":")
						roots[root] = word()
					end
				end
			elseif what == "directive" then
				take("@")
				word()
				if has("(") then inputs(")") end
				has("repeatable")
				take("on")
				has("|")
				word()
				while has("|") do word() end
			else
				local own_kind = KINDS[what] or error("unknown: " .. what, 0)
				local name = word()
				if not all[name] then
					order[#order + 1] = name
					all[name] = { kind = own_kind, name = name, description = said }
				end
				kinds[name] = own_kind
				if has("implements") then
					has("&")
					word()
					while has("&") or kind == "word" do word() end
				end
				directives()
				if own_kind == "UNION" and has("=") then
					local items = {}
					--: is(items, List(Json))
					has("|")
					repeat items[#items + 1] = record({ name = word() }) until not has("|")
					add(name, "possibleTypes", items)
				elseif own_kind ~= "SCALAR" and has("{") then
					if own_kind == "INPUT_OBJECT" then add(name, "inputFields", inputs("}"))
					else
						local items = {}
						--: is(items, List(Json))
						while not has("}") do
							local text = about()
							local field = { name = word(), description = text }
							--: is(field, Fields)
							if own_kind ~= "ENUM" then
								if has("(") then field.args = list(inputs(")")) end
								take(":")
								field.type = read_type()
							end
							field.isDeprecated = directives()
							items[#items + 1] = record(field)
						end
						add(name, own_kind == "ENUM" and "enumValues" or "fields", items)
					end
				end
			end
		end
		return true
	end)
	if not result then return nil, "line " .. line .. ": " .. (why or "") end
	for _, name in ipairs({ "String", "ID", "Boolean", "Float", "Int" }) do
		if not all[name] then
			order[#order + 1] = name
			all[name] = { kind = "SCALAR", name = name }
		end
	end
	for name, own in pairs(lists) do
		local fields = all[name]
		if fields then for key, items in pairs(own) do fields[key] = list(items) end end
	end
	local items = {}
	--: is(items, List(Json))
	for _, name in ipairs(order) do items[#items + 1] = record(all[name] or NONE) end
	local whole = { types = list(items) }
	--: is(whole, Fields)
	for root, name in pairs(roots) do
		if all[name] then whole[root .. "Type"] = record({ name = name }) end
	end
	return M.read(record({ __schema = record(whole) }))
end
--: is_function(M.parse, { String }, { Optional(Schema), Optional(String) })

-- What is asked for of a type if nobody says: "" if it has no fields.
-- taken: in the same place, by name: the type of a field that other possible types have as well. Two of one name have to be alike (section 5.3.2).
local function selection(own, name, depth, taken)
	--: is(own, Schema)
	--: is(name, String)
	--: is(depth, Number)
	--: is(taken, Map(String, String))
	local union, outputs = own.unions[name], own.outputs[name]
	if union then
		local parts = { "__typename" }
		--: is(parts, List(String))
		if depth > 0 then
			local shared = {}
			--: is(shared, Map(String, String))
			for _, each in ipairs(union) do parts[#parts + 1] = "... on " .. each .. selection(own, each, depth - 1, shared) end
		end
		return " { " .. table.concat(parts, " ") .. " }"
	end
	if not outputs then return "" end
	local parts = {}
	--: is(parts, List(String))
	for _, field in ipairs(outputs) do
		local called, before = field[2]:gsub("[%[%]!]", ""), taken[field[1]]
		if before and before ~= field[2] then continue end
		taken[field[1]] = field[2]
		local has_fields = own.outputs[called] or own.unions[called]
		if not has_fields then parts[#parts + 1] = field[1]
		elseif depth > 0 then parts[#parts + 1] = field[1] .. selection(own, called, depth - 1, {}) end
	end
	if #parts == 0 then parts[1] = "__typename" end
	return " { " .. table.concat(parts, " ") .. " }"
end
--: is_function(selection, { Schema, String, Number, Map(String, String) }, { String })

-- The document and its variables.
function M.request(own, name, arguments, depth)
	--: is(own, Schema)
	--: is(name, String)
	--: is(arguments, services.Arguments)
	--: is(depth, Optional(Number))
	local asked = own.asked[name] or error("there is no " .. name, 0)
	local variables, heads, uses = {}, {}, {}
	--: is(variables, Fields); is(heads, List(String)); is(uses, List(String))
	for _, key in ipairs(schema.sorted(arguments)) do
		local how = asked.written[key]
		if how then
			variables[key] = arguments[key]
			heads[#heads + 1] = "$" .. key .. ": " .. how
			uses[#uses + 1] = key .. ": $" .. key
		end
	end
	local wanted = text_of(arguments[WHAT])
	local what = wanted and " { " .. wanted .. " }" or selection(own, asked.gives, depth or DEPTH, {})
	return asked.kind .. (#heads > 0 and " (" .. table.concat(heads, ", ") .. ")" or "") .. " { " .. asked.field .. (#uses > 0 and "(" .. table.concat(uses, ", ") .. ")" or "") .. what .. " }", variables
end
--: is_function(M.request, { Schema, String, services.Arguments, Optional(Number) }, { String, Fields })

function M.connect(tools, reach, path, own, options)
	--: is(tools, routes.Tools)
	--: is(reach, streams.Reach)
	--: is(path, String)
	--: is(own, Schema)
	--: is(options, Options)
	-- One route for all: what is asked is in the body.
	local list = {}
	--: is(list, routes.Routes)
	local anything = types.anything("")
	local inner, inner_routes = {}, list
	--: is(inner, List(services.Operation))
	for _, kind in ipairs({ "query", "subscription" }) do
		local media = kind == "query" and "application/json" or "text/event-stream"
		inner[#inner + 1] = { name = kind, about = "", takes = { is = "record", fields = { { name = "body", type = anything, is_required = true } } }, gives = anything, effect = "unknown", is_in_parts = kind ~= "query", is_old = false }
		inner_routes[kind] = { method = "POST", path = path, places = {}, body = { field = "body", media = "application/json", type = anything },
			answers = { { status = "200", media = media, type = anything, headers = {} }, { status = "default", media = "application/json", type = anything, headers = {} } }, keys = {}, headers = {} }
	end
	local about = { name = "", about = "", operations = inner, names = {}, gaps = {} }
	--: is(about, services.Service)
	local below = routes.connect(tools, reach, about, list, { base = "", headers = options.headers })
	local slow = routes.connect(tools, reach, about, list, { base = "", headers = options.headers, silent_ms = SUBSCRIPTION_MS })

	local function call(name, arguments, hearing)
		--: is(name, String)
		--: is(arguments, services.Arguments)
		--: is(hearing, services.Hearing)
		local problems = services.checked(own.about, name, arguments)
		local asked, operation = own.asked[name], services.operation(own.about, name)
		if problems or not asked or not operation then
			local is_over = false
			local function finish(outcome)
				--: is(outcome, services.Outcome)
				if not is_over then is_over = true hearing.ended(outcome) end
			end
			tools.wake(function() finish({ is = "wrong", problems = problems or {} }) end, tools.now_ms())
			return { stop = function() finish({ is = "stopped", was_sent = false }) end }
		end
		local text, variables = M.request(own, name, arguments, options.depth)
		local body = { is = "object", fields = { query = text, variables = { is = "object", fields = variables } } }
		--: is(body, Json)
		-- { data, errors } as an outcome. Some of it can have failed, and the rest is there (section 7.1).
		local function read(value)
			--: is(value, Json)
			local fields = fields_of(value) or NONE
			local notes = {}
			--: is(notes, List(String))
			for _, one in ipairs(items_of(fields.errors) or {}) do
				local failure = fields_of(one) or NONE
				local place = {}
				--: is(place, List(String))
				for _, part in ipairs(items_of(failure.path) or {}) do place[#place + 1] = type(part) == "table" and "?" or tostring(part) end
				notes[#notes + 1] = (#place > 0 and table.concat(place, ".") .. ": " or "") .. (text_of(failure.message) or "it failed")
			end
			local data = fields_of(fields.data)
			local result = data and data[asked.field]
			local is_nothing = type(result) == "table" and result.is == "null"
			if result == nil or #notes > 0 and is_nothing then
				return nil, { is = "refused", code = "errors", why = #notes > 0 and table.concat(notes, "; ") or "no data", value = value }
			end
			if #notes == 0 then notes = types.check(result, operation.gives, own.about.names) end
			return result, { is = "answer", value = result, notes = notes }
		end
		--: is_function(read, { Json }, { Optional(Json), services.Outcome })
		local is_stream, on_part, collected = asked.kind == "subscription", hearing.part, {}
		--: is(collected, List(Json))
		return (is_stream and slow or below).call(is_stream and "subscription" or "query", { body = body }, {
			progress = hearing.progress,
			part = is_stream and function(value)
				--: is(value, Json)
				local result = read(value)
				if result == nil then return end
				if on_part then on_part(result) else collected[#collected + 1] = result end
			end or nil,
			ended = function(outcome)
				if outcome.is == "answer" then
					if is_stream then return hearing.ended({ is = "answer", value = { is = "list", items = collected }, notes = {} }) end
					local _, own_outcome = read(outcome.value)
					hearing.ended(own_outcome)
				elseif outcome.is == "refused" and (fields_of(outcome.value) or NONE).errors ~= nil then
					local _, own_outcome = read(outcome.value)
					hearing.ended(own_outcome)
				else hearing.ended(outcome) end
			end,
		})
	end
	--: is_function(call, { String, services.Arguments, services.Hearing }, { services.Call })
	return { about = own.about, call = call }
end
--: is_function(M.connect, { routes.Tools, streams.Reach, String, Schema, Options }, { services.Connection })

return M
