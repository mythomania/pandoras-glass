-- A folder with games in it, each a folder of its own, which run-game (https://github.com/rhizone/run-game) knows how to run: it finds out the engine, and brings
-- the runtime.
--
--   run_game(options) -> a game.Library. options:
--     tools, program: linux.commands' Program of run-game. runner: games.running's, and path: where run-game is, for that. environment: "NAME=value": it needs a PATH with sh and coreutils
--     place: a commands.places' Place of the folder. folder: a folder.Folder of the same
--     folder_at(path) -> a Folder, for where run-game says that it keeps saves, or nil: then no game has any
--
-- What run-game can do besides, such as making translations, which costs money, and changing versions, isn't here.
local commands = require("commands.running")
local folders = require("folders.folder")
local games = require("games.game")
local json = require("web.json")
local mods = require("games.mods")
local places = require("commands.places")
local results = require("results")
local running = require("games.running")
local schema = require("net.schema")
local words = require("commands.words")

--: local Running = results.Running
--: Options = { tools = results.Tools, program = commands.Program, runner = running.Runner, path = String, environment = List(String), place = places.Place, folder = folders.Folder, folder_at = Optional(Function({ String }, { Optional(folders.Folder) })) }

local function text_in(fields, name)
	--: is(fields, Optional(schema.Fields))
	--: is(name, String)
	local value = fields and fields[name]
	return type(value) == "string" and value or nil
end
--: is_function(text_in, { Optional(schema.Fields), String }, { Optional(String) })

return function(options)
	--: is(options, Options)
	local tools = options.tools
	-- What run-game says about it as JSON, also after a change of its settings.
	local function ask(place, setting, told)
		--: is(place, places.Place)
		--: is(setting, Optional(String))
		--: is(told, results.Told(schema.Fields))
		local list, output, said, run = {}, {}, "", nil
		--: is(list, List(words.Argument)); is(output, List(String)); is(run, Optional(commands.Run))
		for i, one in ipairs(setting and { "--set", setting, "--json", place.path } or { "--detect", "--json", place.path }) do list[i] = words.raw(one) end
		local is_stopped = false
		local started, why = options.program:run(words.call(options.program.name, {}, list), { directory = place, environment = options.environment }, { output = function(bytes) output[#output + 1] = bytes end, said = function(bytes)
			--: is(bytes, String)
			said = (said .. bytes):sub(-1000)
		end, ended = function(ending)
			if is_stopped then return end
			local value = json.read(table.concat(output))
			local fields = value ~= nil and schema.fields(value) or nil
			local problem = text_in(fields, "error")
			if problem then return told(results.failed(problem)) end
			if not fields or ending.code ~= 0 then return told(results.failed(said ~= "" and said or "run-game said nothing that can be understood")) end
			told(results.done(fields))
		end })
		if not started then return results.later(tools, told, results.failed(why or "")) end
		run = started
		return { stop = function()
			is_stopped = true
			started:stop()
		end }
	end
	--: is_function(ask, { places.Place, Optional(String), results.Told(schema.Fields) }, { Running })

	local function entry_of(place, name, found)
		--: is(place, places.Place)
		--: is(name, String)
		--: is(found, schema.Fields)
		local function set(setting)
			--: is(setting, String)
			return function(told)
				--: is(told, results.Told(results.Nothing))
				return ask(place, setting, function(result) if result.is == "done" then told(results.nothing) else told(result) end end)
			end
		end
		--: is_function(set, { String }, { Function({ results.Told(results.Nothing) }, { Running }) })
		local about = games.about(text_in(found, "title") or name)
		local engine = text_in(schema.fields(found.engine), "name")
		if engine then about.tags = { engine } end
		local ways, language = {}, nil
		--: is(ways, List(games.Way)); is(language, Optional(games.Language))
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
			list_plays = function(told) return results.later(tools, told, results.done(runner.plays(key))) end }, install = nil, uninstall = nil, saves = saves, list_mods = nil, language = language, ways = ways }
	end
	--: is_function(entry_of, { places.Place, String, schema.Fields }, { games.Entry })

	-- next_(nil): it's no folder of a game's place.
	local function look_at(steps, one, fail, next_)
		--: is(steps, results.Steps); is(one, folders.Entry); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ Optional(games.Entry) }, {}))
		local place = one.is == "folder" and options.place:child(one.name)
		if one.is ~= "folder" or not place then return next_(nil) end
		steps.now(ask(place, nil, function(result)
			if result.is ~= "done" then return fail(result) end
			local entry = entry_of(place, one.name, result.value)
			local engine = text_in(schema.fields(result.value.engine), "id") or ""
			if engine ~= "rpgmv" and engine ~= "rpgmz" then return next_(entry) end
			-- MV puts the game into "www" when it's handed on.
			local function look(folder, is_inner)
				--: is(folder, folders.Folder)
				--: is(is_inner, Boolean)
				steps.now(folder.find_one("js", function(js)
					if js.is == "done" and js.value and js.value.is == "folder" then
						entry.list_mods = mods.rpg_maker(js.value)
						return next_(entry)
					end
					if is_inner then return next_(entry) end
					steps.now(folder.find_one("www", function(www)
						if www.is == "done" and www.value and www.value.is == "folder" then return look(www.value, true) end
						next_(entry)
					end))
				end))
			end
			--: is_function(look, { folders.Folder, Boolean }, {})
			look(one, false)
		end))
	end
	return { name = "run-game", find_one = function(key, told)
		local steps = results.steps()
		steps.now(options.folder.find_one(key, function(found)
			if found.is ~= "done" then return told(found) end
			local one = found.value
			if not one then return told(results.done(nil)) end
			look_at(steps, one, told, function(entry) told(results.done(entry)) end)
		end))
		return steps.running
	end, list_games = function(told)
		--: is(told, results.Told(results.WithLosses(List(games.Entry))))
		local steps, all, losses = results.steps(), {}, {}
		--: is(all, List(games.Entry)); is(losses, List(results.Loss))
		steps.now(results.list_all(options.folder.list, function(listed)
			--: is(listed, results.Result(List(folders.Entry)))
			if listed.is ~= "done" then return told(listed) end
			local at = 0
			local function next_one()
				at = at + 1
				local one = listed.value[at]
				if not one then return told(results.with_losses(all, losses)) end
				look_at(steps, one, function(result)
					losses[#losses + 1] = { what = one.name, why = results.why(result) }
					next_one()
				end, function(entry)
					all[#all + 1] = entry
					next_one()
				end)
			end
			--: is_function(next_one, {}, {})
			next_one()
		end))
		return steps.running
	end }
end
