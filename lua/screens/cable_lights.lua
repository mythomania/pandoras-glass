-- cable_lights(runner, look) -> the screens.screen_light.ScreenLights of monitors, which are told over their cable (DDC/CI) by ddcutil.
--
--   runner: runs ddcutil (repositories.command_queue). There is one for the whole computer: one monitor after the other is spoken to, as graphics cards have crashed from several at once
--   Listing them speaks to none: only what is asked of one is said to that one. So the list has also those that don't listen.
--   look(told): the monitors there are: linux.panels.cables. ddcutil would find them, too, but with three or more it speaks to all at the same time (ddcutil 3.0.2, base/parms.h,
--     DEFAULT_DDC_CHECK_ASYNC_THRESHOLD), so it's always told which one is meant
local ddcutil = require("commands.made.ddcutil")
local screen_light = require("screens.screen_light")
local results = require("results")
local command_queue = require("repositories.command_queue")

--: DdcMonitor = { plug_name = String, screen_name = String, i2c_bus_number = Number }
--: DdcFeatureValue = { current = Number, max = Number }

-- MCCS 2.2, "Luminance" and "Contrast".
local BRIGHTNESS, CONTRAST = "10", "12"

return function(runner, list_monitors)
	--: is(runner, command_queue.Runner)
	--: is(list_monitors, Function({ results.ResultCallback(List(DdcMonitor)) }, { results.Operation }))
	-- next(level): fails if the monitor doesn't have that.
	local function read_feature(steps, monitor, feature_code, on_error, on_value)
		--: is(steps, results.OperationSequence)
		--: is(monitor, DdcMonitor)
		--: is(feature_code, String)
		--: is(on_error, Function({ results.ErrorResult }, {}))
		--: is(on_value, Function({ DdcFeatureValue }, {}))
		--: returns()
		command_queue.run_read_only(runner, steps, ddcutil.itself.call({ ddcutil.itself.terse(), ddcutil.itself.bus(tostring(monitor.i2c_bus_number)), ddcutil.itself.raw("getvcp"), ddcutil.itself.raw(feature_code) }), on_error, function(output)
			local current_text, max_text = output:match("VCP " .. feature_code .. " C (%d+) (%d+)")
			local current, max = tonumber(current_text), tonumber(max_text)
			if not current or not max or max <= 0 then return on_error(results.failed(monitor.screen_name .. " doesn't have this")) end
			on_value({ current = current, max = max })
		end)
	end
	local function create_feature_control(monitor, feature_code)
		--: is(monitor, DdcMonitor); is(feature_code, String)
		--: returns(screen_light.ContrastControl)
		-- Known once it has been asked.
		local known_max = nil --: is(known_max, Optional(Number))
		--: is(monitor, DdcMonitor)
		--: is(feature_code, String)
		return { read_contrast = function(callback)
			--: is(callback, results.ResultCallback(Number))
			return command_queue.queued(runner, function(steps, done)
				--: is(done, results.ResultCallback(Number))
				read_feature(steps, monitor, feature_code, done, function(value)
					known_max = value.max
					done(results.success(value.current / value.max))
				end)
			end, callback)
		end, change_contrast = function(share, callback)
			--: is(share, Number)
			--: is(callback, results.ResultCallback(results.NoValue))
			if not (share >= 0 and share <= 1) then return results.deliver_later(runner.event_loop, callback, results.failed("this is from 0 to 1")) end
			return command_queue.queued(runner, function(steps, done)
				--: is(done, results.ResultCallback(results.NoValue))
				local function write_feature(max)
					--: is(max, Number)
					--: returns()
					command_queue.run(runner, steps, ddcutil.itself.call({ ddcutil.itself.bus(tostring(monitor.i2c_bus_number)), ddcutil.itself.raw("setvcp"), ddcutil.itself.raw(feature_code), ddcutil.itself.raw(tostring(math.floor(share * max + 0.5))) }), done,
						function() done(results.success_without_value) end)
				end
				local max = known_max
				if max then return write_feature(max) end
				read_feature(steps, monitor, feature_code, done, function(value)
					known_max = value.max
					write_feature(value.max)
				end)
			end, callback)
		end }
	end

	return { list = function(callback)
		--: is(callback, results.ResultCallback(List(screen_light.BrightnessControl)))
		return list_monitors(function(result)
			--: is(result, results.Result(List(DdcMonitor)))
			if result.discriminator ~= "done" then return callback(result) end
			local controls = {} --: is(controls, List(screen_light.BrightnessControl))
			for index, monitor in ipairs(result.value) do
				local brightness = create_feature_control(monitor, BRIGHTNESS)
				controls[index] = { screen_name = monitor.screen_name, plug_name = monitor.plug_name, read_brightness = brightness.read_contrast, change_brightness = brightness.change_contrast, contrast_control = create_feature_control(monitor, CONTRAST), subscribe_to_changes = nil }
			end
			callback(results.success(controls))
		end)
	end }
end
