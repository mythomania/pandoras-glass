-- Answers what nothing says about a library with what C libraries usually do: the last thing to ask, after its headers, its comments and what was looked
-- up. An answer can be wrong. So a function that is called because of one belongs in a process that may break (apart.libraries), and never in the
-- program's own: docs/c.md, "One principle", holds there without exception.
--
--   conventions(library) -> claims as text, for library.lua's `claims`. library: of library.lua, with the claims that are known
--
-- It only answers what derive.lua asks, so a claim that was looked up wins by being there. Each answer names its convention, and one that is wrong for a
-- library is put right by a claim in that library's own file, with overrules("convention", ...) where it would contradict.
local expressions = require("bind.expressions")
local claims = require("bind.claims")
local declarations = require("bind.declarations")
local derive = require("bind.derive")

--: local Type = expressions.Type
--: local Param = expressions.Param
--: local Claim = claims.Claim
--: local Header = declarations.Header
--: local Derived = derive.Derived
--: local Missing = derive.Missing
--: Library = { header = Header, claims = List(Claim), derive = Method({ List(String), Optional(String) }, { Derived }) }
--: Function_ = { name = String, params = List(Param), result = Type }

local resolve = expressions.resolve

-- What a function that ends an object is called, the most usual first: libraries that count references have both "free" and "unref" rarely.
local ENDINGS = { "free", "destroy", "unref", "delete", "release", "dispose", "close", "finish", "cleanup", "Free", "Destroy", "Unref", "Delete", "Release", "Close" }
-- Words in the name of a function that makes something new, and gives it away.
local MAKING = { "new", "create", "alloc", "init", "open", "dup", "copy", "clone", "parse", "load", "lookup", "from", "make", "start", "New", "Create", "Open", "Alloc" }
-- Those of one that goes on using what it was given.
local KEEPING = { "open", "init", "set", "attach", "load", "input", "source", "use", "bind", "add", "Set", "Open" }
local LENGTHS = { "size", "len", "length", "count", "n", "num", "cap", "max", "bytes", "nbytes", "Size", "Len", "Length", "Count" }

-- The name of a typedef on the way to what a pointer leads to: `cmsHPROFILE` is one for void *, and CURL in `CURL *` one for void.
local function named(type)
	--: is(type, Type)
	if type.kind == "name" and resolve(type).kind == "pointer" then
		local to = type.to
		return to and (to.kind == "name" and to.to and to.to.kind == "pointer" and named(to) or type.name) or nil
	end
	local to = type.to
	return type.kind == "pointer" and to and to.kind == "name" and to.name or nil
end
--: is_function(named, { Type }, { Optional(String) })

-- Whether one of the words is in the name: as a part between underscores, or as one that begins with a capital letter.
local function has_word(name, words)
	--: is(name, String); is(words, List(String))
	for part in name:gmatch("[^_]+") do
		for _, word in ipairs(words) do
			if part == word or part:find("^%l+" .. word .. "$") and word:find("^%u") or part:find(word .. "%f[%u%z]") and word:find("^%u") then return true end
		end
	end
	return false
end

local function pointee(type)
	--: is(type, Type)
	local to = resolve(type).to
	return resolve(type).kind == "pointer" and to and resolve(to) or nil
end

local function is_text(type)
	--: is(type, Type)
	local to = pointee(type)
	return to ~= nil and to.kind == "integer" and to.size == 1
end

-- What a parameter of a callback is: "void" for `void *`, "text" for `char *`, or "".
local function inner_kind(type, name)
	--: is(type, Type); is(name, String)
	local called = pointee(type)
	for index, param in ipairs(called and called.params or {}) do
		if (param.name or tostring(index)) == name then
			local to = pointee(param.type)
			return to and to.kind == "void" and "void" or is_text(param.type) and "text" or ""
		end
	end
	return ""
end

local function is_const(type)
	--: is(type, Type)
	local to = resolve(type).to
	return to ~= nil and (to.const or resolve(to).const)
end

-- What a type of objects is called: the struct, or for a `void *` with a name of its own, that name. nil for what is no object.
local function object_of(type)
	--: is(type, Type)
	local to = pointee(type)
	if to and to.kind == "record" and to.record and not to.record.is_enum then
		return to.record.tag:match("^%a+ ([%w_]+)$") or named(type)
	end
	return to and to.kind == "void" and named(type) or nil
end
--: is_function(object_of, { Type }, { Optional(String) })

return function(library)
	--: is(library, Library)
	local header = library.header
	local functions, names = {}, {}
	--: is(functions, Map(String, Function_)); is(names, List(String))
	for name, fn in pairs(header.functions) do
		local result = fn.type.to
		if result and not fn.is_inline then
			local own = { name = name, params = fn.type.params or {}, result = result }
			--: is(own, Function_)
			functions[name] = own
			names[#names + 1] = name
		end
	end
	table.sort(names)

	-- Which function ends an object of that type.
	local function releaser(type)
		--: is(type, Type)
		local object = object_of(type)
		if not object then return nil end
		for _, ending in ipairs(ENDINGS) do
			for _, name in ipairs(names) do
				local fn = functions[name]
				local only = fn and #fn.params == 1 and fn.params[1]
				if only and object_of(only.type) == object and name:sub(-#ending) == ending then return name end
			end
		end
		return nil
	end

	-- What ends a text that the library made: its own function for any memory, or free.
	local function text_releaser()
		for _, name in ipairs(names) do
			local fn = functions[name]
			local only = fn and #fn.params == 1 and fn.params[1]
			local to = only and pointee(only.type)
			if to and to.kind == "void" and only and not object_of(only.type) and name:find("[_%l][fF]ree$") then return name end
		end
		return functions["free"] and "free" or nil
	end

	local function first_object(fn, except)
		--: is(fn, Function_); is(except, Number)
		for index, param in ipairs(fn.params) do
			if index ~= except and object_of(param.type) then return index end
		end
		return nil
	end

	-- The parameter with the length of the one before it: the next one, or the one after that.
	local function length_of(fn, index)
		--: is(fn, Function_); is(index, Number)
		local next_ = fn.params[index + 1]
		if not next_ or resolve(next_.type).kind ~= "integer" then return nil end
		-- A size_t behind a pointer is one, whatever it's called.
		local name = next_.name
		return (not name or has_word(name, LENGTHS) or next_.type.name == "size_t" or name:find("len$") or name:find("size$") or name:find("^n")) and index + 1 or nil
	end

	-- What a place for an object, a result or an out parameter, holds.
	local function owner(fn, subject, type, index)
		--: is(fn, Function_); is(subject, String); is(type, Type); is(index, Number)
		local by = releaser(type)
		local from = first_object(fn, index)
		if by and (has_word(fn.name, MAKING) or not from) then return "is_released_by(" .. subject .. ", " .. by .. ")", "a function that makes something gives it away" end
		if from then return "points_into(" .. subject .. ", p" .. from .. ")", "what a function finds in an object belongs to that" end
		return "is_static(" .. subject .. ")", "what nobody can end stays"
	end

	-- The types that the library itself ends are objects, also if the header shows what is in them.
	local function handle(subject, type)
		--: is(subject, String); is(type, Type)
		local name = object_of(type)
		return name and releaser(type) and "is_handle(" .. subject .. ", " .. name .. ")" or nil
	end

	local function answer(fn, missing, subject, index, inner)
		--: is(fn, Function_); is(missing, Missing); is(subject, String); is(index, Number); is(inner, String)
		local question, param = missing.question, fn.params[index]
		if question:find("has to be started first", 1, true) then return "needs_no_start()", "a library is ready when it's loaded" end
		if question:find("can be used in any state", 1, true) then
			local name = missing.answers:match("takes_any_order%(([%w_]+)%)")
			return name and "takes_any_order(" .. name .. ")" or nil, "an object is ready once there is one"
		elseif question:find("which result means failure", 1, true) then
			local result = resolve(fn.result)
			if result.kind == "pointer" then return "is_failure(NULL)", "NULL is no object" end
			if result.kind == "integer" and not result.unsigned then return "is_failure_below(0)", "numbers below 0 are failures" end
			return "never_fails()", "a result that has no room for a failure is none"
		elseif question:find("that nobody else has the result", 1, true) then
			return "is_new(result)", "a function that makes something gives it away"
		elseif question:find("what the result points to", 1, true) then
			if is_text(fn.result) then return "is_string(result)", "char * is a text" end
			local own = handle("result", fn.result)
			if own then return own, "what a library ends is an object" end
			return pointee(fn.result) and object_of(fn.result) and "is_one(result)" or nil, "a struct * is one struct"
		elseif question:find("how long the result is valid", 1, true) or question:find("who ends", 1, true) and subject == "result" then
			return owner(fn, "result", fn.result, 0)
		elseif question:find("has to end", 1, true) or question:find("nothing says that it ends", 1, true) then
			return "releases(p1)", "a function called free ends its object"
		end
		if not param then return nil end
		local general = question:match("nothing says which values of `([%w_.]+)` are safe")
		if general and general:find(".", 1, true) and not general:find("^p%d+%.") then return "takes_any(" .. general .. ")", "a library looks at the numbers it's given" end
		general = question:match("nothing is known about the address `([%w_.]+)`")
		if general and general:find(".", 1, true) and not general:find("^p%d+%.") then return "may_be_null(" .. general .. ")", "an address in a struct can be left out" end
		if inner ~= "" then
			-- About a parameter of a callback.
			if question:find("how long", 1, true) then return "is_valid_during(" .. subject .. ", p" .. index .. ")", "what a callback gets is there until it returns" end
			if question:find("points to", 1, true) then
				local place = inner_kind(param.type, inner)
				if place == "void" then return "is_data_for(" .. subject .. ", p" .. index .. ")", "the void * of a callback is its data" end
				return place == "text" and "is_string(" .. subject .. ")" or nil, "char * is a text"
			end
			return nil
		end
		local to = pointee(param.type)
		if question:find("which numbers are safe", 1, true) then return "takes_any(" .. subject .. ")", "a library looks at the numbers it's given"
		elseif question:find("whether any content", 1, true) then return "takes_any(" .. subject .. ")", "a library looks at what it's given"
		elseif question:find("how long C calls", 1, true) then
			local object = first_object(fn, index)
			if object and has_word(fn.name, KEEPING) then return "is_called_until(" .. subject .. ", p" .. object .. ")", "a callback that is set stays with its object" end
			return "is_called_during(" .. subject .. ")", "a callback is only called by the function that gets it"
		elseif question:find("any answer of", 1, true) then return "takes_any_answer(" .. subject .. ")", "a library looks at an answer"
		elseif question:find("fails", 1, true) then return "is_answer_after_error(" .. subject .. ", -1)", "a callback says -1 for a failure"
		elseif question:find("who ends the text", 1, true) then
			local free = text_releaser()
			return free and "is_released_by(" .. subject .. ", " .. free .. ")" or nil, "a text that a function made is ended by the library's free, or else by C's"
		elseif question:find("who ends", 1, true) and to then
			return owner(fn, subject, to, index)
		elseif question:find("keeps or ends", 1, true) or question:find("whether C keeps", 1, true) then
			if object_of(param.type) and releaser(param.type) == fn.name then return "releases(" .. subject .. ")", "a function called free ends its object" end
			local made = object_of(fn.result) and releaser(fn.result) and has_word(fn.name, MAKING)
			if made and not is_text(param.type) then return "is_kept_by(" .. subject .. ", result)", "what is made of something may go on using it" end
			local object = first_object(fn, index)
			if object and object < index and not is_text(param.type) and not object_of(param.type) and is_const(param.type) and has_word(fn.name, KEEPING) then
				return "is_kept_by(" .. subject .. ", p" .. object .. ")", "what is set in something may stay in use"
			end
			return "keeps_nothing(" .. subject .. ")", "what a function is given is only used until it returns"
		elseif question:find("addresses in what", 1, true) then return "is_plain(" .. subject .. ")", "void * is data"
		elseif question:find("points to", 1, true) and to then
			local own = handle(subject, param.type)
			if own then return own, "what a library ends is an object" end
			if to.kind == "void" and not length_of(fn, index) then
				for other, one in ipairs(fn.params) do
					local called = pointee(one.type)
					if called and called.kind == "function" then return "is_data_for(" .. subject .. ", p" .. other .. ")", "void * beside a callback is its data" end
				end
			end
			-- A place for an object, or for a text that the function makes.
			local inside = to.kind == "pointer" and to.to and resolve(to.to) or nil
			if inside and inside.kind == "integer" and inside.size == 1 and not (to.to and to.to.const) and not inside.const then
				return "is_string_at(" .. subject .. ")", "char ** is a place for a text"
			end
			if inside and handle(subject, to) and not to.const then return handle(subject, to), "what a library ends is an object" end
			local length = length_of(fn, index)
			if length and not (is_text(param.type) and is_const(param.type) and not (fn.params[length] or param).type.name) then
				return (to.kind == "void" and "is_size_of(p" or "is_length_of(p") .. length .. ", " .. subject .. ")", "a length stands behind its memory"
			elseif is_text(param.type) and is_const(param.type) then return "is_string(" .. subject .. ")", "const char * is a text"
			elseif to.kind == "void" then return nil end
			return "is_one(" .. subject .. ")", "a pointer without a length leads to one value"
		elseif question:find("wants to find", 1, true) or question:find("whether C writes", 1, true) then
			return "only_writes(" .. subject .. ")", "a pointer that isn't const is for a result"
		elseif question:find("doesn't write to", 1, true) then return "only_reads(" .. subject .. ")", "a text isn't changed" end
		return nil
	end
	--: is_function(answer, { Function_, Missing, String, Number, String }, { Optional(String), Optional(String) })

	-- What a question is about: "p2", "p2.name" or "result", and of the second the number and what is behind it.
	local function subject_of(fn, label)
		--: is(fn, Function_); is(label, String)
		if label == "result" or label == "" then return label, 0, "" end
		local first, rest = label:match("^([^.]+)%.?(.*)$")
		-- What the header has no name for, and what the claims from here call it afterwards.
		local index = tonumber((first or ""):match("^parameter (%d+)$") or (first or ""):match("^p(%d+)$") or "")
		for number, param in ipairs(fn.params) do
			if not index and param.name == first then index = number end
		end
		if not index then return nil, 0, "" end
		return "p" .. index .. (rest ~= "" and "." .. (rest or "") or ""), index, rest or ""
	end

	local known = #library.claims
	local said = {}
	--: is(said, Set(String))
	local general, by_function = {}, {}
	--: is(general, List(String)); is(by_function, Map(String, List(String)))
	local open = names
	-- An answer can lead to further questions, never in circles: each can only be given once.
	for _ = 1, 12 do
		local fresh, asked, is_general_new = {}, {}, false
		--: is(fresh, List(String)); is(asked, Set(String))
		for _, missing in ipairs(library:derive(open).missing) do
			local fn = functions[missing.name]
			if fn then
				local subject, index, inner = subject_of(fn, missing.subject)
				local claim, why = nil, nil
				--: is(claim, Optional(String)); is(why, Optional(String))
				if subject and #missing.claims == 0 then claim, why = answer(fn, missing, subject, index, inner) end
				local is_general = claim and (claim:find("^needs_no_start") or claim:find("^takes_any_order") or claim:find("^[%w_]+%([^p][%w_]*%.") or claim:find("^[%w_]+%(p%D[%w_]*%.")) ~= nil
				local key = is_general and claim or fn.name .. " " .. (claim or "")
				if claim and not said[key] then
					said[key], asked[fn.name] = true, true
					local line = "--:   from(\"convention\", \"" .. (why or "") .. "\")\n--:   " .. claim
					if is_general then
						general[#general + 1] = line
						is_general_new = true
						fresh[#fresh + 1] = line
					else
						local own = by_function[fn.name] ?? {}
						own[#own + 1] = line
						by_function[fn.name] = own
						local list = {}
						for number in ipairs(fn.params) do list[number] = "p" .. number end
						fresh[#fresh + 1] = "--: function c." .. fn.name .. "(" .. table.concat(list, ", ") .. ")\n" .. line .. "\n--: end"
					end
				end
			end
		end
		if #fresh == 0 then break end
		local read, trouble = claims.read("conventions", table.concat(fresh, "\n"))
		if not read then error("a convention can't be read: " .. (trouble and trouble.message or ""), 0) end
		for _, claim in ipairs(read) do library.claims[#library.claims + 1] = claim end
		-- What is said of a type or the library can matter for all.
		if not is_general_new then
			local rest = {}
			for name in pairs(asked) do rest[#rest + 1] = name end
			table.sort(rest)
			open = rest
		end
	end
	while #library.claims > known do table.remove(library.claims) end

	local out = { "-- Guessed from what C libraries usually do. Only for a process that may break. Made by lua/bind/conventions.lua" }
	for _, line in ipairs(general) do out[#out + 1] = line end
	for _, name in ipairs(names) do
		local lines, fn = by_function[name], functions[name]
		if lines and fn then
			local list = {}
			for number in ipairs(fn.params) do list[number] = "p" .. number end
			out[#out + 1] = "--: function c." .. name .. "(" .. table.concat(list, ", ") .. ")\n" .. table.concat(lines, "\n") .. "\n--: end"
		end
	end
	return table.concat(out, "\n") .. "\n"
end
