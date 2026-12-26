-- What the user types to search files, as conditions (finding.property). Words have to occur in any property. A property name with a colon looks in that one only: camera:x100, prompt:"golden hour", taken:2024-07.
--
--   typed_search(text) -> conditions, List(String): the texts to look for, for showing where they are
--     taken: a year, month or day, or two of them with ".." between, one of which can be left out. It means the local time where the picture was taken
--     Without a value, such as "camera:", it finds all files that have the property. Anything else with a colon is a normal word
local days = require("times.days")
local property = require("finding.property")

-- A name that can be typed is another line here. All of these come from picture.metadata.interpreting.
local NAMES = { camera = "camera", lens = "lens", prompt = "prompt", model = "model", author = "author", keyword = "keywords", keywords = "keywords", description = "description", software = "software", taken = "taken_at" } --: is(NAMES, Map(String, String))

local DAY = 86400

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

return function(text)
	--: is(text, String)
	local out, said, at = {}, {}, 1 --: is(out, List(property.Condition)); is(said, List(String))
	while true do
		local from = text:find("%S", at)
		if not from then return out, said end
		local typed_name, after = text:match("^(%a+):()", from)
		local name = type(typed_name) == "string" and NAMES[typed_name:lower()] or nil
		local begins = name and type(after) == "number" and after or from
		-- Quotes keep words together. The last one can be missing while it's typed.
		local value, stop = text:match('^"([^"]*)"?()', begins)
		if not name or type(value) ~= "string" then value, stop = text:match("^(%S*)()", begins) end
		local wanted = type(value) == "string" and value or ""
		at = type(stop) == "number" and stop or #text + 1
		local own = nil --: is(own, Optional(property.Condition))
		if name and wanted == "" then own = { is = "has", name = name }
		elseif name == NAMES.taken then own = taken(wanted)
		elseif name then own, said[#said + 1] = { is = "text has", name = name, text = wanted }, wanted end
		if own then out[#out + 1] = own
		else
			local word = text:sub(from, at - 1)
			out[#out + 1], said[#said + 1] = { is = "text has", name = nil, text = word }, word
		end
	end
end
