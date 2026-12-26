-- Games: the same tests for each library, with made-up games. Steam is a stand-in: its files are made up as the real ones look, and what takes its addresses is in
-- here, but starts a real process that looks like Steam's. run-game is the real one (RUN_GAME), with a browser that is made up.
local built_in = require("games.built_in")
local desktop_entries = require("games.desktop_entries")
local games = require("games.game")
local mines = require("games.mines")
local mods = require("games.mods")
local neighbors = require("neighbors")
local property = require("finding.property")
local results = require("results")
local run_game = require("games.run_game")
local running = require("games.running")
local saves = require("games.saves")
local steam = require("games.steam")
local vdf = require("games.vdf")
local support = ...
local eq = support.eq

local IMPLS, CHECKS = {}, {}

local function runner(world, environment) return running({ tools = world.tools, open = world.commands.open, environment = environment or {}, moment_ms = 150 }) end
local function make_folders(own, ...) for _, name in ipairs({ ... }) do support.run(5, "mkdir", "-p", own.path .. "/" .. name) end end
local function make_program(own, name, text)
	own.write(name, text)
	support.run(5, "chmod", "+x", own.path .. "/" .. name)
	return own.path .. "/" .. name
end
-- Goes on until it's asked to end.
local function playing(world) return "#!/bin/sh\nexec " .. world.need("sleep", "SLEEP") .. " 600\n" end

function IMPLS.from_steam(world)
	local own, other = world.directory(), world.directory()
	make_folders(own, "steamapps", "appcache/librarycache/11")
	make_folders(other, "steamapps")
	local function manifest(id, name, flags, more) return ('"AppState"\n{\n\t"appid"\t\t"%d"\n\t"name"\t\t"%s"\n\t"StateFlags"\t\t"%d"\n\t"LastPlayed"\t\t"1700000000"\n\t"SizeOnDisk"\t\t"1234"\n%s}\n'):format(id, name, flags, more or "") end
	own.write("steamapps/libraryfolders.vdf", ('"libraryfolders"\n{\n\t"0"\n\t{\n\t\t"path"\t\t"%s"\n\t}\n\t"1"\n\t{\n\t\t"path"\t\t"%s"\n\t}\n\t"2"\n\t{\n\t\t"path"\t\t"/nowhere"\n\t}\n}\n'):format(own.path, other.path))
	own.write("steamapps/appmanifest_11.acf", manifest(11, "Made \\\"Up\\\" ä", 4, '\t"UserConfig"\n\t{\n\t\t"language"\t\t"german"\n\t}\n'))
	other.write("steamapps/appmanifest_12.acf", manifest(12, "Half there", 1026))
	other.write("steamapps/appmanifest_13.acf", manifest(13, "Proton 9.0", 6))
	other.write("steamapps/appmanifest_14.acf", '"AppState"\n{\n')
	own.write("appcache/librarycache/11/library_600x900.jpg", "a picture")
	local bash = world.need("bash", "BASH_PROGRAM")
	support.run(5, "ln", "-s", bash, own.path .. "/reaper")
	local sleep = world.need("sleep", "SLEEP")
	own.write("SteamLaunch", sleep .. " 600 &\nwait\n")
	local asked, place = {}, world.commands.place(own.path, "read")
	local plays = require("linux.steam_plays")({ c = world.c, memory = world.memory })
	local reaper = running({ tools = world.tools, open = world.commands.open, environment = {}, moment_ms = 0 })
	local library = steam({ tools = world.tools, steam = world.folder(own.path), folder_at = function(path) return path ~= "/nowhere" and world.folder(path) or nil end, open_address = function(address, told)
		asked[#asked + 1] = address
		local id = address:match("^steam://rungameid/(11)$")
		if not id then return results.later(world.tools, told, results.nothing) end
		return reaper.launch({ key = id, path = own.path .. "/reaper", words = { "SteamLaunch", "AppId=" .. id, "--", "game" }, directory = place }, function(started) if started.is == "done" then told(results.nothing) else told(started) end end)
	end, plays = plays, start_ms = 2000, owned = function(told)
		return results.later(world.tools, told, results.done({ { app_id = "11", about = { title = "x", description = "", tags = {}, played_seconds = 3600 } }, { app_id = "15", about = games.about("Only owned") } }))
	end })
	return { library = library, title = "Made \"Up\" ä", count = 4, losses = { "/nowhere", "appmanifest_14.acf" }, asked = asked }
end

-- butler is the real one, but its server is an address where nobody is, and what somebody would have installed is put into its database.
function IMPLS.from_itch(world)
	local own, at = world.directory(), nil
	local sqlite = world.need("sqlite3", "SQLITE")
	make_folders(own, "games/made-up")
	make_program(own, "games/made-up/game.sh", playing(world))
	local program, words = assert(world.commands.open(world.need("butler", "BUTLER"))), require("commands.words")
	local list = {}
	for i, one in ipairs({ "--json", "--address", "http://127.0.0.1:9", "--dbpath", own.path .. "/butler.db", "daemon", "--keep-alive" }) do list[i] = words.raw(one) end
	local json, push = require("web.json"), nil
	push = require("net.rpc").lines(function(line)
		local value = json.read(line)
		if value and value.fields.type == "butlerd/listen-notification" then at = value.fields end
	end)
	local is_over = false
	local run = assert(program:run(words.call("butler", {}, list), { directory = world.commands.place(own.path, "write") }, { output = push, ended = function() is_over = true end }))
	local function leave()
		if not is_over then run:stop() end
		world.run(function() return is_over end)
	end
	world.at_close(leave)
	world.run(function() return at end)
	local ok, said = support.run(10, sqlite, own.path .. "/butler.db", ([[pragma busy_timeout=5000; insert into profiles(id,api_key,user_id,last_connected) values(1,'made-up',1,'2026-01-02 03:04:05+00:00');
		insert into install_locations(id,path) values('a','%s/games'); insert into uploads(id,filename,display_name,size,type,linux) values(70,'m.zip','Linux',10,'default','all');
		insert into games(id,url,title,short_text,type,classification,min_price,can_be_bought) values(7,'https://example.itch.io/made-up','Made up','a game','default','game',0,1),(8,'https://example.itch.io/gone','Gone','','default','game',0,1);
		insert into caves(id,game_id,upload_id,installed_at,last_touched_at,seconds_run,installed_size,install_location_id,install_folder_name)
			values('c1',7,70,'2026-01-02T03:04:05Z','2026-01-02T03:04:05Z',120,10,'a','made-up'),('c2',8,70,'2026-01-02 03:04:05+00:00','2026-01-02 03:04:05+00:00',0,10,'a','gone');]]):format(own.path))
	assert(ok, said)
	local butlerd = require("net.butlerd")
	local about = butlerd.read(json.read(support.read(support.root .. "/data/net/butlerd.json")))
	local reach = world.to(tonumber(at.tcp.fields.address:match(":(%d+)$")))
	local library = require("games.itch")({ tools = world.tools, accept_license = function() return false end, connect = function(answer, hear) return butlerd.connect(world.tools, reach, about, { secret = at.secret, answer = answer, hear = hear }) end })
	return { library = library, title = "Made up", count = 2, losses = {}, leave = leave }
end

function IMPLS.from_run_game(world)
	-- Never the one in PATH: that is somebody's own, of any version.
	local path = support.program("RUN_GAME") or support.skip("there is no run-game (RUN_GAME)")
	local own, tools_path = world.directory(), assert(world.need("uname", "UNAME"):match("^(.*)/"))
	make_folders(own, "games/page", "games/rpg/js", "games/empty", "games/rpg/img")
	own.write("games/page/index.html", "<html><head><title>Made up page</title></head><body>hello</body></html>")
	own.write("games/rpg/index.html", "<html><head><title>Made up</title></head></html>")
	own.write("games/rpg/package.json", '{"name":"","main":"index.html","window":{"title":"Made up"}}')
	own.write("games/rpg/js/rpg_core.js", "// rpg_core.js v1.6.2\n")
	own.write("games/rpg/js/plugins.js", 'var $plugins =\n[\n{"name":"A","status":true,"description":"does a","parameters":{"x":"{}"}},\n{"name":"B","status":false,"description":"","parameters":{}}\n];\n')
	support.run(5, "mkdir", "-p", world.home .. "/.config/run-game")
	local config = assert(support.write_file or function(name, text)
		local at = world.directory()
		at.write("x", text)
		return support.run(5, "cp", at.path .. "/x", name)
	end)
	config(world.home .. "/.config/run-game/config.toml", '[html]\nrunner = "browser"\n[browser]\ncommand = "' .. make_program(own, "browser", playing(world)) .. '"\n')
	local environment = { "PATH=" .. tools_path, "XDG_RUNTIME_DIR=" .. world.home }
	local library = run_game({ tools = world.tools, program = assert(world.commands.open(path)), runner = runner(world, environment), path = path, environment = environment, place = world.commands.place(own.path .. "/games", "write"), folder = world.folder(own.path .. "/games"),
		folder_at = function(at) return at:find(world.home, 1, true) == 1 and world.folder(at) or nil end })
	return { library = library, title = "Made up page", count = 2, losses = { "empty" }, own = own }
end

function IMPLS.from_the_menu(world)
	local own, first, second = world.directory(), world.directory(), world.directory()
	local program = make_program(own, "my game", playing(world))
	first.write("a.desktop", "[Desktop Entry]\nType=Application\nName=Chess\nName[de]=Schach\nComment=Checkmate\\sand more\nExec=\"" .. program .. "\" --name \"a \\\"b\\\"\" %U 100%%\nCategories=Game;BoardGame;X-Made-Up;\n[Desktop Action new]\nName=New\nExec=other\n")
	first.write("b.desktop", "[Desktop Entry]\nType=Application\nName=Editor\nExec=" .. "editor" .. "\nCategories=Utility;\n")
	second.write("a.desktop", "[Desktop Entry]\nType=Application\nName=Behind the first\nExec=other\nCategories=Game;\n")
	second.write("c.desktop", "[Desktop Entry]\nType=Application\nName=Gone\nExec=not-there\nCategories=Game;\n")
	second.write("d.desktop", "[Desktop Entry]\nType=Application\nName=Hidden\nExec=other\nCategories=Game;\nNoDisplay=true\n")
	local library = desktop_entries({ tools = world.tools, runner = runner(world), folders = { world.folder(first.path), world.folder(second.path) }, find_program = function(name) return name == program and program or nil end,
		directory = world.commands.place(own.path, "write"), place_of = function() return nil end, languages = { "de" } })
	return { library = library, title = "Schach", count = 1, losses = { "c.desktop" }, own = own }
end

function IMPLS.built_in(world)
	local ended, board
	local about = games.about("Minesweeper")
	about.tags = { "puzzle" }
	return { title = "Minesweeper", count = 1, losses = {}, board = function() return board end, close = function() ended() end, library = built_in({ tools = world.tools, name = "Here", list = { { about = about, start = function(told_ended)
		ended, board = told_ended, mines.new(9, 9, 10, function(below) return below - 1 end)
		return function() board = nil end
	end } } }) }
end

local function list(world, own)
	local all = {}
	for _, one in ipairs(world.value(own.library.list_games).value) do all[one.about.title] = one end
	return all
end

function CHECKS.what_there_is(world, own)
	local told = world.value(own.library.list_games)
	eq(#told.value, own.count)
	local lost = {}
	for i, one in ipairs(told.losses) do lost[i] = one.what end
	table.sort(lost)
	eq(table.concat(lost, ", "), table.concat(own.losses, ", "))
	assert(list(world, own)[own.title].game, own.title .. " isn't there")
	local found = world.value(function(hear) return games.findable(own.library).find({ words = own.title, conditions = {} }, hear) end).items
	eq(#found, own.title == "Made up page" and 1 or 1)
end

function CHECKS.launching(world, own)
	local game = list(world, own)[own.title].game
	eq(#world.value(game.list_plays), 0)
	local play = world.value(game.launch)
	eq(#world.value(game.list_plays), 1)
	local is_over = false
	play.wait_for_end(function(result) is_over = result.is end)
	world.value(world.value(game.list_plays)[1].quit)
	world.run(function() return is_over end)
	eq(is_over, "done")
	eq(#world.value(game.list_plays), 0)
	world.value(play.wait_for_end)
	-- Again, and nobody waits for it.
	world.value(world.value(game.launch).quit)
end

neighbors.add_watched(IMPLS, "from_the_menu", require("games.game_watched").Library, "library")
neighbors.add_watched(IMPLS, "built_in", require("games.game_watched").Library, "library")
local tests = neighbors.each(support, IMPLS, CHECKS)

function tests.what_steam_knows()
	local world = neighbors.new(support)
	local own = IMPLS.from_steam(world)
	local all = list(world, own)
	local made_up = all[own.title]
	eq(made_up.about.last_played_unix_seconds, 1700000000)
	eq(made_up.about.played_seconds, 3600)
	eq(made_up.about.size_bytes, 1234)
	eq(made_up.language.tag, "german")
	eq(made_up.install, nil)
	eq(world.value(made_up.about.read_cover).content, "a picture")
	eq(world.ask(all["Proton 9.0"].about.read_cover).is, "failed")
	eq(all["Proton 9.0"].about.tags[1], "tool")
	assert(all["Proton 9.0"].game, "that there is an update doesn't make it go away")
	eq(all["Half there"].game, nil)
	eq(all["Only owned"].game, nil)
	eq(world.ask(all["Only owned"].install).is, "unclear")
	eq(own.asked[#own.asked], "steam://install/15")
	-- Steam takes it, and nothing happens.
	eq(world.ask(all["Proton 9.0"].game.launch).is, "unclear")
	local found = world.value(function(told) return games.findable(own.library).find({ words = "", conditions = { { is = "number from to", name = "played_seconds", from = 1000 } } }, told) end).items
	eq(#found, 1)
	eq(vdf.read('"a" "b" // c\n"D"\n{\n"e" "\\\\"\n}\n').blocks.d.texts.e, "\\")
	for _, text in ipairs({ "}", '"a"', '"a" {', '"a" "b', "{" }) do eq(vdf.read(text), nil, text) end
	world.close()
end

function tests.what_itch_knows()
	local world = neighbors.new(support)
	local own = IMPLS.from_itch(world)
	local all = list(world, own)
	eq(all["Made up"].about.played_seconds, 120)
	eq(all["Made up"].about.last_played_unix_seconds, 1767323045)
	eq(all["Made up"].about.description, "a game")
	eq(world.ask(all.Gone.game.launch).is, "failed")
	world.value(all.Gone.uninstall)
	eq(list(world, own).Gone, nil)
	own.leave()
	eq(world.ask(own.library.list_games).is, "not now")
	world.close()
end

function tests.what_run_game_knows()
	local world = neighbors.new(support)
	local own = IMPLS.from_run_game(world)
	local all = list(world, own)
	local rpg = all["Made up"]
	eq(rpg.about.tags[1], "RPG Maker MV")
	assert(#rpg.ways > 1 and rpg.ways[1].is_chosen, "no ways")
	world.value(rpg.ways[2].choose)
	eq(list(world, own)["Made up"].ways[2].is_chosen, true)
	eq(rpg.language.tag, nil)
	eq(all["Made up page"].language, nil)
	local result = world.ask(function(told) return rpg.language.choose("fr", told) end)
	eq(result.is, "done")
	local list_mods = rpg.list_mods
	local own_mods = world.value(list_mods)
	eq(#own_mods, 2)
	eq(own_mods[1].is_on, true)
	eq(own_mods[1].description, "does a")
	eq(world.value(own_mods[2].turn_on).is_on, true)
	local off = world.value(own_mods[1].turn_off)
	eq(off.is_on, false)
	eq(world.ask(own_mods[1].turn_on).is, "failed")
	eq(own.own.read("games/rpg/js/plugins.js"), 'var $plugins =\n[\n{"name":"A","status":false,"description":"does a","parameters":{"x":"{}"}},\n{"name":"B","status":true,"description":"","parameters":{}}\n];\n')
	world.close()
end

function tests.mods_in_a_plugins_txt()
	local world = neighbors.new(support)
	local own = world.directory()
	own.write("plugins.txt", "# made up\r\n*A.esp\r\nB.esm\r\n")
	local list_mods = mods.bethesda(world.folder(own.path), "plugins.txt")
	local all = world.value(list_mods)
	eq(#all, 2)
	eq(all[1].is_on, true)
	world.value(all[1].turn_off)
	world.value(all[2].turn_on)
	eq(own.read("plugins.txt"), "# made up\r\nA.esp\r\n*B.esm\r\n")
	world.close()
end

function tests.a_game_that_breaks_off()
	local world = neighbors.new(support)
	local own = world.directory()
	local start = { key = "x", path = make_program(own, "game", "#!/bin/sh\necho 'no screen' >&2\nexit 3\n"), words = {}, directory = world.commands.place(own.path, "write") }
	local result = world.ask(function(told) return runner(world).launch(start, told) end)
	eq(result.is, "failed")
	eq(result.why, "it ended with 3: no screen")
	start.path = own.path .. "/gone"
	eq(world.ask(function(told) return runner(world).launch(start, told) end).is, "failed")
	world.close()
end

function tests.saves_of_a_game()
	local world = neighbors.new(support)
	local own = world.directory()
	make_folders(own, "saves/slot 1", "backups")
	own.write("saves/slot 1/a.sav", "one")
	own.write("saves/b.sav", "b")
	local is_running = false
	local entry = { about = games.about("x"), saves = world.folder(own.path .. "/saves"), ways = {}, game = { list_plays = function(told) return results.later(world.tools, told, results.done(is_running and { {} } or {})) end } }
	local backups = world.folder(own.path .. "/backups")
	local copy = world.value(function(told) return saves.back_up(world.tools, entry, backups, "Monday", told) end)
	eq(own.read("backups/Monday/slot 1/a.sav"), "one")
	eq(world.ask(function(told) return saves.back_up(world.tools, entry, backups, "Monday", told) end).is, "failed")
	own.write("saves/slot 1/a.sav", "two")
	own.write("saves/c.sav", "c")
	is_running = true
	eq(world.ask(function(told) return saves.restore(world.tools, entry, copy, backups, "Tuesday", told) end).is, "not now")
	is_running = false
	world.value(function(told) return saves.restore(world.tools, entry, copy, backups, "Tuesday", told) end)
	eq(own.read("saves/slot 1/a.sav"), "one")
	eq(own.read("backups/Tuesday/slot 1/a.sav"), "two")
	eq(own.read("backups/Tuesday/c.sav"), "c")
	eq(#world.value(function(told) return results.list_all(entry.saves.list, told) end), 2)
	eq(world.ask(function(told) return saves.back_up(world.tools, { ways = {} }, backups, "x", told) end).is, "failed")
	world.close()
end

function tests.playing_minesweeper()
	local world = neighbors.new(support)
	local own = IMPLS.built_in(world)
	local entry = world.value(own.library.list_games).value[1]
	local play = world.value(entry.game.launch)
	local board = own.board()
	eq(board.state(), "playing")
	board.flag(9, 8)
	eq(board.mines_left(), 9)
	board.open(9, 8)
	eq(board.at(9, 8).is, "flag")
	-- The mines are the last ten fields: all of the last row, and the end of the one before. So one is enough to open all others.
	board.open(1, 1)
	eq(board.state(), "won")
	eq(board.at(1, 1).around, 0)
	eq(board.at(1, 8).around, 2)
	eq(board.at(9, 9).is, "mine")
	own.close()
	world.value(play.wait_for_end)
	assert(entry.about.played_seconds, "nobody counted")
	local other = mines.new(3, 1, 1, function() return 0 end)
	other.open(1, 1)
	eq(other.state(), "playing")
	other.open(2, 1)
	eq(other.state(), "lost")
	eq(other.at(2, 1).is, "mine")
	world.close()
end

return tests
