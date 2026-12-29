-- Formats the names and values of any interface for display. The end of a name determines the unit of a number: size_bytes, changed_at_unix_seconds, read_bytes_per_second,
-- processor_share (1 is all of one, written as 100%). How long something plays is a clock: length_seconds is "1:02:03".
--
--   words.label(name): "changed_at_unix_seconds" -> "Changed at"
--   words.type(name): the display name of a type
--   words.line(text) -> its first line, without invisible characters, shortened to fit a table row
--   words.new({ zone, unix_time }) -> Words: of(name, value) -> the text for a simple value, or nil
local days = require("times.days")
local json = require("web.json")
local zones = require("times.zones")

local M = {}

--: local Json = json.Json
--: Options = { zone = zones.Zone, unix_time = Function({}, { Number }) }
--: Words = { of = Function({ String, Optional(Json) }, { Optional(String) }) }

local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
local UNITS = { "bytes", "kB", "MB", "GB", "TB", "PB" }
-- Longer ones first.
local ENDS = { "_bytes_per_second", "_unix_seconds", "_seconds", "_bytes", "_share", "_ms" }
local LINE = 160

function M.bytes(count)
	--: is(count, Number)
	local unit = 1
	while count >= 1000 and unit < #UNITS do count, unit = count / 1000, unit + 1 end
	return (unit > 1 and count < 100 and ("%.1f"):format(count) or ("%.0f"):format(count)) .. " " .. (UNITS[unit] or "")
end

local function seconds_text(count)
	--: is(count, Number)
	if count < 60 then return (count == math.floor(count) and ("%.0f"):format(count) or ("%.1f"):format(count)) .. " s" end
	local minutes = math.floor(count / 60)
	if minutes < 60 then return ("%d min %02d s"):format(minutes, math.floor(count % 60)) end
	return ("%d h %02d min"):format(math.floor(minutes / 60), minutes % 60)
end

function M.label(name)
	--: is(name, String)
	for _, one in ipairs(ENDS) do
		if name:sub(-#one) == one and #name > #one then
			name = name:sub(1, -#one - 1)
			break
		end
	end
	name = name:gsub("_", " ")
	return name:sub(1, 1):upper() .. name:sub(2)
end
--: is_function(M.label, { String }, { String })

-- "folders.folder.Subfolder" -> "Subfolder", "notes.notebook.OldVersion" -> "Old version"
function M.type(name)
	--: is(name, String)
	local own = (name:match("[^.]*$") or ""):gsub("(%l)(%u)", "%1 %2"):lower()
	return own:sub(1, 1):upper() .. own:sub(2)
end
--: is_function(M.type, { String }, { String })

function M.line(text)
	--: is(text, String)
	local first = text:match("^%s*([^\r\n]*)") or ""
	if #first > LINE then first = first:sub(1, LINE):gsub("[\192-\255]?[\128-\191]*$", "") .. "…" end
	if not json.is_utf8(first) then first = first:gsub("[\128-\255]", "?") end
	return (first:gsub("%c", " "))
end
--: is_function(M.line, { String }, { String })

function M.new(o)
	--: is(o, Options)
	local function time_text(at)
		--: is(at, Number)
		local day, hour, minute = days.parts(zones.clock(o.zone, at))
		local today = days.parts(zones.clock(o.zone, o.unix_time()))
		local clock = (" %02d:%02d"):format(hour, minute)
		if day.year == today.year and day.month == today.month and day.day == today.day then return "Today" .. clock end
		return ("%s %d, %d%s"):format(MONTHS[day.month] or "", day.day, day.year, clock)
	end
	return { of = function(name, value)
		if type(value) == "string" then return value end
		if type(value) == "boolean" then return value and "Yes" or "No" end
		if type(value) == "number" then
			if name:sub(-13) == "_unix_seconds" then return time_text(value) end
			if name:sub(-6) == "_bytes" then return M.bytes(value) end
			if name:sub(-17) == "_bytes_per_second" then return M.bytes(value) .. "/s" end
			-- Of one: 2 is two of them in full.
			if name:sub(-6) == "_share" then return json.number(math.floor(value * 1000 + 0.5) / 10) .. "%" end
			if name == "length_seconds" then
				local whole = math.floor(value + 0.5)
				local hours, minutes, seconds = math.floor(whole / 3600), math.floor(whole / 60) % 60, whole % 60
				return hours > 0 and ("%d:%02d:%02d"):format(hours, minutes, seconds) or ("%d:%02d"):format(minutes, seconds)
			end
			if name == "frames_per_second" then return json.number(math.floor(value * 100 + 0.5) / 100) .. " fps" end
			if name:sub(-8) == "_seconds" then return seconds_text(value) end
			if name:sub(-3) == "_ms" then return seconds_text(value / 1000) end
			return json.number(value)
		end
		return nil
	end }
end
--: is_function(M.new, { Options }, { Words })

return M
