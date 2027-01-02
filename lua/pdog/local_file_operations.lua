-- pdog.undoable_actions's Files, for what is on the disk of this computer.
--
--   files_here(options) -> Files; options: reach. folder(path): the folder on disk. entry_transfers: folders.disk_folder's DiskFolders. trash: files.trash' Trash
--     between: pdog.remote_file_transfer's transfer, for what is on another machine; nil: there is none
--     open_inside: pdog.resource_opener's, for what is copied out of an archive (docs/archives.md). room(path) -> how many bytes can still be written there, or nil if the system doesn't say. wake, now_ms
--     packing: files.archive_writer's, for new archives; nil: none are made here
local addresses = require("folders.remote_address")
local doing = require("pdog.undoable_actions")
local disk_folder = require("folders.disk_folder")
local folders = require("folders.folder")
local reaching = require("pdog.resource_client")
local results = require("results")
local thing = require("pdog.resource")
local on_disk = require("files.file_system")
local packings = require("files.archive_writer")
local trashes = require("files.trash")
local opener = require("pdog.resource_opener")
local words = require("pdog.display_text")
--: local disk = require("pdog.disk")

--: Options = { between = Optional(Function({ thing.Resource, String, String, Boolean, doing.Copied }, { Optional(results.Operation) })), packing = Optional(packings.ArchivePacker), open_inside = Function({ opener.Inside, results.ResultCallback(folders.Folder) }, { results.Operation }), room = Function({ String }, { Optional(Number) }), wake = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), entry_transfers = disk_folder.EntryTransfers, reach = reaching.ResourceClient, folder = Function({ String }, { folders.Folder }), trash = trashes.Trash }
--: is_data_type(Options)

local NOT_HERE = "Only files and folders on this computer can be moved to the trash."

local function same_server(a, b)
	--: is(a, String); is(b, String)
	--: returns(Boolean)
	local first, second = addresses.parse_address(a, true), addresses.parse_address(b, true)
	return first ~= nil and second ~= nil and addresses.server_key_from_address(first) == addresses.server_key_from_address(second)
end

return function(disk_addresses, o)
	--: is(disk_addresses, disk.DiskAddresses); is(o, Options)
	local reach, trash = o.reach, o.trash

	local function put_in_trash(one, told, as)
		--: is(one, thing.Resource); is(told, doing.Put); is(as, Optional(trashes.TrashInfo))
		--: returns()
		local path = disk_addresses.path_from_address(one.address)
		local far = not path and disk_addresses.remote_location_from_address(one.address)
		local server = far and addresses.parse_address(far.address, true)
		if server then return told(nil, "There is no trash on “" .. server.host .. "”. To delete “" .. one.name .. "” there: “Delete permanently…”.") end
		if not path then return told(nil, NOT_HERE) end
		trash.move_path_to_trash(path, thing.find_entity_tag(one), function(now, why)
			local place, name = (now or ""):match("^(.*)/([^/]+)$")
			if not place or not name then return told(nil, why) end
			told(thing.in_folder(reach, disk_addresses.folder_address_from_path(reach, place), name), "")
		end, as)
	end

	-- What is at these names below a folder: next_(the entry), or next_(nil) for the folder itself.
	local function find_below(steps, folder, names, fail, next_)
		--: is(steps, results.OperationSequence); is(folder, folders.Folder); is(names, List(String))
		--: is(fail, Function({ String }, {})); is(next_, Function({ Optional(folders.Entry), folders.Folder }, {}))
		--: returns()
		local function go_on(from, i)
			--: is(from, folders.Folder); is(i, Number)
			--: returns()
			local name = names[i]
			if not name then return next_(nil, from) end
			steps.set_current_operation(folders.get_entry_by_name(from, name, function(found)
				if found.discriminator ~= "done" then return fail(results.error_message_from_result(found)) end
				local entry = found.value
				if not names[i + 1] then return next_(entry, from) end
				if entry.discriminator ~= "folder" then return fail("“" .. name .. "” isn't a folder.") end
				go_on(entry, i + 1)
			end))
		end
		go_on(folder, 1)
	end

	-- How many bytes the files below a folder say they have, for a folder of any kind.
	local function measure(steps, folder, fail, next_)
		--: is(steps, results.OperationSequence); is(folder, folders.Folder)
		--: is(fail, Function({ String }, {})); is(next_, Function({ Number }, {}))
		--: returns()
		local total, waiting = 0, { folder } --: is(waiting, List(folders.Folder))
		local function go_on()
			--: returns()
			local from = table.remove(waiting)
			if not from then return next_(total) end
			if steps.is_canceled() then return fail("it was stopped") end
			steps.set_current_operation(results.list_all_ignoring_data_losses(from.list, function(listed)
				--: is(listed, results.Result(List(folders.Entry)))
				if listed.discriminator ~= "done" then return fail(results.error_message_from_result(listed)) end
				for _, entry in ipairs(listed.value) do
					if entry.discriminator == "folder" then waiting[#waiting + 1] = entry elseif entry.discriminator == "file" then total = total + (entry.file.size_bytes or 0) else continue end
				end
				go_on()
			end))
		end
		go_on()
	end

	-- Out of an archive, onto the disk. A folder is called NAME.part until all of it is there, and a file is only there when it's complete (folder.add_file_in_chunks).
	-- No more is written than was free when it began, whatever the archive says about its sizes.
	local function copy_out(inside, to, name, told)
		--: is(inside, disk.Inside); is(to, String); is(name, String); is(told, doing.Copied)
		--: returns(results.Operation)
		local steps, target, room = results.create_operation_sequence_with_progress(), o.folder(to), o.room(to)
		local function fail(why)
			--: is(why, String)
			--: returns()
			told(why, {}, nil)
		end
		local function fits(bytes)
			--: is(bytes, Number)
			--: returns(Boolean)
			if not room or bytes <= room then return true end
			fail(("It extracts to %s, and only %s is free there."):format(words.bytes(bytes), words.bytes(room)))
			return false
		end
		steps.set_current_operation(o.open_inside({ path = inside.path, within = inside.within }, function(opened)
			if opened.discriminator ~= "done" then return fail(results.error_message_from_result(opened)) end
			find_below(steps, opened.value, inside.names, fail, function(entry, around)
				if entry and entry.discriminator == "file" then
					if not fits(entry.file.size_bytes or 0) then return end
					local copying = folders.copy_file(entry.file, { folder = target, name = name }, function(copied)
						if copied.discriminator ~= "done" then return fail(results.error_message_from_result(copied)) end
						told(nil, copied.value.data_losses, nil)
					end)
					local follow = copying.subscribe_to_progress
					if follow then follow(steps.report_progress) end
					return steps.set_current_operation(copying)
				end
				local from = around --: is(from, folders.Folder)
				if entry then
					if entry.discriminator ~= "folder" then return fail("Only files and folders can be copied.") end
					from = entry
				end
				measure(steps, from, fail, function(bytes)
					if not fits(bytes) then return end
					local part = name .. ".part"
					-- What was written of a copy that didn't end is removed (docs/archives.md). Not as one of the steps, which may have been stopped.
					local function discard(why)
						--: is(why, String)
						--: returns()
						folders.get_entry_by_name(target, part, function(found)
							if found.discriminator ~= "done" or found.value.discriminator ~= "folder" then return told(why, {}, part) end
							folders.remove_with_contents(found.value, function(removed) told(why, {}, removed.discriminator ~= "done" and part or nil) end)
						end)
					end
					local copying = folders.copy_folder(from, { folder = target, name = part }, room, function(copied)
						if copied.discriminator ~= "done" then return discard(results.error_message_from_result(copied)) end
						local rename = copied.value.value.rename
						if not rename then return discard("It can't be renamed there.") end
						steps.set_current_operation(rename(name, function(renamed)
							if renamed.discriminator ~= "done" then return discard(results.error_message_from_result(renamed)) end
							told(nil, copied.value.data_losses, nil)
						end))
					end)
					local follow = copying.subscribe_to_progress
					if follow then follow(steps.report_progress) end
					steps.set_current_operation(copying)
				end)
			end)
		end))
		return steps.operation
	end

	local function transfer(one, folder_at, name, takes, told)
		--: is(takes, Boolean)
		--: is(one, thing.Resource); is(folder_at, String); is(name, String); is(told, doing.Copied)
		--: returns(Optional(results.Operation))
		local path, to = disk_addresses.path_from_address(one.address), disk_addresses.path_from_address(thing.strip_version(folder_at))
		local far = o.between and o.between(one, folder_at, name, takes, told)
		if far then return far end
		local inside = not path and not takes and disk_addresses.inside_of(thing.strip_version(one.address)) or nil
		if inside and to then return copy_out(inside, to, name, told) end
		if (path or inside) and not to and disk_addresses.inside_of(thing.strip_version(folder_at)) then
			o.wake(function() told("Archives are read-only. Extract it to change its files.", {}, nil) end, o.now_ms())
			return { cancel = function() end }
		end
		if not path or not to then return nil end
		local parent, own_name = path:match("^(.*)/([^/]+)/*$")
		if not parent or not own_name then return nil end
		local steps = results.create_operation_sequence_with_progress()
		local seen = thing.find_entity_tag(one)
		steps.set_current_operation(folders.get_entry_if_unchanged(o.folder(parent == "" and "/" or parent), own_name, seen ~= "" and seen or nil, function(found)
			if found.discriminator ~= "done" then return told(results.error_message_from_result(found), {}, nil) end
			local entry, place = found.value, { folder = o.folder(to), name = name } --: is(place, folders.EntryDestination)
			if entry.discriminator ~= "folder" and entry.discriminator ~= "file" then return told(takes and "Only files and folders can be moved to another file system." or "Only files and folders can be copied.", {}, nil) end
			if entry.discriminator == "folder" and (to .. "/"):sub(1, #path + 1) == path .. "/" then return told(takes and "A folder can't be moved into itself." or "A folder can't be copied into itself.", {}, nil) end
			local running = (takes and o.entry_transfers.move_entry_by_copying or o.entry_transfers.copy_entry)(entry, place, function(copied) told(copied.discriminator ~= "done" and results.error_message_from_result(copied) or nil, copied.discriminator == "done" and copied.value.data_losses or {}, not takes and entry.discriminator == "folder" and name .. ".part" or nil) end)
			if not running then return told("Can't be copied.", {}, nil) end
			local follow = running.subscribe_to_progress
			if follow then follow(steps.report_progress) end
			steps.set_current_operation(running)
		end))
		return steps.operation
	end
	-- A new archive called name in that folder, with these things in it, each under its own name. Nothing of it is there unless all of it is (folder.add_file_in_chunks).
	local function pack(all, folder_at, name, format, told)
		--: is(all, List(thing.Resource)); is(folder_at, String); is(name, String); is(format, String); is(told, doing.Copied)
		--: returns(Optional(results.Operation))
		local packing, to = o.packing, disk_addresses.path_from_address(thing.strip_version(folder_at))
		local writer = packing and packing.create_archive_writer(format)
		if not packing or not writer or not to then return nil end
		local steps, items, total, taken = results.create_operation_sequence_with_progress(), {}, 0, {}
		--: is(items, List(packings.PackedItem)); is(taken, Set(String))
		local function fail(why)
			--: is(why, String)
			--: returns()
			writer.cancel_archive()
			told(why, {}, nil)
		end
		local function write()
			--: returns()
			local add = o.folder(to).add_file_in_chunks
			if not add then return fail("Files can't be added there.") end
			steps.set_current_operation(add({ name = name, size_bytes = nil }, function(begun)
				if begun.discriminator ~= "done" then return fail(results.error_message_from_result(begun)) end
				local writing = begun.value
				local running = packing.pack_items(writer, items, total, writing.write, function(written)
					-- Not as one of the steps, which may have been stopped.
					if written.discriminator ~= "done" then return writing.cancel(function() told(written.discriminator == "stopped" and "it was stopped" or results.error_message_from_result(written), {}, nil) end) end
					steps.set_current_operation(writing.finish(function(finished)
						if finished.discriminator ~= "done" then return told(results.error_message_from_result(finished), {}, nil) end
						told(nil, written.value, nil)
					end))
				end)
				local follow = running.subscribe_to_progress
				if follow then follow(steps.report_progress) end
				steps.set_current_operation(running)
			end))
		end
		local function find(i)
			--: is(i, Number)
			--: returns()
			local one = all[i]
			if not one then return write() end
			if steps.is_canceled() then return fail("it was stopped") end
			local path = disk_addresses.path_from_address(one.address)
			local parent, own_name = (path or ""):match("^(.*)/([^/]+)/*$")
			if not path or not parent or not own_name then return fail("“" .. one.name .. "” isn't a file or folder on this computer.") end
			if taken[own_name] then return fail("Two of them are called “" .. own_name .. "”.") end
			if (to .. "/"):sub(1, #path + 1) == path .. "/" then return fail("An archive can't be made inside a folder that it contains.") end
			taken[own_name] = true
			local seen = thing.find_entity_tag(one)
			steps.set_current_operation(folders.get_entry_if_unchanged(o.folder(parent == "" and "/" or parent), own_name, seen ~= "" and seen or nil, function(found)
				if found.discriminator ~= "done" then return fail(results.error_message_from_result(found)) end
				local entry = found.value
				items[#items + 1] = { path = own_name, entry = entry }
				if entry.discriminator == "file" then total = total + (entry.file.size_bytes or 0) else end
				if entry.discriminator ~= "folder" then return find(i + 1) end
				measure(steps, entry, fail, function(bytes)
					total = total + bytes
					find(i + 1)
				end)
			end))
		end
		o.wake(function() find(1) end, o.now_ms())
		return steps.operation
	end
	local function copy(one, folder_at, name, told)
		--: is(one, thing.Resource); is(folder_at, String); is(name, String); is(told, doing.Copied)
		--: returns(Optional(results.Operation))
		return transfer(one, folder_at, name, false, told)
	end
	local function carry(one, folder_at, name, trouble, told)
		--: is(one, thing.Resource); is(folder_at, String); is(name, String); is(trouble, String); is(told, doing.Copied)
		--: returns(Optional(results.Operation))
		if not trouble:find(on_disk.DIFFERENT_FILE_SYSTEM, 1, true) then
			-- Between a server and anything else, a move is always a copy and then a removal. On one server, the server moves it or says why not.
			local from, to = disk_addresses.remote_location_from_address(one.address), disk_addresses.remote_location_from_address(thing.strip_version(folder_at))
			if not from and not to or from and to and same_server(from.address, to.address) then return nil end
		end
		return transfer(one, folder_at, name, true, told)
	end

	local files = { inside_at = function(at) return disk_addresses.inside_at_of(reach, at) end, key = function(at) return disk_addresses.path_from_address(at) or at end, is_in_trash = function(at)
		local path = disk_addresses.path_from_address(at)
		return path ~= nil and trash.is_in_trash(path)
	end, trashed = function(at)
		local path, noted = disk_addresses.path_from_address(at), trash.find_trash_info
		return path and noted and trash.is_in_trash(path) and noted(path) or nil
	end, put_in_trash = put_in_trash, put_back = function(one, _, folder_at, name, told)
		local from, to = disk_addresses.path_from_address(one.address), disk_addresses.path_from_address(thing.strip_version(folder_at))
		if not from or not to then return told(NOT_HERE) end
		trash.restore_from_trash(from, to .. "/" .. name, thing.find_entity_tag(one), function(why) told(why) end)
	end, keep_in_trash = function(at, content, told)
		local path = disk_addresses.path_from_address(at)
		if not path then return told(NOT_HERE) end
		trash.add_file_content(path, content, function(new_path, why) told(not new_path and why or nil) end)
	end, copy = copy, carry = carry, pack = o.packing and pack or nil } --: is(files, doing.Files)
	return files
end
