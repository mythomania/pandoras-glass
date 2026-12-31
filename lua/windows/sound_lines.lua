-- The PlaybackDevice (audio_io.pcm_stream) of Windows, on the speaker that the person chose there. If they choose another one, the line is over, and a new one is on that.
--
--   sound_lines({ c, memory, turns, now_ms }) -> a PlaybackDevice; as windows.system has them
-- What has a deadline is a thread in data/c/win/source/sound.c, so a pause of this program only makes a gap if it's longer than the delay that was asked for.
-- TODO: recording. Windows asks nobody for programs outside its store, so it needs what tells people that it happens (audio_io.app_recordings).
local memories = require("bind.memory")
local results = require("results")
local pcm_stream = require("audio_io.pcm_stream")
local texts = require("windows.buffer_strings")
local turns_of = require("windows.event_loop")
local win = require("c.win")

--: Options = { c = win.Library, memory = memories.Memory, turns = turns_of.M, now_ms = Function({}, { Number }) }

return function(options)
	--: is(options, Options)
	local c, memory, turns = options.c, options.memory, options.turns
	local why_of = texts(c, memory).why
	local tools = { now_ms = options.now_ms, schedule = turns.wake } --: is(tools, results.EventLoop)

	local function line_of(own, channels, rate)
		--: is(own, win.win_sound); is(channels, Number); is(rate, Number)
		--: returns(pcm_stream.PlaybackStream)
		local about, following = memory.Doubles(c.WIN_SOUND_ABOUT), {} --: is(following, Map(results.EventListener(pcm_stream.PlaybackEvent), Boolean))
		-- has_told: of the room that there is, until something is written
		local is_closed, has_told, lost, over = false, false, 0, nil --: is(over, Optional(String))
		local function look()
			local ok, code = c.win_sound_about(own, about)
			if not ok and not over then over = "Windows ended it: " .. why_of(code) end
			lost = lost + about:get(4)
		end
		local unwatch = function() end --: is(unwatch, Function({}, {}))
		local function tell(f)
			--: is(f, Function({ results.EventListener(pcm_stream.PlaybackEvent) }, {}))
			--: returns()
			local all = {} --: is(all, List(results.EventListener(pcm_stream.PlaybackEvent)))
			for one in pairs(following) do all[#all + 1] = one end
			for _, one in ipairs(all) do if following[one] and not is_closed then f(one) end end
		end
		unwatch = turns.watch(function() return not over and not has_told and next(following) ~= nil and c.win_sound_has_room(own) ~= 0 end, function()
			look()
			local why = over
			if why then return tell(function(one) one.on_interrupted(why) end) end
			has_told = true
			local room, missed = about:get(1), lost
			lost = 0
			if missed > 0 then tell(function(one) one.on_event({ discriminator = "underrun", lost_samples = missed }) end) end
			tell(function(one) one.on_event({ discriminator = "writable", writable_samples = room }) end)
		end)
		local line = { samples_per_second = rate, channels = channels, has_exclusive_access = false, subscribe = function(follower)
			--: is(follower, results.EventListener(pcm_stream.PlaybackEvent))
			local is_stopped = false
			turns.wake(function()
				if is_stopped or is_closed then return end
				if over then return follower.on_interrupted(over) end
				following[follower], has_told = true, false
				follower.on_started({ can_have_missed_events = false })
			end, options.now_ms())
			return { cancel = function() is_stopped, following[follower] = true, nil end }
		end, write = function(samples, count)
			--: is(samples, memories.Floats); is(count, Number)
			if is_closed or over or count <= 0 then return 0 end
			has_told = false
			return (c.win_sound_write(own, samples:subarray(0, count * channels))) or 0
		end, mark_samples_complete = function() if not is_closed then c.win_sound_rest(own) end end, get_delay_samples = function()
			if is_closed or over then return 0 end
			look()
			return about:get(2)
		end, is_delay_complete = function()
			if is_closed or over then return false end
			look()
			return about:get(3) == 1
		end, set_delay = nil, close = function()
			if is_closed then return end
			is_closed = true
			unwatch()
			c.win_sound_close(own)
		end } --: is(line, pcm_stream.PlaybackStream)
		return line
	end

	local function open(wanted, told)
		--: is(wanted, pcm_stream.PcmStreamOptions); is(told, results.ResultCallback(pcm_stream.PlaybackStream))
		--: returns(results.Operation)
		local own, code = c.win_sound_open(wanted.channels, wanted.max_delay_ms)
		if not own then return results.deliver_later(tools, told, results.failed("no sound: " .. why_of(code))) end
		local about, unwatch, is_told = memory.Doubles(c.WIN_SOUND_ABOUT), function() end, false --: is(unwatch, Function({}, {}))
		local function finish(result)
			--: is(result, results.Result(pcm_stream.PlaybackStream))
			--: returns()
			if is_told then return end
			is_told = true
			unwatch()
			local is_open = result.discriminator == "done"
			if not is_open then c.win_sound_close(own) end
			told(result)
		end
		unwatch = turns.watch(function() return c.win_sound_has_room(own) ~= 0 end, function()
			local ok, reason = c.win_sound_about(own, about)
			if ok then return finish(results.success(line_of(own, wanted.channels, about:get(0)))) end
			-- Somebody can plug one in.
			if reason ~= c.WIN_NOT_YET then finish({ discriminator = "not now", error_message = "no speaker can be had: " .. why_of(reason), retry_after_ms = nil }) end
		end)
		local running = { cancel = function() turns.wake(function() finish({ discriminator = "stopped" }) end, options.now_ms()) end } --: is(running, results.Operation)
		return running
	end
	local own = { name = "Windows", open_stream = open } --: is(own, pcm_stream.PlaybackDevice)
	return own
end
