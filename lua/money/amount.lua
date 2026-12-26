-- Amounts of money, exactly: never as a fraction, which computers can't hold.
--
--   Amount: units of the smallest part, of which 10^digits are one: 12.50 EUR has units 1250 and digits 2. currency: as ISO 4217 has it, "EUR", or another name of
--     what is counted, such as of a share. units can be negative
--   amount.of(currency, units, digits) -> an Amount with as few digits as are needed, but as many as its currency usually has
--   amount.read(currency, text) -> an Amount of "12.5" or "-1000.00", or nil and why not. Nothing but digits, "-" and one "."
--   amount.write(amount) -> "12.50 EUR"
--   amount.add(a, b), amount.is_same(a, b): a and b are of one currency; else nil, or false
--   amount.usual_digits(currency) -> a Number
local M = {}

--: Amount = { currency = String, units = Number, digits = Number }

-- ISO 4217, list one, where it isn't 2.
local DIGITS = { BIF = 0, CLP = 0, DJF = 0, GNF = 0, ISK = 0, JPY = 0, KMF = 0, KRW = 0, PYG = 0, RWF = 0, UGX = 0, UYI = 0, VND = 0, VUV = 0, XAF = 0, XOF = 0, XPF = 0, BHD = 3, IQD = 3, JOD = 3, KWD = 3, LYD = 3, OMR = 3, TND = 3, CLF = 4, UYW = 4 }
--: is(DIGITS, Map(String, Number))
-- What a number holds exactly.
local MOST = 2 ^ 53

function M.usual_digits(currency)
	--: is(currency, String)
	return DIGITS[currency] or 2
end
--: is_function(M.usual_digits, { String }, { Number })

function M.of(currency, units, digits)
	--: is(currency, String)
	--: is(units, Number)
	--: is(digits, Number)
	local usual = M.usual_digits(currency)
	while digits > usual and units % 10 == 0 do units, digits = units / 10, digits - 1 end
	while digits < usual do units, digits = units * 10, digits + 1 end
	assert(units % 1 == 0 and math.abs(units) < MOST, "an amount is a whole number of units that isn't too large")
	return { currency = currency, units = units, digits = digits }
end
--: is_function(M.of, { String, Number, Number }, { Amount })

function M.read(currency, text)
	--: is(currency, String)
	--: is(text, String)
	local sign, whole, rest = text:match("^([+-]?)(%d+)%.?(%d*)$")
	if not whole or not rest then return nil, ("%q isn't an amount"):format(text) end
	rest = rest:gsub("0+$", "")
	if #(whole:gsub("^0+", "")) + math.max(#rest, 4) > 15 then return nil, ("%q is too large or too exact"):format(text) end
	return M.of(currency, (tonumber(whole .. rest) or 0) * (sign == "-" and -1 or 1), #rest)
end
--: is_function(M.read, { String, String }, { Optional(Amount), Optional(String) })

function M.write(amount)
	--: is(amount, Amount)
	local digits = ("%.0f"):format(math.abs(amount.units))
	digits = ("0"):rep(amount.digits + 1 - #digits) .. digits
	return (amount.units < 0 and "-" or "") .. digits:sub(1, #digits - amount.digits) .. (amount.digits > 0 and "." .. digits:sub(-amount.digits) or "") .. " " .. amount.currency
end
--: is_function(M.write, { Amount }, { String })

function M.add(a, b)
	--: is(a, Amount)
	--: is(b, Amount)
	if a.currency ~= b.currency then return nil end
	local digits = math.max(a.digits, b.digits)
	return M.of(a.currency, a.units * 10 ^ (digits - a.digits) + b.units * 10 ^ (digits - b.digits), digits)
end
--: is_function(M.add, { Amount, Amount }, { Optional(Amount) })

function M.is_same(a, b)
	--: is(a, Amount)
	--: is(b, Amount)
	local digits = math.max(a.digits, b.digits)
	return a.currency == b.currency and a.units * 10 ^ (digits - a.digits) == b.units * 10 ^ (digits - b.digits)
end
--: is_function(M.is_same, { Amount, Amount }, { Boolean })

return M
