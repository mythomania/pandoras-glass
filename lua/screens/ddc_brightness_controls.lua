-- Implements screens.brightness_control for monitors on a cable, which ddcutil controls over DDC/CI.
local brightness_control = require("screens.brightness_control")
local command_queue = require("repositories.command_queue")
local ddcutil = require("commands.made.ddcutil")
local results = require("results")

local M = {}

--: DdcMonitor = { plug_name = String, screen_name = String, i2c_bus_number = Number }
--: DdcFeatureValue = { current = Number, max = Number }
--: DdcFeatureControl = {
--:   read_level = results.ReadOnly(Function({ results.ResultCallback(Number) }, { results.Operation })),
--:   change_level = results.Idempotent(Function({ Number, results.ResultCallback(results.NoValue) }, { results.Operation })),
--: }

-- The feature codes of "Luminance" and "Contrast" in MCCS 2.2.
local BRIGHTNESS_CODE, CONTRAST_CODE = "10", "12"

local function read_feature(runner, steps, monitor, feature_code, on_error, on_value)
	--: is(runner, command_queue.Runner); is(steps, results.OperationSequence); is(monitor, DdcMonitor); is(feature_code, String)
	--: is(on_error, Function({ results.ErrorResult }, {})); is(on_value, Function({ DdcFeatureValue }, {}))
	--: returns()
	local command = ddcutil.itself.call({
		ddcutil.itself.terse(), ddcutil.itself.bus(tostring(monitor.i2c_bus_number)), ddcutil.itself.raw("getvcp"),
		ddcutil.itself.raw(feature_code),
	})
	command_queue.run_read_only(runner, steps, command, on_error, function(output)
		local current_text, max_text = output:match("VCP " .. feature_code .. " C (%d+) (%d+)")
		local current, max = tonumber(current_text), tonumber(max_text)
		if not current or not max or max <= 0 then return on_error(results.failed(monitor.screen_name .. " doesn't have this")) end
		on_value({ current = current, max = max })
	end)
end

-- Levels are from 0 to 1.
local function create_feature_control(runner, monitor, feature_code)
	--: is(runner, command_queue.Runner); is(monitor, DdcMonitor); is(feature_code, String)
	--: returns(DdcFeatureControl)
	-- nil until the monitor has been asked.
	local known_max = nil --: is(known_max, Optional(Number))
	return { read_level = function(callback)
		--: is(callback, results.ResultCallback(Number))
		return command_queue.queued(runner, function(steps, done)
			--: is(done, results.ResultCallback(Number))
			read_feature(runner, steps, monitor, feature_code, done, function(value)
				known_max = value.max
				done(results.success(value.current / value.max))
			end)
		end, callback)
	end, change_level = function(level, callback)
		--: is(level, Number); is(callback, results.ResultCallback(results.NoValue))
		if not (level >= 0 and level <= 1) then
			return results.deliver_later(runner.event_loop, callback, results.failed("this is from 0 to 1"))
		end
		return command_queue.queued(runner, function(steps, done)
			--: is(done, results.ResultCallback(results.NoValue))
			local function write_feature(max)
				--: is(max, Number)
				--: returns()
				local command = ddcutil.itself.call({
					ddcutil.itself.bus(tostring(monitor.i2c_bus_number)), ddcutil.itself.raw("setvcp"), ddcutil.itself.raw(feature_code),
					ddcutil.itself.raw(tostring(math.floor(level * max + 0.5))),
				})
				command_queue.run(runner, steps, command, done, function() done(results.success_without_value) end)
			end
			local max = known_max
			if max then return write_feature(max) end
			read_feature(runner, steps, monitor, feature_code, done, function(value)
				known_max = value.max
				write_feature(value.max)
			end)
		end, callback)
	end }
end

-- runner: runs ddcutil. The whole computer needs to share one, because graphics cards have crashed when several monitors were accessed at
-- once.
-- list_monitors: needed because ddcutil accesses three or more monitors at the same time when it detects them itself (ddcutil 3.0.2,
-- base/parms.h, DEFAULT_DDC_CHECK_ASYNC_THRESHOLD).
-- The list also has monitors that don't answer, because listing accesses none of them.
function M.create_brightness_controls(runner, list_monitors)
	--: is(runner, command_queue.Runner)
	--: is(list_monitors, Function({ results.ResultCallback(List(DdcMonitor)) }, { results.Operation }))
	--: returns(brightness_control.BrightnessControls)
	return { list = function(callback)
		--: is(callback, results.ResultCallback(List(brightness_control.BrightnessControl)))
		return list_monitors(function(result)
			--: is(result, results.Result(List(DdcMonitor)))
			if result.discriminator ~= "done" then return callback(result) end
			local controls = {} --: is(controls, List(brightness_control.BrightnessControl))
			for index, monitor in ipairs(result.value) do
				local brightness = create_feature_control(runner, monitor, BRIGHTNESS_CODE)
				local contrast = create_feature_control(runner, monitor, CONTRAST_CODE)
				controls[index] = {
					screen_name = monitor.screen_name, plug_name = monitor.plug_name,
					read_brightness = brightness.read_level, change_brightness = brightness.change_level,
					contrast_control = { read_contrast = contrast.read_level, change_contrast = contrast.change_level },
					subscribe_to_changes = nil,
				}
			end
			callback(results.success(controls))
		end)
	end }
end

return M
