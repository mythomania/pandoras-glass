-- Evaluates C constant expressions with C's types: conditions of #if, array lengths, enum constants, and
-- macros that stand for a constant.
--
-- expressions.evaluate(cursor, types) -> the Value of the expression at the cursor, or nil. Then cursor.trouble says why
-- cursor: { items, at, wide, platform, trouble? }: tokens after macro expansion, and the index of the next
-- types: { read(cursor) -> the Type at the cursor, which advances, or nil if there is none; size(type) -> its size in
--   bytes, or nil; align(type), likewise; constant(name) -> the Value of a name, or nil }
local integers = require("bind.integers")
local platforms = require("bind.c_platform")
local tokens = require("bind.tokens")

--: local Platform = platforms.Platform
--: local Token = tokens.Token
--: Value = { kind = String, hi = Number, lo = Number, bits = Number, unsigned = Boolean, number = Number, text = String }
--   kind: "integer": hi and lo as in integers.lua, of `bits` 32 or 64; "float": number; "string": text, without quotes;
--   "pointer": hi and lo, a constant address, as in ((void *) -1)
--: Cursor = { items = List(Token), at = Number, wide = Boolean, platform = Platform,
--:     trouble = Optional(String) }
--   wide: all integers have 64 bits, as in an #if
--   platform: determines the size of some types, and whether char is signed
--: Type = { kind = String, size = Number, unsigned = Boolean, name = Optional(String), to = Optional(Type),
--:     count = Optional(Number), record = Optional(Record), params = Optional(List(Param)), variadic = Boolean,
--:     const = Boolean }
--   kind: "void", "boolean", "integer", "float", "pointer", "array", "function", "record", "enum", "name" (a typedef; `to`
--     is its type), or "other": something that Lua can't represent. size: of an integer, float or boolean.
--   to: the target of a pointer, array, or typedef, and the result of a function. count: of an array, nil if unspecified
--: Param = { name = Optional(String), type = Type, count = Optional(Number), from = Number, to = Number }
--   count: the length in a declaration such as `int fd[2]`. from, to: indexes of tokens
--: Field = { name = Optional(String), type = Type, bits = Optional(Number), offset = Number, at = Number }
--: Record = { tag = String, is_union = Boolean, is_complete = Boolean, fields = List(Field), size = Number, align = Number,
--:     pack = Number, is_packed = Boolean, demanded = Number, at = Number, is_enum = Boolean, constants = List(String), trouble = Optional(String) }
--   constants: the names of an enum's. is_packed, demanded: from attributes; the alignment, or 0
local Types = {} --: is_interface(Types)
function Types.read(cursor)
	--: is(cursor, Cursor)
	--: returns(Optional(Type))
end
function Types.size(c_type)
	--: is(c_type, Type)
	--: returns(Optional(Number))
end
function Types.align(c_type)
	--: is(c_type, Type)
	--: returns(Optional(Number))
end
function Types.constant(constant_name)
	--: is(constant_name, String)
	--: returns(Optional(Value))
end
local expressions = {}

local SIGN, HALF = 2 ^ 31, 2 ^ 32

-- Operator precedence.
local LEVELS = { ["||"] = 1, ["&&"] = 2, ["|"] = 3, ["^"] = 4, ["&"] = 5, ["=="] = 6, ["!="] = 6, ["<"] = 7, [">"] = 7,
	["<="] = 7, [">="] = 7, ["<<"] = 8, [">>"] = 8, ["+"] = 9, ["-"] = 9, ["*"] = 10, ["/"] = 10, ["%"] = 10 }

local ESCAPES = { n = 10, t = 9, r = 13, a = 7, b = 8, f = 12, v = 11 }

local function fail(cursor, message)
	--: is(cursor, Cursor); is(message, String)
	cursor.trouble = cursor.trouble ?? message
	return nil
end

-- An integer, truncated or extended to its type.
local function integer(hi, lo, bits, unsigned)
	--: is(hi, Number); is(lo, Number); is(bits, Number); is(unsigned, Boolean)
	--: returns(Value)
	if bits == 32 then
		hi = (not unsigned and lo >= SIGN) and HALF - 1 or 0
	end
	return { kind = "integer", hi = hi, lo = lo, bits = bits, unsigned = unsigned, number = 0, text = "" }
end

local function boolean(yes)
	--: is(yes, Boolean)
	--: returns(Value)
	return integer(0, yes and 1 or 0, 32, false)
end

local function float(number)
	--: is(number, Number)
	--: returns(Value)
	return { kind = "float", hi = 0, lo = 0, bits = 64, unsigned = false, number = number, text = "" }
end

function expressions.integer(number)
	--: is(number, Number)
	--: returns(Value)
	local hi, lo = integers.from_number(number)
	return integer(hi, lo, 64, false)
end

-- number: must fit an int
function expressions.int(number)
	--: is(number, Number)
	--: returns(Value)
	local hi, lo = integers.from_number(number)
	return integer(hi, lo, 32, false)
end

function expressions.is_true(value)
	--: is(value, Value)
	--: returns(Boolean)
	if value.kind == "float" then
		return value.number ~= 0
	end
	return value.kind == "string" or value.hi ~= 0 or value.lo ~= 0
end
local is_true = expressions.is_true

-- The value as a Number, or nil if a Number can't represent it exactly, or it isn't a number.
function expressions.to_number(value)
	--: is(value, Value)
	--: returns(Optional(Number))
	if value.kind == "float" then
		return value.number
	elseif value.kind == "integer" then
		return integers.to_number(value.hi, value.lo, value.unsigned)
	end
	return nil
end

local function read_number(cursor, text)
	--: is(cursor, Cursor); is(text, String)
	--: returns(Optional(Value))
	local lower = text:lower()
	local is_hex, is_binary = lower:find("^0x") ~= nil, lower:find("^0b") ~= nil
	if lower:find("%.") or not is_hex and lower:find("^%d+e") or is_hex and lower:find("p") then
		local digits = is_hex and lower:gsub("[fl]$", "") or lower:gsub("[flq]+%d*x?$", "")
		local number = tonumber(digits)
		if not number then
			return fail(cursor, text .. " isn't a number")
		end
		return float(number)
	end
	local digits, suffix = lower:match("^(%w-)([ul]*)$")
	local base = 10
	digits = digits or ""
	if is_hex then
		digits, base = digits:sub(3), 16
	elseif is_binary then
		digits, base = digits:sub(3), 2
	elseif digits:find("^0") then
		base = 8
	end
	local hi, lo = 0, 0
	for index = 1, #digits do
		local digit = tonumber(digits:sub(index, index), 16)
		if not digit or digit >= base then
			return fail(cursor, text .. " isn't a number")
		end
		hi, lo = integers.multiply(hi, lo, 0, base)
		hi, lo = integers.add(hi, lo, 0, digit)
	end
	suffix = suffix or ""
	local unsigned = suffix:find("u") ~= nil
	-- The first type that can hold it. A decimal literal without "u" never becomes unsigned.
	if hi == 0 and not cursor.wide and (not suffix:find("l") or cursor.platform.long == 4 and not suffix:find("ll")) then
		if lo < SIGN or unsigned then
			return integer(0, lo, 32, unsigned)
		elseif base ~= 10 then
			return integer(0, lo, 32, true)
		end
	end
	return integer(hi, lo, 64, unsigned or hi >= SIGN)
end

-- Decodes the escape sequences of a string or character literal.
local function read_text(cursor, text)
	--: is(cursor, Cursor); is(text, String)
	--: returns(Optional(String))
	local inner = text:match("^[\"'](.*)[\"']$")
	if not inner then
		return fail(cursor, text .. " has a prefix")
	end
	local bytes, at = {}, 1
	--: is(bytes, List(String))
	while at <= #inner do
		local slash = inner:find("\\", at, true)
		if not slash then
			bytes[#bytes + 1] = inner:sub(at)
			break
		end
		bytes[#bytes + 1] = inner:sub(at, slash - 1)
		local octal = inner:match("^[0-7][0-7]?[0-7]?", slash + 1)
		local hex = inner:match("^x(%x+)", slash + 1)
		if octal then
			bytes[#bytes + 1] = string.char((tonumber(octal, 8) or 0) % 256)
			at = slash + 1 + #octal
		elseif hex then
			bytes[#bytes + 1] = string.char((tonumber(hex, 16) or 0) % 256)
			at = slash + 2 + #hex
		else
			local letter = inner:sub(slash + 1, slash + 1)
			local code = ESCAPES[letter]
			bytes[#bytes + 1] = code and string.char(code) or letter
			at = slash + 2
		end
	end
	return table.concat(bytes)
end

local function text_of(cursor)
	--: is(cursor, Cursor)
	--: returns(String)
	local token = cursor.items[cursor.at]
	return token and token.text or ""
end

-- Consumes the token `text`, or records an error.
local function expect(cursor, text)
	--: is(cursor, Cursor); is(text, String)
	--: returns()
	if text_of(cursor) ~= text then
		local found = text_of(cursor)
		fail(cursor, "'" .. text .. "' expected" .. (found == "" and " at the end" or " near '" .. found .. "'"))
	end
	cursor.at = cursor.at + 1
end

-- Converts both operands to their common type.
local function together(a, b)
	--: is(a, Value); is(b, Value)
	--: returns(Value, Value)
	local bits = math.max(a.bits, b.bits)
	local unsigned = a.unsigned and a.bits == bits or b.unsigned and b.bits == bits
	return integer(a.hi, a.lo, bits, unsigned), integer(b.hi, b.lo, bits, unsigned)
end

local function as_float(value)
	--: is(value, Value)
	--: returns(Number)
	if value.kind == "float" then
		return value.number
	end
	if value.unsigned or value.hi < SIGN then
		return value.hi * HALF + value.lo
	end
	local hi, lo = integers.negate(value.hi, value.lo)
	return -(hi * HALF + lo)
end

local function binary_float(cursor, operator, a, b)
	--: is(cursor, Cursor); is(operator, String); is(a, Number); is(b, Number)
	--: returns(Optional(Value))
	if operator == "+" then
		return float(a + b)
	elseif operator == "-" then
		return float(a - b)
	elseif operator == "*" then
		return float(a * b)
	elseif operator == "/" then
		return float(a / b)
	elseif operator == "<" then
		return boolean(a < b)
	elseif operator == ">" then
		return boolean(a > b)
	elseif operator == "<=" then
		return boolean(a <= b)
	elseif operator == ">=" then
		return boolean(a >= b)
	elseif operator == "==" then
		return boolean(a == b)
	elseif operator == "!=" then
		return boolean(a ~= b)
	end
	return fail(cursor, "'" .. operator .. "' doesn't work with fractions")
end

local function binary(cursor, operator, left, right)
	--: is(cursor, Cursor); is(operator, String); is(left, Value); is(right, Value)
	--: returns(Optional(Value))
	if left.kind == "string" or right.kind == "string" or left.kind == "pointer" or right.kind == "pointer" then
		return fail(cursor, "'" .. operator .. "' of an address isn't a constant")
	elseif left.kind == "float" or right.kind == "float" then
		return binary_float(cursor, operator, as_float(left), as_float(right))
	elseif operator == "<<" or operator == ">>" then
		-- For shifts, the type only depends on the left operand.
		if right.hi ~= 0 or right.lo >= left.bits then
			return fail(cursor, "a shift by more bits than the number has")
		elseif operator == "<<" then
			local hi, lo = integers.shift_left(left.hi, left.lo, right.lo)
			return integer(hi, lo, left.bits, left.unsigned)
		end
		local hi, lo = integers.shift_right(left.hi, left.lo, right.lo, left.unsigned)
		return integer(hi, lo, left.bits, left.unsigned)
	end
	local a, b = together(left, right)
	local bits, unsigned = a.bits, a.unsigned
	local hi, lo = 0, 0
	if operator == "+" then
		hi, lo = integers.add(a.hi, a.lo, b.hi, b.lo)
	elseif operator == "-" then
		hi, lo = integers.negate(b.hi, b.lo)
		hi, lo = integers.add(a.hi, a.lo, hi, lo)
	elseif operator == "*" then
		hi, lo = integers.multiply(a.hi, a.lo, b.hi, b.lo)
	elseif operator == "/" or operator == "%" then
		if b.hi == 0 and b.lo == 0 then
			return fail(cursor, "a division by 0")
		end
		local rest_hi, rest_lo
		if unsigned then
			hi, lo, rest_hi, rest_lo = integers.divide_unsigned(a.hi, a.lo, b.hi, b.lo)
		else
			hi, lo, rest_hi, rest_lo = integers.divide_signed(a.hi, a.lo, b.hi, b.lo)
		end
		if operator == "%" then
			hi, lo = rest_hi, rest_lo
		end
	elseif operator == "&" then
		hi, lo = integers.both(a.hi, a.lo, b.hi, b.lo)
	elseif operator == "|" then
		hi, lo = integers.either(a.hi, a.lo, b.hi, b.lo)
	elseif operator == "^" then
		hi, lo = integers.differ(a.hi, a.lo, b.hi, b.lo)
	elseif operator == "==" then
		return boolean(a.hi == b.hi and a.lo == b.lo)
	elseif operator == "!=" then
		return boolean(a.hi ~= b.hi or a.lo ~= b.lo)
	elseif operator == "<" then
		return boolean(integers.is_less(a.hi, a.lo, b.hi, b.lo, unsigned))
	elseif operator == ">" then
		return boolean(integers.is_less(b.hi, b.lo, a.hi, a.lo, unsigned))
	elseif operator == "<=" then
		return boolean(not integers.is_less(b.hi, b.lo, a.hi, a.lo, unsigned))
	else
		return boolean(not integers.is_less(a.hi, a.lo, b.hi, b.lo, unsigned))
	end
	return integer(hi, lo, bits, unsigned)
end

-- Resolves typedefs.
function expressions.resolve(type)
	--: is(type, Type)
	--: returns(Type)
	local target = type.to
	while type.kind == "name" and target do
		type, target = target, target.to
	end
	return type
end

local function cast(cursor, value, type)
	--: is(cursor, Cursor); is(value, Value); is(type, Type)
	--: returns(Optional(Value))
	local wanted = expressions.resolve(type)
	if wanted.kind == "pointer" and (value.kind == "integer" or value.kind == "pointer") then
		local address = { kind = "pointer", hi = value.hi, lo = value.lo, bits = 64, unsigned = true, number = 0, text = "" }
		--: is(address, Value)
		return address
	elseif wanted.kind == "pointer" and value.kind == "string" then
		return value
	elseif value.kind == "string" or value.kind == "pointer" and wanted.size ~= 8 then
		return fail(cursor, "an address isn't a constant of this type")
	elseif wanted.kind == "boolean" then
		return boolean(is_true(value))
	elseif wanted.kind == "float" then
		return float(as_float(value))
	elseif wanted.kind ~= "integer" and wanted.kind ~= "enum" then
		return fail(cursor, "this cast doesn't make a constant")
	end
	local hi, lo = value.hi, value.lo
	if value.kind == "float" then
		local whole = value.number < 0 and math.ceil(value.number) or math.floor(value.number)
		if not (whole >= -2 ^ 53 and whole <= 2 ^ 53) then
			return fail(cursor, "a fraction that is too large for an integer")
		end
		hi, lo = integers.from_number(whole)
	end
	if wanted.size == 8 then
		return integer(hi, lo, 64, wanted.unsigned)
	elseif wanted.size == 4 then
		return integer(0, lo, 32, wanted.unsigned)
	end
	-- Integer promotion: smaller types become int in any computation.
	local range = 2 ^ (8 * wanted.size)
	lo = lo % range
	if not wanted.unsigned and lo >= range / 2 then
		lo = lo + HALF - range
	end
	return integer(0, lo, 32, false)
end

local function read_operand(cursor, types, depth)
	--: is(cursor, Cursor); is(types, Types); is(depth, Number)
	local token = cursor.items[cursor.at]
	if not token then
		return fail(cursor, "the expression ends too early")
	elseif depth > 200 then
		return fail(cursor, "the expression is nested too deeply")
	end
	local text = token.text
	cursor.at = cursor.at + 1
	if token.kind == "number" then
		return read_number(cursor, text)
	elseif token.kind == "character" then
		local is_wide = text:sub(1, 1) == "L"
		local bytes = read_text(cursor, is_wide and text:sub(2) or text)
		if not bytes or #bytes ~= 1 then
			return fail(cursor, text .. " isn't one character")
		end
		local code = bytes:byte() or 0
		if is_wide then
			return integer(0, code, cursor.wide and 64 or 32, cursor.platform.has_unsigned_characters or cursor.platform.wide == 2)
		elseif code >= 128 and not cursor.platform.has_unsigned_characters then
			code = code + HALF - 256
		end
		return integer(0, code, 32, false)
	elseif token.kind == "string" then
		local parts = { read_text(cursor, text) or "" }
		while true do
			local more = cursor.items[cursor.at]
			if not more or more.kind ~= "string" then
				break
			end
			parts[#parts + 1] = read_text(cursor, more.text) or ""
			cursor.at = cursor.at + 1
		end
		local whole = { kind = "string", hi = 0, lo = 0, bits = 64, unsigned = false, number = 0, text = table.concat(parts) }
		--: is(whole, Value)
		return whole
	elseif text == "(" then
		local type = types.read(cursor)
		if type then
			expect(cursor, ")")
			local value = read_operand(cursor, types, depth + 1)
			return value and cast(cursor, value, type)
		end
		local value = expressions.read(cursor, types, 0, depth + 1)
		expect(cursor, ")")
		return value
	elseif text == "-" or text == "+" or text == "~" or text == "!" then
		local value = read_operand(cursor, types, depth + 1)
		if not value then
			return nil
		elseif text == "!" then
			return boolean(not is_true(value))
		elseif value.kind == "float" and text ~= "~" then
			return float(text == "-" and -value.number or value.number)
		elseif value.kind ~= "integer" then
			return fail(cursor, "'" .. text .. "' of something that isn't an integer")
		elseif text == "+" then
			return value
		end
		local hi, lo
		if text == "-" then
			hi, lo = integers.negate(value.hi, value.lo)
		else
			hi, lo = integers.complement(value.hi, value.lo)
		end
		return integer(hi, lo, value.bits, value.unsigned)
	elseif text == "sizeof" or text == "_Alignof" or text == "__alignof__" or text == "alignof" or text == "__alignof" then
		local size
		if text_of(cursor) == "(" then
			local start = cursor.at
			cursor.at = start + 1
			local type = types.read(cursor)
			if type then
				expect(cursor, ")")
				size = text == "sizeof" and types.size(type) or text ~= "sizeof" and types.align(type) or nil
			else
				cursor.at = start
			end
		end
		if not size then
			return fail(cursor, text .. " of something whose size isn't known")
		end
		return integer(0, size, 64, true)
	elseif text == "__extension__" then
		return read_operand(cursor, types, depth + 1)
	elseif token.kind == "name" then
		local value = types.constant(text)
		return value or fail(cursor, "'" .. text .. "' isn't a constant")
	end
	return fail(cursor, "'" .. text .. "' isn't part of a constant")
end

-- level: operators with a lower precedence aren't consumed
function expressions.read(cursor, types, level, depth)
	--: is(cursor, Cursor); is(types, Types); is(level, Number); is(depth, Number)
	--: returns(Optional(Value))
	local left = read_operand(cursor, types, depth)
	while left and not cursor.trouble do
		local operator = text_of(cursor)
		local own = LEVELS[operator]
		if own and own > level then
			cursor.at = cursor.at + 1
			local right = expressions.read(cursor, types, own, depth + 1)
			if not right then
				return nil
			elseif operator == "&&" then
				left = boolean(is_true(left) and is_true(right))
			elseif operator == "||" then
				left = boolean(is_true(left) or is_true(right))
			else
				left = binary(cursor, operator, left, right)
			end
		elseif operator == "?" and level == 0 then
			cursor.at = cursor.at + 1
			local yes = expressions.read(cursor, types, 0, depth + 1)
			expect(cursor, ":")
			local no = expressions.read(cursor, types, 0, depth + 1)
			if not yes or not no then
				return nil
			end
			if yes.kind == "integer" and no.kind == "integer" then
				yes, no = together(yes, no)
			end
			left = is_true(left) and yes or no
		else
			break
		end
	end
	return left
end

function expressions.evaluate(cursor, types)
	--: is(cursor, Cursor); is(types, Types)
	--: returns(Optional(Value))
	local value = expressions.read(cursor, types, 0, 0)
	if cursor.trouble then
		return nil
	end
	return value
end

expressions.Types = Types
return expressions
