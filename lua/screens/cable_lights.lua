-- cable_lights(runner, look) -> the screens.screen_light.ScreenLights of monitors, which are told over their cable (DDC/CI) by ddcutil.
--
--   runner: runs ddcutil (repositories.running). There is one for the whole computer: one monitor after the other is spoken to, as graphics cards have crashed from several at once
--   look(told): the monitors there are: linux.panels.cables. ddcutil would find them, too, but with three or more it speaks to all at the same time (ddcutil 3.0.2, base/parms.h,
--     DEFAULT_DDC_CHECK_ASYNC_THRESHOLD), so it's always told which one is meant
local ddcutil = require("commands.made.ddcutil")
local lights = require("screens.screen_light")
local results = require("results")
local running = require("repositories.running")

--: Cable = { plug_name = String, screen_name = String, bus = Number }
--: Look = Function({ results.Told(List(Cable)) }, { results.Running })
--: Level = { now = Number, most = Number }
--: Fail = Function({ results.Trouble }, {})

-- MCCS 2.2, "Luminance" and "Contrast".
local BRIGHTNESS, CONTRAST = "10", "12"

return function(runner, look)
	--: is(runner, running.Runner)
	--: is(look, Look)
	-- next(levels): those that the monitor has.
	local function read(steps, cable, codes, fail, next_)
		--: is(steps, results.Steps)
		--: is(cable, Cable)
		--: is(codes, List(String))
		--: is(fail, Fail)
		--: is(next_, Function({ Map(String, Level) }, {}))
		local arguments = { ddcutil.itself.terse(), ddcutil.itself.bus(tostring(cable.bus)), ddcutil.itself.raw("getvcp") }
		--: is(arguments, List(ddcutil.OfDdcutil))
		for _, code in ipairs(codes) do arguments[#arguments + 1] = ddcutil.itself.raw(code) end
		running.look(runner, steps, ddcutil.itself.call(arguments), fail, function(output)
			local levels = {} --: is(levels, Map(String, Level))
			for code, now, most in output:gmatch("VCP (%x%x) C (%d+) (%d+)") do
				local own, all = tonumber(now), tonumber(most)
				if own and all and all > 0 then levels[code] = { now = own, most = all } end
			end
			next_(levels)
		end)
	end
	--: is_function(read, { results.Steps, Cable, List(String), Fail, Function({ Map(String, Level) }, {}) }, {})
	local function knob(cable, code, most)
		--: is(cable, Cable)
		--: is(code, String)
		--: is(most, Number)
		return { find_share = function(told)
			--: is(told, results.Told(Number))
			return running.queued(runner, function(steps, done)
				--: is(done, results.Told(Number))
				read(steps, cable, { code }, done, function(levels)
					local own = levels[code]
					if not own then return done(results.failed(cable.screen_name .. " doesn't say it")) end
					done(results.done(own.now / own.most))
				end)
			end, told)
		end, change = function(share, told)
			--: is(share, Number)
			--: is(told, results.Told(results.Nothing))
			if not (share >= 0 and share <= 1) then return results.later(runner.tools, told, results.failed("this is from 0 to 1")) end
			return running.queued(runner, function(steps, done)
				--: is(done, results.Told(results.Nothing))
				running.run(runner, steps, ddcutil.itself.call({ ddcutil.itself.bus(tostring(cable.bus)), ddcutil.itself.raw("setvcp"), ddcutil.itself.raw(code), ddcutil.itself.raw(tostring(math.floor(share * most + 0.5))) }), done,
					function() done(results.nothing) end)
			end, told)
		end }
	end
	--: is_function(knob, { Cable, String, Number }, { lights.Contrast })

	return { list = function(told)
		--: is(told, results.Told(List(lights.ScreenLight)))
		return running.queued(runner, function(steps, done)
			--: is(done, results.Told(List(lights.ScreenLight)))
			steps.now(look(function(found)
				--: is(found, results.Result(List(Cable)))
				if found.is ~= "done" then return done(found) end
				local all = {} --: is(all, List(lights.ScreenLight))
				local function go_on(i)
					--: is(i, Number)
					local cable = found.value[i]
					if not cable then return done(results.done(all)) end
					read(steps, cable, { BRIGHTNESS, CONTRAST }, function(trouble)
						if trouble.is == "stopped" then return done(trouble) end
						-- Many monitors don't listen, or are asleep.
						go_on(i + 1)
					end, function(levels)
						local brightness, contrast = levels[BRIGHTNESS], levels[CONTRAST]
						if brightness then
							local own = knob(cable, BRIGHTNESS, brightness.most)
							all[#all + 1] = { screen_name = cable.screen_name, plug_name = cable.plug_name, find_brightness = own.find_share, change_brightness = own.change, contrast = contrast and knob(cable, CONTRAST, contrast.most) or nil, follow = nil }
						end
						go_on(i + 1)
					end)
				end
				go_on(1)
			end))
		end, told)
	end }
end
