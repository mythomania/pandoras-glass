-- The games among the programs that a desktop has in its menu (Desktop Entry Specification 1.5): the .desktop files with "Game" among their Categories.
--
--   desktop_entries(options) -> a game.Library. options:
--     tools, runner: games.running's. folders: where the files are; what an earlier one has takes the place of what has the same name in a later one
--     find_program(name) -> the path of a program, or nil: as PATH says it, or for a path whether it's there
--     directory: a Place, where a game runs that doesn't say so. place_of(path) -> a Place, or nil: for one that does. languages: { "de" }: for names and
--       descriptions, in this order
-- What needs a terminal is left out, as are files that aren't to be shown.
local folders = require("folders.folder")
local games = require("games.game")
local places = require("commands.places")
local results = require("results")
local running = require("games.running")

--: Options = { tools = results.Tools, runner = running.Runner, folders = List(folders.Folder), find_program = Function({ String }, { Optional(String) }), directory = places.Place, place_of = Function({ String }, { Optional(places.Place) }), languages = List(String) }

local ESCAPES = { s = " ", n = "\n", t = "\t", r = "\r", ["\\"] = "\\" }
--: is(ESCAPES, Map(String, String))

local function read(text)
	--: is(text, String)
	local all, is_own = {}, false
	--: is(all, Map(String, String))
	for line in text:gmatch("[^\r\n]+") do
		local group = line:match("^%[(.*)%]%s*$")
		if group then is_own = group == "Desktop Entry"
		elseif is_own and not line:find("^%s*#") then
			local key, value = line:match("^([%w@_.%[%]-]+)%s*=%s*(.-)%s*$")
			if key and value then all[key] = value:gsub("\\(.)", ESCAPES) end
		end
	end
	return all
end
--: is_function(read, { String }, { Map(String, String) })

-- The words of Exec, without its field codes, as no file is given (section "The Exec key").
local function words_of(exec)
	--: is(exec, String)
	local all, word, is_quoted, at = {}, nil, false, 1
	--: is(all, List(String)); is(word, Optional(String))
	while at <= #exec do
		local sign = exec:sub(at, at)
		if is_quoted then
			if sign == '"' then is_quoted = false
			elseif sign == "\\" then
				at = at + 1
				word = (word or "") .. exec:sub(at, at)
			else word = (word or "") .. sign end
		elseif sign == '"' then word, is_quoted = word or "", true
		elseif sign == "%" then
			at = at + 1
			if exec:sub(at, at) == "%" then word = (word or "") .. "%" end
		elseif sign:find("%s") then
			if word then all[#all + 1] = word end
			word = nil
		else word = (word or "") .. sign end
		at = at + 1
	end
	if is_quoted then return nil end
	if word then all[#all + 1] = word end
	return all
end
--: is_function(words_of, { String }, { Optional(List(String)) })

local function desktop_entries(options)
	--: is(options, Options)
	local tools, runner = options.tools, options.runner
	local function entry_of(name, text)
		--: is(name, String)
		--: is(text, String)
		local own = read(text)
		local function said(key)
			--: is(key, String)
			for _, language in ipairs(options.languages) do
				local value = own[key .. "[" .. language .. "]"]
				if value then return value end
			end
			return own[key]
		end
		--: is_function(said, { String }, { Optional(String) })
		local categories = ";" .. (own.Categories or "") .. ";"
		if not categories:find(";Game;", 1, true) or own.Type ~= "Application" or own.NoDisplay == "true" or own.Hidden == "true" or own.Terminal == "true" then return nil, nil end
		local title, exec = said("Name"), own.Exec
		if not title or not exec then return nil, "it has no name, or nothing to run" end
		local words = words_of(exec)
		local first = words and words[1]
		if not words or not first then return nil, "what it runs can't be understood" end
		local needed = own.TryExec
		if needed and not options.find_program(needed) then return nil, nil end
		local path = options.find_program(first)
		if not path then return nil, first .. " isn't there" end
		local rest, about, directory = {}, games.about(title), own.Path
		--: is(rest, List(String))
		for i = 2, #words do rest[i - 1] = words[i] or "" end
		about.description = said("Comment") or ""
		local tags = {}
		--: is(tags, List(String))
		for one in categories:gmatch("[^;]+") do if one ~= "Game" and not one:find("^X%-") then tags[#tags + 1] = one:gsub("Game$", "") end end
		about.tags = tags
		local start = { key = name, path = path, words = rest, directory = directory and options.place_of(directory) or options.directory } --: is(start, running.Start)
		return { key = name, about = about, game = { launch = function(told) return runner.launch(start, told) end, list_plays = function(told) return results.later(tools, told, results.done(runner.plays(name))) end },
			install = nil, uninstall = nil, saves = nil, list_mods = nil, language = nil, ways = {} }, nil
	end
	--: is_function(entry_of, { String, String }, { Optional(games.Entry), Optional(String) })
	return { name = "Programs", list_games = function(told)
		--: is(told, results.Told(results.WithLosses(List(games.Entry))))
		local steps, all, losses, known, at = results.steps(), {}, {}, {}, 0
		--: is(all, List(games.Entry)); is(losses, List(results.Loss)); is(known, Set(String))
		local function next_folder()
			at = at + 1
			local folder = options.folders[at]
			if not folder then return told(results.with_losses(all, losses)) end
			steps.now(results.list_all(folder.list, function(listed)
				--: is(listed, results.Result(List(folders.Entry)))
				if listed.is ~= "done" then
					losses[#losses + 1] = { what = "a folder of programs", why = results.why(listed) }
					return next_folder()
				end
				local files = {}
				--: is(files, List(folders.PlacedFile))
				for _, one in ipairs(listed.value) do if one.is == "file" then if one.name:find("%.desktop$") and not known[one.name] then files[#files + 1] = one end else continue end end
				local function next_file()
					local file = table.remove(files)
					if not file then return next_folder() end
					known[file.name] = true
					steps.now(file.file.read(function(got)
						if got.is == "done" then
							local entry, why = entry_of(file.name, got.value)
							if entry then all[#all + 1] = entry elseif why then losses[#losses + 1] = { what = file.name, why = why } end
						else losses[#losses + 1] = { what = file.name, why = results.why(got) } end
						next_file()
					end))
				end
				--: is_function(next_file, {}, {})
				next_file()
			end))
		end
		--: is_function(next_folder, {}, {})
		next_folder()
		return steps.running
	end, find_one = function(key, told)
		local steps, at = results.steps(), 0
		local function next_folder()
			at = at + 1
			local folder = options.folders[at]
			if not folder then return told(results.done(nil)) end
			steps.now(folder.find_one(key, function(found)
				if found.is ~= "done" then return told(found) end
				local one = found.value
				if not one or one.is ~= "file" then return next_folder() end
				steps.now(one.file.read(function(got)
					if got.is ~= "done" then return told(got) end
					told(results.done((entry_of(key, got.value))))
				end))
			end))
		end
		--: is_function(next_folder, {}, {})
		if #options.folders == 0 or not key:find("%.desktop$") then return results.later(tools, told, results.done(nil)) end
		next_folder()
		return steps.running
	end }
end
--: is_function(desktop_entries, { Options }, { games.Library })

return desktop_entries
