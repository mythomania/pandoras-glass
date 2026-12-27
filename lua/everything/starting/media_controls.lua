-- Announces what plays to the desktop's media keys and "now playing" display (everything.mpris_service), where there is a session bus.
--
--   media_controls({ sys, stage, path_of }): stage: everything.one_playing's. path_of(at): everything.disk's
local mpris_service = require("everything.mpris_service")

return function(o)
	local sys, stage, path_of = o.sys, o.stage, o.path_of
	local open = sys.bus
	if not open then return end
	local tries = 0
	mpris_service.announce({ stage = stage, bus = function() return open("session") end, url_of = function(at)
		local path = path_of(at)
		-- RFC 8089, with all but RFC 3986's unreserved characters and "/" written as their bytes.
		return path and "file://" .. path:gsub("[^%w%-%._~/]", function(c) return ("%%%02X"):format(c:byte()) end) or nil
	end, soon = function(f) sys.wake(f, sys.now_ms()) end, instance = function()
		tries = tries + 1
		return ("%.0f"):format(sys.unix_time()) .. tries
	end })
end
