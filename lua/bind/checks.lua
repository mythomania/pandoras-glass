-- Checks of plain values for the generated wrappers (wrappers.lua): numbers, flags and texts. Errors are raised at
-- the caller of the wrapper. label: the parameter, for the message.
local bit = require("bit")

local checks = {}

local function show(value)
	return type(value) == "number" and ("%.17g"):format(value) or type(value) == "string" and "a String" or type(value)
end

function checks.refuse(label, expected, value)
	--: is(label, String); is(expected, String)
	--: returns()
	error(label .. ": " .. expected .. " expected, not " .. show(value), 4)
end
local refuse = checks.refuse

-- never?: whole numbers between lo and hi that aren't allowed, as { [number] = true }
function checks.whole(label, value, lo, hi, never)
	--: is(label, String); is(lo, Number); is(hi, Number); is(never, Optional(Map(Number, Boolean)))
	--: returns()
	if type(value) ~= "number" or not (value >= lo and value <= hi and value % 1 == 0) then
		refuse(label, ("a whole number from %.17g to %.17g"):format(lo, hi), value)
	elseif never and never[value] then
		refuse(label, "an allowed number", value)
	end
end

function checks.float(label, value, lo, hi)
	--: is(label, String); is(lo, Number); is(hi, Number)
	--: returns()
	if type(value) ~= "number" then
		refuse(label, "a number", value)
	elseif not (value >= lo and value <= hi) and (lo > -math.huge or hi < math.huge) then
		refuse(label, ("a number from %.17g to %.17g"):format(lo, hi), value)
	end
end

-- values: { [value] = true }
function checks.choice(label, value, values)
	--: is(label, String); is(values, Map(Number, Boolean))
	--: returns()
	if type(value) ~= "number" or not values[value] then
		refuse(label, "one of the allowed values", value)
	end
end

-- masks: the allowed groups of bits, each only as a whole. required: bits that must be set. values: the remaining bits must equal one of these
function checks.flags(label, value, masks, required, values)
	--: is(label, String); is(masks, List(Number)); is(required, Number); is(values, Map(Number, Boolean))
	--: returns()
	-- `bit` only has 32 bits.
	if type(value) ~= "number" or not (value >= -2 ^ 31 and value < 2 ^ 32 and value % 1 == 0) then
		refuse(label, "a whole number of 32 bits", value)
		return
	end
	local seen = 0
	for index = 1, #masks do
		local mask = masks[index] or 0
		if bit.band(value, mask) == bit.tobit(mask) then
			seen = bit.bor(seen, mask)
		end
	end
	if not values[bit.band(value, bit.bnot(seen))] then
		refuse(label, "only allowed flags", value)
	elseif bit.band(value, required) ~= bit.tobit(required) then
		refuse(label, "all required flags", value)
	end
end

function checks.boolean(label, value)
	--: is(label, String)
	--: returns()
	if type(value) ~= "boolean" then
		refuse(label, "a Boolean", value)
	end
end

function checks.some(label, value, least, most)
	--: is(label, String); is(least, Number); is(most, Number)
	--: returns()
	if type(value) ~= "table" or #value < least or #value > most then
		refuse(label, ("a List of %d to %d"):format(least, most), value)
	end
end

-- A String that C reads up to the first zero.
function checks.text(label, value)
	--: is(label, String); is(value, String)
	--: returns()
	if type(value) ~= "string" then
		refuse(label, "a String", value)
	elseif value:find("\0", 1, true) then
		error(label .. ": a String without zero bytes expected, because C would treat the first one as its end", 3)
	end
end

-- A String with any content, for C that gets its length.
function checks.bytes(label, value, least)
	--: is(label, String); is(value, String); is(least, Number)
	--: returns()
	if type(value) ~= "string" then
		refuse(label, "a String", value)
	elseif #value < least then
		error(label .. ": a String of at least " .. least .. " bytes expected", 3)
	end
end

-- A List of such Strings.
function checks.texts(label, value)
	--: is(label, String); is(value, List(String))
	--: returns()
	if type(value) ~= "table" then
		refuse(label, "a List(String)", value)
	end
	for _, text in ipairs(value) do
		checks.text(label, text)
	end
end

-- How messages show opaque C values.
--: Address = {}

return checks
