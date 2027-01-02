-- The applications of a desktop's menu on Linux: its .desktop files (Desktop Entry Specification 1.5).
--
--   desktop_entries(options) -> an application.Applications. options:
--     folders: { folder, path }: where the files are; what an earlier one has takes the place of what has the same name in a later one. languages: { "de" }: for names, in this order
--     desktops: the names of the desktop that runs, as XDG_CURRENT_DESKTOP has them, for OnlyShowIn and NotShowIn
--     find_program(name) -> the path of a program, or nil: as PATH says it, or for a path whether it's there
--     start(start) -> true, or nil and why: runs it apart from this program. Start: key, path, words, directory: nil where the entry names none
-- Left out: entries that need a terminal, as this program has none to give them, and those that aren't to be shown.
-- Field codes are expanded as the specification says (programs.desktop_entry), with no file given; nothing goes through a shell.
-- Not done: DBusActivatable entries are started by their Exec like the others, and nothing passes on the right to come to the front (xdg-activation).
local applications = require("applications.application")
local entries = require("programs.desktop_entry")
local folders = require("folders.folder")
local results = require("results")

--: Start = { key = String, path = String, words = List(String), directory = Optional(String) }
--: Place = { folder = folders.Folder, path = String }
--: Options = { tools = results.EventLoop, folders = List(Place), languages = List(String), desktops = List(String), find_program = Function({ String }, { Optional(String) }), start = Function({ Start }, { Optional(Boolean), Optional(String) }) }
--: is_data_type(Options)

local function has_any(list, names)
	--: is(list, Optional(String)); is(names, List(String))
	--: returns(Boolean)
	for one in (list or ""):gmatch("[^;]+") do for _, name in ipairs(names) do if one == name then return true end end end
	return false
end

local function desktop_entries(options)
	--: is(options, Options)
	--: returns(applications.Applications)
	local function application_of(name, text, location)
		--: is(name, String); is(text, String); is(location, String)
		--: returns(Optional(applications.Application), Optional(String))
		local own = entries.read(text)
		local function said(key)
			--: is(key, String)
			--: returns(Optional(String))
			for _, language in ipairs(options.languages) do
				local value = own[key .. "[" .. language .. "]"]
				if value then return value end
			end
			return own[key]
		end
		if own.Type ~= "Application" or own.NoDisplay == "true" or own.Hidden == "true" or own.Terminal == "true" then return nil, nil end
		if own.OnlyShowIn and not has_any(own.OnlyShowIn, options.desktops) or has_any(own.NotShowIn, options.desktops) then return nil, nil end
		local title, exec = said("Name"), own.Exec
		if not title or not exec then return nil, "it has no Name or no Exec key" end
		local words = entries.arguments(exec, { files = {}, name = title, icon = own.Icon, location = location })
		local first = words and words[1]
		if not words or not first then return nil, "its Exec key can't be parsed" end
		local needed = own.TryExec
		if needed and not options.find_program(needed) then return nil, nil end
		local path = options.find_program(first)
		if not path then return nil, first .. " not found" end
		local rest, more = {}, {} --: is(rest, List(String)); is(more, List(String))
		for i = 2, #words do rest[i - 1] = words[i] or "" end
		for one in (said("Keywords") or ""):gmatch("[^;]+") do more[#more + 1] = one end
		local start = { key = name, path = path, words = rest, directory = own.Path } --: is(start, Start)
		return { key = name, name = title, description = said("GenericName") or said("Comment") or "", keywords = more, start = function(told)
			local ok, why = options.start(start)
			return results.deliver_later(options.tools, told, ok and results.success_without_value or results.failed(why or ""))
		end }, nil
	end
	return { list = function(told)
		local steps, all, losses, known, at = results.create_operation_sequence(), {}, {}, {}, 0
		--: is(all, List(applications.Application)); is(losses, List(results.DataLoss)); is(known, Set(String))
		local function next_folder()
			--: returns()
			at = at + 1
			local place = options.folders[at]
			local folder = place and place.folder
			if not place or not folder then return told(results.success_with_data_losses(all, losses)) end
			steps.set_current_operation(results.list_all_ignoring_data_losses(folder.list, function(listed)
				--: is(listed, results.Result(List(folders.Entry)))
				if listed.discriminator ~= "done" then
					losses[#losses + 1] = { lost_item_description = "an applications folder", reason = results.error_message_from_result(listed) }
					return next_folder()
				end
				local files = {} --: is(files, List(folders.FileEntry))
				for _, one in ipairs(listed.value) do if one.discriminator == "file" then if one.name:find("%.desktop$") and not known[one.name] then files[#files + 1] = one end else continue end end
				local function next_file()
					--: returns()
					local file = table.remove(files)
					if not file then return next_folder() end
					known[file.name] = true
					steps.set_current_operation(file.file.read(function(got)
						if got.discriminator == "done" then
							local one, why = application_of(file.name, got.value, place.path .. "/" .. file.name)
							if one then all[#all + 1] = one elseif why then losses[#losses + 1] = { lost_item_description = file.name, reason = why } end
						else losses[#losses + 1] = { lost_item_description = file.name, reason = results.error_message_from_result(got) } end
						next_file()
					end))
				end
				next_file()
			end))
		end
		next_folder()
		return steps.operation
	end }
end

return desktop_entries
