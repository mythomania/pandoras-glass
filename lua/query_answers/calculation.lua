-- Reads a text as a calculation: 3 * (4 + 5), 2^10, sqrt(2) / 2, 1.5e3 % 7, 0xff + 1.
--
--   calculation.reading -> a reading.Reading. A number alone isn't a calculation, nor is a text with anything that isn't part of one
--   calculation.value(text) -> the number, or nil; whether anything was computed, which a number alone isn't
--   calculation.shown(number) -> as people write it: whole numbers in full up to 2^53, others with 12 significant digits
-- Operators: + - * / % ^, with × ÷ · and − as they're typed elsewhere; ^ binds from the right and before a sign in front: -2^2 is -4.
-- Names: pi, e, tau; sqrt, cbrt, abs, floor, ceil, round, exp, ln, log (base 10), log2, sin, cos, tan, asin, acos, atan (in radians), min, max.
-- Numbers are binary floating point (IEEE 754 double), so 0.1 + 0.2 is shown as 0.3 only because of the 12 digits.
local readings = require("query_answers.query_answer")

local M = {}

local CONSTANTS = { pi = math.pi, tau = 2 * math.pi, e = math.exp(1) } --: is(CONSTANTS, Map(String, Number))
local ONE = { sqrt = math.sqrt, abs = math.abs, floor = math.floor, ceil = math.ceil, exp = math.exp, ln = function(x) return math.log(x) end, log = math.log10, sin = math.sin, cos = math.cos, tan = math.tan, asin = math.asin, acos = math.acos,
	atan = function(x) return math.atan(x) end, round = function(x) return math.floor(x + 0.5) end, cbrt = function(x) return x < 0 and -(-x) ^ (1 / 3) or x ^ (1 / 3) end, log2 = function(x) return math.log(x) / math.log(2) end }
--: is(ONE, Map(String, Function({ Number }, { Number })))
local SEVERAL = { min = math.min, max = math.max } --: is(SEVERAL, Map(String, Function({ Number, Number }, { Number })))
local SAME = { ["×"] = "*", ["·"] = "*", ["÷"] = "/", ["−"] = "-" } --: is(SAME, Map(String, String))

local function value_of(text)
	--: is(text, String)
	--: returns(Optional(Number), Boolean)
	local s = text
	for from, to in pairs(SAME) do s = s:gsub(from, to) end
	local at, computed = 1, false --: is(at, Number); is(computed, Boolean)
	local function skip() at = s:find("%S", at) or #s + 1 end
	local function take(sign)
		--: is(sign, String)
		--: returns(Boolean)
		skip()
		if s:sub(at, at) ~= sign then return false end
		at = at + 1
		return true
	end
	local sum = nil --: is(sum, Optional(Function({}, { Optional(Number) })))
	local sign = nil --: is(sign, Optional(Function({}, { Optional(Number) })))
	local function atom()
		--: returns(Optional(Number))
		skip()
		if take("(") then
			local inner = sum and sum()
			return inner and take(")") and inner or nil
		end
		local hex = s:match("^0[xX](%x+)", at)
		if hex then
			at = at + 2 + #hex
			return tonumber(hex, 16)
		end
		local digits = s:match("^%d+%.?%d*[eE][+-]?%d+", at) or s:match("^%d+%.?%d*", at) or s:match("^%.%d+[eE][+-]?%d+", at) or s:match("^%.%d+", at)
		if digits then
			at = at + #digits
			return tonumber(digits)
		end
		local name = s:match("^%a[%a%d]*", at)
		if not name then return nil end
		at = at + #name
		name = name:lower()
		local one, several = ONE[name], SEVERAL[name]
		if not one and not several then return CONSTANTS[name] end
		if not take("(") then return nil end
		local value = sum and sum()
		if not value then return nil end
		computed = true
		if one then return take(")") and one(value) or nil end
		while take(",") do
			local more = sum and sum()
			if not more or not several then return nil end
			value = several(value, more)
		end
		return take(")") and value or nil
	end
	local function power()
		--: returns(Optional(Number))
		local base = atom()
		if not base or not take("^") then return base end
		local exponent = sign and sign()
		computed = true
		return exponent and base ^ exponent
	end
	sign = function()
		if take("-") then
			local value = sign and sign()
			return value and -value
		end
		if take("+") then return sign and sign() end
		return power()
	end
	local function product()
		--: returns(Optional(Number))
		local value = sign and sign()
		while value do
			local by = take("*") and "*" or take("/") and "/" or take("%") and "%" or nil
			if not by then break end
			local other = sign and sign()
			if not other then return nil end
			computed = true
			if by == "*" then value = value * other elseif by == "/" then value = value / other else value = value % other end
		end
		return value
	end
	sum = function()
		local value = product()
		while value do
			local by = take("+") and 1 or take("-") and -1 or nil
			if not by then break end
			local other = product()
			if not other then return nil end
			computed = true
			value = value + by * other
		end
		return value
	end
	local value = sum()
	skip()
	if not value or at <= #s then return nil, false end
	return value, computed
end
M.value = value_of

local function shown(number)
	--: is(number, Number)
	--: returns(String)
	if number == math.floor(number) and math.abs(number) < 2 ^ 53 then return (string.format("%.0f", number):gsub("^%-0$", "0")) end
	return (string.format("%.12g", number))
end
M.format_number = shown

local reading = { read = function(text)
	local value, computed = value_of(text)
	-- Not a number: 0/0, or the root of something negative. Without end: 1/0.
	if not value or not computed or value ~= value or math.abs(value) == math.huge then return {} end
	return { { discriminator = "answer", text = shown(value), secondary_text = (text:match("^%s*(.-)%s*$") or text) .. " =" } }
end } --: is(reading, readings.AnswerProvider)
M.answer_provider = reading

return M
