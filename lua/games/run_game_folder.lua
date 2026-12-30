-- A folder with games in it, each a folder of its own, which run-game (https://github.com/rhizone/run-game) knows how to run: it finds out the engine, and brings
-- the runtime.
--
--   run_game(options) -> a game.Library. options:
--     tools, program: linux.commands' Program of run-game. runner: games.running_games's, and path: where run-game is, for that. environment: "NAME=value": it needs a PATH with sh and coreutils
--     place: a commands.path_capabilities' Place of the folder. folder: a folder.Folder of the same
--     folder_at(path) -> a Folder, for where run-game says that it keeps saves, or nil: then no game has any
--
-- What run-game can do besides, such as making translations, which costs money, and changing versions, isn't here.
local commands = require("commands.process_runner")
local folders = require("folders.folder")
local games = require("games.game")
local json = require("web.json")
local mods = require("games.mods")
local places = require("commands.path_capabilities")
local results = require("results")
local running = require("games.running_games")
local schema = require("net.schema")
local words = require("commands.argument_list")

--: local Running = results.Operation
--: Options = { tools = results.EventLoop, program = commands.Program, runner = running.Runner, path = String, environment = List(String), place = places.Place, folder = folders.Folder, folder_at = Optional(Function({ String }, { Optional(folders.Folder) })) }

local function text_in(fields, name)
	--: is(fields, Optional(schema.Fields))
	--: is(name, String)
	--: returns(Optional(String))
	local value = fields and fields[name]
	return type(value) == "string" and value or nil
end

return function(options)
	--: is(options, Options)
	local tools = options.tools
	-- What run-game says about it as JSON, also after a change of its settings.
	local function ask(place, setting, told)
		--: is(place, places.Place)
		--: is(setting, Optional(String))
		--: is(told, results.ResultCallback(schema.Fields))
		--: returns(Running)
		local list, output, said, run = {}, {}, "", nil
		--: is(list, List(words.Argument)); is(output, List(String)); is(run, Optional(commands.RunningProcess))
		for i, one in ipairs(setting and { "--set", setting, "--json", place.path } or { "--detect", "--json", place.path }) do list[i] = words.raw(one) end
		local is_stopped = false
		local started, why = options.program:run(words.call(options.program.name, {}, list), { directory = place, environment = options.environment }, { output = function(bytes) output[#output + 1] = bytes end, on_stderr = function(bytes)
			--: is(bytes, String)
			said = (said .. bytes):sub(-1000)
		end, on_exit = function(ending)
			if is_stopped then return end
			local value = json.read(table.concat(output))
			local fields = value ~= nil and schema.fields(value) or nil
			local problem = text_in(fields, "error")
			if problem then return told(results.failed(problem)) end
			if not fields or ending.code ~= 0 then return told(results.failed(said ~= "" and said or "run-game said nothing that can be understood")) end
			told(results.success(fields))
		end })
		if not started then return results.deliver_later(tools, told, results.failed(why or "")) end
		run = started
		return { cancel = function()
			is_stopped = true
			started:stop()
		end }
	end

	local function entry_of(place, name, found)
		--: is(place, places.Place)
		--: is(name, String)
		--: is(found, schema.Fields)
		--: returns(games.Entry)
		local function set(setting)
			--: is(setting, String)
			--: returns(Function({ results.ResultCallback(results.NoValue) }, { Running }))
			return function(told)
				--: is(told, results.ResultCallback(results.NoValue))
				return ask(place, setting, function(result) if result.discriminator == "done" then told(results.success_without_value) else told(result) end end)
			end
		end
		local about = games.create_metadata(text_in(found, "title") or name)
		local engine = text_in(schema.fields(found.engine), "name")
		if engine then about.tags = { engine } end
		local ways, language = {}, nil
		--: is(ways, List(games.LaunchOption)); is(language, Optional(games.Language))
		for _, one in ipairs(schema.items(found.ways) or {}) do
			local own = schema.fields(one)
			local id, label = text_in(own, "id"), text_in(own, "label")
			if own and id and label then ways[#ways + 1] = { name = label, is_chosen = own.chosen == true, choose = set("run=" .. id) } end
		end
		local settings = schema.fields(found.settings)
		local translation = settings and schema.fields(settings.translation)
		if translation and translation.supported == true then
			language = { tag = text_in(translation, "value"), choose = function(tag, told) return set("translation=" .. (tag or "off"))(told) end }
		end
		local saves
		for _, one in ipairs(schema.items(found.notes) or {}) do
			local path = type(one) == "string" and one:match("^the game's saves? [ia][sr]e? kept in (/.*)$")
			if path and options.folder_at then saves = options.folder_at(path) end
		end
		local runner, key = options.runner, place.path
		return { key = name, about = about, game = { launch = function(told) return runner.launch({ key = key, path = options.path, words = { key }, directory = place }, told) end,
			list_plays = function(told) return results.deliver_later(tools, told, results.success(runner.plays(key))) end }, install = nil, uninstall = nil, saves = saves, list_mods = nil, language = language, ways = ways }
	end

	-- next_(nil): it's no folder of a game's place.
	local function look_at(steps, one, fail, next_)
		--: is(steps, results.OperationSequence); is(one, folders.Entry); is(fail, Function({ results.ErrorResult }, {})); is(next_, Function({ Optional(games.Entry) }, {}))
		--: returns()
		local place = one.discriminator == "folder" and options.place:child(one.name)
		if one.discriminator ~= "folder" or not place then return next_(nil) end
		steps.set_current_operation(ask(place, nil, function(result)
			if result.discriminator ~= "done" then return fail(result) end
			local entry = entry_of(place, one.name, result.value)
			local engine = text_in(schema.fields(result.value.engine), "id") or ""
			if engine ~= "rpgmv" and engine ~= "rpgmz" then return next_(entry) end
			-- MV puts the game into "www" when it's handed on.
			local function look(folder, is_inner)
				--: is(folder, folders.Folder)
				--: is(is_inner, Boolean)
				--: returns()
				steps.set_current_operation(folder.find_one("js", function(js)
					if js.discriminator == "done" and js.value and js.value.discriminator == "folder" then
						entry.list_mods = mods.rpg_maker(js.value)
						return next_(entry)
					end
					if is_inner then return next_(entry) end
					steps.set_current_operation(folder.find_one("www", function(www)
						if www.discriminator == "done" and www.value and www.value.discriminator == "folder" then return look(www.value, true) end
						next_(entry)
					end))
				end))
			end
			look(one, false)
		end))
	end
	return { name = "run-game", find_one = function(key, told)
		local steps = results.create_operation_sequence()
		steps.set_current_operation(options.folder.find_one(key, function(found)
			if found.discriminator ~= "done" then return told(found) end
			local one = found.value
			if not one then return told(results.success(nil)) end
			look_at(steps, one, told, function(entry) told(results.success(entry)) end)
		end))
		return steps.operation
	end, list_games = function(told)
		--: is(told, results.ResultCallback(results.WithDataLosses(List(games.Entry))))
		local steps, all, losses = results.create_operation_sequence(), {}, {}
		--: is(all, List(games.Entry)); is(losses, List(results.DataLoss))
		steps.set_current_operation(results.list_all(options.folder.list, function(listed)
			--: is(listed, results.Result(List(folders.Entry)))
			if listed.discriminator ~= "done" then return told(listed) end
			local at = 0
			local function next_one()
				--: returns()
				at = at + 1
				local one = listed.value[at]
				if not one then return told(results.with_losses(all, losses)) end
				look_at(steps, one, function(result)
					losses[#losses + 1] = { lost_item_description = one.name, reason = results.error_message_from_result(result) }
					next_one()
				end, function(entry)
					all[#all + 1] = entry
					next_one()
				end)
			end
			next_one()
		end))
		return steps.operation
	end }
end
