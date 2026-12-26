-- Reads a text as a conversion between units: "5 km in mi", "72 F to C", "1.5 h in minutes", "3 * 12 in to cm".
--
--   units.reading -> a reading.Reading. The amount can be a calculation (readings.calculation). Between the units: in, to, as or =
-- Symbols are as written, so that "mm" and "Mm", "mb" and "MB" stay apart; names are in any case, with or without a plural s.
-- Gallons, quarts, pints, cups, fluid ounces and spoons are the US customary ones. Ton and "t" are 1000 kg. Prefixes of bytes: kB is 1000, KiB is 1024 (IEC 80000-13).
local calculation = require("readings.calculation")
local readings = require("readings.reading")

local M = {}

-- Each unit: its kind, and how many of the kind's base unit one is. offset: added after that, for temperatures.
--: Unit = { kind = String, by = Number, offset = Optional(Number), shown = String }
local by_symbol, by_name = {}, {} --: is(by_symbol, Map(String, Unit)); is(by_name, Map(String, Unit))

local function add(kind, by, offset, symbols, names)
	--: is(kind, String); is(by, Number); is(offset, Optional(Number)); is(symbols, List(String)); is(names, List(String))
	local unit = { kind = kind, by = by, offset = offset, shown = symbols[1] or names[1] or "" } --: is(unit, Unit)
	for _, one in ipairs(symbols) do by_symbol[one] = unit end
	for _, one in ipairs(names) do by_name[one] = unit end
end
--: is_function(add, { String, Number, Optional(Number), List(String), List(String) }, {})

add("length", 1, nil, { "m" }, { "meter", "metre" })
add("length", 1000, nil, { "km" }, { "kilometer", "kilometre" })
add("length", 0.01, nil, { "cm" }, { "centimeter", "centimetre" })
add("length", 0.001, nil, { "mm" }, { "millimeter", "millimetre" })
add("length", 1e-6, nil, { "µm", "um" }, { "micrometer", "micrometre", "micron" })
add("length", 1e-9, nil, { "nm" }, { "nanometer", "nanometre" })
add("length", 1609.344, nil, { "mi" }, { "mile" })
add("length", 0.9144, nil, { "yd" }, { "yard" })
add("length", 0.3048, nil, { "ft", "'" }, { "foot", "feet" })
add("length", 0.0254, nil, { "in", "\"" }, { "inch", "inches" })
add("length", 1852, nil, { "nmi" }, { "nautical mile" })
add("mass", 1, nil, { "kg" }, { "kilogram", "kilo" })
add("mass", 0.001, nil, { "g" }, { "gram" })
add("mass", 1e-6, nil, { "mg" }, { "milligram" })
add("mass", 1000, nil, { "t" }, { "ton", "tonne" })
add("mass", 0.45359237, nil, { "lb", "lbs" }, { "pound" })
add("mass", 0.028349523125, nil, { "oz" }, { "ounce" })
add("mass", 6.35029318, nil, { "st" }, { "stone" })
add("time", 1, nil, { "s" }, { "second", "sec" })
add("time", 0.001, nil, { "ms" }, { "millisecond" })
add("time", 60, nil, { "min" }, { "minute" })
add("time", 3600, nil, { "h" }, { "hour", "hr" })
add("time", 86400, nil, { "d" }, { "day" })
add("time", 604800, nil, { "wk" }, { "week" })
-- A year of 365.25 days, as astronomers count it.
add("time", 31557600, nil, { "yr", "a" }, { "year" })
add("temperature", 1, 0, { "K" }, { "kelvin" })
add("temperature", 1, 273.15, { "°C", "C" }, { "celsius" })
add("temperature", 5 / 9, 459.67 * 5 / 9, { "°F", "F" }, { "fahrenheit" })
add("volume", 1, nil, { "l", "L" }, { "liter", "litre" })
add("volume", 0.001, nil, { "ml", "mL" }, { "milliliter", "millilitre" })
add("volume", 1000, nil, { "m3", "m³" }, { "cubic meter", "cubic metre" })
add("volume", 3.785411784, nil, { "gal" }, { "gallon" })
add("volume", 0.946352946, nil, { "qt" }, { "quart" })
add("volume", 0.473176473, nil, { "pt" }, { "pint" })
add("volume", 0.2365882365, nil, {}, { "cup" })
add("volume", 0.0295735295625, nil, { "floz" }, { "fluid ounce" })
add("volume", 0.01478676478125, nil, { "tbsp" }, { "tablespoon" })
add("volume", 0.00492892159375, nil, { "tsp" }, { "teaspoon" })
add("area", 1, nil, { "m2", "m²" }, { "square meter", "square metre" })
add("area", 1e6, nil, { "km2", "km²" }, { "square kilometer", "square kilometre" })
add("area", 10000, nil, { "ha" }, { "hectare" })
add("area", 4046.8564224, nil, { "ac" }, { "acre" })
add("area", 0.09290304, nil, { "ft2", "ft²", "sqft" }, { "square foot", "square feet" })
add("area", 2589988.110336, nil, { "mi2", "mi²" }, { "square mile" })
add("speed", 1, nil, { "m/s" }, {})
add("speed", 1 / 3.6, nil, { "km/h", "kph" }, {})
add("speed", 0.44704, nil, { "mph" }, {})
add("speed", 1852 / 3600, nil, { "kn", "kt" }, { "knot" })
add("data", 1, nil, { "B" }, { "byte" })
add("data", 0.125, nil, { "bit", "b" }, {})
add("data", 1e3, nil, { "kB", "KB" }, { "kilobyte" })
add("data", 1e6, nil, { "MB" }, { "megabyte" })
add("data", 1e9, nil, { "GB" }, { "gigabyte" })
add("data", 1e12, nil, { "TB" }, { "terabyte" })
add("data", 2 ^ 10, nil, { "KiB" }, { "kibibyte" })
add("data", 2 ^ 20, nil, { "MiB" }, { "mebibyte" })
add("data", 2 ^ 30, nil, { "GiB" }, { "gibibyte" })
add("data", 2 ^ 40, nil, { "TiB" }, { "tebibyte" })
add("energy", 1, nil, { "J" }, { "joule" })
add("energy", 1000, nil, { "kJ" }, { "kilojoule" })
add("energy", 4.184, nil, { "cal" }, { "calorie" })
add("energy", 4184, nil, { "kcal" }, { "kilocalorie" })
add("energy", 3600, nil, { "Wh" }, { "watt hour" })
add("energy", 3.6e6, nil, { "kWh" }, { "kilowatt hour" })
add("power", 1, nil, { "W" }, { "watt" })
add("power", 1000, nil, { "kW" }, { "kilowatt" })
-- Mechanical horsepower, 550 foot-pounds a second.
add("power", 745.69987158227022, nil, { "hp" }, { "horsepower" })
add("pressure", 1, nil, { "Pa" }, { "pascal" })
add("pressure", 100, nil, { "hPa", "mbar" }, { "hectopascal", "millibar" })
add("pressure", 1000, nil, { "kPa" }, { "kilopascal" })
add("pressure", 1e5, nil, { "bar" }, {})
add("pressure", 101325, nil, { "atm" }, { "atmosphere" })
add("pressure", 6894.757293168, nil, { "psi" }, {})
add("angle", 1, nil, { "rad" }, { "radian" })
add("angle", math.pi / 180, nil, { "deg", "°" }, { "degree" })

local function unit_of(text)
	--: is(text, String)
	local name = text:lower()
	return by_symbol[text] or by_name[name] or by_name[name:gsub("s$", "")]
end
--: is_function(unit_of, { String }, { Optional(Unit) })

local reading = { read = function(text)
	local s = text:match("^%s*(.-)%s*$") or text
	local at = 1
	-- "in" is a unit as well, so every place where the two sides could part is tried.
	while true do
		local from, to = s:find("%s+in%s+", at)
		for _, word in ipairs({ "to", "as", "=" }) do
			local f, t = s:find("%s+" .. word .. "%s+", at)
			if f and (not from or f < from) then from, to = f, t end
		end
		if not from or not to then return {} end
		local left, into = s:sub(1, from - 1), unit_of(s:sub(to + 1))
		-- The unit is what follows the amount: after its last digit or bracket, as no unit begins with one.
		local amount, name = left:match("^(.*[%d%)%.])%s*(%D-)$")
		local of = name and unit_of(name)
		local value = amount and calculation.value(amount)
		if value and of and into and of.kind == into.kind and of ~= into then
			local result = (value * of.by + (of.offset or 0) - (into.offset or 0)) / into.by
			if result == result and math.abs(result) ~= math.huge then return { { is = "answer", text = calculation.shown(result) .. " " .. into.shown, note = calculation.shown(value) .. " " .. of.shown .. " =" } } end
		end
		at = to
	end
end } --: is(reading, readings.Reading)
M.reading = reading

return M
