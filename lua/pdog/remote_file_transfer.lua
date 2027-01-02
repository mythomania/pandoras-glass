-- Copies and moves between folders of different kinds, where at least one is on another machine (folders.remote_folders): from this computer's disk there, from there here, and from one
-- server to another. Everything goes through this computer, piece by piece (folders.folder's copy_file and copy_folder), so it tells its progress and can be stopped.
--
--   files_between({ reach, folder, place, create_random_name }) -> transfer
--     folder(path): the folder on this computer's disk. place(address, told): pdog.resource_opener's open_place, with the address alone
--   transfer(one, folder_at, name, takes, told) -> Running, or nil if neither is on another machine
--     as pdog.local_file_operations's: `one` gets to the folder at folder_at with this name. takes: the original is removed after all of it is there
--     A folder is called NAME.<random>.part there until all of it is there. told(why, losses, unfinished) as pdog.undoable_actions's Copied
local addresses = require("folders.remote_address")
local doing = require("pdog.undoable_actions")
local folder_error_messages = require("folders.error_messages")
local folders = require("folders.folder")
local reaching = require("pdog.resource_client")
local results = require("results")
local thing = require("pdog.resource")
--: local disk = require("pdog.disk")

-- create_random_name(): a file name that nothing has.
--: RandomNameDependency = { create_random_name = Function({}, { String }) }
--: is_data_type(RandomNameDependency); extends(Options, RandomNameDependency)
--: Options = { create_random_name = Function({}, { String }), reach = reaching.ResourceClient, folder = Function({ String }, { folders.Folder }), place = Function({ String, results.ResultCallback(folders.Folder) }, { results.Operation }) }
--: is_data_type(Options)
--: Transfer = Function({ thing.Resource, String, String, Boolean, doing.Copied }, { Optional(results.Operation) })
-- A folder and the names from it to what is meant.
--: Side = { open = Function({ results.ResultCallback(folders.Folder) }, { results.Operation }), names = List(String) }

return function(disk_addresses, o)
	--: is(disk_addresses, disk.DiskAddresses); is(o, Options)
	local function side_of(at)
		--: is(at, String)
		--: returns(Optional(Side), Boolean)
		local path, place = disk_addresses.path_from_address(at), disk_addresses.remote_location_from_address(at)
		if path then
			local names = {} --: is(names, List(String))
			for name in path:gmatch("[^/]+") do names[#names + 1] = name end
			local side = { open = function(told)
				told(results.success(o.folder("/")))
				return { cancel = function() end }
			end, names = names } --: is(side, Side)
			return side, false
		end
		if not place then return nil, false end
		local address = place.address
		local side = { open = function(told) return o.place(address, told) end, names = place.names } --: is(side, Side)
		return side, true
	end

	-- The entry at the end of the names; next_(nil, folder) for the opened folder itself. seen: what the last one was told by, or nil for any.
	local function find_below(steps, folder, names, seen, fail, next_)
		--: is(steps, results.OperationSequence); is(folder, folders.Folder); is(names, List(String)); is(seen, Optional(String))
		--: is(fail, Function({ String }, {})); is(next_, Function({ Optional(folders.Entry), folders.Folder }, {}))
		--: returns()
		local function go_on(from, i)
			--: is(from, folders.Folder); is(i, Number)
			--: returns()
			local name = names[i]
			if not name then return next_(nil, from) end
			local is_last = not names[i + 1]
			steps.set_current_operation(folders.get_entry_if_unchanged(from, name, is_last and seen or nil, function(found)
				if found.discriminator ~= "done" then return fail(results.error_message_from_result(found)) end
				local entry = found.value
				if is_last then return next_(entry, from) end
				if entry.discriminator ~= "folder" then return fail("“" .. name .. "” isn't a folder.") end
				go_on(entry, i + 1)
			end))
		end
		go_on(folder, 1)
	end

	local function transfer(one, folder_at, name, takes, told)
		--: is(one, thing.Resource); is(folder_at, String); is(name, String); is(takes, Boolean); is(told, doing.Copied)
		local from, from_far = side_of(one.address)
		local to, to_far = side_of(thing.strip_version(folder_at))
		if not from or not to or not (from_far or to_far) then return nil end
		local steps = results.create_operation_sequence_with_progress()
		local function fail(why)
			--: is(why, String)
			--: returns()
			told(why, {}, nil)
		end
		local seen = thing.find_entity_tag(one)
		local function follow(running)
			--: is(running, results.Operation)
			--: returns()
			local hear = running.subscribe_to_progress
			if hear then hear(steps.report_progress) end
			steps.set_current_operation(running)
		end
		steps.set_current_operation(to.open(function(target_opened)
			if target_opened.discriminator ~= "done" then return fail(results.error_message_from_result(target_opened)) end
			find_below(steps, target_opened.value, to.names, nil, fail, function(into, top)
				local target = top --: is(target, folders.Folder)
				if into then
					if into.discriminator ~= "folder" then return fail("“" .. into.name .. "” isn't a folder.") end
					target = into
				end
				steps.set_current_operation(from.open(function(source_opened)
					if source_opened.discriminator ~= "done" then return fail(results.error_message_from_result(source_opened)) end
					find_below(steps, source_opened.value, from.names, seen ~= "" and seen or nil, fail, function(entry)
						if not entry or (entry.discriminator ~= "file" and entry.discriminator ~= "folder") then return fail(takes and "Only files and folders can be moved between these places." or "Only files and folders can be copied between these places.") end
						if entry.discriminator == "file" then
							local place = { folder = target, name = name } --: is(place, folders.EntryDestination)
							local function copied(result)
								--: is(result, results.Result(results.WithDataLosses(folders.FileEntry)))
								if result.discriminator ~= "done" then return fail(results.error_message_from_result(result)) end
								told(nil, result.value.data_losses, nil)
							end
							--: is(copied, results.ResultCallback(results.WithDataLosses(folders.FileEntry)))
							return follow(takes and folders.move_file_by_copying(entry, place, copied) or folders.copy_file(entry.file, place, copied))
						end
						local part, is_copied_into_itself = name .. "." .. o.create_random_name() .. ".part", false
						follow(folders.copy_folder(entry, { folder = target, name = part }, nil, function(copied)
							if copied.discriminator ~= "done" then return told(results.error_message_from_result(copied), {}, part) end
							-- Usually refused before. But both addresses can lead to the same folder, for example through different names of a server, and then removing the original would also remove the copy.
							if takes and is_copied_into_itself then
								return steps.set_current_operation(folders.remove_with_contents(copied.value.value, function(removed)
									told(folder_error_messages.FOLDER_MOVED_INTO_ITSELF, {}, removed.discriminator ~= "done" and part or nil)
								end))
							end
							local rename = copied.value.value.rename
							if not rename then return told("It can't be renamed there.", {}, part) end
							steps.set_current_operation(rename(name, function(renamed)
								if renamed.discriminator ~= "done" then return told(results.error_message_from_result(renamed), {}, part) end
								local losses = copied.value.data_losses
								if not takes then return told(nil, losses, nil) end
								-- Only now that all of it is there under its name. If something was lost on the way, the original stays.
								if #losses > 0 then return told("“" .. one.name .. "” was copied, but not everything of it, so the original was kept.", losses, nil) end
								steps.set_current_operation(folders.remove_with_contents(entry, function(removed)
									if removed.discriminator ~= "done" then return told("“" .. one.name .. "” was copied, but the original wasn't removed: " .. results.error_message_from_result(removed), losses, nil) end
									told(nil, losses, nil)
								end))
							end))
						end, function() is_copied_into_itself = true end))
					end)
				end))
			end)
		end))
		return steps.operation
	end
	--: is(transfer, Transfer)
	return transfer
end
