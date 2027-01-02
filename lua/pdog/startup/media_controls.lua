-- Announces what plays to the desktop's media keys and "now playing" display (pdog.mpris_service), where there is a session bus.
--
--   media_controls({ stage, path_of, bus, wake, now_ms, now_unix_seconds })
--     stage: pdog.exclusive_playback's. path_of(at): pdog.disk's
--     bus(): a new connection to the session bus, as linux.system's bus("session"); nil: this system has none
--     wake(f, time), now_ms(), now_unix_seconds(): linux.system's
local mpris_service = require("pdog.mpris_service")
local one_playing = require("pdog.exclusive_playback")
local services = require("dbus.service")

--: Options = {
--:   stage = one_playing.Stage,
--:   path_of = Function({ String }, { Optional(String) }),
--:   bus = Optional(Function({}, { services.Bus })),
--:   wake = Function({ Function({}, {}), Optional(Number) }, {}),
--:   now_ms = Function({}, { Number }),
--:   now_unix_seconds = Function({}, { Number }),
--: }
--: is_data_type(Options)

return function(o)
	--: is(o, Options)
	local open = o.bus
	if not open then return end
	local tries = 0
	mpris_service.announce({ stage = o.stage, bus = open, url_of = function(at)
		local path = o.path_of(at)
		-- RFC 8089, with all but RFC 3986's unreserved characters and "/" written as their bytes.
		local url = path and path:gsub("[^%w%-%._~/]", function(c)
			--: is(c, String)
			return ("%%%02X"):format(c:byte() or 0)
		end)
		return url and "file://" .. url or nil
	end, soon = function(f) o.wake(f, o.now_ms()) end, instance = function()
		tries = tries + 1
		return ("%.0f"):format(o.now_unix_seconds()) .. tries
	end })
end
