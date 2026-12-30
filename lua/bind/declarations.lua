-- Parses the declarations of a header: functions, types, and constants. Computes the size and the offsets of structs
-- by the rules shared by x86-64 and aarch64 (System V ABI, "Aggregates and Unions"; AAPCS64, 5.9) and Windows, except
-- for bit fields (https://learn.microsoft.com/en-us/cpp/build/x64-software-conventions).
--
-- declarations.read(headers, platform) -> a Header. headers: from preprocess.lua; platform: one of c_platform.lua
-- declarations.evaluator(platform) -> `evaluate` for preprocess.lua's options
-- header:constant(name) -> the Value of an enum's constant or of a macro without parameters; or nil and why not
-- header:type(name) -> the Type of a typedef, or of "struct x", "union x" or "enum x"; or nil and why not
-- declarations.size(type), declarations.align(type) -> in bytes, or nil if C doesn't define it
--
-- Declarations that can't be parsed are skipped, and recorded under the names in them. Nothing is guessed.
local expressions = require("bind.expressions")
local platforms = require("bind.c_platform")
local preprocess = require("bind.preprocess")
local tokens = require("bind.tokens")

--: local Platform = platforms.Platform
--: local Token = tokens.Token
--: local Cursor = expressions.Cursor
--: local Type = expressions.Type
--: local Param = expressions.Param
--: local Field = expressions.Field
--: local Record = expressions.Record
--: local Value = expressions.Value
--: local Types = expressions.Types
--: local Headers = preprocess.Headers
--: Attribute = { name = String, arguments = List(String) }
--: Function_ = { name = String, type = Type, symbol = String, from = Number, to = Number, attributes = List(Attribute),
--:     is_inline = Boolean }
--   symbol: its name in the library. from, to: indexes of the first and last token of the declaration
--: Declarator = { name = Optional(String), type = Type, at = Number }
--: Specifiers = { type = Type, storage = String, is_inline = Boolean, attributes = List(Attribute) }
--: Unread = { message = String, at = Number }
--: Place = { file = String, from = Number, to = Number }
local declarations = {}

local function new_type(kind, size, unsigned)
	--: is(kind, String); is(size, Number); is(unsigned, Boolean)
	--: returns(Type)
	return { kind = kind, size = size, unsigned = unsigned, variadic = false, const = false }
end

local function other(name)
	--: is(name, String)
	--: returns(Type)
	local type = new_type("other", 0, false)
	type.name = name
	return type
end

-- Keywords and qualifiers in types that have no further effect here.
local IGNORED = {}
for word in ([[volatile __volatile__ __volatile restrict __restrict __restrict__ register auto _Noreturn noreturn
	__extension__ __inline __inline__ inline _Thread_local __thread extern static typedef const __const __const__ constexpr
	]]):gmatch("%S+") do
	IGNORED[word] = true
end
local WORDS = { void = true, char = true, short = true, int = true, long = true, float = true, double = true, signed = true,
	unsigned = true, _Bool = true, bool = true, __signed__ = true, __signed = true, __int128 = true, _Complex = true,
	__complex__ = true, _Float16 = true, _Float32 = true, _Float64 = true, _Float128 = true, __float128 = true,
	_Float32x = true, _Float64x = true, __int128_t = true, __uint128_t = true }

local Header = {}
Header.__index = Header

-- Layout -------------------------------------------------------------------------------------------------------------

local resolve = expressions.resolve

function declarations.size(type)
	--: is(type, Type)
	--: returns(Optional(Number))
	type = resolve(type)
	local kind, record, to, count = type.kind, type.record, type.to, type.count
	if kind == "pointer" then
		return 8
	elseif kind == "array" and to and count then
		local one = declarations.size(to)
		return one and one * count
	elseif (kind == "record" or kind == "enum") and record then
		return record.is_complete and not record.trouble and record.size or nil
	end
	return type.size > 0 and type.size or nil
end

function declarations.align(type)
	--: is(type, Type)
	type = resolve(type)
	local record, to = type.record, type.to
	if type.kind == "array" and to then
		return declarations.align(to)
	elseif record then
		return record.is_complete and not record.trouble and record.align or nil
	end
	return declarations.size(type)
end

local function up(number, step)
	--: is(number, Number); is(step, Number)
	--: returns(Number)
	return math.ceil(number / step) * step
end

-- demanded: the alignment set by an attribute, or 0. packed: whether an attribute says so
local function lay_out(record, packed, demanded)
	--: is(record, Record); is(packed, Boolean); is(demanded, Number)
	--: returns()
	local bit_at, align, size = 0, 1, 0
	for index, field in ipairs(record.fields) do
		local own_size, own_align = declarations.size(field.type), declarations.align(field.type)
		local type = resolve(field.type)
		if type.kind == "array" and not type.count and index == #record.fields then
			-- A flexible array at the end adds no size.
			local to = type.to
			own_size, own_align = 0, to and declarations.align(to) or nil
		end
		if not own_size or not own_align then
			record.trouble = "the size of " .. (field.name or "a field") .. " isn't known"
			return
		end
		local limit = packed and 1 or record.pack > 0 and record.pack or own_align
		own_align = math.min(own_align, limit)
		local bits = field.bits
		if record.is_union then
			bit_at = 0
		end
		if bits then
			local unit = own_size * 8
			if packed or record.pack > 0 then
				-- Compilers differ here.
				record.trouble = "it's packed and has bit fields"
				return
			elseif bits == 0 then
				bit_at = up(bit_at, unit)
			else
				if math.floor(bit_at / unit) ~= math.floor((bit_at + bits - 1) / unit) then
					bit_at = up(bit_at, unit)
				end
				field.offset = math.floor(bit_at / 8)
				bit_at = bit_at + bits
				if field.name then
					align = math.max(align, own_align)
				end
			end
		else
			bit_at = up(bit_at, own_align * 8)
			field.offset = bit_at / 8
			bit_at = bit_at + own_size * 8
			align = math.max(align, own_align)
		end
		size = math.max(size, math.ceil(bit_at / 8))
	end
	align = math.max(align, demanded)
	record.align, record.size = align, up(size, align)
end

-- Reading ------------------------------------------------------------------------------------------------------------

function Header:text()
	local token = self.cursor.items[self.cursor.at]
	return token and token.text or ""
end

function Header:fail(message)
	--: is(message, String)
	--: returns()
	self.cursor.trouble = self.cursor.trouble ?? message
end

function Header:accept(text)
	--: is(text, String)
	--: returns(Boolean)
	if self:text() == text and not self.cursor.trouble then
		self.cursor.at = self.cursor.at + 1
		return true
	end
	return false
end

function Header:expect(text)
	--: is(text, String)
	--: returns()
	if not self:accept(text) then
		self:fail("'" .. text .. "' expected near '" .. self:text() .. "'")
	end
end

-- Whether the parser has already given up on this declaration.
function Header:is_over()
	return self.cursor.trouble ~= nil or self.cursor.items[self.cursor.at] == nil
end

-- Skips a bracketed group that starts at the next token. Returns the index of the closing bracket.
function Header:skip_brackets()
	local cursor = self.cursor
	local depth = 0
	while true do
		local token = cursor.items[cursor.at]
		if not token then
			self:fail("a bracket isn't closed")
			return cursor.at
		end
		local text = token.kind == "mark" and token.text or ""
		if text == "(" or text == "[" or text == "{" then
			depth = depth + 1
		elseif text == ")" or text == "]" or text == "}" then
			depth = depth - 1
		end
		cursor.at = cursor.at + 1
		if depth == 0 then
			return cursor.at - 1
		end
	end
	return cursor.at
end

-- Adds the attributes that begin here to a list.
function Header:read_attributes(list)
	--: is(list, List(Attribute))
	--: returns()
	local cursor = self.cursor
	while true do
		local text = self:text()
		if text == "__attribute__" or text == "__attribute" or text == "__declspec" then
			-- __attribute__ has two pairs of parentheses, __declspec of Windows one.
			local depth_of_names = text == "__declspec" and 1 or 2
			cursor.at = cursor.at + 1
			local start = cursor.at
			local stop = self:skip_brackets()
			local index = start + depth_of_names
			while index < stop - depth_of_names + 1 do
				local token = cursor.items[index]
				local name = (token and token.text or ""):gsub("^__(.*)__$", "%1"):gsub("^align$", "aligned")
				local arguments = {}
				--: is(arguments, List(String))
				index = index + 1
				local open = cursor.items[index]
				if open and open.text == "(" then
					local depth = 0
					repeat
						local part = cursor.items[index]
						local part_text = part and part.text or ")"
						if part_text == "(" then
							depth = depth + 1
						elseif part_text == ")" then
							depth = depth - 1
						elseif part_text ~= "," then
							arguments[#arguments + 1] = part_text
						end
						index = index + 1
					until depth == 0
				end
				if name ~= "," and name ~= "" then
					list[#list + 1] = { name = name, arguments = arguments }
				end
			end
		elseif text == "__asm__" or text == "asm" or text == "__asm" then
			cursor.at = cursor.at + 1
			local start = cursor.at
			local stop = self:skip_brackets()
			local names = {}
			for index = start + 1, stop - 1 do
				local token = cursor.items[index]
				names[#names + 1] = token and token.text:sub(2, -2) or ""
			end
			list[#list + 1] = { name = "asm", arguments = { table.concat(names) } }
		elseif text == "[" then
			local second = cursor.items[cursor.at + 1]
			if not second or second.text ~= "[" then
				return
			end
			self:skip_brackets()
		elseif text == "_Alignas" or text == "alignas" then
			self:fail(text .. " isn't known")
			return
		else
			return
		end
	end
end

local function find_attribute(attributes, name)
	--: is(attributes, List(Attribute)); is(name, String)
	--: returns(Optional(Attribute))
	for _, attribute in ipairs(attributes) do
		if attribute.name == name then
			return attribute
		end
	end
	return nil
end

function Header:read_fields(record)
	--: is(record, Record)
	--: returns()
	while not self:is_over() and self:text() ~= "}" do
		if self:accept(";") then
			continue
		end
		if self:text() == "_Static_assert" or self:text() == "static_assert" then
			self.cursor.at = self.cursor.at + 1
			self:skip_brackets()
			continue
		end
		local specifiers = self:read_specifiers()
		if self:text() == ";" then
			-- The members of an anonymous struct belong to the surrounding one.
			if specifiers.type.record and specifiers.type.kind == "record" then
				record.fields[#record.fields + 1] = { type = specifiers.type, offset = 0, at = self.cursor.at }
			end
		else
			repeat
				local declarator = self:read_declarator(specifiers.type)
				local bits
				if self:accept(":") then
					bits = self:read_count()
				end
				local attributes = {}
				self:read_attributes(attributes)
				if #attributes > 0 or #specifiers.attributes > 0 then
					for _, name in ipairs({ "aligned", "packed", "mode", "vector_size" }) do
						if find_attribute(attributes, name) or find_attribute(specifiers.attributes, name) then
							self:fail("a field with the attribute " .. name)
						end
					end
				end
				record.fields[#record.fields + 1] = { name = declarator.name, type = declarator.type, bits = bits, offset = 0,
					at = declarator.at }
			until not self:accept(",")
		end
		self:expect(";")
	end
end

-- The next token is "struct", "union" or "enum".
function Header:read_record()
	local cursor = self.cursor
	local word, start = self:text(), cursor.at
	cursor.at = cursor.at + 1
	local attributes = {}
	self:read_attributes(attributes)
	local token = cursor.items[cursor.at]
	local tag = token and token.kind == "name" and token.text or nil
	if tag then
		cursor.at = cursor.at + 1
	end
	local key = word .. " " .. (tag or "(without a name, " .. start .. ")")
	local records = self.records
	local record = records[key]
	if not record then
		local new = { tag = key, is_union = word == "union", is_complete = false, fields = {}, size = 4, align = 4, pack = 0,
			is_packed = false, demanded = 0, at = start, is_enum = word == "enum",
			constants = {} }
		--: is(new, Record)
		-- Its fields can lead back to it, so it's there before they are read.
		records[key] = new
		record = records[key]
	end
	local type = new_type(word == "enum" and "enum" or "record", word == "enum" and 4 or 0, true)
	type.record = record
	if word == "enum" and self:accept(":") then
		self:fail("an enum with an explicit type")
	elseif self:accept("{") then
		if record.is_complete then
			self:fail(key .. " is declared twice")
			return type
		end
		record.at, record.pack = start, self.pack
		if word == "enum" then
			self:read_constants(record)
			-- As in compilers: int if a constant is negative, otherwise unsigned int.
			type.unsigned = record.align == 4
			record.align = 4
		else
			self:read_fields(record)
		end
		self:expect("}")
		self:read_attributes(attributes)
		local is_whole = not cursor.trouble
		-- Registered only once its size is known, because it can't contain itself.
		record.is_complete = is_whole and word == "enum"
		if word ~= "enum" and is_whole then
			local aligned = find_attribute(attributes, "aligned")
			record.demanded = aligned and tonumber(aligned.arguments[1] or "16") or 0
			record.is_packed = find_attribute(attributes, "packed") ~= nil
			lay_out(record, record.is_packed, record.demanded)
			if aligned and #aligned.arguments > 1 then
				record.trouble = "its alignment is computed"
			end
			record.is_complete = true
		elseif #attributes > 0 and word == "enum" and find_attribute(attributes, "packed") then
			record.trouble = "it's packed"
		end
		self.signs[key] = type.unsigned
	elseif word == "enum" then
		type.unsigned = self.signs[key] ?? true
	end
	return type
end

function Header:read_constants(record)
	--: is(record, Record)
	--: returns()
	local cursor = self.cursor
	local previous = nil
	--: is(previous, Optional(Value))
	while not self:is_over() and self:text() ~= "}" do
		local name = self:text()
		cursor.at = cursor.at + 1
		self:read_attributes({})
		local value
		if self:accept("=") then
			value = expressions.evaluate(cursor, self:types())
		elseif previous then
			value = expressions.integer((expressions.to_number(previous) or 0) + 1)
		else
			value = expressions.integer(0)
		end
		if not value then
			self:fail("the value of " .. name)
			return
		end
		local number = expressions.to_number(value)
		if not number or number < -2 ^ 31 or number >= 2 ^ 32 then
			self:fail(name .. " doesn't fit an int")
			return
		elseif number < 0 then
			-- Whether there is a negative constant is only known at the end of the enum.
			record.align = 8
		end
		-- Constants that fit an int have that type, also in macros. For others it depends on the compiler.
		value = number < 2 ^ 31 and expressions.int(number) or value
		previous = value
		self.constants[name] = value
		record.constants[#record.constants + 1] = name
		if not self:accept(",") then
			break
		end
	end
end

function Header:read_specifiers()
	local cursor = self.cursor
	local counts = {}
	--: is(counts, Map(String, Number))
	local attributes = {}
	--: is(attributes, List(Attribute))
	local type = nil
	--: is(type, Optional(Type))
	local storage, is_inline, is_const, any = "", false, false, false
	while not self:is_over() do
		self:read_attributes(attributes)
		local token = cursor.items[cursor.at]
		if not token or token.kind ~= "name" then
			break
		end
		local text = token.text
		if text == "struct" or text == "union" or text == "enum" then
			type = self:read_record()
		elseif WORDS[text] then
			counts[text] = (counts[text] or 0) + 1
			any = true
			cursor.at = cursor.at + 1
		elseif IGNORED[text] then
			if text == "typedef" or text == "extern" or text == "static" then
				storage = text
			elseif text:find("inline") then
				is_inline = true
			elseif text:find("const") then
				is_const = true
			elseif text == "_Noreturn" or text == "noreturn" then
				attributes[#attributes + 1] = { name = "noreturn", arguments = {} }
			end
			cursor.at = cursor.at + 1
		elseif text == "typeof" or text == "__typeof__" or text == "_Atomic" or text == "__auto_type" then
			self:fail(text .. " isn't known")
		elseif self.typedefs[text] and not type and not any then
			type = { kind = "name", name = text, size = 0, unsigned = false, to = self.typedefs[text], variadic = false,
				const = false }
			cursor.at = cursor.at + 1
		else
			break
		end
	end
	if any then
		type = self:basic_type(counts)
	end
	if not type then
		self:fail("a type expected near '" .. self:text() .. "'")
		type = new_type("void", 0, false)
	end
	if is_const then
		type = { kind = type.kind, size = type.size, unsigned = type.unsigned, name = type.name, to = type.to,
			count = type.count, record = type.record, params = type.params, variadic = type.variadic, const = true }
	end
	for _, name in ipairs({ "mode", "vector_size", "aligned", "packed" }) do
		if find_attribute(attributes, name) then
			type = other("something with the attribute " .. name)
		end
	end
	return { type = type, storage = storage, is_inline = is_inline, attributes = attributes }
end

function Header:basic_type(counts)
	--: is(counts, Map(String, Number))
	--: returns(Type)
	local unsigned = counts.unsigned ~= nil
	if counts._Complex or counts.__complex__ then
		return other("a complex number")
	elseif counts.void then
		return new_type("void", 0, false)
	elseif counts._Bool or counts.bool then
		return new_type("boolean", 1, true)
	elseif counts.char then
		local signed = counts.signed or counts.__signed__ or counts.__signed
		local type = new_type("integer", 1, unsigned or not signed and self.platform.has_unsigned_characters)
		-- Plain char, signed char and unsigned char are different types. Plain char is for text.
		type.name = not signed and not unsigned and "char" or nil
		return type
	elseif counts.short then
		return new_type("integer", 2, unsigned)
	elseif counts.float or counts._Float32 then
		return new_type("float", 4, false)
	elseif counts.double or counts._Float64 or counts._Float32x then
		if not counts.long then
			return new_type("float", 8, false)
		end
		local type = other("a long double")
		type.size = 16
		return type
	elseif counts.long then
		return new_type("integer", counts.long > 1 and 8 or self.platform.long, unsigned)
	elseif counts.int or unsigned or counts.signed or counts.__signed__ or counts.__signed then
		return counts.__int128 and other("an integer of 128 bits") or new_type("integer", 4, unsigned)
	elseif counts._Float16 then
		return other("a _Float16")
	end
	local type = other("a number of 128 bits")
	-- The size is known, so later fields of a struct still have correct offsets.
	type.size = 16
	return type
end

-- The length of an array or of a bit field.
function Header:read_count()
	local value = expressions.evaluate(self.cursor, self:types())
	local number = value and expressions.to_number(value)
	if not number or number < 0 then
		self:fail("a length that can't be computed")
		return 0
	end
	return number
end

-- The suffixes of a declarator: array lengths and parameters.
function Header:read_suffix(type)
	--: is(type, Type)
	--: returns(Type)
	if self:accept("[") then
		local count
		while self:text() == "static" or IGNORED[self:text()] do
			self.cursor.at = self.cursor.at + 1
		end
		if self:text() ~= "]" then
			count = self:read_count()
		end
		self:expect("]")
		local array = new_type("array", 0, false)
		array.to, array.count = self:read_suffix(type), count
		return array
	elseif self:accept("(") then
		local list, variadic = {}, false
		--: is(list, List(Param))
		local second = self.cursor.items[self.cursor.at + 1]
		if self:text() == "void" and second and second.text == ")" then
			self.cursor.at = self.cursor.at + 1
		elseif self:text() == ")" then
			-- Before C23, `f()` doesn't specify the parameters.
			variadic = true
		end
		while not self:is_over() and self:text() ~= ")" do
			if self:accept("...") then
				variadic = true
				break
			end
			local from = self.cursor.at
			local specifiers = self:read_specifiers()
			local declarator = self:read_declarator(specifiers.type)
			self:read_attributes(specifiers.attributes)
			local kind = resolve(declarator.type)
			local own, count = declarator.type, nil
			local to = kind.to
			if kind.kind == "array" and to then
				count = kind.count
				own = new_type("pointer", 8, true)
				own.to = to
			elseif kind.kind == "function" then
				own = new_type("pointer", 8, true)
				own.to = declarator.type
			end
			list[#list + 1] = { name = declarator.name, type = own, count = count, from = from, to = self.cursor.at - 1 }
			if not self:accept(",") then
				break
			end
		end
		self:expect(")")
		local result = new_type("function", 0, false)
		result.params, result.variadic = list, variadic
		result.to = self:read_suffix(type)
		return result
	end
	return type
end

function Header:read_declarator(type)
	--: is(type, Type)
	--: returns(Declarator)
	self:read_attributes({})
	while self:text() == "*" or self:text() == "^" or IGNORED[self:text()] do
		if self:text() == "*" then
			local pointer = new_type("pointer", 8, true)
			pointer.to = type
			type = pointer
		elseif self:text() == "^" then
			self:fail("a block")
		elseif self:text():find("const") and type.kind == "pointer" then
			type.const = true
		end
		self.cursor.at = self.cursor.at + 1
		self:read_attributes({})
	end
	local cursor = self.cursor
	local token, following = cursor.items[cursor.at], cursor.items[cursor.at + 1]
	local name, at = nil, cursor.at
	if token and token.text == "(" and following and following.text ~= ")" and not (self:begins_type(following)) then
		-- A declarator in parentheses applies to the suffixes after them.
		local inside = cursor.at + 1
		self:skip_brackets()
		type = self:read_suffix(type)
		local after = cursor.at
		cursor.at = inside
		local inner = self:read_declarator(type)
		cursor.at = after
		return inner
	elseif token and token.kind == "name" then
		name = token.text
		cursor.at = cursor.at + 1
	end
	return { name = name, type = self:read_suffix(type), at = at }
end

function Header:begins_type(token)
	--: is(token, Token)
	--: returns(Boolean)
	local text = token.text
	return token.kind == "name" and (WORDS[text] or IGNORED[text] or text == "struct" or text == "union" or text == "enum"
		or self.typedefs[text] ~= nil) or false
end

-- For expressions.lua: reads the type in a cast or sizeof.
function Header:types()
	local header = self
	local types = {
		read = function(cursor)
			--: is(cursor, Cursor)
			local token = cursor.items[cursor.at]
			if not token or not header:begins_type(token) then
				return nil
			end
			local own = header.cursor
			header.cursor = cursor
			local specifiers = header:read_specifiers()
			local declarator = header:read_declarator(specifiers.type)
			header.cursor = own
			return declarator.type
		end,
		size = declarations.size,
		align = declarations.align,
		constant = function(name)
			-- Macros are already expanded, so the name must be an enum's constant.
			return header.constants[name]
		end,
	}
	--: is(types, Types)
	return types
end

-- Reads one declaration. Returns the names in it.
function Header:read_declaration()
	local cursor = self.cursor
	local start = cursor.at
	local names = {}
	--: is(names, List(String))
	if self:text() == "_Static_assert" or self:text() == "static_assert" then
		cursor.at = cursor.at + 1
		self:skip_brackets()
		self:expect(";")
		return names
	end
	local second = cursor.items[cursor.at + 1]
	if self:text() == "extern" and second and second.kind == "string" then
		-- extern "C" is only for C++.
		self:fail("this is C++")
		return names
	end
	local specifiers = self:read_specifiers()
	if self:accept(";") then
		return names
	end
	repeat
		local declarator = self:read_declarator(specifiers.type)
		local attributes = {}
		--: is(attributes, List(Attribute))
		for _, attribute in ipairs(specifiers.attributes) do
			attributes[#attributes + 1] = attribute
		end
		self:read_attributes(attributes)
		local name = declarator.name
		if not name then
			self:fail("a name expected near '" .. self:text() .. "'")
			return names
		end
		names[#names + 1] = name
		local kind = resolve(declarator.type).kind
		if specifiers.storage == "typedef" then
			local type = declarator.type
			for _, word in ipairs({ "mode", "vector_size", "aligned" }) do
				if find_attribute(attributes, word) then
					type = other("something with the attribute " .. word)
				end
			end
			if not cursor.trouble then
				self.typedefs[name] = self.typedefs[name] or type
			end
		elseif kind == "function" then
			local label = find_attribute(attributes, "asm")
			local is_body = self:text() == "{"
			if is_body then
				self:skip_brackets()
			end
			local known = self.functions[name]
			if not cursor.trouble and (not known or known.is_inline) then
				self.functions[name] = { name = name, type = resolve(declarator.type), symbol = label and label.arguments[1] or name,
					from = start, to = cursor.at - 1, attributes = attributes,
					is_inline = is_body or specifiers.is_inline or specifiers.storage == "static" }
			elseif known then
				for _, attribute in ipairs(attributes) do
					known.attributes[#known.attributes + 1] = attribute
				end
			end
			if is_body then
				return names
			end
		else
			self.variables[name] = true
			if self:accept("=") then
				while not self:is_over() and self:text() ~= ";" and self:text() ~= "," do
					if self:text() == "{" or self:text() == "(" then
						self:skip_brackets()
					else
						cursor.at = cursor.at + 1
					end
				end
			end
		end
	until not self:accept(",")
	self:expect(";")
	return names
end

-- Skips a declaration that can't be parsed, and records the reason for each name in it.
function Header:skip_declaration(start, message)
	--: is(start, Number); is(message, String)
	--: returns()
	local cursor = self.cursor
	cursor.at, cursor.trouble = start, nil
	local depth = 0
	while true do
		local token = cursor.items[cursor.at]
		if not token then
			return
		end
		cursor.at = cursor.at + 1
		local text = token.kind == "mark" and token.text or ""
		if token.kind == "name" and not WORDS[token.text] and not IGNORED[token.text] then
			if not self.unread[token.text] then
				local why = { message = message, at = start }
				--: is(why, Unread)
				self.unread[token.text] = why
			end
		elseif text == "{" or text == "(" then
			depth = depth + 1
		elseif text == "}" or text == ")" then
			depth = depth - 1
			local following = cursor.items[cursor.at]
			if depth <= 0 and text == "}" and (not following or following.text ~= ";" and following.kind ~= "name") then
				return
			end
		elseif text == ";" and depth <= 0 then
			return
		end
	end
end

-- The parsed header ----------------------------------------------------------------------------------------------

function Header:constant(name)
	--: is(name, String)
	local known = self.constants[name]
	if known then
		return known, nil
	end
	local macro = self.macros[name]
	if not macro then
		return nil, "the header doesn't have it"
	elseif macro.params then
		return nil, "it's a macro with parameters"
	elseif #macro.body == 0 then
		return nil, "it's a macro without a value"
	end
	local items = self.expand(name)
	local cursor = { items = items, at = 1, wide = false, platform = self.platform }
	--: is(cursor, Cursor)
	local value = expressions.evaluate(cursor, self:types())
	if not value then
		return nil, cursor.trouble or "it isn't a constant"
	end
	local rest = items[cursor.at]
	if rest then
		return nil, "'" .. rest.text .. "' isn't part of a constant"
	end
	self.constants[name] = value
	return value, nil
end

function Header:type(name)
	--: is(name, String)
	local own = self.typedefs[name]
	if own then
		local type = { kind = "name", name = name, size = 0, unsigned = false, to = own, variadic = false, const = false }
		--: is(type, Type)
		return type, nil
	end
	local record = self.records[name]
	if record then
		local type = new_type(record.is_enum and "enum" or "record", record.is_enum and 4 or 0, self.signs[name] ?? true)
		type.record = record
		return type, nil
	end
	local unread = self.unread[name:match("%S+$") or name]
	return nil, unread and unread.message or "the header doesn't have it"
end

-- The type that a claim states for a parameter that the header doesn't declare: a name for `type`, an integer type of C or `char`, or a
-- pointer to either, optionally `const`. Returns nil and why for anything else.
local WHOLE = { int = 4, ["unsigned int"] = 4, ["long long"] = 8, ["unsigned long long"] = 8 }
--: is(WHOLE, Map(String, Number))

function Header:named_type(text)
	--: is(text, String)
	local stars = text:match("%**$") or ""
	local inner = text:sub(1, -#stars - 1):gsub("%s+$", "")
	local base = inner:gsub("^const ", "")
	local size = (base == "long" or base == "unsigned long") and self.platform.long or WHOLE[base]
	local type, why
	if size then
		type = new_type("integer", size, base:find("^unsigned") ~= nil)
	elseif base == "char" then
		type = self:basic_type({ char = 1 })
	else
		type, why = self:type(base)
	end
	if not type then
		return nil, why
	end
	type.const = base ~= inner
	for _ = 1, #stars do
		local pointer = new_type("pointer", 8, false)
		pointer.to = type
		type = pointer
	end
	return type, nil
end

-- The file, and the first and last byte, of a range of tokens, which must be in one file.
function Header:place(from, to)
	--: is(from, Number); is(to, Number)
	--: returns(Optional(Place))
	local first, last = self.cursor.items[from], self.cursor.items[to]
	if not first then
		return nil
	end
	local file = self.files[first.file]
	local stop = last and last.file == first.file and last.at >= first.at and last.at + #last.text - 1
		or first.at + #first.text - 1
	if not file then
		return nil
	end
	local place = { file = file.path, from = first.at, to = stop }
	--: is(place, Place)
	return place
end

local function evaluate(items, platform)
	--: is(items, List(Token)); is(platform, Platform)
	local cursor = { items = items, at = 1, wide = true, platform = platform }
	--: is(cursor, Cursor)
	local value = expressions.evaluate(cursor, {
		read = function(_)
			return nil
		end,
		size = function(_)
			return nil
		end,
		align = function(_)
			return nil
		end,
		-- Undefined names are 0 in an #if.
		constant = function(_)
			return expressions.integer(0)
		end,
	})
	if not value then
		return nil, cursor.trouble
	elseif items[cursor.at] then
		return nil, "there's something after its end"
	end
	return expressions.is_true(value), nil
end

function declarations.evaluator(platform)
	--: is(platform, Platform)
	--: returns(Function({ List(Token) }, { Optional(Boolean), Optional(String) }))
	return function(items)
		return evaluate(items, platform)
	end
end

function declarations.read(headers, platform)
	--: is(headers, Headers); is(platform, Platform)
	--: returns(Header)
	local whole = { items = headers.tokens, at = 1, wide = false, platform = platform }
	--: is(whole, Cursor)
	local self = setmetatable({ cursor = whole, macros = headers.macros, files = headers.files, expand = headers.expand, platform = platform, functions = {},
		typedefs = { __builtin_va_list = other("a va_list"), __gnuc_va_list = other("a va_list") }, records = {}, constants = {}, variables = {}, signs = {}, unread = {}, pack = 0 }, Header)
	local cursor, seen = self.cursor, 0
	while true do
		local token = cursor.items[cursor.at]
		if not token then
			break
		end
		local start = cursor.at
		for index = seen + 1, start do
			self.pack = headers.packs[index] or self.pack
		end
		seen = start
		if token.text == ";" then
			cursor.at = cursor.at + 1
		else
			self:read_declaration()
			if cursor.trouble then
				self:skip_declaration(start, cursor.trouble or "")
			end
		end
	end
	return self
end

return declarations
