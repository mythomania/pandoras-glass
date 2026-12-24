-- Decides from C's declarations and from claims how each function is called: what core.lua does, as a plan (plan.lua), and
-- the type that checked Lua sees. What no claim says is a missing fact, and then the function can't be called. The rules
-- are in docs/c.md, sections 1 to 3.
--
-- derive(input) -> a Derived. input:
--   header: from declarations.lua. claims: of all sources, as claims.lua reads them
--   version: of the library, as claims name it, such as "harfbuzz 15.2.0". What was only seen in code holds for that alone
--   names: what is wanted: functions ("open", or "open.O_CREAT" for a case), constants, "struct x" or a typedef of a
--     struct, for its constructor, and "Bytes" and its siblings
-- derived.missing: what stands in the way of each function that can't be called
-- derived.texts, signatures: types in the notation of docs/types.md
local claims = require("bind.claims")
local declarations = require("bind.declarations")
local expressions = require("bind.expressions")
local make = require("bind.plan")

--: local Header = declarations.Header
--: local Type = expressions.Type
--: local Param_ = expressions.Param
--: local Record = expressions.Record
--: local Claim = claims.Claim
--: local Argument = claims.Argument
--: local Param = make.Param
--: local Result = make.Result
--: local Field = make.Field
--: local Failure = make.Failure
--: local Callback = make.Callback
--: local Call = make.Call
--: local Layout = make.Layout
--: local Kind = make.Kind
--: local Library = make.Library
--: Fact = { word = String, subject = String, rest = List(Argument), claim = Claim }
--   subject: "p1" for the first parameter in C, "p1.x" for the parameter x of a callback, "result", or "". In rest, the
--     names are likewise
--: Missing = { name = String, question = String, answers = String, subject = String, from = Number, to = Number,
--:     claims = List(Claim) }
--   question: what nothing says. answers: claims that would. from, to: tokens of the header, or 0
--   claims: those that contradict each other, or are about another function
--: Derived = { library = Library, missing = List(Missing), constants = Map(String, Number), strings = Map(String, String),
--:     texts = Map(String, String), signatures = Map(String, String) }
--   texts: the declaration of each type that is mentioned. signatures: the type of each function
--: Question = { of = String, about = Number }
--: Pair = { first = String, second = String }
--: Input = { header = Header, claims = List(Claim), version = String, names = List(String) }

local resolve = expressions.resolve

local EXACT = 2 ^ 53 - 1

-- The question that a claim answers, and which of its arguments it is about. Claims for the same question exclude each
-- other, unless they are equal.
local QUESTIONS = {}
--: is(QUESTIONS, Map(String, Question))
for word, question, about in ([[
	is_string:what:1 is_length_of:what:2 is_size_of:what:2 has_length:what:1 is_one:what:1 is_length_at:what:2
	is_data_for:what:1 has_size_at:what:1 is_handle:handle:1 points_to:target:1 is_plain:target:1 is_same:same:1
	keeps_nothing:keeps:1 is_kept_by:keeps:1 is_kept_forever:keeps:1 releases:keeps:1 releases_on_success:keeps:1
	only_reads:direction:1 only_writes:direction:1 reads_and_writes:direction:1 may_be_null:null:1
	never_null:null:1 is_between:number:1 takes_any:number:1 is_one_of:values:1 is_flags:flags:1
	is_boolean:boolean:1 is_case:case:1 has_type:type:1 is_released_by:release:1 points_into:into:1
	is_valid_until:until:1 is_valid_during:during:1 is_static:static:1 is_failure:failure:0 never_fails:failure:0
	is_failure_below:failure:0 is_failure_if:failure:0 has_reason:reason:0 is_ready_after:ready:1 is_written_on_failure:both:1
	is_zero_on_success:zero:1 sets_errno:errno:0 may_change:change:1 may_be_used_during:use:1 writes_to:leads:1
	never_writes_to:leads:1 is_new:new:1 is_called_during:called:1 is_called_until:called:1
	is_called_on_other_threads:called:1 is_answer_after_error:answer:1 takes_any_answer:answers:1
	is_always_same:always:1 needs_no_more:more:0 is_followed_by:followed:1
	]]):gmatch("([%w_]+):(%w+):(%d)") do
	QUESTIONS[word] = { of = question or "", about = tonumber(about or "") or 0 }
end

-- Functions that don't return once, in the thread that called them, or that make something run at any time. No header
-- shows that. docs/c.md, "What a C type doesn't ask"
local UNUSUAL = {}
for name in ([[vfork setjmp _setjmp sigsetjmp __sigsetjmp longjmp _longjmp siglongjmp clone pthread_exit signal sigaction
	bsd_signal sigset getcontext setcontext makecontext swapcontext timer_create thrd_exit]]):gmatch("%S+") do
	UNUSUAL[name] = true
end

local ELEMENTS = { int8_t = "Bytes", uint8_t = "Bytes", int16_t = "Int16s", uint16_t = "UInt16s", int32_t = "Int32s",
	uint32_t = "UInt32s", int64_t = "Int64s", uint64_t = "UInt64s", float = "Floats", double = "Doubles" }
local PLAIN = {}
for _, name in pairs(ELEMENTS) do
	PLAIN[name] = true
end

local Deriver = {}
Deriver.__index = Deriver

-- Claims -------------------------------------------------------------------------------------------------------------

-- Whether a claim holds for the version that is used.
local function holds(claim, version)
	--: is(claim, Claim); is(version, String)
	local is_code_only = true
	for _, evidence in ipairs(claim.evidence) do
		if evidence.how == "from" or evidence.how == "documented" or evidence.how == "concluded_for_every_kernel" then
			return true
		elseif evidence.how == "seen_in_code" and evidence.source .. " " .. evidence.version == version then
			return true
		elseif evidence.how ~= "seen_in_code" then
			is_code_only = false
		end
	end
	return not is_code_only and false
end

local function copy_argument(argument, text)
	--: is(argument, Argument); is(text, String)
	return { kind = argument.kind, text = text, number = argument.number }
end

-- A name that a claim uses, with the parameter's place instead of its name.
local function placed(text, params)
	--: is(text, String); is(params, List(String))
	local first, rest = text:match("^([^.]+)(.*)$")
	for index, name in ipairs(params) do
		if name == first then
			return "p" .. index .. (rest or "")
		end
	end
	return text
end

-- The claims of a function as Facts. Those about a function with another number of parameters are left out.
function Deriver:facts_of(name, count, is_open)
	--: is(name, String); is(count, Number); is(is_open, Boolean)
	local facts, others = {}, {}
	--: is(facts, List(Fact)); is(others, List(Claim))
	for _, claim in ipairs(self.by_subject[name] or {}) do
		if #claim.params ~= count and not (is_open and #claim.params > count) then
			others[#others + 1] = claim
		else
			local question = QUESTIONS[claim.name]
			if question then
				local rest, subject = {}, ""
				--: is(rest, List(Argument))
				for index, argument in ipairs(claim.arguments) do
					local text = argument.kind == "name" and placed(argument.text, claim.params) or argument.text
					if index == question.about then
						subject = text
					else
						rest[#rest + 1] = copy_argument(argument, text)
					end
				end
				facts[#facts + 1] = { word = claim.name, subject = subject, rest = rest, claim = claim }
			else
				self:miss(claim.subject, "nobody knows what the claim " .. claim.name .. " means", "", "", 0, 0, { claim })
			end
		end
	end
	return facts, others
end

function Deriver:miss(name, question, answers, subject, from, to, list)
	--: is(name, String); is(question, String); is(answers, String); is(subject, String); is(from, Number)
	--: is(to, Number); is(list, List(Claim))
	self.missing[#self.missing + 1] = { name = name, question = question, answers = answers, subject = subject, from = from,
		to = to, claims = list }
end

local function key_of(fact)
	--: is(fact, Fact)
	local texts = { fact.word }
	for _, argument in ipairs(fact.rest) do
		texts[#texts + 1] = argument.text
	end
	return table.concat(texts, " ")
end

local function overrules(fact, other)
	--: is(fact, Fact); is(other, Fact)
	for _, evidence in ipairs(fact.claim.evidence) do
		if evidence.how == "overrules" then
			for _, theirs in ipairs(other.claim.evidence) do
				if theirs.source == evidence.source then
					return true
				end
			end
		end
	end
	return false
end

-- What the claims say about a question, or nil. If they contradict each other, that is a missing fact.
function Deriver:answer(subject, question)
	--: is(subject, String); is(question, String)
	local found
	--: is(found, Optional(Fact))
	for _, facts in ipairs({ self.facts, self.base }) do
		for _, fact in ipairs(facts) do
			local about = QUESTIONS[fact.word]
			if about and about.of == question and fact.subject == subject then
				if not found or overrules(fact, found) or fact.word == "releases" and found.word == "keeps_nothing" then
					found = fact
				elseif found.word == "releases" and fact.word == "keeps_nothing" then
					-- LLVM says of closedir, too, that it keeps nothing.
					continue
				elseif key_of(fact) ~= key_of(found) and not overrules(found, fact) then
					self:lack("the claims contradict each other about `" .. self:show(subject) .. "`: "
						.. claims.show(found.claim) .. " and " .. claims.show(fact.claim), "", subject, { found.claim, fact.claim })
					return found
				end
			end
		end
		if found then
			return found
		end
	end
	return nil
end

-- A claim about a type: of a typedef, or of a field, such as "pollfd.events".
function Deriver:about_type(name, question)
	--: is(name, String); is(question, String)
	local found
	--: is(found, Optional(Fact))
	for _, claim in ipairs(self.by_type[name] or {}) do
		local about = QUESTIONS[claim.name]
		if about and about.of == question then
			local rest = {}
			--: is(rest, List(Argument))
			for index, argument in ipairs(claim.arguments) do
				if index ~= about.about then
					rest[#rest + 1] = argument
				end
			end
			local fact = { word = claim.name, subject = name, rest = rest, claim = claim }
			--: is(fact, Fact)
			if not found or overrules(fact, found) then
				found = fact
			elseif key_of(fact) ~= key_of(found) and not overrules(found, fact) then
				if question == "direction" then
					-- In some calls C reads it, in others it writes.
					found = { word = "reads_and_writes", subject = name, rest = {}, claim = claim }
				else
					self:lack("the claims contradict each other about `" .. name .. "`: " .. claims.show(found.claim) .. " and "
						.. claims.show(claim), "", "", { found.claim, claim })
				end
			end
		end
	end
	return found
end

-- What a subject is called in the header or in the claims.
function Deriver:show(subject)
	--: is(subject, String)
	local index, rest = subject:match("^p(%d+)(.*)$")
	local number = index and tonumber(index) or 0
	return number > 0 and (self.labels[number] or "") .. (rest or "") or subject
end

-- Notes a fact that is missing for the function that is derived now. `it` in `answers` stands for the subject.
function Deriver:lack(question, answers, subject, list)
	--: is(question, String); is(answers, String); is(subject, String); is(list, Optional(List(Claim)))
	local index = subject:match("^p(%d+)")
	local param = self.params[index and tonumber(index) or 0]
	local from, to = param and param.from or self.from, param and param.to or self.to
	local label = self:show(subject)
	self.is_whole = false
	self:miss(self.name, question, (answers:gsub("%f[%a]it%f[%A]", (label:gsub("%%", "%%%%")))), label, from, to, list or {})
end

function Deriver:unsupported(what, subject)
	--: is(what, String); is(subject, String)
	self:lack(what, "", subject, nil)
end

-- Types --------------------------------------------------------------------------------------------------------------

-- The first word about a question for a type or what it is a typedef of.
function Deriver:about_names(type, question)
	--: is(type, Type); is(question, String)
	local one = type
	while one.kind == "name" do
		local name, to = one.name, one.to
		local fact = name and self:about_type(name, question)
		if fact then
			return fact
		end
		if not to then
			break
		end
		one = to
	end
	return nil
end

-- The type in the C that LuaJIT gets. "" if there is none.
local function c_type(type)
	--: is(type, Type)
	type = resolve(type)
	if type.kind == "boolean" then
		return "bool"
	elseif type.kind == "integer" or type.kind == "enum" then
		return (type.unsigned and "uint" or "int") .. type.size * 8 .. "_t"
	elseif type.kind == "float" then
		return type.size == 4 and "float" or type.size == 8 and "double" or ""
	elseif type.kind == "pointer" then
		return "void *"
	elseif type.kind == "void" then
		return "void"
	end
	return ""
end

local function limits(type)
	--: is(type, Type)
	type = resolve(type)
	local bits = type.size * 8
	if bits >= 64 then
		return type.unsigned and 0 or -EXACT, EXACT
	elseif type.unsigned then
		return 0, 2 ^ bits - 1
	end
	return -2 ^ (bits - 1), 2 ^ (bits - 1) - 1
end

local function is_number(type)
	--: is(type, Type)
	local kind = resolve(type).kind
	return kind == "integer" or kind == "enum" or kind == "boolean" or kind == "float" and c_type(type) ~= ""
end

-- If a type stands for an object whose content the header doesn't show: what it's called. Otherwise nil.
local function handle_name(type)
	--: is(type, Type)
	local pointer = resolve(type)
	local to = pointer.to
	if pointer.kind ~= "pointer" or not to then
		return nil
	end
	local target = resolve(to)
	local record = target.record
	if target.kind ~= "record" or not record or record.is_complete then
		return nil
	end
	return type.kind == "name" and type.name or to.kind == "name" and to.name or record.tag:match("%S+$")
end

-- The value of a constant that a claim names.
function Deriver:value_of(argument, subject)
	--: is(argument, Argument); is(subject, String)
	if argument.kind == "number" then
		return argument.number
	end
	local value, why = self.header:constant(argument.text)
	local number = value and expressions.to_number(value)
	if not number then
		self:lack("the value of " .. argument.text .. " isn't known: " .. (why or "it has no exact Number"), "", subject, nil)
	end
	return number or 0
end

-- Writes into `plan` which numbers a claim allows. Returns whether one does. get(question) -> the Fact
function Deriver:allow(plan, type, subject, get)
	--: is(plan, Param); is(type, Type); is(subject, String); is(get, Function({ String }, { Optional(Fact) }))
	plan.lo, plan.hi = limits(type)
	local target = resolve(type)
	local range, values, flags = get("number"), get("values"), get("flags")
	if target.kind == "float" then
		local low, high = range and range.rest[1], range and range.rest[2]
		plan.how, plan.lo, plan.hi = "float", -math.huge, math.huge
		if low and high then
			plan.lo, plan.hi = self:value_of(low, subject), self:value_of(high, subject)
		end
		return range ~= nil
	elseif target.kind == "boolean" or self:about_names(type, "boolean") then
		plan.how = "boolean"
		return true
	end
	plan.how = "number"
	if range and range.word == "is_between" then
		local low, high = range.rest[1], range.rest[2]
		if low and high then
			plan.lo = math.max(plan.lo, self:value_of(low, subject))
			plan.hi = math.min(plan.hi, self:value_of(high, subject))
		end
	end
	for _, argument in ipairs(values and values.rest or {}) do
		plan.values[#plan.values + 1] = self:value_of(argument, subject)
		plan.how = "choice"
	end
	for _, argument in ipairs(flags and flags.rest or {}) do
		plan.masks[#plan.masks + 1] = self:value_of(argument, subject)
		plan.how = "flags"
	end
	local record = target.record
	if not range and not values and not flags and target.kind == "enum" and record then
		plan.how = "choice"
		for _, name in ipairs(record.constants) do
			local value = self.header:constant(name)
			plan.values[#plan.values + 1] = value and expressions.to_number(value) or 0
		end
		return true
	end
	return range ~= nil or values ~= nil or flags ~= nil
end

local NUMBER_ANSWERS = "is_between(it, ...), is_one_of(it, ...), is_flags(it, ...), or takes_any(it)"

-- Handles and memory -------------------------------------------------------------------------------------------------

function Deriver:kind(name, is_number_, subject)
	--: is(name, String); is(is_number_, Boolean); is(subject, String)
	local known = self.library.kinds[name]
	if not known then
		known = { name = name, is_number = is_number_, release = "" }
		self.library.kinds[name] = known
		self.texts[name] = name .. " = { is_open = Method({}, { Boolean }) }"
	elseif known.is_number ~= is_number_ then
		self:unsupported("`" .. name .. "` is a number in one place and an address in another", subject)
	end
	return name
end

-- The function that ends an object, which is declared for the core and known to all of its kind.
function Deriver:released_by(kind_name, release, subject)
	--: is(kind_name, String); is(release, String); is(subject, String)
	local kind = self.library.kinds[kind_name]
	local fn = self.header.functions[release]
	if not kind then
		return
	elseif not fn then
		self:unsupported("`" .. release .. "`, which should end it, isn't in the header", subject)
		return
	end
	local first = (fn.type.params or {})[1]
	if not first or #(fn.type.params or {}) ~= 1 then
		self:unsupported("`" .. release .. "`, which should end it, takes something else, too", subject)
		return
	end
	local c_name = "@release_" .. release
	if kind.release ~= "" and kind.release ~= c_name then
		self:unsupported("two functions end a " .. kind_name, subject)
		return
	end
	kind.release = c_name
	self:declare(c_name, release, "void", { c_type(first.type) })
end

function Deriver:declare(c_name, symbol, result, params)
	--: is(c_name, String); is(symbol, String); is(result, String); is(params, List(String))
	if not self.declared[c_name] then
		self.declared[c_name] = true
		local list = self.library.declarations
		list[#list + 1] = result .. " " .. c_name .. "(" .. (#params > 0 and table.concat(params, ", ") or "void")
			.. ") __asm__(\"" .. symbol .. "\");"
	end
end

-- The fields of a struct as C, by the same rules that the header has. nil, and why, if LuaJIT can't be given it.
local function c_fields(record)
	--: is(record, Record)
	local texts = {}
	for index, field in ipairs(record.fields) do
		local type, dimensions = resolve(field.type), ""
		while type.kind == "array" do
			local to = type.to
			dimensions = dimensions .. "[" .. tostring(type.count or -1) .. "]"
			if not to then
				break
			end
			type = resolve(to)
		end
		local text = c_type(type)
		local inner = type.record
		if type.kind == "record" and inner then
			local body, why = c_fields(inner)
			if not body then
				return nil, why
			end
			text = body
		elseif text == "" then
			return nil, "`" .. (field.name or "a field") .. "` has a type that Lua can't be given"
		end
		if dimensions:find("-1", 1, true) then
			if index ~= #record.fields then
				return nil, "the length of `" .. (field.name or "a field") .. "` isn't known"
			end
			dimensions = "[0]"
		end
		local bits = field.bits
		texts[#texts + 1] = text .. " " .. (field.name or "") .. dimensions .. (bits and ":" .. bits or "") .. ";"
	end
	if record.pack > 0 and not record.is_packed then
		return nil, "it is laid out by `#pragma pack`"
	end
	return (record.is_union and "union" or "struct") .. (record.is_packed and " __attribute__((packed))" or "")
		.. (record.demanded > 0 and " __attribute__((aligned(" .. record.demanded .. ")))" or "") .. " { "
		.. table.concat(texts, " ") .. " }", nil
end

-- Short names that a header gives to long paths, such as st_atime for st_atim.tv_sec.
function Deriver:short_name(path)
	--: is(path, String)
	if not self.short_names then
		local names = {}
		--: is(names, Map(String, String))
		for name, macro in pairs(self.header.macros) do
			local first = macro.body[1]
			if not macro.params and first and first.kind == "name" and #macro.body > 1 then
				local texts, is_path = {}, true
				for _, token in ipairs(self.header.expand(name)) do
					texts[#texts + 1] = token.text
					is_path = is_path and (token.kind == "name" or token.text == ".")
				end
				local whole = table.concat(texts)
				if is_path and (not names[whole] or name < (names[whole] or "")) then
					names[whole] = name
				end
			end
		end
		self.short_names = names
	end
	return (self.short_names or {})[path] or (path:gsub("%.", "_"))
end

-- One field that isn't a struct. Returns nothing: it's added to the layout, if claims say how it can be used.
function Deriver:add_field(layout, record, struct_name, path, type, offset, in_union)
	--: is(layout, Layout); is(record, Record); is(struct_name, String); is(path, String); is(type, Type); is(offset, Number)
	--: is(in_union, Boolean)
	local target = resolve(type)
	local full = struct_name .. "." .. path
	local field = make.field(self:short_name(path), "number")
	if field.name:find("^_") then
		-- Padding, or what only the library's own macros are for.
		return
	end
	field.path, field.offset = path, offset
	local function get(question)
		return self:about_type(full, question)
	end
	local handle, what, null = get("handle"), get("what"), get("null")
	local to = target.to
	field.nullable = null ~= nil and null.word == "may_be_null"
	field.is_static = get("static") ~= nil or self:about_names(type, "static") ~= nil
	local own_kind = handle_name(type)
	if target.kind == "array" and to and target.count then
		local element, bytes = resolve(to), declarations.size(to)
		field.count = target.count or 0
		if bytes == 1 then
			field.how = what and what.word == "is_string" and "text" or "bytes"
			field.can_set = get("number") ~= nil
		elseif (element.kind == "integer" or element.kind == "enum" or element.kind == "float") and c_type(element) ~= "" then
			field.how, field.wide = "numbers", bytes == 8 and element.kind ~= "float"
		else
			return
		end
	elseif is_number(type) then
		local numbers = make.param("number", "")
		local kind_argument = handle and handle.rest[1]
		if kind_argument then
			field.how, field.kind = "handle", self:kind(kind_argument.text, true, "")
			layout.has_addresses = true
		else
			field.can_set = self:allow(numbers, type, "", get)
			field.how, field.lo, field.hi, field.masks, field.values = numbers.how, numbers.lo, numbers.hi, numbers.masks,
				numbers.values
			field.wide = declarations.size(type) == 8 and target.kind ~= "float"
			if field.how == "boolean" then
				field.can_set = false
			end
		end
	elseif own_kind and field.is_static then
		field.how, field.kind = "owner", self:kind(own_kind, false, "")
	elseif target.kind == "pointer" and to and what and not in_union
		and (what.word == "is_length_of" or what.word == "is_size_of") then
		-- Lua gives memory, and the core writes the address and the length.
		local length = what.rest[1]
		local about = get("target")
		local target_name = (about or resolve(to).kind ~= "void") and self:memory_name(to, full, about, "") or nil
		if not length or not target_name then
			if not field.nullable then
				layout.unset = layout.unset or path
			end
			return
		end
		field.how, field.memory = "memory", target_name
		field.length_path = length.text:match("^[^.]+%.(.+)$") or ""
		local own_layout = self.library.layouts[target_name]
		field.scale = what.word == "is_size_of" and own_layout and own_layout.size or 1
		-- What its type can hold.
		for _, one in ipairs(record.fields) do
			if one.name == field.length_path:match("[^.]*$") then
				_, field.hi = limits(one.type)
			end
		end
		local direction = get("direction")
		field.reads = direction ~= nil and direction.word == "only_reads" or to.const
		layout.has_addresses = true
	else
		if target.kind == "pointer" and not field.nullable then
			-- NULL is all that Lua could put there.
			layout.unset = layout.unset or path
		end
		return
	end
	layout.fields[#layout.fields + 1] = field
end

function Deriver:add_fields(layout, struct_name, prefix, record, offset, in_union)
	--: is(layout, Layout); is(struct_name, String); is(prefix, String); is(record, Record); is(offset, Number)
	--: is(in_union, Boolean)
	for _, field in ipairs(record.fields) do
		local name = field.name
		local type = resolve(field.type)
		local inner = type.record
		local path = name and prefix .. name or prefix
		if type.kind == "record" and inner then
			self:add_fields(layout, struct_name, name and path .. "." or prefix, inner, offset + field.offset,
				in_union or record.is_union)
		elseif name and not field.bits then
			self:add_field(layout, record, struct_name, path, field.type, offset + field.offset, in_union or record.is_union)
		end
	end
end

local GET = { number = "Number", flags = "Number", choice = "Number", float = "Number", boolean = "Boolean",
	numbers = "Number", bytes = "String", text = "String" }

local function layout_text(layout)
	--: is(layout, Layout)
	local lines = { "size = Method({}, { Number })" }
	for _, field in ipairs(layout.fields) do
		local type = GET[field.how] or "Optional(" .. (field.how == "memory" and field.memory or field.kind) .. ")"
		lines[#lines + 1] = "get_" .. field.name .. " = Method({ Number" .. (field.how == "numbers" and ", Number" or "")
			.. " }, { " .. type .. " })"
		if field.can_set or field.how == "memory" or field.how == "handle" then
			lines[#lines + 1] = "set_" .. field.name .. " = Method({ Number, " .. type .. " }, {})"
		end
	end
	if layout.element == "records" then
		lines[#lines + 1] = "get_handles = Method({}, { List(" .. layout.kind .. ") })"
		lines[#lines + 1] = "set_handles = Method({ List(" .. layout.kind .. ") }, {})"
	elseif not layout.has_addresses then
		lines[#lines + 1] = "part = Method({ Number, Number }, { " .. layout.name .. " })"
		lines[#lines + 1] = "copy = Method({ Number, " .. layout.name .. ", Number, Number }, {})"
	end
	return layout.name .. " = { " .. table.concat(lines, ",\n\t") .. " }"
end

-- The layout of a struct, made once. nil, and why, if there is none.
function Deriver:layout_of(type)
	--: is(type, Type)
	local target = resolve(type)
	local record = target.record
	if target.kind ~= "record" or not record then
		return nil, "it's no struct"
	end
	local name = type.kind == "name" and type.name or record.tag:match("%S+$") or ""
	local known = self.library.layouts[name]
	if known then
		return known, nil
	elseif not record.is_complete or record.trouble then
		return nil, record.trouble or "the header doesn't show what is in it"
	end
	local body, why = c_fields(record)
	if not body then
		return nil, why
	end
	local layout = { name = name, c_name = "@type_" .. name, size = record.size, fields = {}, element = "struct", lo = 0, hi = 0,
		wide = false, has_addresses = false, constants = {}, handle_size = 0, size_path = "", kind = "" }
	--: is(layout, Layout)
	self.library.layouts[name] = layout
	local tag = record.tag:match("%S+$") or ""
	local own = self.by_struct[name] and name or tag
	self:add_fields(layout, own, "", record, 0, record.is_union)
	local size, followed = self:about_type(own, "what"), self:about_type(own, "followed")
	local size_path, kind = size and size.rest[1], followed and followed.rest[1]
	if size_path and kind then
		-- A struct that says its size itself, with handles after it.
		layout.element, layout.handle_size = "records", 4
		layout.size_path = size_path.text:match("%.(.+)$") or ""
		layout.kind = self:kind(kind.text, true, "")
		for _, field in ipairs(layout.fields) do
			if #field.values == 1 then
				layout.constants[#layout.constants + 1] = { path = field.path, value = field.values[1] or 0 }
			end
		end
		layout.fields, layout.has_addresses = {}, false
	end
	local list = self.library.declarations
	list[#list + 1] = "typedef " .. body .. " " .. layout.c_name .. ";"
	self.texts[name] = layout_text(layout)
	return layout, nil
end

-- The name of the memory for what a pointer leads to: "Bytes", "Int32s", or that of a struct.
function Deriver:memory_name(to, subject, target, about)
	--: is(to, Type); is(subject, String); is(target, Optional(Fact)); is(about, String)
	local struct = target ? target.word == "points_to" ? target.rest[1] : nil : nil
	if struct then
		local type = self.header:type(struct.text) or self.header:type("struct " .. struct.text)
		if not type then
			self:unsupported("the header has no `" .. struct.text .. "`", about)
			return nil
		end
		to = type
	end
	local kind = resolve(to).kind
	if kind == "void" then
		if not target then
			self:lack("nothing says whether there are addresses in what `" .. self:show(subject) .. "` points to",
				"is_plain(it), or points_to(it, \"struct ...\")", about == "" and subject or about, nil)
			return nil
		end
		return "Bytes"
	elseif kind == "record" then
		local layout, why = self:layout_of(to)
		if not layout then
			self:unsupported("`" .. self:show(subject) .. "` can't be given to Lua: " .. (why or ""), about)
		end
		return layout and layout.name
	end
	local name = ELEMENTS[c_type(to)]
	if not name then
		self:unsupported("`" .. self:show(subject) .. "` points to something that Lua can't be given", about)
	end
	return name
end

-- Parameters ---------------------------------------------------------------------------------------------------------

-- What happens to what a pointer leads to, after the call.
function Deriver:keep(plan, type, subject)
	--: is(plan, Param); is(type, Type); is(subject, String)
	local fact = self:answer(subject, "keeps")
	if self:about_names(type, "static") or self:answer(subject, "static") then
		return
	elseif not fact then
		self:lack("nothing says whether C keeps `" .. self:show(subject) .. "` after the call",
			"keeps_nothing(it), is_kept_by(it, ...), is_kept_forever(it), or releases(it)", subject, nil)
	elseif fact.word == "is_kept_by" then
		local keeper = fact.rest[1]
		local index = keeper and tonumber(keeper.text:match("^p(%d+)$") or "")
		if keeper and keeper.text == "result" then
			plan.keep = "result"
		elseif index then
			plan.keep, plan.keeper = "param", index
		else
			self:unsupported("what keeps `" .. self:show(subject) .. "` is neither the result nor a parameter", subject)
		end
	elseif fact.word == "is_kept_forever" then
		plan.keep = "forever"
	elseif fact.word == "releases" then
		plan.keep = "release"
		if plan.how ~= "handle" then
			self:unsupported("the call ends `" .. self:show(subject) .. "`, which isn't a handle", subject)
		end
	elseif fact.word ~= "keeps_nothing" then
		self:unsupported("the call ends `" .. self:show(subject) .. "` only in some cases", subject)
	end
	plan.may_change = self:answer(subject, "change") ~= nil
end

-- The index of the parameter that a claim names, or 0
local function index_in(fact, position)
	--: is(fact, Fact); is(position, Number)
	local argument = fact.rest[position]
	return argument and tonumber(argument.text:match("^p(%d+)$") or "") or 0
end

-- A parameter that holds the length of another, or nil. Those claims are about the memory, so they are searched.
function Deriver:length_for(subject)
	--: is(subject, String)
	for _, facts in ipairs({ self.facts, self.base }) do
		for _, fact in ipairs(facts) do
			local first = fact.rest[1]
			if first and first.text == subject
				and (fact.word == "is_length_of" or fact.word == "is_size_of" or fact.word == "is_length_at") then
				return fact
			end
		end
	end
	return nil
end

function Deriver:callback(type, subject)
	--: is(type, Type); is(subject, String)
	local pointer = resolve(type)
	local to = pointer.to
	local own = to and resolve(to)
	local label = self:show(subject)
	local answer = make.param("number", label)
	local callback = { type = "", params = {}, results = {}, answer = 0, lasts = "call", keeper = 0 }
	--: is(callback, Callback)
	if not own then
		return callback, ""
	end
	local params, types = own.params or {}, {}
	local arguments = {}
	--: is(types, List(String)); is(arguments, List(String))
	for index, param in ipairs(params) do
		local name = param.name or tostring(index)
		local inside = subject .. "." .. name
		local plan = make.param("null", label .. "." .. name)
		local target = resolve(param.type)
		local to_type = target.to
		local what, during = self:answer(inside, "what"), self:answer(inside, "during")
		local null = self:answer(inside, "null")
		local handle_claim = self:answer(inside, "handle")
		local claimed = handle_claim and handle_claim.rest[1]
		local kind = claimed and claimed.text or handle_name(param.type)
		types[index] = c_type(param.type)
		plan.nullable = not (null and null.word == "never_null")
		local text = ""
		if what and what.word == "is_data_for" then
			plan.how = "null"
		elseif is_number(param.type) then
			local fact = self:length_for(inside)
			plan.how = target.kind == "float" and "float" or "number"
			plan.wide = declarations.size(param.type) == 8 and target.kind ~= "float"
			if target.kind == "boolean" or self:about_names(param.type, "boolean") then
				plan.how = "boolean"
			end
			text = plan.how == "boolean" and "Boolean" or "Number"
			if fact then
				plan.how, text = "null", ""
			end
		elseif target.kind == "pointer" and to_type then
			if not during and not self:about_names(param.type, "static") then
				self:lack("nothing says how long `" .. self:show(inside) .. "` is valid",
					"is_valid_during(it, " .. label .. ")", inside, nil)
			end
			if kind then
				plan.how, plan.kind = "handle", self:kind(kind, false, inside)
				plan.is_new = self:answer(inside, "new") ~= nil
				local keeps = self:answer(inside, "keeps")
				local keeper = keeps ? keeps.word == "is_kept_by" ? keeps.rest[1] : nil : nil
				plan.keep = keeper and keeper.text == "arguments" and "arguments" or "nothing"
				text = kind
			elseif what and what.word == "is_string" then
				plan.how, text, types[index] = "string", "String", "const char *"
			elseif what and (what.word == "is_one" or what.word == "is_length_of") then
				local direction = self:answer(inside, "direction")
				plan.how = "memory"
				plan.memory = self:memory_name(to_type, inside, self:answer(inside, "target"), inside) or ""
				plan.of = 0
				text = plan.memory
				local length = what.rest[1]
				for other, one in ipairs(params) do
					if length and length.text == subject .. "." .. (one.name or tostring(other)) then
						plan.of = other
					end
				end
				if what.word == "is_length_of" and plan.of == 0 then
					self:unsupported("the length of `" .. self:show(inside) .. "` isn't a parameter of the callback", inside)
				end
				if not to_type.const and not (direction and direction.word == "only_reads") then
					self:lack("nothing says whether C expects an answer in `" .. self:show(inside) .. "`",
						"only_reads(it), if the callback only reads it", inside, nil)
				end
			else
				self:lack("nothing says what `" .. self:show(inside) .. "` points to",
					"is_string(it), is_one(it), is_length_of(..., it), or is_data_for(it, " .. label .. ")", inside, nil)
			end
			if plan.nullable then
				text = "Optional(" .. text .. ")"
			end
		else
			self:unsupported("`" .. self:show(inside) .. "` has a type that Lua can't be given", inside)
		end
		if plan.how ~= "null" then
			arguments[#arguments + 1] = text
		end
		callback.params[index] = plan
	end
	local result = own.to
	local result_text = ""
	if result and resolve(result).kind ~= "void" then
		result_text = "Number"
		local answers, after = self:answer(subject, "answers"), self:answer(subject, "answer")
		if not is_number(result) then
			self:unsupported("`" .. label .. "` returns something that Lua can't make", subject)
		else
			answer.lo, answer.hi = limits(result)
			if resolve(result).kind == "float" then
				answer.how, answer.lo, answer.hi = "float", -math.huge, math.huge
			elseif resolve(result).kind == "boolean" or self:about_names(result, "boolean") then
				answer.how, result_text = "boolean", "Boolean"
			end
			callback.result = answer
		end
		if not answers then
			self:lack("nothing says whether any answer of `" .. label .. "` is safe", "takes_any_answer(it)", subject, nil)
		end
		local value = after and after.rest[1]
		if not value then
			self:lack("nothing says what C gets if `" .. label .. "` fails", "is_answer_after_error(it, ...)", subject, nil)
		else
			callback.answer = self:value_of(value, subject)
		end
	end
	local called = self:answer(subject, "called")
	if not called then
		self:lack("nothing says how long C calls `" .. label .. "`",
			"is_called_during(it), or is_called_until(it, ...) with what keeps it", subject, nil)
	elseif called.word == "is_called_on_other_threads" then
		self:unsupported("C calls `" .. label .. "` on other threads, and Lua runs in one", subject)
	elseif called.word == "is_called_until" then
		callback.lasts, callback.keeper = "param", index_in(called, 1)
		if callback.keeper == 0 then
			self:lack("nothing says which parameter keeps `" .. label .. "`", "is_called_until(it, ...)", subject, nil)
		end
	end
	for index, text in ipairs(types) do
		if text == "" then
			types[index] = "void *"
		end
	end
	local name = "@callback_" .. self.name:gsub("%.", "_") .. "_" .. label
	callback.type = name
	local list = self.library.declarations
	list[#list + 1] = "typedef " .. (result and c_type(result) or "void") .. " (*" .. name .. ")("
		.. (#types > 0 and table.concat(types, ", ") or "void") .. ");"
	return callback, "Function({ " .. table.concat(arguments, ", ") .. " }, { " .. result_text .. " })"
end

-- A pointer that goes in. Returns its plan and its type in Lua, "" if it isn't a parameter there.
function Deriver:pointer(index, param, subject)
	--: is(index, Number); is(param, Param_); is(subject, String)
	local plan = make.param("null", self:show(subject))
	local target = resolve(param.type)
	local to = target.to
	plan.type = "void *"
	if not to then
		self:unsupported("`" .. plan.label .. "` has a type that Lua can't be given", subject)
		return plan, ""
	end
	local element = resolve(to)
	local null, what = self:answer(subject, "null"), self:answer(subject, "what")
	local direction, target_fact = self:answer(subject, "direction"), self:answer(subject, "target")
	local handle, length = self:answer(subject, "handle"), self:length_for(subject)
	plan.nullable = null ~= nil and null.word == "may_be_null"
	local is_read = to.const or element.const or direction ~= nil and direction.word == "only_reads"
	if element.kind == "function" then
		if plan.nullable and not self:answer(subject, "called") then
			-- Nothing says when C would call it, and it may be left out.
			return plan, ""
		end
		local callback, text = self:callback(param.type, subject)
		plan.how, plan.callback, plan.type, plan.nullable = "callback", callback, callback.type, false
		return plan, text
	end
	local claimed = handle and handle.rest[1]
	local kind = claimed and element.kind ~= "integer" and claimed.text or handle_name(param.type)
	if what and what.word == "is_data_for" then
		-- A Lua function has its own data.
		return plan, ""
	elseif kind then
		plan.how, plan.kind = "handle", self:kind(kind, false, subject)
		plan.during = self:answer(subject, "use") ~= nil
		local ready = self:answer(subject, "ready")
		local first = ready and ready.rest[1]
		if first then
			plan.after = first.text
			if not self.header.functions[first.text] then
				self:unsupported("the header has no `" .. first.text .. "`", subject)
			end
		end
		self:keep(plan, param.type, subject)
		return plan, plan.nullable and "Optional(" .. kind .. ")" or kind
	elseif length then
		-- It has the length of another one: room before, and the count after.
		local of = tonumber(length.subject:match("^p(%d+)$") or "") or 0
		plan.type, plan.nullable = c_type(to), false
		plan.lo, plan.hi = limits(to)
		if of > 0 then
			plan.how, plan.of = "count", of
		else
			plan.how = "place"
			if direction and direction.word ~= "only_writes" then
				self:unsupported("C reads `" .. plan.label .. "`, and what it wants there isn't known", subject)
			end
		end
		self:keep(plan, param.type, subject)
		return plan, ""
	elseif not what then
		self:lack("nothing says what `" .. plan.label .. "` points to", element.size == 1 and element.kind == "integer"
			and "is_string(it), is_length_of(..., it), has_length(it, ...), or is_one(it)"
			or "is_length_of(..., it), has_length(it, ...), or is_one(it)", subject, nil)
		self:keep(plan, param.type, subject)
		return plan, ""
	elseif what.word == "is_string" then
		plan.how, plan.type = "string", "const char *"
		if not is_read then
			self:lack("nothing says that C doesn't write to `" .. plan.label .. "`", "only_reads(it)", subject, nil)
		end
		self:keep(plan, param.type, subject)
		return plan, plan.nullable and "Optional(String)" or "String"
	end
	local count_argument = what.word == "has_length" ? what.rest[1] : nil
	local count = count_argument and self:value_of(count_argument, subject) or 1
	local is_place = element.kind == "integer" or element.kind == "enum" or element.kind == "float"
		or element.kind == "boolean" or element.kind == "pointer"
	if not is_read and (what.word == "is_one" and is_place or claimed) then
		-- A place that C fills, for a number or for handles.
		plan.least, plan.type = count, c_type(to)
		self:keep(plan, param.type, subject)
		plan.keep, plan.nullable = "nothing", false
		if direction and direction.word == "only_writes" then
			plan.how, plan.scale = "place", element.kind == "pointer" and 0 or 1
			return plan, ""
		end
		plan.how = "exchange"
		if element.kind == "pointer" or not self:allow(plan, to, subject, function(question)
			return self:answer(subject, question)
		end) then
			self:lack("nothing says what C wants to find in `" .. plan.label .. "`",
				"only_writes(it) if nothing, or " .. NUMBER_ANSWERS, subject, nil)
		end
		plan.how = "exchange"
		return plan, "Number"
	end
	plan.how, plan.least = "memory", what.word == "is_one" and 1 or what.word == "has_length" and count or 0
	plan.memory = self:memory_name(to, subject, target_fact, subject) or ""
	plan.writes = not is_read
	local layout = self.library.layouts[plan.memory]
	local unset = layout and layout.unset
	if layout and unset and not (direction and direction.word == "only_writes") then
		self:unsupported("nothing says what `" .. layout.name .. "." .. unset .. "` points to, and C may read it", subject)
	end
	if layout and layout.has_addresses then
		for _, facts in ipairs({ self.facts, self.base }) do
			for _, fact in ipairs(facts) do
				local path = fact.word == "only_reads" ? (fact.subject:match("^" .. subject .. "%.(.+)$")) : nil
				if path then
					plan.reads_inside[#plan.reads_inside + 1] = path
				end
			end
		end
	end
	self:keep(plan, param.type, subject)
	local text = plan.memory == "Bytes" and is_read and "View" or plan.memory
	return plan, plan.nullable and "Optional(" .. text .. ")" or text
end

function Deriver:parameter(index, param)
	--: is(index, Number); is(param, Param_)
	local subject = "p" .. index
	local target = resolve(param.type)
	if target.kind == "pointer" or target.kind == "array" then
		return self:pointer(index, param, subject)
	end
	local plan = make.param("number", self:show(subject))
	plan.type = c_type(param.type)
	if not is_number(param.type) then
		self:unsupported("`" .. plan.label .. "` has a type that Lua can't be given", subject)
		return plan, ""
	end
	plan.lo, plan.hi = limits(param.type)
	local length, case, handle = self:length_for(subject), self:answer(subject, "case"), self:answer(subject, "handle")
	local kind = handle and handle.rest[1]
	if kind then
		plan.how, plan.kind = "handle", self:kind(kind.text, true, subject)
		local keeps, leads = self:answer(subject, "keeps"), self:answer(subject, "leads")
		if keeps and keeps.word == "releases" then
			plan.keep = "release"
		elseif not leads then
			self:lack("nothing says whether C writes to where `" .. plan.label .. "` leads",
				"writes_to(it), or never_writes_to(it)", subject, nil)
		else
			plan.leads = leads.word == "writes_to"
		end
		return plan, kind.text
	elseif length then
		plan.how, plan.of = "length", tonumber(length.subject:match("^p(%d+)$") or "") or 0
		if length.word == "is_size_of" then
			-- Set below, once the layout is known.
			plan.scale = 0
		end
		return plan, ""
	end
	local is_allowed = self:allow(plan, param.type, subject, function(question)
		return self:answer(subject, question)
	end)
	if case and plan.how == "flags" then
		for _, argument in ipairs(case.rest) do
			local mask = self:value_of(argument, subject)
			-- Sums, as masks may be larger than what `bit` gives without a sign.
			local seen = plan.required
			plan.required = bit.bor(seen, mask)
			plan.required = plan.required < 0 and plan.required + 2 ^ 32 or plan.required
		end
		return plan, "Number"
	elseif case then
		local constant = case.rest[1]
		plan.how = "constant"
		plan.lo = constant and self:value_of(constant, subject) or 0
		return plan, ""
	elseif not is_allowed then
		self:lack("nothing says which numbers are safe for `" .. plan.label .. "`", NUMBER_ANSWERS, subject, nil)
	end
	return plan, plan.how == "boolean" and "Boolean" or "Number"
end

-- Results ------------------------------------------------------------------------------------------------------------

-- What has to live as long as the result: what it keeps, and what it points into.
function Deriver:needs(params, subject)
	--: is(params, List(Param)); is(subject, String)
	local list = {}
	--: is(list, List(Number))
	for index, param in ipairs(params) do
		if param.keep == "result" then
			list[#list + 1] = index
		end
	end
	local always = #list
	local into = self:answer(subject, "into")
	local index = into and index_in(into, 1) or 0
	if index > 0 then
		list[#list + 1] = index
	end
	return list, always
end

-- An address that C returns.
function Deriver:returned_pointer(type, params, failure)
	--: is(type, Type); is(params, List(Param)); is(failure, Failure)
	local subject = "result"
	local result = make.result("window", 0)
	local target = resolve(type)
	local to = target.to
	result.type = "void *"
	local what, null = self:answer(subject, "what"), self:answer(subject, "null")
	local release, valid = self:answer(subject, "release"), self:answer(subject, "until")
	local into = self:answer(subject, "into")
	local is_static = self:answer(subject, "static") ~= nil or self:about_names(type, "static") ~= nil
	local handle = self:answer(subject, "handle")
	local claimed = handle and handle.rest[1]
	local kind = claimed and claimed.text or handle_name(type)
	result.nullable = not (null and null.word == "never_null") and failure.how ~= "null" and failure.how ~= "object"
	result.needs, result.always = self:needs(params, subject)
	local is_copied = valid ~= nil or self:answer(subject, "same") ~= nil and what ~= nil and what.word == "is_string"
	if not release and not into and not is_static and (kind or not is_copied) then
		-- An object can't be copied, so for one it doesn't help to know what ends it.
		self:lack("nothing says how long the result is valid, or who ends it", "is_released_by(it, ...), points_into(it, ...), "
			.. (kind and "" or "is_valid_until(it, ...), ") .. "or is_static(it)", subject, nil)
	end
	local ends = release and release.rest[1]
	local text = ""
	if kind then
		result.how, result.kind = "handle", self:kind(kind, false, subject)
		if ends then
			result.release = ends.text
			self:released_by(kind, ends.text, subject)
		end
		text = kind
	elseif not to then
		self:unsupported("the result has a type that Lua can't be given", subject)
	elseif not what then
		self:lack("nothing says what the result points to",
			"is_string(it), is_length_at(..., it), has_length(it, ...), or is_one(it)", subject, nil)
	elseif what.word == "is_string" then
		result.how, result.type, text = "string", "const char *", "String"
		if ends then
			result.release = "@release_" .. ends.text
			self:declare(result.release, ends.text, "void", { "const void *" })
		end
	else
		local length = what.rest[1]
		result.memory = self:memory_name(to, subject, self:answer(subject, "target"), subject) or ""
		text = result.memory
		if ends then
			self:unsupported("Lua would have to end memory that C gave, which isn't built", subject)
		end
		result.how = valid and "copy" or "window"
		if what.word == "is_length_at" and length then
			result.length = tonumber(length.text:match("^p(%d+)$") or "") or 0
		elseif what.word == "has_length" and length then
			result.times = self:value_of(length, subject)
		elseif what.word == "has_size_at" and length then
			result.how, result.size_field = "copy", length.text
		elseif what.word ~= "is_one" then
			self:unsupported("the length of the result isn't in a place of its own", subject)
		end
		if text == "Bytes" and result.how == "window" then
			text = "View"
		end
	end
	return result, text
end

-- The C name of a function that says something about the results of others. It has to take every such result.
function Deriver:judge(name, type)
	--: is(name, String); is(type, Type)
	local fn = self.header.functions[name]
	local params = fn and fn.type.params or {}
	local param, to = params[1], fn ? fn.type.to : nil
	local own = "@judge_" .. name
	if not param or #params ~= 1 or not to or not is_number(to) or c_type(param.type) ~= c_type(type) then
		self:unsupported("`" .. name .. "` isn't a function from such a result to a number", "result")
		return own
	end
	local fails, takes_any = true, false
	for _, one in ipairs(self:facts_of(name, 1, false)) do
		fails = fails and one.word ~= "never_fails"
		takes_any = takes_any or one.word == "takes_any"
	end
	if fails or not takes_any then
		self:unsupported("nothing says that `" .. name .. "` takes any result and never fails", "result")
	end
	self:declare(own, name, c_type(to), { c_type(param.type) })
	return own
end

function Deriver:failure(type)
	--: is(type, Type)
	local failure = { how = "never", value = 0, name = "", reason = "" }
	--: is(failure, Failure)
	local target = resolve(type)
	local fact = self:answer("", "failure")
	local is_answer = target.kind == "enum" or target.kind == "boolean" or self:about_names(type, "boolean") ~= nil
	if target.kind == "void" then
		return failure
	elseif not fact then
		if not is_answer or self.readying[self.name:match("^[^.]+") or self.name] then
			self:lack("nothing says which result means failure", "is_failure(...), is_failure_below(...), is_failure_if(...), or never_fails()", "result", nil)
		end
		return failure
	elseif fact.word == "never_fails" then
		return failure
	end
	local argument = fact.rest[1]
	if not argument then
		return failure
	elseif fact.word == "is_failure_below" then
		if target.kind == "pointer" or target.unsigned then
			self:unsupported("the result can't be below anything", "result")
		end
		failure.how, failure.value = "below", self:value_of(argument, "result")
	elseif fact.word == "is_failure_if" then
		failure.how, failure.name = "asked", self:judge(argument.text, type)
	elseif argument.kind == "call" then
		local fn = self.header.functions[argument.text]
		local own = fn and self:facts_of(argument.text, 0, false) or {}
		local is_same, fails = false, true
		for _, one in ipairs(own) do
			is_same = is_same or one.word == "is_always_same"
			fails = fails and one.word ~= "never_fails"
		end
		if not fn or not is_same or fails then
			self:unsupported("nothing says that `" .. argument.text .. "()` always gives the same object, and never fails",
				"result")
		end
		failure.how, failure.name = "object", argument.text
		self.library.empties[argument.text] = "@empty_" .. argument.text
		self:declare("@empty_" .. argument.text, argument.text, "void *", {})
	elseif target.kind == "pointer" and argument.text == "NULL" then
		failure.how = "null"
	elseif target.kind == "pointer" then
		local value = self.header:constant(argument.text)
		failure.how = "address"
		failure.value = value and (value.hi == 2 ^ 32 - 1 and value.lo - 2 ^ 32 or value.hi * 2 ^ 32 + value.lo)
			or self:value_of(argument, "result")
	else
		failure.how, failure.value = "value", self:value_of(argument, "result")
		if target.unsigned and failure.value < 0 then
			if target.size == 8 then
				self:unsupported("a failure of -1 in a number without a sign of 64 bits isn't built", "result")
			end
			failure.value = failure.value + 2 ^ (target.size * 8)
		end
	end
	local reason = self:answer("", "reason")
	local judge = reason and reason.rest[1]
	if judge then
		failure.reason = self:judge(judge.text, type)
	end
	return failure
end

-- Functions ----------------------------------------------------------------------------------------------------------

function Deriver:results(type, params, failure)
	--: is(type, Type); is(params, List(Param)); is(failure, Failure)
	local results, texts = {}, {}
	local places = {}
	--: is(results, List(Result)); is(texts, List(String)); is(places, List(String))
	local target = resolve(type)
	local can_fail = failure.how ~= "never"
	if target.kind == "pointer" then
		local result, text = self:returned_pointer(type, params, failure)
		results[1], texts[1] = result, (can_fail or result.nullable) and "Optional(" .. text .. ")" or text
	elseif is_number(type) then
		local result = make.result("number", 0)
		local handle = self:answer("result", "handle")
		local kind = handle and handle.rest[1]
		local text = "Number"
		result.type = c_type(type)
		result.wide = declarations.size(type) == 8 and target.kind ~= "float"
		if kind then
			local release = self:answer("result", "release") or self:about_type(kind.text, "release")
			local ends = release and release.rest[1]
			result.how, result.kind, text = "handle", self:kind(kind.text, true, "result"), kind.text
			result.is_new = self:answer("result", "new") ~= nil
			if ends then
				result.release = ends.text
				self:released_by(kind.text, ends.text, "result")
			else
				self:lack("nothing says who closes the result", "is_released_by(it, ...)", "result", nil)
			end
		elseif target.kind == "boolean" or self:about_names(type, "boolean") then
			result.how, text = "boolean", "Boolean"
		elseif self:answer("result", "zero") and can_fail then
			result.how, text = "done", "Boolean"
		end
		results[1], texts[1] = result, can_fail and result.how ~= "done" and "Optional(" .. text .. ")" or text
	elseif target.kind ~= "void" then
		self:unsupported("the result has a type that Lua can't be given", "result")
	end
	for index, param in ipairs(params) do
		local subject = "p" .. index
		local own = self.params[index]
		local to = own and resolve(own.type).to
		if to and (param.how == "count" or param.how == "exchange"
			or param.how == "place" and not self:length_for(subject)) then
			local handle = self:answer(subject, "handle")
			local kind = handle and handle.rest[1]
			local result = make.result("number", index)
			local text = "Number"
			local own_kind = handle_name(to)
			result.type, result.count = param.type, math.max(param.least, 1)
			result.wide = declarations.size(to) == 8 and resolve(to).kind == "integer"
			if param.how == "count" or param.how == "exchange" then
				result.count = 1
			end
			if kind then
				local release = self:about_type(kind.text, "release")
				local ends = release and release.rest[1]
				result.how, result.kind, text = "handle", self:kind(kind.text, true, subject), kind.text
				result.is_new = self:answer(subject, "new") ~= nil
				if ends then
					result.release = ends.text
					self:released_by(kind.text, ends.text, subject)
				else
					self:lack("nothing says who closes what C puts into `" .. param.label .. "`", "is_released_by(it, ...)", subject,
						nil)
				end
			elseif resolve(to).kind == "pointer" then
				-- An object in a place.
				local release = self:answer(subject, "release")
				local ends = release and release.rest[1]
				if own_kind and ends then
					result.how, result.kind, result.release = "handle", self:kind(own_kind, false, subject), ends.text
					result.needs, result.always = self:needs(params, subject)
					self:released_by(own_kind, ends.text, subject)
					text = "Optional(" .. own_kind .. ")"
				else
					self:unsupported("`" .. param.label .. "` gets an address, and nothing says who ends what is there", subject)
				end
			elseif self:about_names(to, "boolean") or resolve(to).kind == "boolean" then
				result.how, text = "boolean", "Boolean"
			end
			results[#results + 1] = result
			result.is_always = self:answer(subject, "both") ~= nil
			if result.is_always and result.how ~= "number" and result.how ~= "boolean" then
				self:unsupported("only a number can be given to Lua after a failure as well", subject)
			end
			local is_optional = can_fail and not result.is_always
			for _ = 1, result.count do
				places[#places + 1] = text
				texts[#texts + 1] = is_optional and not text:find("^Optional") and "Optional(" .. text .. ")" or text
			end
		end
	end
	if #results == 0 and can_fail then
		self:unsupported("a failure without a result", "result")
	end
	local first = results[1]
	if first and #results > 1 and first.how == "done" and not (table.concat(places)):find("Optional") then
		-- What C put into the places says as well that it worked, and leaves the reason of a failure where it always is:
		-- after the results.
		table.remove(results, 1)
		table.remove(texts, 1)
	end
	return results, texts
end

-- One function, or one case of it. name: "open" or "open.O_CREAT"
function Deriver:call(name)
	--: is(name, String)
	local c_name = name:match("^[^.]+") or name
	local fn = self.header.functions[c_name]
	self.name, self.is_whole, self.params, self.labels, self.from, self.to = name, true, {}, {}, 0, 0
	self.facts, self.base = {}, {}
	if not fn then
		local unread = self.header.unread[c_name]
		local macro = self.header.macros[c_name]
		self:miss(name, unread and "its declaration can't be read: " .. unread.message
			or macro and "it's a macro, and not in the library" or "the header doesn't have it", "", "", unread and unread.at or 0,
			unread and unread.at or 0, {})
		return
	end
	self.from, self.to = fn.from, fn.to
	if fn.is_inline then
		self:lack("it's only code in the header, and not in the library", "", "", nil)
		return
	elseif UNUSUAL[c_name] then
		self:lack("it doesn't return once, in the thread that called it, or makes something run at any time", "", "", nil)
		return
	end
	local params = {}
	--: is(params, List(Param_))
	for index, param in ipairs(fn.type.params or {}) do
		params[index] = param
		self.labels[index] = param.name or "parameter " .. index
	end
	local count = #params
	local own, others = self:facts_of(name, count, fn.type.variadic)
	self.facts = own
	-- Headers without names for parameters get them from the claims.
	for _, list in ipairs({ self.by_subject[name] or {}, self.by_subject[c_name] or {} }) do
		for _, claim in ipairs(list) do
			for index, param in ipairs(params) do
				local known = claim.params[index]
				if not param.name and known and not known:find("^_") and #claim.params >= count then
					self.labels[index] = known
				end
			end
		end
	end
	if name ~= c_name then
		local base, more = self:facts_of(c_name, count, fn.type.variadic)
		self.base = base
		for _, claim in ipairs(more) do
			others[#others + 1] = claim
		end
	end
	if others[1] then
		self:lack("some claims are about a function with another number of parameters", "", "", others)
	end
	if fn.type.variadic then
		-- What a case adds. All cases together may have more names than the header.
		local first = own[1]
		local names = first and first.claim.params or {}
		for index = count + 1, name ~= c_name and #names or count do
			local label = names[index] or ""
			self.labels[index] = label
			local fact = self:answer("p" .. index, "type")
			local type_argument = fact and fact.rest[1]
			local type, why
			if type_argument then
				type, why = self.header:type(type_argument.text)
				if type_argument.text == "int" then
					type = { kind = "integer", size = 4, unsigned = false, variadic = false, const = false }
				end
			end
			if type then
				params[index] = { type = type, name = label, from = fn.from, to = fn.to }
			else
				self:lack("nothing says which type `" .. label .. "` has" .. (why and ": " .. why or ""),
					"has_type(it, \"...\")", "", nil)
			end
		end
		if name == c_name and not self:answer("", "more") then
			self:lack("it takes more parameters than the header names, and nothing says when it takes which",
				"needs_no_more(), or cases such as c." .. name .. ".SOMETHING", "", nil)
		end
	end
	self.params = params
	local plans, arguments, types = {}, {}, {}
	--: is(plans, List(Param)); is(arguments, List(String)); is(types, List(String))
	local call = { name = name, symbol = fn.symbol, c_name = "@" .. name:gsub("%.", "_"), params = plans, results = {},
		failure = { how = "never", value = 0, name = "", reason = "" }, sets_errno = self:answer("", "errno") ~= nil, calls_back = false,
		arguments = 0, readies = self.readying[c_name] and c_name or "" }
	--: is(call, Call)
	for index, param in ipairs(params) do
		local plan, text = self:parameter(index, param)
		plans[index] = plan
		if text ~= "" then
			call.arguments = call.arguments + 1
			plan.index = call.arguments
			arguments[#arguments + 1] = text
		end
		types[index] = plan.how == "callback" and plan.type or plan.how == "string" and "const char *"
			or resolve(param.type).kind == "pointer" and "void *" or resolve(param.type).kind == "array" and "void *"
			or c_type(param.type)
		local last = plan.keeper
		if plan.keep == "param" and (last < 1 or last > #params) then
			self:unsupported("what keeps `" .. plan.label .. "` isn't a parameter", "p" .. index)
		end
	end
	for index, plan in ipairs(plans) do
		if plan.how == "length" or plan.how == "count" then
			local memory = plans[plan.of]
			if not memory or memory.how ~= "memory" then
				if self.is_whole then
					self:unsupported("`" .. plan.label .. "` is the length of something that isn't memory", "p" .. index)
				end
			elseif plan.scale == 0 then
				local layout = self.library.layouts[memory.memory]
				local own_param = params[plan.of]
				local to = own_param and resolve(own_param.type).to
				plan.scale = layout and layout.size or to and declarations.size(to) or 1
			end
			for _, facts in ipairs({ self.facts, self.base }) do
				for _, fact in ipairs(facts) do
					local first = fact.rest[1]
					local other = tonumber(fact.subject:match("^p(%d+)$") or "") or 0
					local one = plans[other]
					if first and first.text == "p" .. index and other ~= plan.of and one and memory
						and (fact.word == "is_length_of" or fact.word == "is_size_of" or fact.word == "is_length_at") then
						if one.memory ~= memory.memory then
							self:unsupported("`" .. plan.label .. "` is the length of different kinds of memory", "p" .. index)
						end
						plan.also[#plan.also + 1] = other
					end
				end
			end
		end
		local callback = plan.callback
		if callback and callback.lasts == "param" and self.is_whole then
			local keeper = plans[callback.keeper]
			if not keeper or keeper.how ~= "handle" then
				self:unsupported("what keeps `" .. plan.label .. "` isn't a handle", "p" .. index)
			end
		end
		local keeper = plans[plan.keeper]
		if plan.keep == "param" and self.is_whole and not (keeper and keeper.how == "handle") then
			self:unsupported("what keeps `" .. plan.label .. "` isn't a handle", "p" .. index)
		end
	end
	local result = fn.type.to
	local texts = {}
	--: is(texts, List(String))
	if result then
		call.failure = self:failure(result)
		local results, list = self:results(result, plans, call.failure)
		call.results, texts = results, list
		local first = results[1]
		for index, plan in ipairs(plans) do
			if plan.keep == "result" and not (first and first.how == "handle" and first.from == 0) and self.is_whole then
				self:unsupported("the result keeps `" .. plan.label .. "`, and isn't a handle", "p" .. index)
			end
		end
	end
	local has_reason = call.failure.how == "below" or call.failure.reason ~= ""
	if call.sets_errno and has_reason then
		self:unsupported("the reason of a failure is in two places", "result")
	elseif call.sets_errno or has_reason then
		texts[#texts + 1] = "Optional(Number)"
	end
	for _, plan in ipairs(plans) do
		local callback = plan.callback
		if callback or self.calling[plan.kind] and plan.how == "handle" then
			call.calls_back = true
		end
	end
	if not self.is_whole then
		return
	end
	self.library.calls[name] = call
	local first = call.results[1]
	local returned = result and c_type(result) or "void"
	if first and first.from == 0 and first.how == "string" then
		returned = "const char *"
	end
	self:declare(call.c_name, fn.symbol, returned, types)
	self.signatures[name] = "Function({ " .. table.concat(arguments, ", ") .. " }, { " .. table.concat(texts, ", ") .. " })"
end

-- The kinds of handles with which C may call back: those that keep a callback, and those that keep these.
function Deriver:find_calling()
	local keepers, keeps = {}, {}
	--: is(keepers, Map(String, Boolean)); is(keeps, List(Pair))
	for name, list in pairs(self.by_subject) do
		local fn = self.header.functions[name:match("^[^.]+") or name]
		local params = fn and fn.type.params or {}
		local result = fn ? fn.type.to : nil
		for _, claim in ipairs(list) do
			local what, by = claim.arguments[1], claim.arguments[2]
			if what and by and (claim.name == "is_called_until" or claim.name == "is_kept_by" or claim.name == "points_into") then
				local function kind_of(text)
					local index = tonumber(placed(text, claim.params):match("^p(%d+)$") or "")
					local param = index and params[index]
					local type = param ? param.type : text == "result" ? result : nil
					return type and handle_name(type) or ""
				end
				local kept, keeper = kind_of(what.text), kind_of(by.text)
				if claim.name == "is_called_until" then
					keepers[keeper] = true
				elseif claim.name == "is_kept_by" then
					keeps[#keeps + 1] = { first = keeper, second = kept }
				else
					keeps[#keeps + 1] = { first = kept, second = keeper }
				end
			end
		end
	end
	keepers[""] = nil
	local is_growing = true
	while is_growing do
		is_growing = false
		for _, pair in ipairs(keeps) do
			if keepers[pair.second] and not keepers[pair.first] and pair.first ~= "" then
				keepers[pair.first] = true
				is_growing = true
			end
		end
	end
	return keepers
end

-- A name that is no function: a constant, or a struct whose memory Lua makes.
function Deriver:other_name(name)
	--: is(name, String)
	if PLAIN[name] then
		return
	end
	local type = self.header:type(name)
	self.name, self.is_whole, self.params, self.labels, self.from, self.to = name, true, {}, {}, 0, 0
	if type and resolve(type).kind == "record" then
		local layout, why = self:layout_of(type)
		if not layout then
			self:miss(name, "it can't be given to Lua: " .. (why or ""), "", "", 0, 0, {})
		end
		return
	end
	local value, why = self.header:constant(name)
	local number = value and expressions.to_number(value)
	if value and value.kind == "string" then
		self.strings[name] = value.text
	elseif number then
		self.constants[name] = number
	else
		self:miss(name, value and "it has no exact Number" or why or "the header doesn't have it", "", "", 0, 0, {})
	end
end

return function(input)
	--: is(input, Input)
	local by_subject, by_type, by_struct = {}, {}, {}
	--: is(by_subject, Map(String, List(Claim))); is(by_type, Map(String, List(Claim))); is(by_struct, Map(String, Boolean))
	for _, claim in ipairs(input.claims) do
		if holds(claim, input.version) then
			local key, map = claim.subject, by_subject
			if key == "" then
				local about = QUESTIONS[claim.name]
				local argument = claim.arguments[about and about.about or 1]
				key, map = argument and argument.text:gsub("^struct ", "") or "", by_type
				by_struct[key:match("^[^.]+") or key] = true
			end
			local list = map[key] or {}
			list[#list + 1] = claim
			map[key] = list
		end
	end
	local library = { declarations = {}, layouts = {}, calls = {}, kinds = {}, empties = {} }
	--: is(library, Library)
	local self = setmetatable({ header = input.header, by_subject = by_subject, by_type = by_type, by_struct = by_struct,
		library = library, missing = {}, constants = {}, strings = {}, texts = {}, signatures = {}, declared = {}, facts = {},
		base = {}, params = {}, labels = {}, calling = {}, readying = {}, name = "", is_whole = true, from = 0, to = 0 }, Deriver)
	self.calling = self:find_calling()
	for _, claim in ipairs(input.claims) do
		local first = claim.arguments[2]
		if claim.name == "is_ready_after" and first then
			self.readying[first.text] = true
		end
	end
	for _, name in ipairs(input.names) do
		if input.header.functions[name:match("^[^.]+") or name] then
			self:call(name)
		elseif input.header:type(name) or input.header.macros[name] or input.header:constant(name) or PLAIN[name] then
			self:other_name(name)
		else
			self:call(name)
		end
	end
	return { library = library, missing = self.missing, constants = self.constants, strings = self.strings,
		texts = self.texts, signatures = self.signatures }
end
