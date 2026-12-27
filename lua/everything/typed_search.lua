-- What the user types to search files, as conditions (finding.property). Words have to occur in any property. A property name with a colon looks in that one only: camera:x100, prompt:"golden hour", taken:2024-07.
--
--   typed_search(text, kind_of) -> conditions, List(String): the texts to look for, for showing where they are
--     taken: a year, month or day, or two of them with ".." between, one of which can be left out. It means the local time where the picture was taken
--     length, width, height, fps: of a film (film.facts): a number, two with ".." between, one of which can be left out, or one behind > or <. length:10min.. length:<90s length:1:30..2:00 width:1920 fps:>50
--       A length is in seconds, with "min" or "h" behind it in these, or as on a clock. codec: of its pictures or its sound
--     Without a value, such as "camera:", it finds all files that have the property.
--     Any other name with a colon is the property that is called so, as it is typed: tag:blue, for:harbor, for:"the harbor project". A property of any name can be set on a thing
--       (finding.settable), so the names can't be listed here. What begins with a slash behind the colon, such as an address (https://…), is a normal word
--     kind_of(name) -> the kind that is declared for such a name (finding.property_kind), whose values are then compared as it says: rating:>3, due:2026-12, done:yes; nil: all are texts
local days = require("times.days")
local property = require("finding.property")
local property_kind = require("finding.property_kind")

local typed_names = require("everything.typed_names")

-- The names that can be typed, and where a name, its colon and its value are in a text, are in everything.typed_names.
local NAMES, NUMBERS = typed_names.texts, typed_names.numbers

local DAY = 86400

local UNITS = { [""] = 1, s = 1, sec = 1, min = 60, m = 60, h = 3600 } --: is(UNITS, Map(String, Number))

-- "90", "90s", "10min", "1.5h", "1:30", "1:02:03" -> seconds; without a unit, the number as it is.
local function amount(text)
	--: is(text, String)
	local hours, minutes, seconds = text:match("^(%d+):(%d%d):(%d%d)$")
	if hours then return (tonumber(hours) or 0) * 3600 + (tonumber(minutes) or 0) * 60 + (tonumber(seconds) or 0) end
	minutes, seconds = text:match("^(%d+):(%d%d)$")
	if minutes then return (tonumber(minutes) or 0) * 60 + (tonumber(seconds) or 0) end
	local number, unit = text:match("^(%d+%.?%d*)(%a*)$")
	local times = UNITS[(unit or ""):lower()]
	local n = tonumber(number or "")
	return n and times and n * times or nil
end
--: is_function(amount, { String }, { Optional(Number) })

local function measured(key, value)
	--: is(key, String); is(value, String)
	local known = NUMBERS[key]
	if not known then return nil end
	local from, to = nil, nil --: is(from, Optional(Number)); is(to, Optional(Number))
	local first, last = value:match("^(.-)%.%.(.*)$")
	local sign, rest = value:match("^([<>]=?)(.+)$")
	if first and last then
		from, to = amount(first), amount(last)
		if first ~= "" and not from or last ~= "" and not to then return nil end
	elseif sign and rest then
		local n = amount(rest)
		if not n then return nil end
		if sign:sub(1, 1) == ">" then from = n else to = n end
	else
		local n = amount(value)
		if not n then return nil end
		from, to = n - known.slack, n + known.slack
	end
	if not from and not to then return nil end
	return { is = "number from to", name = known.name, from = from, to = to }
end
--: is_function(measured, { String, String }, { Optional(property.Condition) })

-- "2024", "2024-07" or "2024-07-04" -> its first second, and the first one after it, as Clocks; or nil.
local function span(text)
	--: is(text, String)
	local year, rest = text:match("^(%d%d%d%d)(.*)$")
	if not year or not rest then return nil, nil end
	local month, more = rest:match("^%-(%d%d?)(.*)$")
	local date = more and more:match("^%-(%d%d?)$")
	if rest ~= "" and not month or more and more ~= "" and not date then return nil, nil end
	local y, m = tonumber(year) or 0, tonumber(month or "") or 1
	local first = { year = y, month = m, day = tonumber(date or "") or 1 } --: is(first, days.Day)
	if not days.is_real(first) then return nil, nil end
	local from = days.number(first) * DAY
	if date then return from, from + DAY end
	local next_ = month and m < 12 and { year = y, month = m + 1, day = 1 } or { year = y + 1, month = 1, day = 1 } --: is(next_, days.Day)
	return from, days.number(next_) * DAY
end
--: is_function(span, { String }, { Optional(Number), Optional(Number) })

local function taken(value)
	--: is(value, String)
	local first, last = value:match("^(.-)%.%.(.*)$")
	local begins, ends = span(first or value)
	local _, late = span(last or "")
	if not first or not last then late = ends end
	if first and (first ~= "" and not begins or last ~= "" and not late) or not begins and not late then return nil end
	return { is = "time from before", name = NAMES.taken, from_unix_seconds = begins, before_unix_seconds = late }
end
--: is_function(taken, { String }, { Optional(property.Condition) })

return function(text, kind_of)
	--: is(text, String); is(kind_of, Optional(Function({ String }, { Optional(property_kind.Kind) })))
	local out, said = {}, {} --: is(out, List(property.Condition)); is(said, List(String))
	for _, piece in ipairs(typed_names.pieces(text)) do
		local typed = piece.typed
		local key = typed and typed:find("^%a+$") and typed:lower() or ""
		local name = NAMES[key] or NUMBERS[key] and NUMBERS[key].name or key == "codec" and "video_codec" or typed
		local wanted = piece.value
		local own = nil --: is(own, Optional(property.Condition))
		local kind = name and wanted ~= "" and not NAMES[key] and not NUMBERS[key] and key ~= "codec" and kind_of and kind_of(name) or nil
		local of_kind = kind and name and property_kind.conditions(kind, name, wanted) or nil
		if of_kind then
			for i, one in ipairs(of_kind) do if i == 1 then own = one else out[#out + 1] = one end end
			said[#said + 1] = wanted
		elseif name and wanted == "" then own = { is = "has", name = name }
		elseif name == NAMES.taken then own = taken(wanted)
		elseif NUMBERS[key] then own = measured(key, wanted)
		elseif key == "codec" then
			own, said[#said + 1] = { is = "any of", conditions = { { is = "text has", name = "video_codec", text = wanted }, { is = "text has", name = "audio_codec", text = wanted } } }, wanted
		elseif name then own, said[#said + 1] = { is = "text has", name = name, text = wanted }, wanted end
		if own then out[#out + 1] = own
		else
			local word = text:sub(piece.from, piece.to - 1)
			out[#out + 1], said[#said + 1] = { is = "text has", name = nil, text = word }, word
		end
	end
	return out, said
end
