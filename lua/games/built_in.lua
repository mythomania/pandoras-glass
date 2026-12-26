-- Games that are part of this program: launching one starts no other program.
--
--   built_in({ tools, name, list }) -> a game.Library. list: { about, start } each, and no title twice:
--     start(ended) -> stop: shows it and lets somebody play. ended(): they closed it, or finished; not called for stop()
-- lua/games/mines.lua is one.
local games = require("games.game")
local results = require("results")

--: BuiltIn = { about = games.About, start = Function({ Function({}, {}) }, { Function({}, {}) }) }
--: Options = { tools = results.Tools, name = String, list = List(BuiltIn) }

return function(options)
	--: is(options, Options)
	local tools, all = options.tools, {}
	--: is(all, List(games.Entry))
	for i, own in ipairs(options.list) do
		local plays, seconds = {}, 0
		--: is(plays, List(games.Play))
		all[i] = { key = own.about.title, about = own.about, game = { launch = function(told)
			local is_running, waiting, stop, from = true, {}, nil, tools.now_ms()
			--: is(waiting, List(results.Told(results.Nothing))); is(stop, Optional(Function({}, {})))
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
				for _, hear in ipairs(waiting) do hear(results.nothing) end
			end
			local function wait(hear)
				--: is(hear, results.Told(results.Nothing))
				if not is_running then return results.later(tools, hear, results.nothing) end
				waiting[#waiting + 1] = hear
				return { stop = function() for at, one in ipairs(waiting) do if one == hear then return table.remove(waiting, at) end end end }
			end
			--: is_function(wait, { results.Told(results.Nothing) }, { results.Running })
			local own_play = { wait_for_end = wait, quit = function(hear)
				--: is(hear, results.Told(results.Nothing))
				local running = wait(hear)
				if is_running then
					if stop then stop() end
					tools.wake(finish, tools.now_ms())
				end
				return running
			end } --: is(own_play, games.Play)
			play = own_play
			plays[#plays + 1] = own_play
			stop = own.start(finish)
			return results.later(tools, told, results.done(own_play))
		end, list_plays = function(told)
			local some = {}
			--: is(some, List(games.Play))
			for at, one in ipairs(plays) do some[at] = one end
			return results.later(tools, told, results.done(some))
		end }, install = nil, uninstall = nil, saves = nil, list_mods = nil, language = nil, ways = {} }
	end
	return { name = options.name, list_games = function(told) return results.later(tools, told, results.with_losses(all, {})) end, find_one = function(key, told)
		local found = nil
		--: is(found, Optional(games.Entry))
		for _, one in ipairs(all) do if one.key == key then found = one end end
		return results.later(tools, told, results.done(found))
	end }
end
