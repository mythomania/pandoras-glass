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
--: BacklightPanel = { name = String, plug_name = Optional(String), level = Number, max_level = Number }

function M.create_brightness_controls(event_loop, list_panels, subscribe_to_changes, set_level)
	--: is(event_loop, results.EventLoop)
	--: is(list_panels, Function({ results.ResultCallback(List(BacklightPanel)) }, { results.Operation }))
	--: is(subscribe_to_changes, Function({ Function({}, {}) }, { Function({}, {}) }))
	--: is(set_level, Function({ String, Number, results.ResultCallback(results.NoValue) }, { results.Operation }))
	--: returns(lights.BrightnessControls)
	local function light_of(panel)
		--: is(panel, BacklightPanel)
		--: returns(lights.BrightnessControl)
		local function find(callback)
			--: is(callback, results.ResultCallback(Number))
			--: returns(results.Operation)
			return list_panels(function(result)
				--: is(result, results.Result(List(BacklightPanel)))
				if result.discriminator ~= "done" then return callback(result) end
				for _, one in ipairs(result.value) do if one.name == panel.name then return callback(results.success(one.level / one.max_level)) end end
				callback(results.failed("it no longer exists"))
			end)
		end
		return { screen_name = panel.plug_name or panel.name, plug_name = panel.plug_name, read_brightness = find, change_brightness = function(share, callback)
			--: is(share, Number)
			--: is(callback, results.ResultCallback(results.NoValue))
			if not (share >= 0 and share <= 1) then return results.deliver_later(event_loop, callback, results.failed("a brightness is from 0 to 1")) end
			return set_level(panel.name, math.floor(share * panel.max_level + 0.5), callback)
		end, contrast_control = nil, subscribe_to_changes = function(follower)
			--: is(follower, results.EventListener(Number))
			return looked_again.follow(event_loop, find, subscribe_to_changes, tostring, follower)
		end }
	end
	return { list = function(callback)
		--: is(callback, results.ResultCallback(List(lights.BrightnessControl)))
		return list_panels(function(result)
			--: is(result, results.Result(List(BacklightPanel)))
			if result.discriminator ~= "done" then return callback(result) end
			local all = {} --: is(all, List(lights.BrightnessControl))
			for i, panel in ipairs(result.value) do all[i] = light_of(panel) end
			callback(results.success(all))
		end)
	end }
end

function M.create_logind_level_setter(session)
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
