-- Writes the Lua that calls C, from the plans that derive.lua makes: one text for each function and each struct. They are
-- meant to be read, also by people: data/c/kept/ has those that ship. They have no FFI but what core.lua hands them as
-- `core`, and `library` has what belongs to the library: C's functions, structs, and kinds of handles.
--
-- wrappers.describe(library) -> a Description, which core.load takes
--
-- Each wrapper goes in this order, and nothing changes before all checks have passed:
--   check the arguments; keep what C keeps; call; count what C ended; make the results; raise what a callback raised
local make = require("bind.plan")

--: local Param = make.Param
--: local Result = make.Result
--: local Field = make.Field
--: local Failure = make.Failure
--: local Callback = make.Callback
--: local Call = make.Call
--: local Layout = make.Layout
--: local Kind = make.Kind
--: local Library = make.Library
--: Description = { declarations = List(String), layouts = Map(String, String), calls = Map(String, String),
--:     kinds = Map(String, Kind), releases = Map(String, String), empties = Map(String, String) }
--   layouts, calls: Lua, by name. The rest is as in a Library
local wrappers = {}

-- Names that a wrapper has for itself, or that Lua has.
local TAKEN = {}
for name in ([[core library C library_C call result reason cell shown answer func_ and break do else elseif end false for
	function goto if in local nil not or repeat return then true until while tonumber type]]):gmatch("%S+") do
	TAKEN[name] = true
end

-- What a wrapper adds to the name of a parameter.
local ENDINGS = { "_size", "_place", "_cell", "_masks", "_values", "_reads" }

-- Whether a parameter's name can be used in the text.
local function is_usable(name)
	--: is(name, String)
	for _, ending in ipairs(ENDINGS) do
		if name:sub(-#ending) == ending then
			return false
		end
	end
	return name:find("^[%a_][%w_]*$") ~= nil and not TAKEN[name] and not name:find("^[op]%d+$") and not name:find("^new_")
		and not name:find("^call_")
end

local Writer = {}
Writer.__index = Writer

local function new_writer()
	local lines = {}
	--: is(lines, List(String))
	return setmetatable({ lines = lines, depth = 0 }, Writer)
end

function Writer:add(text)
	--: is(text, String)
	self.lines[#self.lines + 1] = ("\t"):rep(self.depth) .. text
end

-- A line after which others are deeper.
function Writer:open(text)
	--: is(text, String)
	self:add(text)
	self.depth = self.depth + 1
end

function Writer:close(text)
	--: is(text, String)
	self.depth = self.depth - 1
	self:add(text)
end

function Writer:finish()
	return table.concat(self.lines, "\n") .. "\n"
end

local function number(value)
	--: is(value, Number)
	return value == math.huge and "math.huge" or value == -math.huge and "-math.huge" or ("%.17g"):format(value)
end

local function quoted(text)
	--: is(text, String)
	return (("%q"):format(text))
end

local function list_of(values)
	--: is(values, List(Number))
	local texts = {}
	for index, value in ipairs(values) do
		texts[index] = number(value)
	end
	return "{ " .. table.concat(texts, ", ") .. " }"
end

local function set_of(values)
	--: is(values, List(Number))
	local texts = {}
	for index, value in ipairs(values) do
		texts[index] = "[" .. number(value) .. "] = true"
	end
	return "{ " .. table.concat(texts, ", ") .. " }"
end

-- `.name`, or what does the same if Lua can't write that.
local function member(name)
	--: is(name, String)
	return name:find("^[%a_][%w_]*$") and not TAKEN[name] and "." .. name or "[" .. quoted(name) .. "]"
end

-- The same for what stands before "=" in a table.
local function key_for(name)
	--: is(name, String)
	return name:find("^[%a_][%w_]*$") and not TAKEN[name] and name or "[" .. quoted(name) .. "]"
end

-- The place of a field in C, from its path: `.a.b`.
local function access(path)
	--: is(path, String)
	local text = ""
	for part in path:gmatch("[^.]+") do
		text = text .. member(part)
	end
	return text
end

-- The line that raises an error unless a number is allowed, or "" if all are. Constant lists go into `head`, under a name
-- that begins with `name`.
local function number_check(head, how, label, value, name, lo, hi, masks, required, values)
	--: is(head, Writer); is(how, String); is(label, String); is(value, String); is(name, String); is(lo, Number)
	--: is(hi, Number); is(masks, List(Number)); is(required, Number); is(values, List(Number))
	local start = "(" .. quoted(label) .. ", " .. value
	if how == "float" then
		return "core.float" .. start .. ", " .. number(lo) .. ", " .. number(hi) .. ")"
	elseif how == "choice" then
		head:add("local " .. name .. "_values = " .. set_of(values))
		return "core.choice" .. start .. ", " .. name .. "_values)"
	elseif how == "flags" then
		head:add("local " .. name .. "_masks = " .. list_of(masks))
		head:add("local " .. name .. "_values = " .. set_of(values))
		return "core.flags" .. start .. ", " .. name .. "_masks, " .. number(required) .. ", " .. name .. "_values)"
	elseif how == "boolean" then
		return "core.boolean" .. start .. ")"
	end
	return "core.whole" .. start .. ", " .. number(lo) .. ", " .. number(hi) .. ")"
end

local function kind_of(name)
	--: is(name, String)
	return "library.kinds" .. member(name)
end

local function layout_of(name)
	--: is(name, String)
	return "library.layouts" .. member(name)
end

-- Structs ------------------------------------------------------------------------------------------------------------

local function write_field(head, body, layout, field)
	--: is(head, Writer); is(body, Writer); is(layout, Layout); is(field, Field)
	local at = "self.p[i]" .. access(field.path)
	local getter, setter = "get_" .. field.name, "set_" .. field.name
	local how = field.how
	if how == "null" then
		return
	end
	body:open("function class:" .. getter .. "(i" .. (how == "numbers" and ", j" or "") .. ")")
	body:add("core.index(self, i)")
	local read = field.wide and "core.exact" or "tonumber"
	if how == "boolean" then
		body:add("return " .. at .. " ~= 0 and " .. at .. " ~= false")
	elseif how == "numbers" then
		body:add("core.within(j, " .. field.count .. ")")
		body:add("return " .. read .. "(" .. at .. "[j])")
	elseif how == "bytes" or how == "text" then
		body:add("return core.bytes_at(self, i, " .. field.offset .. ", " .. field.count .. ", " .. tostring(how == "text") .. ")")
	elseif how == "owner" then
		body:add("local result = " .. at)
		body:add("if result == nil then return nil end")
		body:add("return core.object(" .. kind_of(field.kind) .. ", result, nil, false, core.none, core.none)")
	elseif how == "memory" or how == "handle" then
		body:add("return core.get_link(self, i, links" .. member(field.name) .. ")")
	else
		body:add("return " .. read .. "(" .. at .. ")")
	end
	body:close("end")
	if not field.can_set then
		return
	end
	body:open("function class:" .. setter .. "(i, value)")
	body:add("core.index(self, i)")
	body:add("core.writable(self)")
	if how == "memory" or how == "handle" then
		body:add("core.put_link(" .. quoted(setter) .. ", self, i, links" .. member(field.name) .. ", value, library)")
	elseif how == "bytes" or how == "text" then
		body:add("core.put_bytes(" .. quoted(setter) .. ", self, i, " .. field.offset .. ", " .. field.count .. ", value, "
			.. tostring(how == "text") .. ")")
	else
		body:add(number_check(head, how, setter, "value", field.name, field.lo, field.hi, field.masks, 0, field.values))
		body:add(at .. " = value")
	end
	body:close("end")
	if layout.has_addresses then
		body:add("")
	end
end

-- What a memory of these structs starts with, where zeros aren't allowed.
local function first_value(field)
	--: is(field, Field)
	if field.how == "choice" then
		for _, value in ipairs(field.values) do
			if value == 0 then
				return nil
			end
		end
		return field.values[1]
	elseif field.how == "number" and field.lo > 0 then
		return field.lo
	elseif field.how == "number" and field.hi < 0 then
		return field.hi
	end
	return nil
end

local function write_layout(layout)
	--: is(layout, Layout)
	local head, body = new_writer(), new_writer()
	head:add("-- " .. layout.name .. ", " .. layout.size .. " bytes")
	head:add("local core, library = ...")
	head:add("local class = {}")
	local offsets, links, link_names, first, checked, smallest = {}, {}, {}, {}, {}, 0
	--: is(offsets, List(String)); is(links, List(String)); is(link_names, List(String)); is(first, List(String))
	--: is(checked, List(String))
	for _, field in ipairs(layout.fields) do
		local how = field.how
		if not field.path:find(".", 1, true) then
			offsets[#offsets + 1] = key_for(field.path) .. " = " .. field.offset
		end
		if how ~= "text" then
			smallest = math.max(smallest, field.offset + 1)
		end
		local value = first_value(field)
		if value then
			first[#first + 1] = "p[i]" .. access(field.path) .. " = " .. number(value)
		end
		if how == "memory" or how == "handle" or how == "null" then
			links[#links + 1] = "links" .. member(field.name)
			link_names[#link_names + 1] = field.name
			head:open("local link_" .. field.name .. " = {")
			head:add("name = " .. quoted(field.name) .. ", how = " .. quoted(how) .. ", nullable = " .. tostring(field.nullable)
				.. ", memory = " .. quoted(field.memory) .. ", kind = " .. quoted(field.kind) .. ",")
			head:add("scale = " .. field.scale .. ", most = " .. number(field.hi) .. ", reads = " .. tostring(field.reads) .. ",")
			head:open("write = function(p, i, value, size)")
			local place = "p[i]" .. access(field.path)
			if how == "handle" then
				-- No descriptor is -1, while 0 is one.
				head:add(place .. " = value or -1")
			else
				head:add(place .. " = value")
			end
			if field.length_path ~= "" then
				head:add("p[i]" .. access(field.length_path) .. " = size")
			end
			head:close("end,")
			if field.length_path ~= "" then
				head:add("length = function(p, i) return tonumber(p[i]" .. access(field.length_path) .. ") end,")
			end
			head:close("}")
		elseif field.is_limited and how == "text" then
			checked[#checked + 1] = "core.ends(label .. " .. quoted("." .. field.path) .. ", memory, i, " .. field.offset .. ", "
				.. field.count .. ")"
		elseif field.is_limited then
			local line = number_check(head, how, "", "tonumber(p[i]" .. access(field.path) .. ")", "read_" .. field.name, field.lo,
				field.hi, field.masks, 0, field.values)
			-- The label isn't known before the call.
			checked[#checked + 1] = line:gsub('^([%w_.]+)%(""', function(name)
				return name .. "(label .. " .. quoted("." .. field.path)
			end)
		end
	end
	if #links > 0 then
		local names = {}
		--: is(names, List(String))
		for index, link in ipairs(link_names) do
			names[index] = key_for(link) .. " = link_" .. link
		end
		head:add("local links = { " .. table.concat(names, ", ") .. " }")
	end
	head:add("")
	for _, field in ipairs(layout.fields) do
		if layout.element ~= "records" then
			write_field(head, body, layout, field)
		end
	end
	body:open("return {")
	body:add("name = " .. quoted(layout.name) .. ", type = library.type(" .. quoted(layout.c_name) .. "), size = " .. layout.size
		.. ", smallest = " .. smallest .. ", class = class,")
	body:add("offsets = { " .. table.concat(offsets, ", ") .. " },")
	if layout.element == "records" then
		local constants, size_at = {}, 0
		--: is(constants, List(String))
		for index, constant in ipairs(layout.constants) do
			constants[index] = "{ at = " .. constant.offset / 4 .. ", value = " .. number(constant.value) .. " }"
		end
		for _, field in ipairs(layout.fields) do
			if field.path == layout.size_path then
				size_at = field.offset / 4
			end
		end
		body:add("records = { head = " .. layout.size .. ", size_at = " .. size_at .. ", constants = { "
			.. table.concat(constants, ", ") .. " }, kind = " .. quoted(layout.kind) .. ", ending = " .. quoted(layout.release)
			.. " },")
	else
		if #links > 0 then
			body:add("links = { " .. table.concat(links, ", ") .. " },")
		end
		if #first > 0 then
			body:open("start = function(p, count)")
			body:open("for i = 0, count - 1 do")
			for _, line in ipairs(first) do
				body:add(line)
			end
			body:close("end")
			body:close("end,")
		end
		if #checked > 0 then
			body:open("check = function(label, memory)")
			body:add("local p = memory.p")
			body:open("for i = 0, memory.length - 1 do")
			for _, line in ipairs(checked) do
				body:add(line)
			end
			body:close("end")
			body:close("end,")
		end
	end
	body:close("}")
	return head:finish() .. body:finish()
end

-- Callbacks ----------------------------------------------------------------------------------------------------------

-- The function that turns C's arguments into Lua's, calls `func_`, and turns its answer into C's.
local function write_callback(head, callback, label, name)
	--: is(head, Writer); is(callback, Callback); is(label, String); is(name, String)
	local names, given = {}, {}
	--: is(names, List(String)); is(given, List(String))
	local seen = { shown = true, func_ = true }
	--: is(seen, Map(String, Boolean))
	for index, param in ipairs(callback.params) do
		local own = param.label:match("([%a_][%w_]*)$") or ""
		names[index] = (seen[own] or not is_usable(own)) and "p" .. index or own
		seen[names[index] or ""] = true
	end
	for index, param in ipairs(callback.params) do
		local own, how = names[index] or "", param.how
		if how == "number" and param.wide then
			given[#given + 1] = "core.exact(" .. own .. ")"
		elseif how == "number" or how == "float" then
			given[#given + 1] = own
		elseif how == "boolean" then
			given[#given + 1] = "(" .. own .. " ~= 0 and " .. own .. " ~= false)"
		elseif how == "string" then
			given[#given + 1] = "core.string_at(" .. own .. ")"
		elseif how == "memory" then
			local size = param.sizes[1]
			local value = "core.copied(" .. layout_of(param.memory) .. ", " .. own .. ", "
				.. (size and "tonumber(" .. (names[size.of] or "") .. ")" or number(param.least)) .. ")"
			given[#given + 1] = "(" .. own .. " ~= nil and " .. value .. " or nil)"
		elseif how == "handle" then
			given[#given + 1] = "core.shown(shown, " .. kind_of(param.kind) .. ", " .. own .. ", " .. tostring(param.is_new) .. ")"
		end
	end
	local result = callback.result
	head:open("local function " .. name .. "(func_, shown" .. (#names > 0 and ", " or "") .. table.concat(names, ", ") .. ")")
	head:add((result and "local answer = " or "") .. "func_(" .. table.concat(given, ", ") .. ")")
	if result then
		-- Its lists aren't constants of the file, but callbacks aren't compiled anyway.
		head:add(number_check(head, result.how, label .. ", the answer", "answer", "answer", result.lo, result.hi, result.masks, 0,
			result.values))
		head:add(result.how == "boolean" and "return answer and 1 or 0" or "return answer")
	end
	head:close("end")
end

-- Functions ----------------------------------------------------------------------------------------------------------

-- How a failure is recognized, or nil.
local function test_of(failure)
	--: is(failure, Failure)
	if failure.how == "value" then
		-- LuaJIT makes a Boolean of a _Bool.
		return "result == " .. number(failure.value) .. (failure.value == 0 and " or result == false" or failure.value == 1
			and " or result == true" or "")
	elseif failure.how == "null" then
		return "result == nil"
	elseif failure.how == "object" then
		return "result == nil or result == library.empties" .. member(failure.name)
	end
	return nil
end

-- The value in Lua of a result. source: where it is in C. cells, cell_of: how to write the
-- cells of parameters, and of one
local function value_of(result, source, count, cells, cell_of)
	--: is(result, Result); is(source, String); is(count, String); is(cells, Function({ List(Number) }, { String }))
	--: is(cell_of, Function({ Number }, { String }))
	local how = result.how
	if how == "done" then
		return "true"
	elseif how == "number" then
		return (result.wide and "core.exact(" or "tonumber(") .. source .. ")"
	elseif how == "boolean" then
		return source .. " ~= 0 and " .. source .. " ~= false"
	elseif how == "string" then
		return "core.string_at(" .. source .. ")"
	elseif how == "handle" then
		return "core.object(" .. kind_of(result.kind) .. ", " .. source .. ", "
			.. (result.release ~= "" and "library.endings" .. member(result.release) or "nil") .. ", " .. tostring(result.is_new)
			.. ", " .. cells(result.owners) .. ", " .. cells(result.needs)
			.. (result.except > 0 and ", " .. cell_of(result.except) or "") .. ")"
	elseif result.size_field ~= "" then
		return "core.copied_whole(" .. layout_of(result.memory) .. ", " .. source .. ", " .. quoted(result.size_field) .. ")"
	elseif how == "copy" then
		return "core.copied(" .. layout_of(result.memory) .. ", " .. source .. ", " .. count .. ")"
	end
	return "core.window(" .. layout_of(result.memory) .. ", " .. source .. ", " .. count .. ", " .. cells(result.owners) .. ")"
end

local function write_call(call, library)
	--: is(call, Call); is(library, Library)
	local head, body = new_writer(), new_writer()
	body.depth = 1
	head:add("-- " .. call.name .. (call.name ~= call.symbol and ", which is C's " .. call.symbol or ""))
	head:add("local core, library = ...")
	head:add("local C = library.find(" .. quoted(call.c_name:sub(2)) .. ")")

	-- names: of each parameter; for those that Lua doesn't give, of the place that is made for C.
	local names, arguments, values, taken = {}, {}, {}, {}
	--: is(names, List(String)); is(arguments, List(String)); is(values, List(String)); is(taken, Map(String, Boolean))
	for index, param in ipairs(call.params) do
		local own = param.label
		if taken[own] or not is_usable(own) then
			own = "p" .. index
		end
		names[index], taken[own] = own, true
		if param.index > 0 then
			arguments[param.index] = own
		end
	end
	local function has_links(param)
		--: is(param, Param)
		local layout = param.how == "memory" and library.layouts[param.memory] or nil
		return layout and layout.has_addresses or false
	end
	-- How the cell of a parameter is written.
	local function cell_of(index)
		--: is(index, Number)
		local param, own = call.params[index], names[index] or ""
		local how = param and param.how or ""
		local text = own .. (how == "handle" and ".cell" or ".store")
		if how == "string" then
			text = "core.kept_text(" .. own .. ")"
		elseif how == "callback" then
			text = own .. "_cell"
		end
		return param and param.nullable and how ~= "callback" and "(" .. own .. " and " .. text .. ")" or text
	end
	local function cells(list)
		--: is(list, List(Number))
		local texts = {}
		--: is(texts, List(String))
		for index, one in ipairs(list) do
			texts[index] = cell_of(one)
		end
		return #texts > 0 and "core.list(" .. table.concat(texts, ", ") .. ")" or "core.none"
	end

	local makes = false
	for _, result in ipairs(call.results) do
		makes = makes or result.how == "handle" or result.how == "window"
	end
	for _, param in ipairs(call.params) do
		makes = makes or param.how == "callback" or has_links(param)
	end
	if makes then
		body:add("core.sweep()")
	end

	local given, after = {}, {}
	--: is(given, List(String)); is(after, List(String))
	local releasing
	--: is(releasing, Optional(Number))
	for index, param in ipairs(call.params) do
		local own, how = names[index] or "", param.how
		local label = call.name .. ", " .. param.label
		local optional = param.nullable and param.index > 0
		if optional then
			body:open("if " .. own .. " ~= nil then")
		end
		values[index] = own
		if how == "number" or how == "float" or how == "flags" or how == "choice" or how == "boolean" then
			body:add(number_check(head, how, label, own, own, param.lo, param.hi, param.masks, param.required, param.values))
			if how == "boolean" and param.type ~= "bool" then
				values[index] = own .. " and 1 or 0"
			end
		elseif how == "constant" then
			values[index] = number(param.lo)
		elseif how == "null" then
			values[index] = "nil"
		elseif how == "string" then
			body:add("core.text(" .. quoted(label) .. ", " .. own .. ")")
			given[#given + 1] = own
		elseif how == "memory" then
			body:add("core.memory(" .. quoted(label) .. ", " .. layout_of(param.memory) .. ", " .. own .. ", " .. param.least .. ")")
			if param.writes or has_links(param) then
				body:add("core.writable(" .. own .. ")")
			end
			values[index] = param.nullable and "(" .. own .. " and " .. own .. ".p)" or own .. ".p"
			given[#given + 1] = own
		elseif how == "exchange" then
			body:add(number_check(head, "number", label, own, own, param.lo, param.hi, {}, 0, {}))
		elseif how == "handle" then
			body:add("core.handle(" .. quoted(label) .. ", " .. kind_of(param.kind) .. ", " .. own .. ")")
			if param.leads then
				body:add("core.channel(" .. quoted(label) .. ", " .. own .. ")")
			end
			values[index] = param.nullable and "(" .. own .. " and " .. own .. ".cell.pointer)" or own .. ".cell.pointer"
			if param.keep == "release" then
				releasing = index
				values[index] = "cell.pointer"
				given[#given + 1] = "cell"
			else
				given[#given + 1] = own
			end
		end
		if param.keep == "param" or param.keep == "result" then
			body:add("core.keepable(" .. quoted(label) .. ", " .. cell_of(index) .. ", " .. tostring(param.refers) .. ")")
		end
		if optional then
			body:close("end")
		end
	end

	-- What several parameters have to do with each other.
	local memories, links = {}, false
	--: is(memories, List(String))
	for index, param in ipairs(call.params) do
		local own = names[index] or ""
		for other = 1, index - 1 do
			local before = call.params[other]
			local is_thing = param.how == "handle" or param.how == "memory"
			local was_thing = before and (before.how == "handle" or before.how == "memory")
			if before and is_thing and was_thing and (param.how == "handle" or before.how == "handle")
				and (param.writes or before.writes) then
				body:add("core.apart(" .. quoted(call.name .. ", " .. before.label .. " and " .. param.label) .. ", " .. cell_of(other)
					.. ", " .. cell_of(index) .. ", " .. tostring(before.writes) .. ", " .. tostring(param.writes) .. ")")
			end
		end
		if param.how == "memory" then
			local reads = {}
			--: is(reads, List(String))
			for at, path in ipairs(param.reads) do
				reads[at] = "[" .. quoted(path) .. "] = true"
			end
			links = links or has_links(param)
			if has_links(param) then
				head:add("local " .. own .. "_reads = { " .. table.concat(reads, ", ") .. " }")
			end
			memories[#memories + 1] = own .. " or false, " .. tostring(param.writes) .. ", " .. (has_links(param) and own .. "_reads"
				or "core.none")
		end
	end
	local is_written = links
	for _, param in ipairs(call.params) do
		is_written = is_written or param.how == "memory" and param.writes
	end
	for index, param in ipairs(call.params) do
		local layout = param.how == "memory" and library.layouts[param.memory] or nil
		if layout then
			local own = names[index] or ""
			local line = "core.connect(" .. quoted(call.name .. ", " .. param.label) .. ", " .. own .. ", "
				.. tostring(param.is_read) .. ", " .. (has_links(param) and own .. "_reads" or "core.none") .. ", library)"
			if has_links(param) then
				after[#after + 1] = own
			end
			if has_links(param) or param.is_read then
				body:add(param.nullable and "if " .. own .. " then " .. line .. " end" or line)
			end
		end
	end
	if is_written and (#memories > 1 or links) then
		body:add("core.separate(" .. quoted(call.name) .. ", { " .. table.concat(memories, ", ") .. " })")
	end

	-- Lengths, and places for C.
	for index, param in ipairs(call.params) do
		local own, how = names[index] or "", param.how
		local label = quoted(call.name .. ", " .. param.label)
		if how == "length" or how == "count" then
			local sizes = {}
			--: is(sizes, List(String))
			for at, size in ipairs(param.sizes) do
				local memory, nullable = names[size.of] or "", (call.params[size.of] or param).nullable
				sizes[at] = (nullable and "(" .. memory .. " and " .. memory .. ".length or 0)" or memory .. ".length")
					.. (size.scale ~= 1 and " * " .. size.scale or "")
			end
			body:add("local " .. own .. "_size = " .. (sizes[1] or "0"))
			for at = 2, #sizes do
				local other = sizes[at] or "0"
				body:add("if " .. other .. " ~= " .. own .. "_size then core.refuse(" .. label
					.. ', "the same length in both memories", ' .. other .. ") end")
			end
			body:add("core.whole(" .. label .. ", " .. own .. "_size, " .. number(param.lo) .. ", " .. number(param.hi) .. ")")
			values[index] = own .. "_size"
		end
		if how == "count" or how == "place" or how == "exchange" then
			head:add("local new_" .. own .. " = library.type(" .. quoted(param.type .. "[" .. math.max(param.least, 1) .. "]")
				.. ")")
			body:add("local " .. own .. "_place = new_" .. own .. "()")
			if how ~= "place" then
				body:add(own .. "_place[0] = " .. (how == "count" and own .. "_size" or own))
			end
			values[index] = own .. "_place"
		end
	end

	if releasing then
		local is_plain = #call.results == 0 and #call.params == 1
		body:add("local cell = core.ending(" .. quoted(call.name) .. ", " .. (names[releasing] or "") .. ", " .. quoted(call.symbol)
			.. ", " .. tostring(is_plain) .. ")")
		body:add("if not cell then return end")
	end

	-- What C keeps is kept before the call, so that no error in between can leave it out.
	for index, param in ipairs(call.params) do
		local own, callback = names[index] or "", param.callback
		local label = call.name .. ", " .. param.label
		if callback then
			write_callback(head, callback, label, "call_" .. own)
			body:add("local " .. own .. "_cell = core.callback(library, " .. quoted(label) .. ", " .. quoted(callback.type) .. ", "
				.. own .. ", call_" .. own .. ", " .. (callback.result and number(callback.answer) or "nil") .. ", " .. tostring(callback.is_through) .. ")")
			body:add("core.attach(" .. quoted(label) .. ", " .. cell_of(callback.keeper) .. ", " .. own .. "_cell)")
			values[index] = own .. "_cell.pointer"
		elseif param.keep == "param" then
			body:add((param.nullable and "if " .. own .. " then " or "") .. "core.attach(" .. quoted(label) .. ", "
				.. cell_of(param.keeper) .. ", " .. cell_of(index) .. ")" .. (param.nullable and " end" or ""))
		end
	end

	body:add("local call = C")
	local back = { "library.callback_count > 0" }
	--: is(back, List(String))
	for index, param in ipairs(call.params) do
		if has_links(param) then
			back[#back + 1] = "library.through_count > 0"
		elseif param.how == "handle" or param.how == "memory" then
			local own = names[index] or ""
			back[#back + 1] = index == releasing and "cell.leads_back" or (param.nullable and own .. " and " or "") .. own .. (param.how == "handle" and ".cell" or ".store")
				.. ".leads_back"
		end
	end
	body:add("if " .. table.concat(back, " or ") .. " then call = core.calling(library, C, core.list(" .. table.concat(given, ", ")
		.. ")) end")
	if call.sets_errno then
		body:add("core.errno[0] = 0")
	end
	local first = call.results[1]
	local test = test_of(call.failure)
	local returns = first ~= nil and first.from == 0 or test ~= nil
	body:add((returns and "local result = " or "") .. "call(" .. table.concat(values, ", ") .. ")")
	if call.sets_errno then
		body:add("local reason = core.last_errno()")
	end
	if releasing then
		body:add("core.drop(cell)")
	end
	for _, own in ipairs(after) do
		body:add("core.settle(" .. own .. ", " .. own .. "_reads, " .. (test and "not (" .. test .. ")" or "true") .. ")")
	end
	if test then
		local missing = {}
		--: is(missing, List(String))
		for _, result in ipairs(call.results) do
			for _ = 1, result.count do
				missing[#missing + 1] = result.how == "done" and "false" or "nil"
			end
		end
		if call.sets_errno then
			missing[#missing + 1] = "reason ~= 0 and reason or nil"
		end
		body:open("if " .. test .. " then")
		body:add("core.raise()")
		body:add("return " .. table.concat(missing, ", "))
		body:close("end")
	end
	-- C has lowered a count to what it wrote.
	for index, param in ipairs(call.params) do
		local own = names[index] or ""
		if param.how == "count" then
			body:open("if tonumber(" .. own .. "_place[0]) > " .. own .. "_size then")
			body:add('error("' .. call.name .. ": C says it wrote more than there was room for\", 2)")
			body:close("end")
		end
	end
	local out = {}
	--: is(out, List(String))
	for _, result in ipairs(call.results) do
		for at = 0, result.count - 1 do
			local own = "o" .. #out + 1
			local source = result.from > 0 and (names[result.from] or "") .. "_place[" .. at .. "]" or "result"
			local count = result.length > 0 and "tonumber(" .. (names[result.length] or "") .. "_place[0])" or number(result.times)
			local value = value_of(result, source, count, cells, cell_of)
			out[#out + 1] = own
			if result.nullable and result.how ~= "string" then
				body:add("local " .. own .. " = nil")
				body:add("if " .. source .. " ~= nil then " .. own .. " = " .. value .. " end")
			else
				body:add("local " .. own .. " = " .. value)
			end
		end
	end
	body:add("core.raise()")
	if #out > 0 then
		body:add("return " .. table.concat(out, ", "))
	end
	head:add("")
	head:add("return function(" .. table.concat(arguments, ", ") .. ")")
	return head:finish() .. body:finish() .. "end\n"
end

function wrappers.describe(library)
	--: is(library, Library)
	local layouts, calls = {}, {}
	--: is(layouts, Map(String, String)); is(calls, Map(String, String))
	for name, layout in pairs(library.layouts) do
		layouts[name] = write_layout(layout)
	end
	for name, call in pairs(library.calls) do
		calls[name] = write_call(call, library)
	end
	local description = { declarations = library.declarations, layouts = layouts, calls = calls, kinds = library.kinds,
		releases = library.releases, empties = library.empties }
	--: is(description, Description)
	return description
end

return wrappers
