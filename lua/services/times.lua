-- times.seconds(text) -> seconds since 1970 of a time as RFC 3339 has it, such as "2026-01-03T10:00:00.5+02:00", or nil
local http = require("net.http")

local M = {}

function M.seconds(text)
	--: is(text, String)
	local year, month, day, hour, minute, second, zone = text:match("^(%d%d%d%d)-(%d%d)-(%d%d)[Tt ](%d%d):(%d%d):(%d%d%.?%d*)([Zz+-].*)$")
	if not year or not month or not day or not hour or not minute or not second or not zone then return nil end
	local sign, hours, minutes = zone:match("^([+-])(%d%d):(%d%d)$")
	local off = sign and ((tonumber(hours or "") or 0) * 3600 + (tonumber(minutes or "") or 0) * 60) * (sign == "-" and -1 or 1) or 0
	return http.days(tonumber(year) or 1970, tonumber(month) or 1, tonumber(day) or 1) * 86400 + (tonumber(hour) or 0) * 3600 + (tonumber(minute) or 0) * 60 + (tonumber(second) or 0) - off
end
--: is_function(M.seconds, { String }, { Optional(Number) })

return M
