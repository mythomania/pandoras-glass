-- panel_lights(tools, look, listen, change) -> the screens.screen_light.ScreenLights of the panels that the kernel dims, as those of laptops.
--
--   look(told): each that there is; listen(changed) -> stop: both are linux.panels'. change(name, level, told): sets it, in the panel's own steps. Whoever uses a computer may do that by
--     asking systemd: panel_lights.by_logind(session), a Change; session: the services.Object of a org.freedesktop.login1.Session, "/org/freedesktop/login1/session/auto" for one's own
local bus_outcomes = require("services.bus_outcomes")
local lights = require("screens.screen_light")
local logind_session = require("dbus.made.org_freedesktop_login1_Session")
local looked_again = require("services.looked_again")
local results = require("results")
local services = require("dbus.service")

local M = {}

-- plug_name: nil if the kernel doesn't say what it belongs to. level: of `most`
--: Panel = { name = String, plug_name = Optional(String), level = Number, most = Number }

function M.lights(tools, look, listen, change)
	--: is(tools, results.Tools)
	--: is(look, Function({ results.Told(List(Panel)) }, { results.Running }))
	--: is(listen, Function({ Function({}, {}) }, { Function({}, {}) }))
	--: is(change, Function({ String, Number, results.Told(results.Nothing) }, { results.Running }))
	local function light_of(panel)
		--: is(panel, Panel)
		local function find(told)
			--: is(told, results.Told(Number))
			return look(function(found)
				--: is(found, results.Result(List(Panel)))
				if found.is ~= "done" then return told(found) end
				for _, one in ipairs(found.value) do if one.name == panel.name then return told(results.done(one.level / one.most)) end end
				told(results.failed("it isn't there any more"))
			end)
		end
		--: is_function(find, { results.Told(Number) }, { results.Running })
		return { screen_name = panel.plug_name or panel.name, plug_name = panel.plug_name, find_brightness = find, change_brightness = function(share, told)
			--: is(share, Number)
			--: is(told, results.Told(results.Nothing))
			if not (share >= 0 and share <= 1) then return results.later(tools, told, results.failed("a brightness is from 0 to 1")) end
			return change(panel.name, math.floor(share * panel.most + 0.5), told)
		end, contrast = nil, follow = function(follower)
			--: is(follower, results.Follower(Number))
			return looked_again.follow(tools, find, listen, tostring, follower)
		end }
	end
	--: is_function(light_of, { Panel }, { lights.ScreenLight })
	return { list = function(told)
		--: is(told, results.Told(List(lights.ScreenLight)))
		return look(function(found)
			--: is(found, results.Result(List(Panel)))
			if found.is ~= "done" then return told(found) end
			local all = {} --: is(all, List(lights.ScreenLight))
			for i, panel in ipairs(found.value) do all[i] = light_of(panel) end
			told(results.done(all))
		end)
	end }
end
--: is_function(M.lights, { results.Tools, Function({ results.Told(List(Panel)) }, { results.Running }), Function({ Function({}, {}) }, { Function({}, {}) }), Function({ String, Number, results.Told(results.Nothing) }, { results.Running }) }, { lights.ScreenLights })

function M.by_logind(session)
	--: is(session, services.Object)
	return function(name, level, told)
		--: is(name, String)
		--: is(level, Number)
		--: is(told, results.Told(results.Nothing))
		return bus_outcomes.tell_done(function(done) return logind_session.call.SetBrightness(session, "backlight", name, level, { within = bus_outcomes.WITHIN_MS }, done) end, told)
	end
end
--: is_function(M.by_logind, { services.Object }, { Function({ String, Number, results.Told(results.Nothing) }, { results.Running }) })

return M
