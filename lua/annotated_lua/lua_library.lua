-- What Lua and lua/sandbox.lua provide to every file, declared as our own functions are. Only the checker reads this file, see declared_library.lua; nobody runs it, so the functions
-- are empty. What isn't here is refused. Our files don't get `io`, `os`, `ffi` and the like at all.
--
-- A function that is declared several times has several signatures: the one with as many parameters as there are arguments is meant, and the first one where it's used as a value.
-- A letter stands for any type but nil, a different one for each call.
--
-- These types exist only here, as no value of ours is declared with them:
--   Top: anything, also nil       Ordered: numbers or strings, all of one kind
--   Reads(K, V): a table that is only read       Items(T): a list that is read and changed, but where nothing is removed
--   Iteration: what `pairs` and `ipairs` hand to `for`, and nobody else has
--   Written: what no value is, as only what is written in the call says what fits: the text of a format, or the literal and the class of `setmetatable`
--
-- What a signature can't say is in library.lua, with the reason.

-- The text of an error that `pcall` caught. Every file can name this type.
--: LuaErrorMessage = String; extends(LuaErrorMessage, String)

--: is(_VERSION, String)
--: is(math.huge, Number); is(math.pi, Number)

function assert(value)
	--: is(value, Optional(T))
	--: returns(T)
end
-- What a function gives can be handed over whole. message: never nil, as the error would be nil then; of a Number it makes a text.
function assert(value, message, ...)
	--: is(value, Optional(T)); is(message, OneOf(String, Number)); is(..., U)
	--: returns(T, OneOf(String, Number), Rest(U))
end

-- Only a text, as `pcall` would hand on anything else as it is.
function error(message, level)
	--: is(message, String); is(level, Optional(Number))
	--: returns()
end

function tostring(value)
	--: is(value, Top)
	--: returns(String)
end

function type(value)
	--: is(value, Top)
	--: returns(String)
end

function tonumber(value)
	--: is(value, Top)
	--: returns(Optional(Number))
end
function tonumber(value, base)
	--: is(value, OneOf(String, Number)); is(base, Optional(Number))
	--: returns(Optional(Number))
end

function next(table, key)
	--: is(table, Reads(K, V)); is(key, Optional(K))
	--: returns(K, V)
	--: returns(Nil, Nil)
end

function pairs(table)
	--: is(table, Reads(K, V))
	--: returns(Function({ Iteration, Optional(K) }, { K, V }, { Nil, Nil }), Iteration, Optional(K))
end

function ipairs(list)
	--: is(list, Reads(Number, T))
	--: returns(Function({ Iteration, Number }, { Number, T }, { Nil, Nil }), Iteration, Number)
end

-- The list can have gaps.
function unpack(list, first, last)
	--: is(list, Reads(Number, T)); is(first, Optional(Number)); is(last, Optional(Number))
	--: returns(Rest(Optional(T)))
end

function setmetatable(table, metatable)
	--: is(table, Written); is(metatable, Written)
	--: returns(Top)
end

-- body: only its first result is given on.
function pcall(body)
	--: is(body, Function({}, { T }))
	--: returns(True, T)
	--: returns(False, LuaErrorMessage)
end

function weak_map()
	--: returns(Map(K, V))
end

function create_step_function(body)
	--: is(body, Function({ Function({}, {}) }, {}))
	--: returns(Function({}, { Boolean }))
end

function string.byte(text)
	--: is(text, String)
	--: returns(Optional(Number))
end
function string.byte(text, position)
	--: is(text, String); is(position, Optional(Number))
	--: returns(Optional(Number))
end
function string.byte(text, first, last)
	--: is(text, String); is(first, Optional(Number)); is(last, Optional(Number))
	--: returns(Rest(Number))
end

function string.char(...)
	--: is(..., Number)
	--: returns(String)
end

-- The start and the end of what was found, and its captures: a String each, or the Number that `()` gives. Which of these is only known where the pattern is, see patterns.lua.
function string.find(text, pattern, start, is_plain)
	--: is(text, String); is(pattern, String); is(start, Optional(Number)); is(is_plain, Optional(Boolean))
	--: returns(Optional(Number), Optional(Number), Rest(OneOf(String, Number)))
end

-- A format that isn't known can want anything, so it has to be written in the call.
function string.format(format, ...)
	--: is(format, Written); is(..., Top)
	--: returns(String)
end

function string.gmatch(text, pattern)
	--: is(text, String); is(pattern, String)
	--: returns(Function({ Rest(Top) }, { Rest(OneOf(String, Number)) }))
end

function string.gsub(text, pattern, replacement, most)
	--: is(text, String); is(pattern, String); is(most, Optional(Number))
	--: is(replacement, OneOf(String, Number, Reads(OneOf(String, Number), OneOf(String, Number)), Function({ Rest(OneOf(String, Number)) }, { Optional(OneOf(String, Number)) })))
	--: returns(String, Number)
end

function string.len(text)
	--: is(text, String)
	--: returns(Number)
end

function string.lower(text)
	--: is(text, String)
	--: returns(String)
end

function string.match(text, pattern, start)
	--: is(text, String); is(pattern, String); is(start, Optional(Number))
	--: returns(Rest(OneOf(String, Number)))
end

function string.rep(text, count, separator)
	--: is(text, String); is(count, Number); is(separator, Optional(String))
	--: returns(String)
end

function string.reverse(text)
	--: is(text, String)
	--: returns(String)
end

function string.sub(text, first, last)
	--: is(text, String); is(first, Number); is(last, Optional(Number))
	--: returns(String)
end

function string.upper(text)
	--: is(text, String)
	--: returns(String)
end

-- It fails where it finds nil: at a gap, or if the range goes beyond the list.
function table.concat(list, separator, first, last)
	--: is(list, Reads(Number, OneOf(String, Number))); is(separator, Optional(String)); is(first, Optional(Number)); is(last, Optional(Number))
	--: returns(String)
end

function table.insert(list, item)
	--: is(list, Items(T)); is(item, T)
	--: returns()
end
function table.insert(list, position, item)
	--: is(list, Items(T)); is(position, Number); is(item, T)
	--: returns()
end

function table.move(source, first, last, target_first, target)
	--: is(source, Items(T)); is(first, Number); is(last, Number); is(target_first, Number); is(target, Optional(Items(T)))
	--: returns(Items(T))
end

function table.remove(list, position)
	--: is(list, List(T)); is(position, Optional(Number))
	--: returns(Optional(T))
end

function table.sort(list)
	--: is(list, Items(Ordered))
	--: returns()
end
function table.sort(list, is_before)
	--: is(list, Items(T)); is(is_before, Function({ T, T }, { Top }))
	--: returns()
end

function math.abs(number)
	--: is(number, Number)
	--: returns(Number)
end

function math.acos(cosine)
	--: is(cosine, Number)
	--: returns(Number)
end

function math.asin(sine)
	--: is(sine, Number)
	--: returns(Number)
end

function math.atan(tangent)
	--: is(tangent, Number)
	--: returns(Number)
end

function math.atan2(y, x)
	--: is(y, Number); is(x, Number)
	--: returns(Number)
end

function math.ceil(number)
	--: is(number, Number)
	--: returns(Number)
end

function math.cos(radians)
	--: is(radians, Number)
	--: returns(Number)
end

function math.cosh(number)
	--: is(number, Number)
	--: returns(Number)
end

function math.deg(radians)
	--: is(radians, Number)
	--: returns(Number)
end

function math.exp(exponent)
	--: is(exponent, Number)
	--: returns(Number)
end

function math.floor(number)
	--: is(number, Number)
	--: returns(Number)
end

-- The remainder has the sign of the dividend, unlike that of `%`.
function math.fmod(dividend, divisor)
	--: is(dividend, Number); is(divisor, Number)
	--: returns(Number)
end

-- The fraction and the exponent: number = fraction * 2 ^ exponent
function math.frexp(number)
	--: is(number, Number)
	--: returns(Number, Number)
end

function math.ldexp(fraction, exponent)
	--: is(fraction, Number); is(exponent, Number)
	--: returns(Number)
end

function math.log(number)
	--: is(number, Number)
	--: returns(Number)
end
function math.log(number, base)
	--: is(number, Number); is(base, Number)
	--: returns(Number)
end

function math.log10(number)
	--: is(number, Number)
	--: returns(Number)
end

function math.max(number, ...)
	--: is(number, Number); is(..., Number)
	--: returns(Number)
end

function math.min(number, ...)
	--: is(number, Number); is(..., Number)
	--: returns(Number)
end

-- The whole part and the fraction, both with the sign of the number
function math.modf(number)
	--: is(number, Number)
	--: returns(Number, Number)
end

function math.pow(base, exponent)
	--: is(base, Number); is(exponent, Number)
	--: returns(Number)
end

function math.rad(degrees)
	--: is(degrees, Number)
	--: returns(Number)
end

function math.sin(radians)
	--: is(radians, Number)
	--: returns(Number)
end

function math.sinh(number)
	--: is(number, Number)
	--: returns(Number)
end

function math.sqrt(number)
	--: is(number, Number)
	--: returns(Number)
end

function math.tan(radians)
	--: is(radians, Number)
	--: returns(Number)
end

function math.tanh(number)
	--: is(number, Number)
	--: returns(Number)
end

-- What these give is a whole number from -2 ^ 31 to 2 ^ 31 - 1.
function bit.arshift(number, count)
	--: is(number, Number); is(count, Number)
	--: returns(Number)
end

function bit.band(number, ...)
	--: is(number, Number); is(..., Number)
	--: returns(Number)
end

function bit.bnot(number)
	--: is(number, Number)
	--: returns(Number)
end

function bit.bor(number, ...)
	--: is(number, Number); is(..., Number)
	--: returns(Number)
end

function bit.bswap(number)
	--: is(number, Number)
	--: returns(Number)
end

function bit.bxor(number, ...)
	--: is(number, Number); is(..., Number)
	--: returns(Number)
end

function bit.lshift(number, count)
	--: is(number, Number); is(count, Number)
	--: returns(Number)
end

function bit.rol(number, count)
	--: is(number, Number); is(count, Number)
	--: returns(Number)
end

function bit.ror(number, count)
	--: is(number, Number); is(count, Number)
	--: returns(Number)
end

function bit.rshift(number, count)
	--: is(number, Number); is(count, Number)
	--: returns(Number)
end

function bit.tobit(number)
	--: is(number, Number)
	--: returns(Number)
end

function bit.tohex(number)
	--: is(number, Number)
	--: returns(String)
end
-- A negative count of digits gives capital letters.
function bit.tohex(number, digits)
	--: is(number, Number); is(digits, Number)
	--: returns(String)
end
