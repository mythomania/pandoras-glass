-- What the user types to search files, as conditions (finding.property). Words have to occur in any property. A property name with a colon looks in that one only: camera:x100, prompt:"golden hour", taken:2024-07.
--
--   typed_search(text, kind_of) -> conditions, List(String): the texts to look for, for showing where they are
--     taken: a year, month or day. It means the local time where the picture was taken
--     length, width, height, fps: of a film (film.facts): a number. length:10min.. length:<90s length:1:30..2:00 width:1920 fps:>50
--       A length is in seconds, with "min" or "h" behind it in these, or as on a clock. codec: of its pictures or its sound
--     Each of these, and a set property whose kind is a number or a date, can be compared, in the one way that finding.property_kind's `compared` reads: two with ".."
--       between, one of which can be left out, or one behind >, >=, < or <=. > and < don't have what is typed in them: length:>90s finds nothing that length:90s finds
--     Without a value, such as "camera:", it finds all files that have the property.
--     Any other name with a colon is the property that is called so, as it is typed: tag:blue, for:harbor, for:"the harbor project". A property of any name can be set on a thing
--       (finding.settable), so the names can't be listed here. What begins with a slash behind the colon, such as an address (https://…), is a normal word
--     kind_of(name) -> the kind that is declared for such a name (finding.property_kind), whose values are then compared as it says: rating:>3, due:2026-12, done:yes; nil: all are texts
local property = require("finding.property")
local property_kind = require("finding.property_kind")

-- A name that can be typed is another line here. All of these come from picture.metadata.interpreting.
local NAMES = { camera = "camera", lens = "lens", prompt = "prompt", model = "model", author = "author", keyword = "keywords", keywords = "keywords", description = "description", software = "software", taken = "taken_at",
	-- Of weights.reading.
	architecture = "architecture", quantization = "quantization", base = "base_model", format = "format",
	-- Of executables.reading.
	interpreter = "interpreter", subsystem = "subsystem", product = "product", company = "company", version = "version", signed = "signed_by" } --: is(NAMES, Map(String, String))

-- Numbers of film.facts. slack: how far from a single typed number it may be.
local NUMBERS = { length = { name = "length_seconds", slack = 0.5 }, width = { name = "width_px", slack = 0 }, height = { name = "height_px", slack = 0 }, fps = { name = "frames_per_second", slack = 0.5 },
	parameters = { name = "parameter_count", slack = 0 }, context = { name = "context_length_tokens", slack = 0 }, rank = { name = "network_rank", slack = 0 } } --: is(NUMBERS, Map(String, { name = String, slack = Number }))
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

-- Comparisons are read in one place, for these and for the properties that people set (finding.property_kind's `compared`): a typed number stands for itself and
-- what is within its slack of it.
local function measured(key, value)
	--: is(key, String); is(value, String)
	local known = NUMBERS[key]
	local bounds = known and property_kind.compared(value, function(text)
		--: is(text, String)
		local n = amount(text)
		if not n or not known then return nil, nil end
		return n - known.slack, n + known.slack
	end)
	return known and bounds and property_kind.numbers(known.name, bounds) or nil
end
--: is_function(measured, { String, String }, { Optional(List(property.Condition)) })

local function taken(value)
	--: is(value, String)
	local name, bounds = NAMES.taken, property_kind.compared(value, property_kind.span)
	return name and bounds and property_kind.times(name, bounds) or nil
end
--: is_function(taken, { String }, { Optional(List(property.Condition)) })

return function(text, kind_of)
	--: is(text, String); is(kind_of, Optional(Function({ String }, { Optional(property_kind.Kind) })))
	local out, said, at = {}, {}, 1 --: is(out, List(property.Condition)); is(said, List(String))
	while true do
		local from = text:find("%S", at)
		if not from then return out, said end
		local typed_name, after = text:match("^(%a+):()", from)
		local key = type(typed_name) == "string" and typed_name:lower() or ""
		local name = NAMES[key] or NUMBERS[key] and NUMBERS[key].name or key == "codec" and "video_codec" or nil
		if not name then
			local own_name, own_after = text:match("^([%a_][%w_.%-]*):()", from)
			if type(own_name) == "string" and type(own_after) == "number" and text:sub(own_after, own_after) ~= "/" then name, after = own_name, own_after end
		end
		local begins = name and type(after) == "number" and after or from
		-- Quotes keep words together. The last one can be missing while it's typed.
		local value, stop = text:match('^"([^"]*)"?()', begins)
		if not name or type(value) ~= "string" then value, stop = text:match("^(%S*)()", begins) end
		local wanted = type(value) == "string" and value or ""
		at = type(stop) == "number" and stop or #text + 1
		local own = nil --: is(own, Optional(property.Condition))
		local kind = name and wanted ~= "" and not NAMES[key] and not NUMBERS[key] and key ~= "codec" and kind_of and kind_of(name) or nil
		local of_kind = kind and name and property_kind.conditions(kind, name, wanted) or nil
		if of_kind then
			for i, one in ipairs(of_kind) do if i == 1 then own = one else out[#out + 1] = one end end
			said[#said + 1] = wanted
		elseif name and wanted == "" then own = { is = "has", name = name }
		elseif name == NAMES.taken or NUMBERS[key] then
			-- A comparison can be two conditions.
			for i, one in ipairs(NUMBERS[key] and measured(key, wanted) or taken(wanted) or {}) do if i == 1 then own = one else out[#out + 1] = one end end
		elseif key == "codec" then
			own, said[#said + 1] = { is = "any of", conditions = { { is = "text has", name = "video_codec", text = wanted }, { is = "text has", name = "audio_codec", text = wanted } } }, wanted
		elseif name then own, said[#said + 1] = { is = "text has", name = name, text = wanted }, wanted end
		if own then out[#out + 1] = own
		else
			local word = text:sub(from, at - 1)
			out[#out + 1], said[#said + 1] = { is = "text has", name = nil, text = word }, word
		end
	end
end
