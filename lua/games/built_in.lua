-- Games that are part of this program: launching one starts no other program.
--
--   built_in({ tools, name, list }) -> a game.Library. list: { about, start } each, and no title twice:
--     start(ended) -> stop: shows it and lets somebody play. ended(): they closed it, or finished; not called for stop()
-- lua/games/mines.lua is one.
local games = require("games.game")
local results = require("results")

--: BuiltIn = { about = games.GameMetadata, start = Function({ Function({}, {}) }, { Function({}, {}) }) }
--: Options = { tools = results.EventLoop, name = String, list = List(BuiltIn) }

return function(options)
	--: is(options, Options)
	local tools, all = options.tools, {}
	--: is(all, List(games.Entry))
	for i, own in ipairs(options.list) do
		local plays, seconds = {}, 0
		--: is(plays, List(games.Play))
		all[i] = { key = own.about.title, about = own.about, game = { launch = function(told)
			local is_running, waiting, stop, from = true, {}, nil, tools.now_ms()
			--: is(waiting, List(results.ResultCallback(results.NoValue))); is(stop, Optional(Function({}, {})))
			local play = nil
			--: is(play, Optional(games.Play))
			local function finish()
				if not is_running then return end
				is_running = false
				seconds = seconds + (tools.now_ms() - from) / 1000
				own.about.played_seconds = seconds
				for at, one in ipairs(plays) do if one == play then
					table.remove(plays, at)
					break
				end end
				for _, hear in ipairs(waiting) do hear(results.success_without_value) end
			end
			local function wait(hear)
				--: is(hear, results.ResultCallback(results.NoValue))
				--: returns(results.Operation)
				if not is_running then return results.deliver_later(tools, hear, results.success_without_value) end
				waiting[#waiting + 1] = hear
				return { cancel = function() for at, one in ipairs(waiting) do if one == hear then return table.remove(waiting, at) end end end }
			end
			local own_play = { wait_for_end = wait, quit = function(hear)
				--: is(hear, results.ResultCallback(results.NoValue))
				local running = wait(hear)
				if is_running then
					if stop then stop() end
					tools.schedule(finish, tools.now_ms())
				end
				return running
			end } --: is(own_play, games.Play)
			play = own_play
			plays[#plays + 1] = own_play
			stop = own.start(finish)
			return results.deliver_later(tools, told, results.success(own_play))
		end, list_plays = function(told)
			local some = {}
			--: is(some, List(games.Play))
			for at, one in ipairs(plays) do some[at] = one end
			return results.deliver_later(tools, told, results.success(some))
		end }, install = nil, uninstall = nil, saves = nil, list_mods = nil, language = nil, ways = {} }
	end
	return { name = options.name, list_games = function(told) return results.deliver_later(tools, told, results.with_losses(all, {})) end, find_one = function(key, told)
		local found = nil
		--: is(found, Optional(games.Entry))
		for _, one in ipairs(all) do if one.key == key then found = one end end
		return results.deliver_later(tools, told, results.success(found))
	end }
end
