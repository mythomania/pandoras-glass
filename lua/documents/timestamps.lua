-- Reads and writes the times in documents: RFC 3339, also without a time or a time zone, which then is UTC.
local rfc3339 = require("services.rfc3339")

local M = {}

local floor = math.floor

function M.parse(text)
	--: is(text, String)
	--: returns(Optional(Number))
	if text:find("^%d%d%d%d%-%d%d%-%d%d$") then text = text .. "T00:00:00Z" elseif text:find("^%d%d%d%d%-%d%d%-%d%d[T ]%d%d:%d%d:%d%d%.?%d*$") then text = text .. "Z" end
	return rfc3339.unix_seconds_from_timestamp(text)
end

-- Returns the year, month and day.
-- Howard Hinnant, "chrono-Compatible Low-Level Date Algorithms", civil_from_days.
function M.date_from_days(days)
	--: is(days, Number)
	--: returns(Number, Number, Number)
	local z = days + 719468
	local era = floor(z / 146097)
	local doe = z - era * 146097
	local yoe = floor((doe - floor(doe / 1460) + floor(doe / 36524) - floor(doe / 146096)) / 365)
	local doy = doe - (365 * yoe + floor(yoe / 4) - floor(yoe / 100))
	local mp = floor((5 * doy + 2) / 153)
	local month = mp < 10 and mp + 3 or mp - 9
	return yoe + era * 400 + (month <= 2 and 1 or 0), month, doy - floor((153 * mp + 2) / 5) + 1
end

function M.serialize(unix_seconds)
	--: is(unix_seconds, Number)
	--: returns(String)
	local days = floor(unix_seconds / 86400)
	local seconds_of_day = floor(unix_seconds - days * 86400)
	local year, month, day = M.date_from_days(days)
	return ("%04d-%02d-%02dT%02d:%02d:%02dZ"):format(year, month, day, floor(seconds_of_day / 3600), floor(seconds_of_day / 60) % 60, seconds_of_day % 60)
end

return M
