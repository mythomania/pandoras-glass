-- Answers what nothing says about a library with what C libraries usually do: the last thing to ask, after its headers, its comments and what was looked
-- up. An answer can be wrong. So a function that is called because of one belongs in a process that may break (apart.libraries), and never in the
-- program's own: docs/c.md, "One principle", holds there without exception.
--
--   conventions(library, wanted) -> claims as text, for library.lua's `claims`. library: of library.lua, with the claims that are known. wanted: the functions that
--     they are for, or nil for all of the headers
--
-- It only answers what derive.lua asks, so a claim that was looked up wins by being there. Each answer names its convention, and one that is wrong for a
-- library is put right by a claim in that library's own file, with overrules("convention", ...) where it would contradict.
local expressions = require("bind.expressions")
local claims = require("bind.claims")
local declarations = require("bind.declarations")
local derive = require("bind.derive")

--: local Type = expressions.Type
--: local Param = expressions.Param
--: local Record = expressions.Record
--: local Claim = claims.Claim
--: local Header = declarations.Header
--: local Derived = derive.Derived
--: local Missing = derive.Missing
--: Library = { header = Header, claims = List(Claim), derive = Method({ List(String), Optional(String) }, { Derived }) }
--: Function_ = { name = String, params = List(Param), result = Type }

local resolve = expressions.resolve

-- What a function that ends an object is called, the most usual first: libraries that count references have both "free" and "unref" rarely.
local ENDINGS = { "free", "destroy", "unref", "delete", "release", "dispose", "close", "finish", "finalize", "deinit", "fini", "cleanup", "Free", "Destroy", "Unref", "Delete", "Release", "Close" }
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

-- Whether a function is called so: git_index_free, XML_ParserFree, xmlFreeDoc. Not sqlite3_db_release_memory.
local function ends_with(name, ending)
	--: is(name, String); is(ending, String)
	return name:sub(-#ending) == ending or ending:find("^%u") ~= nil and name:find("%l" .. ending .. "%u") ~= nil
end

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

local function is_number(type)
	--: is(type, Type)
	local to = pointee(type)
	return to ~= nil and (to.kind == "integer" or to.kind == "float" or to.kind == "boolean" or to.kind == "enum")
end

local function is_const(type)
	--: is(type, Type)
	local to = resolve(type).to
	return to ~= nil and (to.const or resolve(to).const)
end

-- Whether a type is all there, and has no address in it: then it can be copied.
local function is_plain(type)
	--: is(type, Type)
	local target = resolve(type)
	local record, to = target.record, target.to
	if target.kind == "record" and record then
		if not record.is_complete or #record.fields == 0 then return false end
		for _, field in ipairs(record.fields) do
			if not is_plain(field.type) then return false end
		end
		return true
	elseif target.kind == "array" and to then return is_plain(to) end
	return target.kind == "integer" or target.kind == "float" or target.kind == "boolean" or target.kind == "enum"
end
--: is_function(is_plain, { Type }, { Boolean })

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

-- `typedef void CURL;` and `typedef void *cmsHPROFILE;` name objects as much as `struct x;` does. derive.lua only knows objects that are structs, so
-- each becomes one that nothing is known of. C sees an address either way.
local function name_objects(header)
	--: is(header, Header)
	for name, type in pairs(header.typedefs) do
		local to = type.kind == "pointer" and type.to or type
		if to.kind == "void" and not header.records["struct " .. name] then
			local record = { tag = "struct " .. name, is_union = false, is_complete = false, fields = {}, size = 0, align = 1, pack = 0, is_packed = false,
				demanded = 0, at = 0, is_enum = false, constants = {} }
			--: is(record, Record)
			to.kind, to.record = "record", record
		end
	end
end

return function(library, wanted)
	--: is(library, Library); is(wanted, Optional(List(String)))
	local header = library.header
	name_objects(header)
	local functions, names, said = {}, {}, {}
	--: is(said, Set(String))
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

	-- The functions that take one object and nothing else, by its type.
	local alone = {}
	--: is(alone, Map(String, List(String)))
	for _, name in ipairs(names) do
		local fn = functions[name]
		local only = fn and #fn.params == 1 and fn.params[1]
		local object = only and object_of(only.type)
		if object then
			local list = alone[object] ?? {}
			list[#list + 1] = name
			alone[object] = list
		end
	end
	if wanted then names = wanted end

	-- Which function ends an object of that type. maker: what made it, or "": of several, the one is taken whose name begins most like that.
	local function releaser(type, maker)
		--: is(type, Type); is(maker, Optional(String))
		local object = object_of(type)
		if not object then return nil end
		for _, ending in ipairs(ENDINGS) do
			local best, most = nil, -1
			--: is(best, Optional(String))
			for _, name in ipairs(alone[object] ?? {}) do
				if ends_with(name, ending) then
					local same = 0
					while maker and same < #name and name:byte(same + 1) == maker:byte(same + 1) do same = same + 1 end
					if same > most then best, most = name, same end
				end
			end
			if best then return best end
		end
		return nil
	end
	--: is_function(releaser, { Type, Optional(String) }, { Optional(String) })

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

	-- Whether a function ends its only object: some libraries have several for one type, such as archive_read_free and archive_free. One called
	-- "close" doesn't, if there's one called "free".
	local function ends(fn)
		--: is(fn, Function_)
		local param = fn.params[1]
		local usual = param and #fn.params == 1 and object_of(param.type) and releaser(param.type)
		if not usual then return false end
		for _, ending in ipairs(ENDINGS) do
			if ends_with(usual, ending) then return ends_with(fn.name, ending) or fn.name:find(ending .. "_v%d+$") ~= nil end
		end
		return false
	end

	local function first_object(fn, except)
		--: is(fn, Function_); is(except, Number)
		for index, param in ipairs(fn.params) do
			local to = pointee(param.type)
			if index ~= except and object_of(param.type) and not (to and is_plain(to) and not releaser(param.type)) then return index end
		end
		return nil
	end

	-- The parameter with the length of the one before it: the next one, or the one after that.
	local function length_of(fn, index)
		--: is(fn, Function_); is(index, Number)
		local next_ = fn.params[index + 1]
		if not next_ or resolve(next_.type).kind ~= "integer" then return nil end
		local own, its = fn.params[index], next_.name ?? ""
		if own and is_text(own.type) and is_const(own.type) and ((own.name ?? ""):lower():find("name") or (own.name ?? ""):lower():find("path") or fn.name:lower():find("file")) or its:find("block") then return nil end
		if own and is_text(own.type) and is_const(own.type) then
			-- Most of these are texts, so it has to say that it is one.
			return (has_word(its, LENGTHS) or its:find("^n%u") or its:find("[Ll]en$") or its:find("[Ss]ize$")) and index + 1 or nil
		end
		-- A size_t behind a pointer is one, whatever it's called.
		local name = next_.name
		return (not name or has_word(name, LENGTHS) or next_.type.name == "size_t" or name:find("len$") or name:find("size$") or name:find("^n")) and index + 1 or nil
	end

	-- What a place for an object, a result or an out parameter, holds.
	local function owner(fn, subject, type, index)
		--: is(fn, Function_); is(subject, String); is(type, Type); is(index, Number)
		local by = releaser(type, fn.name)
		local from = first_object(fn, index)
		if by and (index > 0 or has_word(fn.name, MAKING) or not from) then return "is_released_by(" .. subject .. ", " .. by .. ")", "a function that makes something gives it away" end
		if from then return "points_into(" .. subject .. ", p" .. from .. ")", "what a function finds in an object belongs to that" end
		return "is_static(" .. subject .. ")", "what nobody can end stays"
	end

	-- The callback whose data a `void *` is: the one before it, or else the first.
	local function called_with(fn, index)
		--: is(fn, Function_); is(index, Number)
		local param = fn.params[index]
		local to = param and pointee(param.type)
		if not param or not to or to.kind ~= "void" or object_of(param.type) then return nil end
		local found = nil
		for other, one in ipairs(fn.params) do
			local called = pointee(one.type)
			if called and called.kind == "function" and (not found or other < index) then found = other end
		end
		return found
	end
	--: is_function(called_with, { Function_, Number }, { Optional(Number) })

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
			local name, target = object_of(fn.result), pointee(fn.result)
			if target and target.record and is_plain(target) and is_const(fn.result) and not releaser(fn.result) then return "is_one(result)", "a struct without addresses is a value" end
			return name and "is_handle(result, " .. name .. ")" or pointee(fn.result) and is_number(fn.result) and "is_one(result)" or nil,
				"a pointer to a struct that a library gives is an object"
		elseif question:find("how long the result is valid", 1, true) or question:find("who ends", 1, true) and subject == "result" then
			return owner(fn, "result", fn.result, 0)
		elseif question:find("has to end", 1, true) or question:find("nothing says that it ends", 1, true) then
			return "releases(p1)", "a function called free ends its object"
		end
		if subject == "result" and question:find("which numbers are safe", 1, true) then return "takes_any(result)", "a number that a library gives is any" end
		if not param then return nil end
		local general = question:match("nothing says which values of `([%w_.]+)` are safe")
		if general and general:find(".", 1, true) and not general:find("^p%d+%.") then return "takes_any(" .. general .. ")", "a library looks at the numbers it's given" end
		general = question:match("nothing is known about the address `([%w_.]+)`")
		if general and general:find(".", 1, true) and not general:find("^p%d+%.") then return "may_be_null(" .. general .. ")", "an address in a struct can be left out" end
		if inner ~= "" then
			-- About a parameter of a callback.
			if question:find("how long", 1, true) and inner_kind(param.type, inner) == "void" then return "is_data_for(" .. subject .. ", p" .. index .. ")", "the void * of a callback is its data" end
			if question:find("how long", 1, true) then return "is_valid_during(" .. subject .. ", p" .. index .. ")", "what a callback gets is there until it returns" end
			if question:find("points to", 1, true) then
				local place = inner_kind(param.type, inner)
				if place == "void" then return "is_data_for(" .. subject .. ", p" .. index .. ")", "the void * of a callback is its data" end
				return place == "text" and "is_string(" .. subject .. ")" or nil, "char * is a text"
			end
			return nil
		end
		local to = pointee(param.type)
		local called = called_with(fn, index)
		if called then return "is_data_for(" .. subject .. ", p" .. called .. ")", "void * beside a callback is its data" end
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
			local place = pointee(param.type)
			local text = place and place.to
			if text and (text.const or resolve(text).const) then return "is_static(" .. subject .. ")", "a const text stays the library's" end
			return free and "is_released_by(" .. subject .. ", " .. free .. ")" or nil, "a text that a function made is ended by the library's free, or else by C's"
		elseif question:find("who ends", 1, true) and to then
			return owner(fn, subject, to, index)
		elseif question:find("keeps or ends", 1, true) or question:find("whether C keeps", 1, true) then
			if ends(fn) then return "releases(" .. subject .. ")", "a function called free ends its object" end
			local made = object_of(fn.result) and releaser(fn.result) and has_word(fn.name, MAKING)
			-- A struct that shows what is in it, with addresses, is most often a list of settings, which is read at once.
			local is_settings = to and to.record and to.record.is_complete and not is_plain(to) and not releaser(param.type)
			-- `int *error` is a place for a number, and what is made has no use for it later.
			local is_place = is_number(param.type) and not is_const(param.type)
			if made and not is_text(param.type) and not is_settings and not is_place then return "is_kept_by(" .. subject .. ", result)", "what is made of something may go on using it" end
			local object = first_object(fn, index)
			if object and object < index and not is_text(param.type) and not object_of(param.type) and is_const(param.type) and has_word(fn.name, KEEPING) then
				return "is_kept_by(" .. subject .. ", p" .. object .. ")", "what is set in something may stay in use"
			end
			return "keeps_nothing(" .. subject .. ")", "what a function is given is only used until it returns"
		elseif question:find("addresses in what", 1, true) then return "is_plain(" .. subject .. ")", "void * is data"
		elseif question:find("points to", 1, true) and to then
			local own = handle(subject, param.type)
			if own then return own, "what a library ends is an object" end
			-- A place for an object, or for a text that the function makes; but behind a number of them it's a list of objects, which isn't built.
			local before = fn.params[index - 1]
			if to.kind == "pointer" and before and resolve(before.type).kind == "integer" and has_word(before.name ?? "", { "count", "n", "num", "len" }) then return nil end
			local inside = to.kind == "pointer" and to.to and resolve(to.to) or nil
			if inside and inside.kind == "integer" and inside.size == 1 and not (resolve(param.type).to ?? to).const then
				return "is_string_at(" .. subject .. ")", "char ** is a place for a text"
			end
			if inside and object_of(to) and not to.const then
				local own = "is_handle(" .. subject .. ", " .. (object_of(to) or "") .. ")"
				return said[fn.name .. " " .. own] and "is_one(" .. subject .. ")" or own, "a place for a pointer to a struct gets an object"
			end
			local length = length_of(fn, index)
			if length then
				return (to.kind == "void" and "is_size_of(p" or "is_length_of(p") .. length .. ", " .. subject .. ")", "a length stands behind its memory"
			elseif is_text(param.type) and is_const(param.type) then return "is_string(" .. subject .. ")", "const char * is a text"
			elseif to.kind == "void" then return nil end
			return "is_one(" .. subject .. ")", "a pointer without a length leads to one value"
		elseif missing.answers:find("^only_writes") or question:find("wants to find", 1, true) or question:find("whether C writes", 1, true) then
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
	local general, by_function = {}, {}
	--: is(general, List(String)); is(by_function, Map(String, List(String)))
	-- One function's claims as text.
	local function block(name, lines)
		--: is(name, String); is(lines, List(String))
		local list, fn = {}, functions[name]
		for number in ipairs(fn and fn.params or {}) do list[number] = "p" .. number end
		return "--: function c." .. name .. "(" .. table.concat(list, ", ") .. ")\n" .. table.concat(lines, "\n") .. "\n--: end"
	end
	local function learn(texts)
		--: is(texts, List(String))
		local read, trouble = claims.read("conventions", table.concat(texts, "\n"))
		if not read then error("a convention can't be read: " .. (trouble and trouble.message or ""), 0) end
		for _, claim in ipairs(read) do library.claims[#library.claims + 1] = claim end
	end
	-- Nothing asks for this one, but most libraries have options that can be left out, and no header says which.
	local looked_up = {}
	--: is(looked_up, Set(String))
	-- The objects that some function gives a pointer to.
	local given = {}
	--: is(given, Set(String))
	for _, fn in pairs(functions) do
		local tag = object_of(fn.result)
		if tag then given[tag] = true end
		for _, param in ipairs(fn.params) do
			local to = pointee(param.type)
			tag = to and object_of(to)
			if tag then given[tag] = true end
		end
	end
	for _, claim in ipairs(library.claims) do
		if claim.name == "never_null" or claim.name == "may_be_null" then looked_up[claim.subject] = true end
	end
	for _, name in ipairs(names) do
		local fn = functions[name]
		for index, param in ipairs(fn and fn.params or {}) do
			local to = pointee(param.type)
			if fn and (index > 1 or object_of(fn.result)) and (index ~= first_object(fn, 0) or has_word(fn.name, MAKING) and releaser(fn.result) ~= nil) and to and (to.kind == "record" and object_of(param.type) or is_text(param.type) and is_const(param.type) and not length_of(fn, index))
				and not looked_up[name] then
				local own = by_function[name] ?? {}
				own[#own + 1] = "--:   from(\"convention\", \"what comes after the object can be left out\")\n--:   may_be_null(p" .. index .. ")"
				by_function[name] = own
			end
			-- main's arguments, which only programs have: `char ***argv`.
			local second = to and to.kind == "pointer" and to.to and resolve(to.to) or nil
			if fn and second and second.kind == "pointer" and second.to and resolve(second.to).size == 1 and not looked_up[name] then
				local own = by_function[name] ?? {}
				own[#own + 1] = "--:   from(\"convention\", \"a program's arguments can be left out\")\n--:   may_be_null(p" .. index .. ")\n--:   is_one_of(p" .. index .. ", NULL)"
				by_function[name] = own
			end
			-- git_index_write_tree(git_oid *out, git_index *index): a place for a value comes first, or is called so.
			if fn and to and to.kind == "record" and is_plain(to) and not is_const(param.type) and not releaser(param.type) and not looked_up[name]
				and (index == 1 and first_object(fn, 1) or has_word(param.name ?? "", { "out", "ret", "result" })) then
				local own = by_function[name] ?? {}
				own[#own + 1] = "--:   from(\"convention\", \"a value to fill in comes first\")\n--:   is_one(p" .. index .. ")\n--:   only_writes(p" .. index .. ")"
				by_function[name] = own
			end
		end
		-- git_diff_to_buf(git_buf *out, git_diff *diff): an object in a struct of the caller's, which only is one where nothing gives a pointer to one.
		local place = fn and fn.params[1]
		local target = place and pointee(place.type)
		local tag, by = place and object_of(place.type), place and releaser(place.type)
		if fn and place and target and target.record and target.record.is_complete and tag and by and not is_const(place.type) and not given[tag]
			and first_object(fn, 1) and not looked_up[name] then
			by_function[name] = { "--:   from(\"convention\", \"an object to fill in comes first\")\n--:   is_handle(p1, " .. tag .. ")\n--:   is_released_by(p1, " .. by .. ")\n--:   only_writes(p1)\n--:   is_new(p1)" }
		end
		local own = by_function[name]
		if own then learn({ block(name, own) }) end
	end
	local open = names
	-- An answer can lead to further questions, never in circles: each can only be given once.
	for _ = 1, 200 do
		local fresh, asked = {}, {}
		--: is(fresh, List(String)); is(asked, Set(String))
		for _, missing in ipairs(library:derive(open).missing) do
			local fn = functions[missing.name]
			if fn then
				asked[fn.name] = true
				local subject, index, inner = subject_of(fn, missing.subject)
				local claim, why = nil, nil
				--: is(claim, Optional(String)); is(why, Optional(String))
				if subject and #missing.claims == 0 then claim, why = answer(fn, missing, subject, index, inner) end
				local is_general = claim and (claim:find("^needs_no_start") or claim:find("^takes_any_order") or claim:find("^[%w_]+%([^p][%w_]*%.") or claim:find("^[%w_]+%(p%D[%w_]*%.")) ~= nil
				local key = is_general and claim or fn.name .. " " .. (claim or "")
				if claim and not said[key] then
					said[key] = true
					local line = "--:   from(\"convention\", \"" .. (why or "") .. "\")\n--:   " .. claim
					-- Nobody else has it, so it can keep things.
					local place = fn.params[index]
					local made = place and pointee(place.type) or subject == "result" and fn.result or nil
					if claim:find("^is_released_by") and made and object_of(made) and inner == "" then line = line .. "\n--:   is_new(" .. (subject or "") .. ")" end
					if is_general then
						general[#general + 1] = line
						fresh[#fresh + 1] = line
					else
						local own = by_function[fn.name] ?? {}
						own[#own + 1] = line
						by_function[fn.name] = own
						fresh[#fresh + 1] = block(fn.name, { line })
					end
				end
			end
		end
		if #fresh == 0 then break end
		learn(fresh)
		local rest = {}
		for name in pairs(asked) do rest[#rest + 1] = name end
		table.sort(rest)
		open = rest
	end
	-- What is in objects whose structs the header shows can be read.
	local function type_of(name)
		--: is(name, String)
		local tag, path = name:match("^([%w_]+)%.([%w_]+)$")
		local own = tag and (header:type(tag) or header:type("struct " .. tag))
		local record = own and resolve(own).record
		for _, field in ipairs(record and record.fields or {}) do
			if field.name == path then return field.type end
		end
		return nil
	end
	open = library:derive({}).fields()
	local listed = {}
	--: is(listed, Set(String))
	for _, name in ipairs(open) do listed[name] = true end
	for _, claim in ipairs(library.claims) do
		local tag = claim.name == "is_handle" and claim.arguments[2] and claim.arguments[2].text or ""
		local own = tag ~= "" and (header:type(tag) or header:type("struct " .. tag))
		local record = own and resolve(own).record
		for _, field in ipairs(record and record.fields or {}) do
			local name = tag .. "." .. (field.name ?? "")
			if field.name and not listed[name] and resolve(field.type).kind == "pointer" then
				listed[name] = true
				open[#open + 1] = name
			end
		end
	end
	table.sort(open)
	for _ = 1, 4 do
		local fresh, rest = {}, {}
		--: is(fresh, List(String))
		for _, missing in ipairs(library:derive(open).missing) do
			local name, claim = missing.name, nil
			--: is(claim, Optional(String))
			local type = type_of(name)
			rest[#rest + 1] = name
			if missing.question:find("can be used in any state", 1, true) then claim = missing.answers:match("takes_any_order%([%w_]+%)")
			elseif type and missing.question:find("points to", 1, true) then
				claim = is_text(type) and "is_string(" .. name .. ")" or pointee(type) and object_of(type) and "is_one(" .. name .. ")" or nil
			end
			if claim and not said[claim] then
				said[claim] = true
				local line = "--:   from(\"convention\", \"what an object shows can be read\")\n--:   " .. claim
				general[#general + 1] = line
				fresh[#fresh + 1] = line
			end
		end
		if #fresh == 0 then break end
		learn(fresh)
		open = rest
	end
	while #library.claims > known do table.remove(library.claims) end

	local out = { "-- Guessed from what C libraries usually do. Only for a process that may break. Made by lua/bind/conventions.lua" }
	for _, line in ipairs(general) do out[#out + 1] = line end
	for _, name in ipairs(names) do
		local lines = by_function[name]
		if lines then out[#out + 1] = block(name, lines) end
	end
	return table.concat(out, "\n") .. "\n"
end
