-- The checks of plain values that wrappers.lua writes into each wrapper: numbers, flags and texts. Each raises an error at
-- the place that called the wrapper. label: which parameter, for the message.
local bit = require("bit")

local checks = {}

local function show(value)
	return type(value) == "number" and ("%.17g"):format(value) or type(value) == "string" and "a String" or type(value)
end

function checks.refuse(label, expected, value)
	--: is(label, String); is(expected, String)
	error(label .. ": " .. expected .. " expected, not " .. show(value), 4)
end
local refuse = checks.refuse

-- never?: whole numbers between lo and hi that aren't allowed, as { [number] = true }
function checks.whole(label, value, lo, hi, never)
	--: is(label, String); is(lo, Number); is(hi, Number); is(never, Optional(Map(Number, Boolean)))
	if type(value) ~= "number" or not (value >= lo and value <= hi and value % 1 == 0) then
		refuse(label, ("a whole number from %.17g to %.17g"):format(lo, hi), value)
	elseif never and never[value] then
		refuse(label, "a number that it allows", value)
	end
end

function checks.float(label, value, lo, hi)
	--: is(label, String); is(lo, Number); is(hi, Number)
	if type(value) ~= "number" then
		refuse(label, "a number", value)
	elseif not (value >= lo and value <= hi) and (lo > -math.huge or hi < math.huge) then
		refuse(label, ("a number from %.17g to %.17g"):format(lo, hi), value)
	end
end

-- values: { [value] = true }
function checks.choice(label, value, values)
	--: is(label, String); is(values, Map(Number, Boolean))
	if type(value) ~= "number" or not values[value] then
		refuse(label, "one of the values it allows", value)
	end
end

-- masks: what may be in it, each as a whole. required: what has to be. values: one of these has to be the rest
function checks.flags(label, value, masks, required, values)
	--: is(label, String); is(masks, List(Number)); is(required, Number); is(values, Map(Number, Boolean))
	-- `bit` can tell no more apart.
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
		refuse(label, "only the flags that it allows", value)
	elseif bit.band(value, required) ~= bit.tobit(required) then
		refuse(label, "flags that belong to it", value)
	end
end

function checks.boolean(label, value)
	--: is(label, String)
	if type(value) ~= "boolean" then
		refuse(label, "a Boolean", value)
	end
end

function checks.some(label, value, least, most)
	--: is(label, String); is(least, Number); is(most, Number)
	if type(value) ~= "table" or #value < least or #value > most then
		refuse(label, ("a List of %d to %d"):format(least, most), value)
	end
end

-- A String that C reads up to the first zero.
function checks.text(label, value)
	--: is(label, String); is(value, String)
	if type(value) ~= "string" then
		refuse(label, "a String", value)
	elseif value:find("\0", 1, true) then
		error(label .. ": a String without zero bytes expected, as C would take the first for its end", 3)
	end
end

-- A List of such Strings.
function checks.texts(label, value)
	--: is(label, String); is(value, List(String))
	if type(value) ~= "table" then
		refuse(label, "a List(String)", value)
	end
	for _, text in ipairs(value) do
		checks.text(label, text)
	end
end

-- What belongs to C, as Lua sees it: nothing can be done with it.
--: Address = {}

return checks
