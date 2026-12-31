-- Calls a library as its C headers say, in a process of its own. lua/bind reads the headers, bind.conventions guesses what they leave out, and files of
-- claims put right what it guesses wrong. Since a guess can be wrong, nothing but library_process/child_start.lua may load this file. The interface is that of gir.lua.
--
-- settings.more: headers: as an #include names them; claims: files; defines: "NAME=VALUE"; where: parts of the paths of headers whose functions are wanted, or
-- none for all in the first directory. settings.path: the library's file, or one that lua/library_process/inline_functions.lua helped to make of it.
-- library.call's names: a function of C; "(constant)" with a name; "(functions)": all that can be called; "Struct.field", which reads or sets a field of an object.
-- What goes in: memory that C reads is a String, or Items of numbers. For memory that C writes: how many elements, or what is in it at first; it comes back after
-- the other results. A struct is Fields; a function a Hearer. What C is told of lengths comes from the memory, and isn't given.
local ffi_, collect = ...
local claims = require("bind.claims")
local conventions = require("bind.conventions")
local expressions = require("bind.expressions")
local make_core = require("bind.core")
local make_library = require("bind.library")
local values = require("library_process.protocol")
local wrappers = require("bind.wrappers")

local NONE = values.NONE
-- LuaJIT frees what was dropped when it likes, which could be never in a process that waits.
local DROPS = 32

return function(outside)
	local settings, library = outside.settings, {}
	local more = settings.more.fields
	local core = make_core({ ffi = ffi_, uncompiled = outside.uncompiled, compile = outside.compile, require = outside.require })
	local bound, file, names

	local function fail(kind, text) error({ kind = kind, text = text }, 0) end
	local function wrong(text) return fail("wrong", text) end
	local function items(list) return { discriminator = "items", items = list } end
	local function fields(map) return { discriminator = "fields", fields = map } end
	local function texts(value)
		local list = {}
		for index, one in ipairs(value and value.items or {}) do list[index] = one end
		return list
	end

	-- Objects of C, by number, and by their handle.
	local things, by_handle, last, dropped = {}, setmetatable({}, { __mode = "k" }), 0, 0
	local function wrap(handle, kind)
		local thing = by_handle[handle]
		if not thing or not things[thing.id] then
			last = last + 1
			thing = { id = last, handle = handle, type = kind, sent = 0 }
			things[last], by_handle[handle] = thing, thing
		end
		thing.sent = thing.sent + 1
		return { discriminator = "thing", id = thing.id, type = thing.type }
	end
	function library.drop(id, count)
		local thing = things[id]
		if not thing then return end
		thing.sent = thing.sent - (count or thing.sent)
		if thing.sent > 0 then return end
		things[id], dropped = nil, dropped + 1
		if dropped >= DROPS then
			dropped = 0
			thing = nil
			collect()
		end
	end

	-- What one function needs, once it was asked for: { call, plan, new, layouts }, or { why }.
	local known = {}
	local function function_of(name)
		local own = known[name]
		if not own then
			local derived = bound:derive({ name })
			local miss = derived.missing[1]
			local plan = derived.library.calls[name]
			if miss or not plan then
				own = { why = miss and (miss.subject ~= "" and miss.subject .. ": " or "") .. miss.question or "there's no such function" }
			else
				local loaded = core.load(wrappers.describe(derived.library), file, settings.name)
				own = { call = loaded.calls[name], plan = plan, new = loaded.new, layouts = derived.library.layouts }
				-- LuaJIT looks up a symbol when it's first used, and says it's missing then, in words of its own.
				for _, declared in ipairs(derived.library.declarations) do
					local symbol = declared:match('__asm__%("([^"]+)"%)')
					if symbol and not library.has(symbol) then own = { why = "the library has no " .. symbol, kind = "missing" } end
				end
			end
			known[name] = own
		end
		return own
	end

	local as_value, from_value

	-- A struct of C's in our memory <-> Fields. index: of the element.
	local function read_struct(memory, layout, index)
		local out = {}
		for _, field in ipairs(layout.fields) do
			local get = memory["get_" .. field.path:gsub("%.", "_")]
			if get then
				local ok, value = pcall(get, memory, index)
				if ok and value ~= nil then out[field.path] = as_value(value, field.kind) end
			end
		end
		return fields(out)
	end
	local function write_struct(memory, layout, index, value, own)
		if type(value) ~= "table" or value.discriminator ~= "fields" then wrong(layout.name .. ": Fields expected") end
		for name, one in pairs(value.fields) do
			local set, field = memory["set_" .. name:gsub("%.", "_")], nil
			for _, candidate in ipairs(layout.fields) do if candidate.path == name then field = candidate end end
			if not set or not field then wrong(layout.name .. " has no field " .. name .. " that can be set") end
			set(memory, index, from_value(one, field, own))
		end
	end

	function as_value(value, kind)
		local type_ = type(value)
		if value == nil then return NONE end
		if type_ == "number" or type_ == "string" or type_ == "boolean" then return value end
		if type_ ~= "table" then return tostring(value) end
		if value.kind and value.guard ~= nil or value.cell then return wrap(value, value.kind and value.kind.name or kind or "") end
		local layout = value.layout
		if layout then
			if layout.name == "Bytes" or layout.name == "View" or value.text then return value:text(0, value:size()) end
			local list = {}
			if value.get then
				for index = 1, value:size() do list[index] = value:get(index - 1) end
				return items(list)
			end
			local plan = library.layouts[layout.name]
			for index = 1, plan and value:size() or 0 do list[index] = read_struct(value, plan, index - 1) end
			return #list == 1 and list[1] or items(list)
		end
		local list = {}
		for index, one in ipairs(value) do list[index] = as_value(one) end
		return items(list)
	end

	-- plan: a Param or Field of call_plan.lua
	function from_value(value, plan, own)
		local how = plan.how
		if type(value) == "table" and value.discriminator == "none" then return nil end
		if how == "handle" or how == "owner" then
			local thing = type(value) == "table" and value.discriminator == "thing" and things[value.id]
			if not thing then wrong((plan.label or plan.path) .. ": an object of the library expected") end
			return thing.handle
		elseif how == "callback" then
			if type(value) ~= "table" or value.discriminator ~= "hearer" then wrong(plan.label .. ": a function expected") end
			local answers = plan.callback.result ~= nil
			return function(...)
				local given = {}
				for index = 1, select("#", ...) do given[index] = as_value((select(index, ...))) end
				local got = outside.ask(value.id, given, answers)
				if answers then
					local answer = got and got[1]
					if answer == nil or type(answer) == "table" then
						local result = plan.callback.result.how
						return result == "boolean" and false or result ~= "boolean" and 0 or nil
					end
					return answer
				end
			end
		elseif how == "memory" or how == "value" or how == "length" then
			local name = plan.memory
			local writes = how == "memory" and (plan.writes or false)
			if type(value) == "string" then
				if not writes then return core.view(value) end
				local memory = core.memory.Bytes(#value)
				memory:write_string(0, value)
				return memory, true
			end
			local new, layout = own.new[name] or core.memory[name], own.layouts[name]
			if not new then wrong(plan.label .. ": this can't be made here") end
			if type(value) == "number" and how == "memory" then return new(value), writes end
			local list = type(value) == "table" and value.discriminator == "items" and value.items or { value }
			local memory = new(math.max(#list, 1))
			for index, one in ipairs(list) do
				if layout then write_struct(memory, layout, index - 1, one, own) elseif type(one) == "number" then memory:set(index - 1, one) else wrong(plan.label .. ": numbers expected") end
			end
			return memory, writes
		elseif how == "strings" then
			return type(value) == "table" and texts(value) or wrong(plan.label .. ": a list of texts expected")
		elseif type(value) == "table" and value.discriminator == "whole" then
			return value.high_32_bits * 2 ^ 32 + value.low_32_bits
		end
		return value
	end

	-- Whether the library itself says why something failed: with a function that takes the object of the call, or the number that it returned, or that gives
	-- a struct with the last error's text.
	local tellers = {}
	local function reason_of(plan, given, code)
		local kinds = {}
		for index, param in ipairs(plan.params) do if param.how == "handle" then kinds[#kinds + 1] = { kind = param.kind, value = given[param.index] } end end
		local function try(name, value)
			local own = function_of(name)
			if own.why then return nil end
			local ok, text = pcall(own.call, value)
			return ok and type(text) == "string" and text ~= "" and text or nil
		end
		for _, teller in ipairs(tellers) do
			local text
			for _, one in ipairs(kinds) do
				if teller.kind == one.kind and one.value then text = try(teller.name, one.value) end
			end
			if teller.kind == "" and code then text = try(teller.name, code) end
			if teller.kind == "last" then
				local own, field = function_of(teller.name), function_of(teller.field)
				local error_ = not own.why and not field.why and own.call()
				text = error_ and field.call(error_)
			end
			if text then return text, teller.name end
		end
	end

	local function find_tellers()
		for _, name in ipairs(names) do
			local low = name:lower()
			if low:find("err") and low:find("last") then
				local fn = bound.header.functions[name]
				local result = expressions.resolve(fn.type.to)
				local record = #(fn.type.params or {}) == 0 and result.to and expressions.resolve(result.to).record
				for _, one in ipairs(record and record.fields or {}) do
					if one.name == "message" or one.name == "msg" or one.name == "text" then tellers[#tellers + 1] = { name = name, kind = "last", field = (fn.type.to.to.name or record.tag:match("%S+$") or "") .. "." .. one.name } end
				end
			elseif (low:find("err") and (low:find("str") or low:find("msg") or low:find("message") or low:find("text"))) and not low:find("16") then
				local fn = bound.header.functions[name]
				local params = fn.type.params or {}
				local result = expressions.resolve(fn.type.to)
				local to = result.to and expressions.resolve(result.to)
				if #params == 1 and result.kind == "pointer" and to.size == 1 then
					local own = expressions.resolve(params[1].type)
					local plan = own.kind ~= "pointer" and { kind = "" } or nil
					if not plan then
						local derived = bound:derive({ name }).library.calls[name]
						plan = derived and derived.params[1] and { kind = derived.params[1].kind }
					end
					if plan then tellers[#tellers + 1] = { name = name, kind = plan.kind } end
				end
			end
		end
	end

	local WORDS = {
		["(constant)"] = function(given)
			local name = given[1]
			if type(name) ~= "string" then wrong("(constant) takes a name") end
			local derived = bound:derive({ name })
			local value = derived.constants[name] or derived.strings[name]
			if not value then fail("impossible", "there's no constant " .. name) end
			return { value }
		end,
		["(functions)"] = function()
			local out = {}
			for _, name in ipairs(names) do
				if not function_of(name).why then out[#out + 1] = name end
			end
			return { items(out) }
		end,
	}

	-- The parameters that the wrapper has, as it takes them.
	local function in_order(plan)
		local list = {}
		for _, param in ipairs(plan.params) do if param.index > 0 then list[#list + 1] = param end end
		table.sort(list, function(one, two) return one.index < two.index end)
		return list
	end
	-- Whether C only fills this in, so that nobody has to give it.
	local function is_filled(param, own)
		return param.how == "memory" and param.writes and not param.is_read and param.least <= 1 and own.layouts[param.memory] ~= nil
	end

	-- Whether a struct is only numbers. Left out, one that C can write to is most likely a place for a result.
	local function is_place(param, own)
		local layout = param.how == "memory" and param.writes and param.least <= 1 and own.layouts[param.memory]
		return layout and not layout.links and not layout.has_addresses or false
	end

	function library.call(_, name, given, done)
		local word = WORDS[name]
		if word then return done(word(given)) end
		local own = function_of(name)
		if own.why then
			fail(own.kind or (bound.header.functions[name] or name:find(".", 1, true)) and "impossible" or "wrong", name .. ": " .. own.why)
		end
		library.layouts = own.layouts
		local arguments, count, back, taken = {}, 0, {}, 0
		for _, plan in ipairs(in_order(own.plan)) do
			local made, comes_back
			if is_filled(plan, own) then
				made, comes_back = own.new[plan.memory](1), true
			else
				taken = taken + 1
				local value = given[taken]
				if value == nil then value = NONE end
				if (value == NONE or type(value) == "table" and value.discriminator == "none") and is_place(plan, own) then
					made, comes_back = own.new[plan.memory](1), true
				else
					made, comes_back = from_value(value, plan, own)
				end
			end
			arguments[plan.index], count = made, math.max(count, plan.index)
			if comes_back then back[#back + 1] = made end
		end
		if #given > taken then wrong(("%s takes %d values, not %d"):format(name, taken, #given)) end
		local results = { pcall(own.call, unpack(arguments, 1, count)) }
		if not results[1] then
			local text = tostring(results[2])
			return done(nil, { kind = "wrong", text = (text:gsub("^%S*:%d+: ", "")) })
		end
		local wanted = #own.plan.results
		local failure = own.plan.failure.how
		local is_failure = failure ~= "never" and results[2] == nil and wanted > 0
		local code = results[wanted + 2]
		if is_failure or wanted == 0 and failure ~= "never" and results[2] == nil and code then
			local text, by = reason_of(own.plan, arguments, type(code) == "number" and code or nil)
			return done(nil, { kind = "failed", text = text or name .. " failed" .. (code and " with " .. tostring(code) or ", and doesn't say why"), code = type(code) == "number" and code or 0, domain = by or name })
		end
		local out = {}
		for index = 1, wanted do out[index] = as_value(results[index + 1], own.plan.results[index].kind) end
		for _, memory in ipairs(back) do out[#out + 1] = as_value(memory) end
		done(out)
	end

	function library.describe(name)
		if name == settings.name or name == "" then
			local out = {}
			for _, one in ipairs(names) do out[one] = "function" end
			return fields(out)
		end
		local fn = bound.header.functions[name]
		if not fn then wrong("there's no " .. name) end
		local derived = bound:derive({ name })
		local plan, miss = derived.library.calls[name], derived.missing[1]
		local takes, gives, guessed = {}, {}, {}
		for _, param in ipairs(plan and in_order(plan) or {}) do
			if not is_filled(param, derived.library) then takes[#takes + 1] = fields({ name = param.label, type = param.kind ~= "" and param.kind or param.memory ~= "" and param.memory or param.how, may_be_nil = param.nullable, is_written = param.how == "memory" and param.writes }) end
		end
		for index, result in ipairs(plan and plan.results or {}) do gives[index] = fields({ type = result.kind ~= "" and result.kind or result.memory ~= "" and result.memory or result.how, may_be_nil = result.nullable }) end
		for _, param in ipairs(plan and in_order(plan) or {}) do
			if param.how == "memory" and param.writes then gives[#gives + 1] = fields({ name = param.label, type = param.memory, may_be_nil = false }) end
		end
		for _, line in ipairs(library.guessed[name] or {}) do guessed[#guessed + 1] = line end
		return fields({ takes = items(takes), gives = items(gives), guessed = items(guessed), can_fail = plan and plan.failure.how ~= "never" or false,
			why_not = miss and miss.question or "" })
	end

	-- For counting, as in gir.lua.
	function library.each(_, visit)
		for _, name in ipairs(names) do visit({ name = name }, function_of(name).why, function_of(name).plan) end
	end

	ffi_.cdef([[ void *apart_dlopen(const char *, int) __asm__("dlopen"); void *apart_dlsym(void *, const char *) __asm__("dlsym"); char *apart_dlerror(void) __asm__("dlerror"); ]])

	function library.load(_, _, path)
		local c = outside.root .. "/data/c/"
		local entry = { name = settings.name, version = settings.name .. " " .. settings.version, headers = {}, directories = {}, defines = {}, claims = texts(more.claims), root = "", kept = "", builds = {} }
		for _, header in ipairs(texts(more.headers)) do entry.headers[#entry.headers + 1] = header end
		-- Where free is: texts that a library makes are mostly ended by it.
		entry.headers[#entry.headers + 1] = "stdlib.h"
		for _, directory in ipairs(outside.directories) do entry.directories[#entry.directories + 1] = directory:gsub("/?$", "/") end
		for _, directory in ipairs({ "LIBC/", "linux/ARCH/", "linux/" }) do entry.directories[#entry.directories + 1] = c .. directory end
		for _, define in ipairs(texts(more.defines)) do
			local key, value = define:match("^([^=]+)=?(.*)$")
			entry.defines[key] = value
		end
		local trouble
		bound, trouble = make_library(entry, outside.read, "linux-" .. settings.architecture)
		if not bound then fail("missing", trouble.file .. ": " .. trouble.message) end
		-- LuaJIT loads it once more, and gets the same one.
		local C = ffi_.C
		local handle = C.apart_dlopen(path, 0x102)
		if handle == nil then
			local why = C.apart_dlerror()
			fail("missing", why ~= nil and ffi_.string(why) or path .. " can't be loaded")
		end
		function library.has(symbol) return C.apart_dlsym(handle, symbol) ~= nil end

		-- What's not in the C library's own headers or in those of other libraries.
		names = {}
		local own_place = texts(more.where)
		if #own_place == 0 then own_place[1] = entry.directories[1] end
		for name, fn in pairs(bound.header.functions) do
			local at = bound.header:place(fn.from, fn.to)
			local is_own = false
			for _, where in ipairs(own_place) do is_own = is_own or at ~= nil and at.file:find(where, 1, true) ~= nil end
			-- Made by lua/library_process/inline_functions.lua.
			if fn.is_inline and is_own and library.has("inline_" .. name) then fn.is_inline, fn.symbol = false, "inline_" .. name end
			if not fn.is_inline and is_own then names[#names + 1] = name end
		end
		table.sort(names)
		local text = conventions(bound, names)
		for _, claim in ipairs(assert(claims.read("conventions", text))) do bound.claims[#bound.claims + 1] = claim end
		library.guessed = {}
		for name, body in text:gmatch("%-%-: function c%.([%w_]+)[^\n]*\n(.-)\n%-%-: end") do
			local list = {}
			for because, claim in body:gmatch('from%("convention", "([^"]*)"%)\n%-%-:   ([^\n]+)') do list[#list + 1] = claim .. ": " .. because end
			library.guessed[name] = list
		end

		file = { digest = "", bytes = function() return "" end, close = function() end, load = function() return ffi_.load(path) end }
		outside.lock()
		find_tellers()
		return true
	end

	local poll = ffi_.new("ApartWait[1]")
	function library.step(fd, ms)
		poll[0].fd, poll[0].events, poll[0].revents = fd, 1, 0
		return ffi_.C.apart_wait(poll, 1, ms) > 0
	end

	return library
end
