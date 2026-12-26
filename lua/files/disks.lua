-- Asynchronous disk access: a separate process does all blocking operations (files.disk_work), one at a time, so that a disk that must spin up, or an unreachable network drive, never
-- blocks the program.
--
--   disks({ start, wake, now_ms, is_low }) -> disk() -> a Disk, for one folder, so that a slow one only delays itself. start: of companions.lua. is_low: the processes have low priority
--   Disk: ask(name, given, done): done(values, why): values: nil if it failed. why: nil if the process ended before it answered, so that the outcome is unknown
--     The process starts with the first request, and ends after IDLE_MS without any, unless a file is being written: hold(), let_go()
--     close()
local apart_values = require("apart.values")
local companions = require("companions")
local streams = require("net.streams")

local IDLE_MS = 10000

--: local Value = apart_values.Value
--: Options = { start = companions.Start, wake = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), is_low = Optional(Boolean) }
--: Disk = { ask = Function({ String, List(Value), Function({ Optional(List(Value)), Optional(String) }, {}) }, {}), hold = Function({}, {}), let_go = Function({}, {}), close = Function({}, {}) }

return function(opts)
	--: is(opts, Options)

	return function()
		local link, last, held = nil, 0, 0
		--: is(link, Optional(streams.Link))
		local waiting, count = {}, 0
		--: is(waiting, Map(Number, Function({ Optional(List(Value)), Optional(String) }, {})))
		local function finish()
			local own = link
			link = nil
			if own then own:close() end
			local left = waiting
			waiting, count, held = {}, 0, 0
			for _, done in pairs(left) do done(nil, nil) end
		end
		local function idle() if count == 0 and held == 0 then finish() end end
		local function rest() opts.wake(idle, count == 0 and held == 0 and opts.now_ms() + IDLE_MS or nil) end

		local function start()
			local stream, why = opts.start("files/disk_start.lua", opts.is_low and { "low" } or {})
			if not stream then return nil, why end
			local read = apart_values.reader()
			local own = streams.link(stream, { got = function(data)
				local messages = read(data)
				if not messages then return finish() end
				for _, message in ipairs(messages) do
					local done = waiting[message.id]
					if done then
						waiting[message.id], count = nil, count - 1
						local why_not = message.values[1]
						if message.word == "done" then done(message.values, nil) else done(nil, type(why_not) == "string" and why_not or "unknown error") end
					end
				end
				rest()
			end, ended = finish })
			link = own
			return own, nil
		end
		--: is_function(start, {}, { Optional(streams.Link), Optional(String) })

		local disk = { ask = function(name, given, done)
			--: is(name, String)
			--: is(given, List(Value))
			--: is(done, Function({ Optional(List(Value)), Optional(String) }, {}))
			local own, why = link, nil
			if not own then own, why = start() end
			if not own then
				local reason = why or "the process for disk access couldn't be started"
				return opts.wake(function() done(nil, reason) end, opts.now_ms())
			end
			last, count = last + 1, count + 1
			waiting[last] = done
			local message = { word = "do", id = last, name = name, values = given }
			--: is(message, apart_values.Message)
			own:send(apart_values.write(message))
			opts.wake(idle, nil)
		end, hold = function() held = held + 1 end, let_go = function()
			held = math.max(0, held - 1)
			rest()
		end, close = function()
			opts.wake(idle, nil)
			finish()
		end } --: is(disk, Disk)
		return disk
	end
end
