-- Games that are programs on this computer.
--
--   running({ tools, open, environment }) -> { launch(path, words, directory, told): tells a game.Play. plays(key): those of this key that still run }
--     open: linux.commands' open. environment: "NAME=value", such as the display, which only a program with windows needs
--   A game has started once it has run for a moment: many end right away if something is missing, which is "failed" then, with the last that they said.
--   Those that run are known only as long as this is.
local commands = require("commands.process_runner")
local games = require("games.game")
local places = require("commands.path_capabilities")
local results = require("results")
local command_words = require("commands.argument_list")

--: Options = { tools = results.EventLoop, open = Function({ String }, { Optional(commands.Program), Optional(String), Optional(commands.StartErrorCode) }), environment = List(String), moment_ms = Number }
--: Start = { key = String, path = String, words = List(String), directory = places.Place }
--: local Told = results.ResultCallback(results.NoValue)
--: Runner = { launch = Function({ Start, results.ResultCallback(games.Play) }, { results.Operation }), plays = Function({ String }, { List(games.Play) }) }

local MOST_SAID = 2000

return function(options)
	--: is(options, Options)
	local tools, all = options.tools, {}
	--: is(all, Map(String, List(games.Play)))
	return { launch = function(start, told)
		--: is(start, Start)
		--: is(told, results.ResultCallback(games.Play))
		local program, why, refusal = options.open(start.path)
		if not program then return results.deliver_later(tools, told, refusal == "not_now" and { discriminator = "not now", error_message = why or "" } or results.failed(why or "")) end
		local list, said, ending, is_told, waiting = {}, "", nil, false, {}
		--: is(list, List(command_words.Argument)); is(ending, Optional(commands.ProcessResult)); is(waiting, List(Told))
		for i, one in ipairs(start.words) do list[i] = command_words.raw(one) end
		local function how_it_ended(own)
			--: is(own, commands.ProcessResult)
			--: returns(results.Result(results.NoValue))
			if own.stopped or own.code == 0 then return results.success_without_value end
			local last = said:match("([^\n]*%S[^\n]*)%s*$") or ""
			return results.failed((own.code and "it ended with " .. own.code or "it was ended by signal " .. (own.signal or 0)) .. (last ~= "" and ": " .. last or ""))
		end
		local function wait(hear)
			--: is(hear, Told)
			--: returns(results.Operation)
			local own = ending
			if own then return results.deliver_later(tools, hear, how_it_ended(own)) end
			waiting[#waiting + 1] = hear
			return { cancel = function() for i, one in ipairs(waiting) do if one == hear then return table.remove(waiting, i) end end end }
		end
		local run = nil
		--: is(run, Optional(commands.RunningProcess))
		local play = { wait_for_end = wait, quit = function(hear)
			local own = run
			if own then own:stop() end
			return wait(hear)
		end } --: is(play, games.Play)
		local mine = all[start.key] or {}
		local function hear_text(bytes)
			--: is(bytes, String)
			--: returns()
			said = (said .. bytes):sub(-MOST_SAID)
		end
		local started, problem = program:run(command_words.call(program.name, {}, list), { directory = start.directory, environment = options.environment }, { output = hear_text, on_stderr = hear_text, on_exit = function(own)
			ending = own
			for i, one in ipairs(mine) do if one == play then
				table.remove(mine, i)
				break
			end end
			local some = waiting
			waiting = {}
			for _, hear in ipairs(some) do hear(how_it_ended(own)) end
			if not is_told then
				is_told = true
				local result = how_it_ended(own)
				if result.discriminator == "failed" then told(result) else told(results.success(play)) end
			end
		end })
		if not started then return results.deliver_later(tools, told, results.failed(problem or "")) end
		run = started
		mine[#mine + 1] = play
		all[start.key] = mine
		tools.schedule(function()
			if is_told then return end
			is_told = true
			told(results.success(play))
		end, tools.now_ms() + options.moment_ms)
		return { cancel = function()
			is_told = true
			started:stop()
		end }
	end, plays = function(key)
		local some = {}
		--: is(some, List(games.Play))
		for i, one in ipairs(all[key] or {}) do some[i] = one end
		return some
	end }
end
