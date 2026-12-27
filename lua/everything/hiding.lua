-- "Hide all windows": the desktop takes the app's windows away and brings them back as they were, and what plays is paused meanwhile if the settings say so.
--
--   hiding.new({ set_hidden, stage, sound }) -> Hiding
--     set_hidden(is_hidden, done): the system's (linux.desktops' set_hidden); nil: this system has none
--     stage: everything.one_playing's. sound(): the setting sound.while_windows_hidden, "play" or "pause"
--   Hiding.set(is_hidden, done): done(true), or done(false, why); why: for a person, as the end of "Can't hide windows: "; nil: unknown
local one_playing = require("everything.one_playing")

local M = {}

--: local Done = Function({ Boolean, Optional(String) }, {})
--: Options = {
--:   set_hidden = Optional(Function({ Boolean, Done }, {})),
--:   stage = one_playing.Stage,
--:   sound = Function({}, { String }),
--: }
--: Hiding = {
--:   set = Function({ Boolean, Done }, {}),
--: }

function M.new(o)
	--: is(o, Options)
	-- Plays again what was paused for hiding.
	local resume = nil --: is(resume, Optional(Function({}, {})))
	local own = { set = function(is_hidden, done)
		local set = o.set_hidden
		if not set then return done(false, "not supported on this system") end
		set(is_hidden, function(ok, why)
			--: is(ok, Boolean); is(why, Optional(String))
			if ok then
				local go_on = resume
				resume = nil
				if is_hidden and o.sound() == "pause" then resume = o.stage.pause_all() elseif not is_hidden and go_on then go_on() end
			end
			done(ok, why)
		end)
	end } --: is(own, Hiding)
	return own
end
--: is_function(M.new, { Options }, { Hiding })

return M
