-- The games of somebody's Steam on this computer, from the files that it keeps, and started by its own addresses (steam://).
--
--   steam(options) -> a game.Library. options:
--     tools. steam: the folder of Steam itself, with "steamapps" in it. folder_at(path) -> the Folder for another library, as Steam says where it is, or nil
--     open_address(address, told): hands it to Steam; done once it's handed over
--     plays: { list, end_play } of linux.steam_plays, or nil: then launch is "unclear", and list_plays isn't there
--     owned: nil, or a function that tells all games that somebody has (services.steam_web), as those that aren't installed are in no file
--     start_ms: how long to wait for a game to run after it was handed over. Steam may update it first, or ask something
--
-- Steam asks the user itself before it removes or installs anything, so these are "unclear" until it's done. Its tools, such as Proton, are in the same files and
-- look the same as games; the tag "tool" is a guess by their names.
local folders = require("folders.folder")
local people = require("people.people")
local games = require("games.game")
local results = require("results")
local vdf = require("games.vdf")

--: local Running = results.Operation
--: Seen = { app_id = String, process_id = Number }
--: Plays = { list = Function({}, { List(Seen) }), end_play = Function({ Number }, { Boolean }) }
--: Owned = { app_id = String, about = games.GameMetadata }
--: Options = { tools = results.EventLoop, steam = folders.Folder, folder_at = Function({ String }, { Optional(folders.Folder) }), open_address = Function({ String, results.ResultCallback(results.NoValue) }, { Running }), plays = Optional(Plays), owned = Optional(Function({ results.ResultCallback(List(Owned)) }, { Running })), start_ms = Number }
--: Fail = Function({ results.ErrorResult }, {})
--: extends(results.ResultCallback(T), Fail)

local LOOK_MS = 250
-- StateFlags of an appmanifest: it's all there. More can be set besides, such as that there is an update.
local INSTALLED = 4

local function is_tool(title)
	--: is(title, String)
	--: returns(Boolean)
	return title:find("^Proton ") ~= nil or title:find("^Steam Linux Runtime") ~= nil or title:find("^Steamworks Common") ~= nil
end

local function steam(options)
	--: is(options, Options)
	--: returns(games.Library)
	local tools, plays = options.tools, options.plays

	-- nil: there is no such file.
	local function read(steps, folder, name, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(folder, folders.Folder)
		--: is(name, String)
		--: is(fail, Fail)
		--: is(next_, Function({ Optional(String) }, {}))
		--: returns()
		steps.set_current_operation(folder.find_one(name, function(found)
			if found.discriminator ~= "done" then return fail(found) end
			local one = found.value
			if not one or one.discriminator ~= "file" then return next_(nil) end
			steps.set_current_operation(one.file.read(function(got) if got.discriminator == "done" then next_(got.value) else fail(got) end end))
		end))
	end
	-- Down into folders, whatever is a link there.
	local function inside(steps, folder, names, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(folder, folders.Folder)
		--: is(names, List(String))
		--: is(fail, Fail)
		--: is(next_, Function({ Optional(folders.Folder) }, {}))
		--: returns()
		local name = names[1]
		if not name then return next_(folder) end
		local rest = {}
		--: is(rest, List(String))
		for i = 2, #names do rest[i - 1] = names[i] or "" end
		steps.set_current_operation(folder.find_one(name, function(found)
			if found.discriminator ~= "done" then return fail(found) end
			local one = found.value
			if one and one.discriminator == "folder" then return inside(steps, one, rest, fail, next_) end
			next_(nil)
		end))
	end

	local function play_of(seen)
		--: is(seen, Seen)
		--: returns(games.Play)
		local function wait(told)
			--: is(told, results.ResultCallback(results.NoValue))
			--: returns(Running)
			local is_stopped = false
			local function look()
				if is_stopped then return end
				for _, one in ipairs(plays and plays.list() or {}) do if one.process_id == seen.process_id and one.app_id == seen.app_id then return tools.schedule(look, tools.now_ms() + LOOK_MS) end end
				told(results.success_without_value)
			end
			tools.schedule(look, tools.now_ms())
			return { cancel = function() is_stopped = true end }
		end
		return { wait_for_end = wait, quit = function(told)
			--: is(told, results.ResultCallback(results.NoValue))
			if plays then plays.end_play(seen.process_id) end
			return wait(told)
		end }
	end
	local function running(app_id)
		--: is(app_id, String)
		--: returns(List(games.Play))
		local all = {}
		--: is(all, List(games.Play))
		for _, one in ipairs(plays and plays.list() or {}) do if one.app_id == app_id then all[#all + 1] = play_of(one) end end
		return all
	end
	local function game_of(app_id)
		--: is(app_id, String)
		--: returns(games.Game)
		return { launch = function(told)
			--: is(told, results.ResultCallback(games.Play))
			local steps, before = results.create_operation_sequence(), {}
			--: is(before, Set(Number))
			for _, one in ipairs(plays and plays.list() or {}) do before[one.process_id] = true end
			steps.set_current_operation(options.open_address("steam://rungameid/" .. app_id, function(result)
				if result.discriminator ~= "done" then return told(result) end
				local last = tools.now_ms() + options.start_ms
				local function look()
					if steps.is_stopped() then return end
					for _, one in ipairs(plays and plays.list() or {}) do if one.app_id == app_id and not before[one.process_id] then return told(results.success(play_of(one))) end end
					if not plays or tools.now_ms() >= last then return told({ discriminator = "unclear", error_message = "Steam has it now, but it isn't seen to run" }) end
					tools.schedule(look, tools.now_ms() + LOOK_MS)
				end
				look()
			end))
			return steps.operation
		end, list_plays = plays and function(told)
			--: is(told, results.ResultCallback(List(games.Play)))
			return results.deliver_later(tools, told, results.success(running(app_id)))
		end or nil }
	end

	-- Something that Steam asks the user about.
	local function asked_for(address)
		--: is(address, String)
		--: returns(Function({ results.ResultCallback(results.NoValue) }, { Running }))
		return function(told)
			--: is(told, results.ResultCallback(results.NoValue))
			return options.open_address(address, function(result) if result.discriminator == "done" then told({ discriminator = "unclear", error_message = "Steam has it now, and asks the user" }) else told(result) end end)
		end
	end
	local function entry_of(app_id, about, is_installed, tag)
		--: is(app_id, String)
		--: is(about, games.GameMetadata)
		--: is(is_installed, Boolean)
		--: is(tag, Optional(String))
		--: returns(games.Entry)
		return { key = app_id, about = about, game = is_installed and game_of(app_id) or nil, install = not is_installed and asked_for("steam://install/" .. app_id) or nil, uninstall = is_installed and asked_for("steam://uninstall/" .. app_id) or nil,
			saves = nil, list_mods = nil, language = tag and { tag = tag, choose = nil } or nil, ways = {} }
	end
	local function cover_of(app_id)
		--: is(app_id, String)
		--: returns(Function({ results.ResultCallback(people.Picture) }, { Running }))
		return function(told)
			--: is(told, results.ResultCallback(people.Picture))
			local steps = results.create_operation_sequence()
			inside(steps, options.steam, { "appcache", "librarycache", app_id }, told, function(folder)
				if not folder then return told(results.failed("Steam has no picture of it")) end
				read(steps, folder, "library_600x900.jpg", told, function(content)
					if not content then return told(results.failed("Steam has no picture of it")) end
					local picture = { content_type = "image/jpeg", content = content } --: is(picture, people.Picture)
					told(results.success(picture))
				end)
			end)
			return steps.operation
		end
	end

	-- only: the one that is wanted, or nil for all.
	local function gather(only, told)
		--: is(only, Optional(String)); is(told, results.ResultCallback(results.WithDataLosses(List(games.Entry))))
		--: returns(Running)
		local steps, all, losses, known = results.create_operation_sequence(), {}, {}, {}
		--: is(all, List(games.Entry)); is(losses, List(results.DataLoss)); is(known, Map(String, games.GameMetadata))
		local function finish()
			local owned = options.owned
			if not owned then return told(results.with_losses(all, losses)) end
			steps.set_current_operation(owned(function(listed)
				if listed.discriminator ~= "done" then
					losses[#losses + 1] = { lost_item_description = "what isn't installed", reason = results.error_message_from_result(listed) }
					return told(results.with_losses(all, losses))
				end
				for _, one in ipairs(listed.value) do
					local there = known[one.app_id]
					if there then
						there.played_seconds = one.about.played_seconds
						there.last_played_unix_seconds = one.about.last_played_unix_seconds or there.last_played_unix_seconds
					elseif not only or only == one.app_id then all[#all + 1] = entry_of(one.app_id, one.about, false, nil)
					else continue end
				end
				told(results.with_losses(all, losses))
			end))
		end
		local function add(text, name)
			--: is(text, String)
			--: is(name, String)
			--: returns()
			local block = vdf.read(text)
			local state = block and block.blocks.appstate
			local app_id, title = state and state.texts.appid, state and state.texts.name
			if not state or not app_id or not app_id:find("^%d+$") or not title then
				losses[#losses + 1] = { lost_item_description = name, reason = "it isn't what Steam writes" }
				return
			end
			if known[app_id] then return end
			local about, last = games.create_metadata(title), tonumber(state.texts.lastplayed or "") or 0
			about.last_played_unix_seconds = last > 0 and last or nil
			about.size_bytes = tonumber(state.texts.sizeondisk or "")
			about.read_cover = cover_of(app_id)
			if is_tool(title) then about.tags = { "tool" } end
			known[app_id] = about
			local user = state.blocks.userconfig
			local flags = tonumber(state.texts.stateflags or "") or 0
			local language = user and user.texts.language
			local entry = entry_of(app_id, about, math.floor(flags / INSTALLED) % 2 == 1, language)
			all[#all + 1] = entry
		end
		local function look(places, at)
			--: is(places, List(folders.Folder))
			--: is(at, Number)
			--: returns()
			local place = places[at]
			if not place then return finish() end
			if only then
				local name = "appmanifest_" .. only .. ".acf"
				return read(steps, place, name, function(trouble)
					losses[#losses + 1] = { lost_item_description = name, reason = results.error_message_from_result(trouble) }
					look(places, at + 1)
				end, function(text)
					if text then add(text, name) end
					look(places, at + 1)
				end)
			end
			steps.set_current_operation(results.list_all(place.list, function(listed)
				--: is(listed, results.Result(List(folders.Entry)))
				if listed.discriminator ~= "done" then
					losses[#losses + 1] = { lost_item_description = "a folder of Steam", reason = results.error_message_from_result(listed) }
					return look(places, at + 1)
				end
				local files = {}
				--: is(files, List(folders.PlacedFile))
				for _, one in ipairs(listed.value) do if one.discriminator == "file" then if one.name:find("^appmanifest_%d+%.acf$") then files[#files + 1] = one end else continue end end
				local function next_file()
					--: returns()
					local file = table.remove(files)
					if not file then return look(places, at + 1) end
					steps.set_current_operation(file.file.read(function(got)
						if got.discriminator == "done" then add(got.value, file.name) else losses[#losses + 1] = { lost_item_description = file.name, reason = results.error_message_from_result(got) } end
						next_file()
					end))
				end
				next_file()
			end))
		end
		inside(steps, options.steam, { "steamapps" }, told, function(own)
			if not own then return told(results.failed("there is no Steam here")) end
			read(steps, own, "libraryfolders.vdf", told, function(text)
				local places, block = { own }, text and vdf.read(text)
				--: is(places, List(folders.Folder))
				local others = block and block.blocks.libraryfolders
				local wanted = {}
				--: is(wanted, List(folders.Folder))
				for _, key in ipairs(others and others.order or {}) do
					local one = others and others.blocks[key]
					local path = one and one.texts.path
					local folder = path and options.folder_at(path)
					if folder then wanted[#wanted + 1] = folder elseif path then losses[#losses + 1] = { lost_item_description = path, reason = "it can't be reached" } end
				end
				local function next_library()
					--: returns()
					local folder = table.remove(wanted)
					if not folder then return look(places, 1) end
					inside(steps, folder, { "steamapps" }, function(trouble)
						losses[#losses + 1] = { lost_item_description = "a library of Steam", reason = results.error_message_from_result(trouble) }
						next_library()
					end, function(there)
						if there then places[#places + 1] = there end
						next_library()
					end)
				end
				next_library()
			end)
		end)
		return steps.operation
	end
	return { name = "Steam", list_games = function(told) return gather(nil, told) end, find_one = function(key, told)
		if not key:find("^%d+$") then return results.deliver_later(tools, told, results.success(nil)) end
		return gather(key, function(found)
			if found.discriminator ~= "done" then return told(found) end
			local one, loss = found.value.value[1], found.value.losses[1]
			if not one and loss then return told(results.failed("it isn't in what could be read of Steam: " .. loss.reason)) end
			told(results.success(one))
		end)
	end }
end

return steam
