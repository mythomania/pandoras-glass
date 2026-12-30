-- The games that somebody has installed with itch.io's app, through its butler (net.butlerd).
--
--   itch(options) -> a game.Library. options:
--     tools. connect(answer, hear) -> a Connection: net.butlerd's, a new one for each game that runs, as what it says in between belongs to none else
--     accept_license(text) -> whether the user has accepted it: what a game shows before it runs the first time
--
-- Closing its connection ends a game, so it ends with this program, too. Games that are web pages need somebody to show them, which isn't here: they are "failed".
local butlerd = require("services.butlerd")
local games = require("games.game")
local json = require("web.json")
local outcomes = require("services.results_from_responses")
local results = require("results")
local schema = require("net.schema")
local services = require("net.service")
local times = require("services.times")

--: Connect = Function({ Function({ String, schema.Fields }, { Optional(json.Json) }), Function({ String, schema.Fields }, {}) }, { services.Connection })
--: Options = { tools = results.EventLoop, connect = Connect, accept_license = Function({ String }, { Boolean }) }
--: local Told = results.ResultCallback(results.NoValue)
--: local Running = results.Operation

return function(options)
	--: is(options, Options)
	local tools, plays = options.tools, {}
	--: is(plays, Map(String, List(games.Play)))
	local connection = options.connect(function() return nil end, function() end)

	local function launch(cave_id, told)
		--: is(cave_id, String)
		--: is(told, results.ResultCallback(games.Play))
		--: returns(Running)
		local waiting, ending, is_told, is_asked = {}, nil, false, false
		--: is(waiting, List(Told)); is(ending, Optional(results.Result(results.NoValue)))
		local mine = plays[cave_id] or {}
		plays[cave_id] = mine
		local play = nil
		--: is(play, Optional(games.Play))
		local own = options.connect(function(name, arguments)
			if name == "AcceptLicense" then return { discriminator = "object", fields = { accept = options.accept_license(schema.text(arguments.text) or "") } } end
			-- The first way is the one that whoever made it put first.
			if name == "PickManifestAction" then return { discriminator = "object", fields = { index = 0 } } end
			return nil
		end, function(name)
			local new = play
			if name ~= "LaunchRunning" or is_told or not new then return end
			is_told = true
			mine[#mine + 1] = new
			told(results.success(new))
		end)
		local function close() if own.close then own.close() end end
		local function wait(hear)
			--: is(hear, Told)
			--: returns(Running)
			local result = ending
			if result then return results.deliver_later(tools, hear, result) end
			waiting[#waiting + 1] = hear
			return { cancel = function() for i, one in ipairs(waiting) do if one == hear then return table.remove(waiting, i) end end end }
		end
		local made = { wait_for_end = wait, quit = function(hear)
			is_asked = true
			close()
			return wait(hear)
		end } --: is(made, games.Play)
		play = made
		local call = butlerd.Launch(own, { caveId = cave_id }, function(_, outcome)
			local result = (outcome.discriminator == "answer" or is_asked) and results.success_without_value or outcomes.error_result_from_outcome(outcome, true)
			ending = result
			for i, one in ipairs(mine) do if one == made then
				table.remove(mine, i)
				break
			end end
			for _, hear in ipairs(waiting) do hear(result) end
			tools.schedule(close, tools.now_ms())
			if is_told then return end
			is_told = true
			if result.discriminator == "done" then told(results.success(made)) else told(result) end
		end)
		return { cancel = function()
			is_told = true
			call.cancel()
			close()
		end }
	end

	local function entry_of(cave)
		--: is(cave, butlerd.Cave)
		--: returns(Optional(games.Entry))
		local id, game, stats, info = cave.id, cave.game, cave.stats, cave.installInfo
		local title = game and game.title
		if not id or not title then return nil end
		local about, last = games.create_metadata(title), stats and stats.lastTouchedAt
		about.description = game and game.shortText or ""
		about.played_seconds = stats and stats.secondsRun
		about.last_played_unix_seconds = last and times.seconds(last) or nil
		about.size_bytes = info and info.installedSize
		return { key = id, about = about, game = { launch = function(told) return launch(id, told) end, list_plays = function(told)
			local some = {}
			--: is(some, List(games.Play))
			for i, one in ipairs(plays[id] or {}) do some[i] = one end
			return results.deliver_later(tools, told, results.success(some))
		end }, install = nil, uninstall = function(told)
			return butlerd.Uninstall_Perform(connection, { caveId = id }, function(_, outcome) if outcome.discriminator == "answer" then told(results.success_without_value) else told(outcomes.error_result_from_outcome(outcome, true)) end end)
		end, saves = nil, list_mods = nil, language = nil, ways = {} }
	end

	return { name = "itch.io", list_games = function(told)
		local steps, all = results.create_operation_sequence(), {}
		--: is(all, List(games.Entry))
		local function ask(cursor)
			--: is(cursor, Optional(String))
			--: returns()
			steps.set_current_operation(butlerd.Fetch_Caves(connection, { limit = 100, cursor = cursor }, function(answer, outcome)
				if outcome.discriminator ~= "answer" or not answer then return told(outcomes.error_result_from_outcome(outcome, false)) end
				for _, one in ipairs(answer.items or {}) do
					local entry = entry_of(one)
					if entry then all[#all + 1] = entry end
				end
				local more = answer.nextCursor
				if more and more ~= "" then return ask(more) end
				told(results.with_losses(all, {}))
			end))
		end
		ask(nil)
		return steps.operation
	end, find_one = function(key, told)
		return butlerd.Fetch_Cave(connection, { caveId = key, profileId = nil }, outcomes.expect(false, told, function(answer)
			--: is(answer, butlerd.Fetch_Cave_gives)
			told(results.success(answer.cave and entry_of(answer.cave)))
		end))
	end }
end
