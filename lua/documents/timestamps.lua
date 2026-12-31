-- Times as documents write them (RFC 3339, and without a zone, which then is UTC).
--
--   dates.read(text) -> seconds since 1970, or nil. dates.write(unix_seconds) -> "2026-01-03T10:00:00Z"
--   dates.civil(days) -> year, month, day of so many days after 1970-01-01
local rfc3339 = require("services.rfc3339")

local M = {}

local floor = math.floor

function M.read(text)
	--: is(text, String)
	--: returns(Optional(Number))
	if text:find("^%d%d%d%d%-%d%d%-%d%d$") then text = text .. "T00:00:00Z" elseif text:find("^%d%d%d%d%-%d%d%-%d%d[T ]%d%d:%d%d:%d%d%.?%d*$") then text = text .. "Z" end
	return rfc3339.unix_seconds_from_timestamp(text)
end

-- Howard Hinnant, "chrono-Compatible Low-Level Date Algorithms", civil_from_days.
function M.civil(days)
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

function M.write(unix_seconds)
	--: is(unix_seconds, Number)
	--: returns(String)
	local days = floor(unix_seconds / 86400)
	local left = floor(unix_seconds - days * 86400)
	local year, month, day = M.civil(days)
	return ("%04d-%02d-%02dT%02d:%02d:%02dZ"):format(year, month, day, floor(left / 3600), floor(left / 60) % 60, left % 60)
end

return M
