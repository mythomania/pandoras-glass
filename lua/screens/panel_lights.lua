-- panel_lights(tools, look, listen, change) -> the screens.screen_light.ScreenLights of the panels that the kernel dims, as those of laptops.
--
--   look(told): each that there is; listen(changed) -> stop: both are linux.panels'. change(name, level, told): sets it, in the panel's own steps. Whoever uses a computer may do that by
--     asking systemd: panel_lights.by_logind(session), a Change; session: the services.Object of a org.freedesktop.login1.Session, "/org/freedesktop/login1/session/auto" for one's own
local bus_outcomes = require("services.bus_outcomes")
local lights = require("screens.screen_light")
local logind_session = require("dbus.made.org_freedesktop_login1_Session")
local looked_again = require("services.polling")
local results = require("results")
local services = require("dbus.service")

local M = {}

-- plug_name: nil if the kernel doesn't say what it belongs to. level: of `most`
--: Panel = { name = String, plug_name = Optional(String), level = Number, max_level = Number }

function M.lights(tools, look, listen, change)
	--: is(tools, results.EventLoop)
	--: is(look, Function({ results.ResultCallback(List(Panel)) }, { results.Operation }))
	--: is(listen, Function({ Function({}, {}) }, { Function({}, {}) }))
	--: is(change, Function({ String, Number, results.ResultCallback(results.NoValue) }, { results.Operation }))
	--: returns(lights.ScreenLights)
	local function light_of(panel)
		--: is(panel, Panel)
		--: returns(lights.ScreenLight)
		local function find(callback)
			--: is(callback, results.ResultCallback(Number))
			--: returns(results.Operation)
			return look(function(result)
				--: is(result, results.Result(List(Panel)))
				if result.discriminator ~= "done" then return callback(result) end
				for _, one in ipairs(result.value) do if one.name == panel.name then return callback(results.success(one.level / one.max_level)) end end
				callback(results.failed("it no longer exists"))
			end)
		end
		return { screen_name = panel.plug_name or panel.name, plug_name = panel.plug_name, find_brightness = find, change_brightness = function(share, callback)
			--: is(share, Number)
			--: is(callback, results.ResultCallback(results.NoValue))
			if not (share >= 0 and share <= 1) then return results.deliver_later(tools, callback, results.failed("a brightness is from 0 to 1")) end
			return change(panel.name, math.floor(share * panel.max_level + 0.5), callback)
		end, contrast = nil, follow = function(follower)
			--: is(follower, results.EventListener(Number))
			return looked_again.follow(tools, find, listen, tostring, follower)
		end }
	end
	return { list = function(callback)
		--: is(callback, results.ResultCallback(List(lights.ScreenLight)))
		return look(function(result)
			--: is(result, results.Result(List(Panel)))
			if result.discriminator ~= "done" then return callback(result) end
			local all = {} --: is(all, List(lights.ScreenLight))
			for i, panel in ipairs(result.value) do all[i] = light_of(panel) end
			callback(results.success(all))
		end)
	end }
end

function M.by_logind(session)
	--: is(session, services.ObjectProxy)
	--: returns(Function({ String, Number, results.ResultCallback(results.NoValue) }, { results.Operation }))
	return function(name, level, callback)
		--: is(name, String)
		--: is(level, Number)
		--: is(callback, results.ResultCallback(results.NoValue))
		return bus_outcomes.tell_done(function(done) return logind_session.call.SetBrightness(session, "backlight", name, level, { timeout_ms = bus_outcomes.WITHIN_MS }, done) end, callback)
	end
end

return M
