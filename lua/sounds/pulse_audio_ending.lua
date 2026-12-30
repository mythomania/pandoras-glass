-- Ends what another program records, on a server that speaks PulseAudio's protocol. pactl has no command for it.
--
--   pulse_audio_ending({ connect, key, memory, watch, tools, name, id }) -> end_recording(number, told). number: as in "pactl list source-outputs"; servers don't give one a second time. The others: as for
--     sound.output. "unclear" if the server went away before it answered. That program is told, and can record again.
local libc = require("c.libc")
local memories = require("bind.memory")
local pulse = require("sound.pulse")
local results = require("results")
local sockets = require("linux.sockets")

--: Options = { connect = Function({}, { Optional(sockets.Socket), Optional(String) }), key = Function({}, { Optional(String) }), memory = memories.Memory, watch = Function({ libc.Descriptor, Optional(Function({}, {})), Optional(String) }, {}), tools = results.Tools, name = String, id = String }

local PATIENCE_MS = 5000

return function(options)
	--: is(options, Options)
	local tools = options.tools
	return function(number, told)
		--: is(number, Number)
		--: is(told, results.Told(results.Nothing))
		local socket, why = options.connect()
		if not socket then return results.later(tools, told, { is = "not now", why = why or "there's no sound server" }) end
		local close, is_over, is_asked = function() end, false, false
		local ask = function() end
		local give_up = function() end
		local function finish(result)
			--: is(result, results.Result(results.Nothing))
			--: returns()
			if is_over then return end
			is_over = true
			tools.wake(give_up, nil)
			-- Never before this function has returned.
			tools.wake(function()
				close()
				told(result)
			end, tools.now_ms())
		end
		local function lost(reason)
			--: is(reason, String)
			--: returns()
			if is_asked then finish({ is = "unclear", why = reason }) else finish({ is = "not now", why = reason }) end
		end
		give_up = function() lost("the sound server doesn't answer") end
		tools.wake(give_up, tools.now_ms() + PATIENCE_MS)
		local connection = pulse.connection({ socket = socket, watch = options.watch, memory = options.memory, key = options.key(), name = options.name, id = options.id, told = function() end,
			let_in = function() end, named = function() ask() end, lost = lost })
		close = function() connection:close() end
		ask = function()
			if is_over then return end
			is_asked = true
			connection:ask(pulse.COMMANDS.kill_recording, pulse.number(number), function(answer, reason)
				if answer then finish(results.nothing) else finish(results.failed(reason or "the sound server refuses it")) end
			end)
		end
		return { stop = function() if not is_asked then finish({ is = "stopped" }) end end }
	end
end
