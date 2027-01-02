-- Implements screens.brightness_control for panels whose backlight the kernel controls, such as those of laptops.
local brightness_control = require("screens.brightness_control")
local results_from_bus_calls = require("services.results_from_bus_calls")
local dbus_service = require("dbus.service")
local logind_session = require("dbus.made.org_freedesktop_login1_Session")
local state_subscriptions = require("services.state_subscriptions")
local results = require("results")

local M = {}

-- name: the kernel's name of the backlight. plug_name: nil if the kernel doesn't say which screen it belongs to.
--: BacklightPanel = { name = String, plug_name = Optional(String), level = Number, max_level = Number }
-- Gets the name of a backlight and the new level, from 0 to its max_level.
--: SetBacklightLevel = Function({ String, Number, results.ResultCallback(results.NoValue) }, { results.Operation })

-- subscribe_to_changes: gets a function that is called when a panel may have changed, and returns one that ends this.
function M.create_brightness_controls(event_loop, list_panels, subscribe_to_changes, set_level)
	--: is(event_loop, results.EventLoop); is(set_level, SetBacklightLevel)
	--: is(list_panels, Function({ results.ResultCallback(List(BacklightPanel)) }, { results.Operation }))
	--: is(subscribe_to_changes, Function({ Function({}, {}) }, { Function({}, {}) }))
	--: returns(brightness_control.BrightnessControls)
	local function create_brightness_control(panel)
		--: is(panel, BacklightPanel)
		--: returns(brightness_control.BrightnessControl)
		local function read_brightness(callback)
			--: is(callback, results.ResultCallback(Number))
			--: returns(results.Operation)
			return list_panels(function(result)
				--: is(result, results.Result(List(BacklightPanel)))
				if result.discriminator ~= "done" then return callback(result) end
				for _, current_panel in ipairs(result.value) do
					if current_panel.name == panel.name then return callback(results.success(current_panel.level / current_panel.max_level)) end
				end
				callback(results.failed("it no longer exists"))
			end)
		end
		return {
			screen_name = panel.plug_name or panel.name, plug_name = panel.plug_name, contrast_control = nil, read_brightness = read_brightness,
			change_brightness = function(brightness, callback)
				--: is(brightness, Number); is(callback, results.ResultCallback(results.NoValue))
				if not (brightness >= 0 and brightness <= 1) then
					return results.deliver_later(event_loop, callback, results.failed("a brightness is from 0 to 1"))
				end
				return set_level(panel.name, math.floor(brightness * panel.max_level + 0.5), callback)
			end,
			subscribe_to_changes = function(listener)
				--: is(listener, results.EventListener(Number))
				return state_subscriptions.subscribe_to_state(event_loop, read_brightness, subscribe_to_changes, tostring, listener)
			end,
		}
	end
	return { list = function(callback)
		--: is(callback, results.ResultCallback(List(brightness_control.BrightnessControl)))
		return list_panels(function(result)
			--: is(result, results.Result(List(BacklightPanel)))
			if result.discriminator ~= "done" then return callback(result) end
			local controls = {} --: is(controls, List(brightness_control.BrightnessControl))
			for index, panel in ipairs(result.value) do controls[index] = create_brightness_control(panel) end
			callback(results.success(controls))
		end)
	end }
end

-- Sets levels by asking systemd, which lets whoever uses the computer do it.
-- session: an org.freedesktop.login1.Session. "/org/freedesktop/login1/session/auto" is the caller's own.
function M.create_logind_level_setter(session)
	--: is(session, dbus_service.ObjectProxy)
	--: returns(SetBacklightLevel)
	return function(panel_name, level, callback)
		--: is(panel_name, String); is(level, Number); is(callback, results.ResultCallback(results.NoValue))
		return results_from_bus_calls.start_operation_without_value(function(done)
			return logind_session.call.SetBrightness(session, "backlight", panel_name, level, { timeout_ms = results_from_bus_calls.CALL_TIMEOUT_MS }, done)
		end, callback)
	end
end

return M
