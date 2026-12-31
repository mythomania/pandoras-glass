-- cable_lights(runner, look) -> the screens.screen_light.ScreenLights of monitors, which are told over their cable (DDC/CI) by ddcutil.
--
--   runner: runs ddcutil (repositories.command_queue). There is one for the whole computer: one monitor after the other is spoken to, as graphics cards have crashed from several at once
--   Listing them speaks to none: only what is asked of one is said to that one. So the list has also those that don't listen.
--   look(told): the monitors there are: linux.panels.cables. ddcutil would find them, too, but with three or more it speaks to all at the same time (ddcutil 3.0.2, base/parms.h,
--     DEFAULT_DDC_CHECK_ASYNC_THRESHOLD), so it's always told which one is meant
local ddcutil = require("commands.made.ddcutil")
local lights = require("screens.screen_light")
local results = require("results")
local running = require("repositories.command_queue")

--: DdcMonitor = { plug_name = String, screen_name = String, i2c_bus_number = Number }
--: DdcFeatureValue = { current = Number, max = Number }

-- MCCS 2.2, "Luminance" and "Contrast".
local BRIGHTNESS, CONTRAST = "10", "12"

return function(runner, list_monitors)
	--: is(runner, running.Runner)
	--: is(list_monitors, Function({ results.ResultCallback(List(DdcMonitor)) }, { results.Operation }))
	-- next(level): fails if the monitor doesn't have that.
	local function read(steps, cable, code, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(cable, DdcMonitor)
		--: is(code, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ DdcFeatureValue }, {}))
		--: returns()
		running.run_read_only(runner, steps, ddcutil.itself.call({ ddcutil.itself.terse(), ddcutil.itself.bus(tostring(cable.i2c_bus_number)), ddcutil.itself.raw("getvcp"), ddcutil.itself.raw(code) }), fail, function(output)
			local now, most = output:match("VCP " .. code .. " C (%d+) (%d+)")
			local own, all = tonumber(now), tonumber(most)
			if not own or not all or all <= 0 then return fail(results.failed(cable.screen_name .. " doesn't have this")) end
			next_({ current = own, max = all })
		end)
	end
	local function knob(cable, code)
		--: is(cable, DdcMonitor); is(code, String)
		--: returns(lights.ContrastControl)
		-- Known once it has been asked.
		local most = nil --: is(most, Optional(Number))
		--: is(cable, DdcMonitor)
		--: is(code, String)
		return { read_contrast = function(callback)
			--: is(callback, results.ResultCallback(Number))
			return running.queued(runner, function(steps, done)
				--: is(done, results.ResultCallback(Number))
				read(steps, cable, code, done, function(level)
					most = level.max
					done(results.success(level.current / level.max))
				end)
			end, callback)
		end, change_contrast = function(share, callback)
			--: is(share, Number)
			--: is(callback, results.ResultCallback(results.NoValue))
			if not (share >= 0 and share <= 1) then return results.deliver_later(runner.event_loop, callback, results.failed("this is from 0 to 1")) end
			return running.queued(runner, function(steps, done)
				--: is(done, results.ResultCallback(results.NoValue))
				local function set(all)
					--: is(all, Number)
					--: returns()
					running.run(runner, steps, ddcutil.itself.call({ ddcutil.itself.bus(tostring(cable.i2c_bus_number)), ddcutil.itself.raw("setvcp"), ddcutil.itself.raw(code), ddcutil.itself.raw(tostring(math.floor(share * all + 0.5))) }), done,
						function() done(results.success_without_value) end)
				end
				local known = most
				if known then return set(known) end
				read(steps, cable, code, done, function(level)
					most = level.max
					set(level.max)
				end)
			end, callback)
		end }
	end

	return { list = function(callback)
		--: is(callback, results.ResultCallback(List(lights.BrightnessControl)))
		return list_monitors(function(result)
			--: is(result, results.Result(List(DdcMonitor)))
			if result.discriminator ~= "done" then return callback(result) end
			local all = {} --: is(all, List(lights.BrightnessControl))
			for i, cable in ipairs(result.value) do
				local own = knob(cable, BRIGHTNESS)
				all[i] = { screen_name = cable.screen_name, plug_name = cable.plug_name, read_brightness = own.read_contrast, change_brightness = own.change_contrast, contrast_control = knob(cable, CONTRAST), subscribe_to_changes = nil }
			end
			callback(results.success(all))
		end)
	end }
end
