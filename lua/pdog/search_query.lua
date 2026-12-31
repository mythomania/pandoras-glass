-- What the user types to search files, as conditions (search.property). Words have to occur in any property. A property name with a colon looks in that one only: camera:x100, prompt:"golden hour", taken:2024-07.
--
--   typed_search(text, kind_of) -> conditions, List(String): the texts to look for, for showing where they are
--     taken: a year, month or day. It means the local time where the picture was taken
--     length, width, height, fps: of a film (video.container_metadata): a number. length:10min.. length:<90s length:1:30..2:00 width:1920 fps:>50
--       A length is in seconds, with "min" or "h" behind it in these, or as on a clock. codec: of its pictures or its sound
--     Each of these, and a set property whose kind is a number or a date, can be compared, in the one way that search.property_type's `compared` reads: two with ".."
--       between, one of which can be left out, or one behind >, >=, < or <=. > and < don't have what is typed in them: length:>90s finds nothing that length:90s finds
--     Without a value, such as "camera:", it finds all files that have the property.
--     Any other name with a colon is the property that is called so, as it is typed: tag:blue, for:harbor, for:"the harbor project". A property of any name can be set on a thing
--       (search.editable_properties), so the names can't be listed here. What begins with a slash behind the colon, such as an address (https://…), is a normal word
--     kind_of(name) -> the kind that is declared for such a name (search.property_type), whose values are then compared as it says: rating:>3, due:2026-12, done:yes; nil: all are texts
local property = require("search.property")
local property_kind = require("search.property_type")

local typed_names = require("pdog.query_tokens")

-- The names that can be typed, and where a name, its colon and its value are in a text, are in pdog.query_tokens.
local NAMES, NUMBERS = typed_names.texts, typed_names.numbers

local UNITS = { [""] = 1, s = 1, sec = 1, min = 60, m = 60, h = 3600 } --: is(UNITS, Map(String, Number))

-- "90", "90s", "10min", "1.5h", "1:30", "1:02:03" -> seconds; without a unit, the number as it is.
local function amount(text)
	--: is(text, String)
	--: returns(Optional(Number))
	local hours, minutes, seconds = text:match("^(%d+):(%d%d):(%d%d)$")
	if hours then return (tonumber(hours) or 0) * 3600 + (tonumber(minutes) or 0) * 60 + (tonumber(seconds) or 0) end
	minutes, seconds = text:match("^(%d+):(%d%d)$")
	if minutes then return (tonumber(minutes) or 0) * 60 + (tonumber(seconds) or 0) end
	local number, unit = text:match("^(%d+%.?%d*)(%a*)$")
	local times = UNITS[(unit or ""):lower()]
	local n = tonumber(number or "")
	return n and times and n * times or nil
end

-- Comparisons are read in one place, for these and for the properties that people set (search.property_type's `compared`): a typed number stands for itself and
-- what is within its slack of it.
local function measured(key, value)
	--: is(key, String); is(value, String)
	--: returns(Optional(List(property.Condition)))
	local known = NUMBERS[key]
	local bounds = known and property_kind.parse_comparison(value, function(text)
		--: is(text, String)
		local n = amount(text)
		if not n or not known then return nil, nil end
		return n - known.slack, n + known.slack
	end)
	return known and bounds and property_kind.number_conditions_from_bounds(known.name, bounds) or nil
end

local function taken(value)
	--: is(value, String)
	--: returns(Optional(List(property.Condition)))
	local name, bounds = NAMES.taken, property_kind.parse_comparison(value, property_kind.parse_utc_date_range)
	return name and bounds and property_kind.time_conditions_from_bounds(name, bounds) or nil
end

return function(text, kind_of)
	--: is(text, String); is(kind_of, Optional(Function({ String }, { Optional(property_kind.PropertyType) })))
	local out, said = {}, {} --: is(out, List(property.Condition)); is(said, List(String))
	for _, piece in ipairs(typed_names.tokenize(text)) do
		local typed = piece.typed
		local key = typed and typed:find("^%a+$") and typed:lower() or ""
		local name = NAMES[key] or NUMBERS[key] and NUMBERS[key].name or key == "codec" and "video_codec" or typed
		local wanted = piece.value
		local own = nil --: is(own, Optional(property.Condition))
		local kind = name and wanted ~= "" and not NAMES[key] and not NUMBERS[key] and key ~= "codec" and kind_of and kind_of(name) or nil
		local of_kind = kind and name and property_kind.conditions_from_search_value(kind, name, wanted) or nil
		if of_kind then
			for i, one in ipairs(of_kind) do if i == 1 then own = one else out[#out + 1] = one end end
			said[#said + 1] = wanted
		elseif name and wanted == "" then own = { discriminator = "has", name = name }
		elseif name == NAMES.taken or NUMBERS[key] then
			-- A comparison can be two conditions.
			for i, one in ipairs(NUMBERS[key] and measured(key, wanted) or taken(wanted) or {}) do if i == 1 then own = one else out[#out + 1] = one end end
		elseif key == "codec" then
			own, said[#said + 1] = { discriminator = "any of", conditions = { { discriminator = "text has", name = "video_codec", text = wanted }, { discriminator = "text has", name = "audio_codec", text = wanted } } }, wanted
		elseif name then own, said[#said + 1] = { discriminator = "text has", name = name, text = wanted }, wanted end
		if own then out[#out + 1] = own
		else
			local word = text:sub(piece.from, piece.to - 1)
			out[#out + 1], said[#said + 1] = { discriminator = "text has", name = nil, text = word }, word
		end
	end
	return out, said
end
