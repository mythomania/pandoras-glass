-- The games among the programs that a desktop has in its menu (Desktop Entry Specification 1.5): the .desktop files with "Game" among their Categories.
--
--   desktop_entries(options) -> a game.Library. options:
--     tools, runner: games.running_games's. folders: where the files are; what an earlier one has takes the place of what has the same name in a later one
--     find_program(name) -> the path of a program, or nil: as PATH says it, or for a path whether it's there
--     directory: a Place, where a game runs that doesn't say so. place_of(path) -> a Place, or nil: for one that does. languages: { "de" }: for names and
--       descriptions, in this order
-- What needs a terminal is left out, as are files that aren't to be shown.
local entries = require("programs.desktop_entry")
local folders = require("folders.folder")
local games = require("games.game")
local places = require("commands.path_capabilities")
local results = require("results")
local running = require("games.running_games")

--: Options = { tools = results.EventLoop, runner = running.Runner, folders = List(folders.Folder), find_program = Function({ String }, { Optional(String) }), directory = places.Place, place_of = Function({ String }, { Optional(places.Place) }), languages = List(String) }

local read, words_of = entries.read, entries.parse_exec_without_field_codes

local function desktop_entries(options)
	--: is(options, Options)
	--: returns(games.Library)
	local tools, runner = options.tools, options.runner
	local function entry_of(name, text)
		--: is(name, String)
		--: is(text, String)
		--: returns(Optional(games.Entry), Optional(String))
		local own = read(text)
		local function said(key)
			--: is(key, String)
			--: returns(Optional(String))
			for _, language in ipairs(options.languages) do
				local value = own[key .. "[" .. language .. "]"]
				if value then return value end
			end
			return own[key]
		end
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
		local rest, about, directory = {}, games.create_metadata(title), own.Path
		--: is(rest, List(String))
		for i = 2, #words do rest[i - 1] = words[i] or "" end
		about.description = said("Comment") or ""
		local tags = {}
		--: is(tags, List(String))
		for one in categories:gmatch("[^;]+") do if one ~= "Game" and not one:find("^X%-") then tags[#tags + 1] = one:gsub("Game$", "") end end
		about.tags = tags
		local start = { key = name, path = path, words = rest, directory = directory and options.place_of(directory) or options.directory } --: is(start, running.Start)
		return { key = name, about = about, game = { launch = function(told) return runner.launch(start, told) end, list_plays = function(told) return results.deliver_later(tools, told, results.success(runner.plays(name))) end },
			install = nil, uninstall = nil, saves = nil, list_mods = nil, language = nil, ways = {} }, nil
	end
	return { name = "Programs", list_games = function(told)
		--: is(told, results.ResultCallback(results.WithDataLosses(List(games.Entry))))
		local steps, all, losses, known, at = results.create_operation_sequence(), {}, {}, {}, 0
		--: is(all, List(games.Entry)); is(losses, List(results.DataLoss)); is(known, Set(String))
		local function next_folder()
			--: returns()
			at = at + 1
			local folder = options.folders[at]
			if not folder then return told(results.with_losses(all, losses)) end
			steps.set_current_operation(results.list_all(folder.list, function(listed)
				--: is(listed, results.Result(List(folders.Entry)))
				if listed.discriminator ~= "done" then
					losses[#losses + 1] = { lost_item_description = "a folder of programs", reason = results.error_message_from_result(listed) }
					return next_folder()
				end
				local files = {}
				--: is(files, List(folders.PlacedFile))
				for _, one in ipairs(listed.value) do if one.discriminator == "file" then if one.name:find("%.desktop$") and not known[one.name] then files[#files + 1] = one end else continue end end
				local function next_file()
					--: returns()
					local file = table.remove(files)
					if not file then return next_folder() end
					known[file.name] = true
					steps.set_current_operation(file.file.read(function(got)
						if got.discriminator == "done" then
							local entry, why = entry_of(file.name, got.value)
							if entry then all[#all + 1] = entry elseif why then losses[#losses + 1] = { lost_item_description = file.name, reason = why } end
						else losses[#losses + 1] = { lost_item_description = file.name, reason = results.error_message_from_result(got) } end
						next_file()
					end))
				end
				next_file()
			end))
		end
		next_folder()
		return steps.operation
	end, find_one = function(key, told)
		local steps, at = results.create_operation_sequence(), 0
		local function next_folder()
			--: returns()
			at = at + 1
			local folder = options.folders[at]
			if not folder then return told(results.success(nil)) end
			steps.set_current_operation(folder.find_one(key, function(found)
				if found.discriminator ~= "done" then return told(found) end
				local one = found.value
				if not one or one.discriminator ~= "file" then return next_folder() end
				steps.set_current_operation(one.file.read(function(got)
					if got.discriminator ~= "done" then return told(got) end
					told(results.success((entry_of(key, got.value))))
				end))
			end))
		end
		if #options.folders == 0 or not key:find("%.desktop$") then return results.deliver_later(tools, told, results.success(nil)) end
		next_folder()
		return steps.operation
	end }
end

return desktop_entries
