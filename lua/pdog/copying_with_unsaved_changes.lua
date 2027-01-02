-- Copies of files that have unsaved changes contain them (pdog.unsaved_file_contents). The original files aren't touched.
--
--   create_files_writing_unsaved_changes(dependencies) -> doing.Files that behaves like disk_file_access.underlying_file_operations, except that copy()
--     and pack() write what is shown of the files that have unsaved changes
--: local disk = require("pdog.disk")
--: local doing = require("pdog.undoable_actions")
--: local execute_permission = require("files.execute_permission")
--: local file_replacing = require("pdog.replacing_shown_files")
--: local json_codec_types = require("web.json_codec_types")
local reaching = require("pdog.resource_client")
local results = require("results")
local thing = require("pdog.resource")
local unsaved_file_contents = require("pdog.unsaved_file_contents")

local M = {}

--: local Thing = thing.Resource

-- captured_files: by the key of the file (key_of_file_address). path_from_address: nil where it isn't a file on this computer.
-- copy_execute_permission(original_path, new_path): the copy of a program is a program too: nil, or why not.
-- write_bytes_to_disk_path(path, bytes), remove_file_at_disk_path(path): nil, or why not. create_folder_for_copies(): a new empty folder, or nil and why not.
-- resource_client: writes the copy into the target folder.
--: DiskFileAccessForCopies = {
--:   folder_change_json_codecs = json_codec_types.FolderChangeJsonCodecs,
--:   underlying_file_operations = doing.Files,
--:   key_of_file_address = Function({ String }, { String }),
--:   path_from_address = Function({ String }, { Optional(String) }),
--:   folder_address_of_disk_path = Function({ String }, { String }),
--:   file_address_of_disk_path = Function({ String }, { String }),
--:   resource_client_for_writing_copies = reaching.ResourceClient,
--:   write_bytes_to_disk_path = Function({ String, String }, { Optional(String) }),
--:   copy_execute_permission = Function({ String, String }, { Optional(String) }),
--:   remove_file_at_disk_path = Function({ String }, { Optional(String) }),
--:   create_folder_for_copies = Function({}, { Optional(String), String }),
--: }
--: is_data_type(DiskFileAccessForCopies); extends(DiskFileAccessForCopies, disk.DiskPathFromAddressNeed); extends(DiskFileAccessForCopies, execute_permission.CopyExecutePermissionDependency)
--: extends(DiskFileAccessForCopies, file_replacing.FileKeyDependency); extends(DiskFileAccessForCopies, json_codec_types.FolderChangeJsonCodecsNeed)

-- The name of a copy of a file within a folder that is copied: the file's own, with the ending of what it's written as.
local function name_inside_folder(file_name, shown_file_name)
	--: is(file_name, String); is(shown_file_name, String)
	--: returns(String)
	local ending, shown_ending = file_name:match("%.[^./]*$") or "", shown_file_name:match("%.[^./]*$") or ""
	if ending:lower() == shown_ending:lower() or ending:lower() == ".jpeg" and shown_ending == ".jpg" then return file_name end
	return file_name:sub(1, #file_name - #ending) .. shown_ending
end

function M.create_files_writing_unsaved_changes(disk_file_access, captured_files)
	--: is(disk_file_access, DiskFileAccessForCopies); is(captured_files, Map(String, unsaved_file_contents.CapturedFile))
	--: returns(doing.Files)
	local files = disk_file_access.underlying_file_operations

	local function find_captured(one)
		--: is(one, Thing)
		--: returns(Optional(unsaved_file_contents.CapturedFile))
		local captured = captured_files[disk_file_access.key_of_file_address(thing.strip_version(one.address))]
		if captured and (captured.shown_content or #captured.changed_files_inside > 0) then return captured end
		return nil
	end

	local function replace_files_inside(folder_path, captured)
		--: is(folder_path, String); is(captured, unsaved_file_contents.CapturedFile)
		--: returns(Optional(String))
		for _, changed in ipairs(captured.changed_files_inside) do
			local path = folder_path .. "/" .. changed.path_inside_folder
			local folder, file_name = path:match("^(.*/)([^/]*)$")
			local new_path = (folder or "") .. name_inside_folder(file_name or "", changed.changed_file_content.shown_file_name)
			local why = disk_file_access.write_bytes_to_disk_path(new_path, changed.changed_file_content.shown_file_bytes)
			if not why and new_path ~= path then why = disk_file_access.remove_file_at_disk_path(path) end
			if why then return "Its unsaved changes aren't in the copy of “" .. changed.path_inside_folder .. "”: " .. why end
		end
		return nil
	end

	local function copy(one, target_folder_address, target_name, on_copied)
		--: is(one, Thing); is(target_folder_address, String); is(target_name, String); is(on_copied, doing.Copied)
		--: returns(Optional(results.Operation))
		local captured = find_captured(one)
		if not captured then return files.copy(one, target_folder_address, target_name, on_copied) end
		local folder_address = thing.strip_version(target_folder_address)
		local shown_content = captured.shown_content
		if shown_content then
			local new_file = disk_file_access.folder_change_json_codecs.new_file_json_codec.write({ name = target_name, content = shown_content.shown_file_bytes }, "")
			disk_file_access.resource_client_for_writing_copies.call(folder_address, "add_file", new_file, function(result)
				if result.discriminator ~= "done" then return on_copied(results.error_message_from_result(result), {}, nil) end
				local original_path, new_folder_path = disk_file_access.path_from_address(one.address), disk_file_access.path_from_address(folder_address)
				local why = original_path and new_folder_path and disk_file_access.copy_execute_permission(original_path, new_folder_path .. "/" .. target_name)
				on_copied(why and "“" .. target_name .. "” can't be made executable: " .. why or nil, {}, why and target_name or nil)
			end)
			return { cancel = function() end }
		end
		local folder_path = disk_file_access.path_from_address(folder_address)
		if not folder_path then
			on_copied("A folder with unsaved changes in it can only be copied on this computer.", {}, nil)
			return { cancel = function() end }
		end
		return files.copy(one, target_folder_address, target_name, function(why, losses, unfinished)
			if why then return on_copied(why, losses, unfinished) end
			local trouble = replace_files_inside(folder_path .. "/" .. target_name, captured)
			on_copied(trouble, losses, trouble and target_name or nil)
		end)
	end

	local pack_files = files.pack
	-- The archive is made of copies that are written into a folder of their own first.
	local function pack(all, target_folder_address, archive_name, archive_format, on_packed)
		--: is(all, List(Thing)); is(target_folder_address, String); is(archive_name, String); is(archive_format, String); is(on_packed, doing.Copied)
		--: returns(Optional(results.Operation))
		if not pack_files then return nil end
		local has_changes = false
		for _, one in ipairs(all) do has_changes = has_changes or find_captured(one) ~= nil end
		if not has_changes then return pack_files(all, target_folder_address, archive_name, archive_format, on_packed) end
		local staging_path, why_not = disk_file_access.create_folder_for_copies()
		local steps = results.create_operation_sequence_with_progress()
		if not staging_path then
			on_packed(why_not, {}, nil)
			return steps.operation
		end
		local staged = {} --: is(staged, List(Thing))
		local function stage(i)
			--: is(i, Number)
			--: returns()
			local one = all[i]
			if not one then
				local running = pack_files(staged, target_folder_address, archive_name, archive_format, on_packed)
				if not running then return on_packed("Only files and folders on this computer can be compressed.", {}, nil) end
				return steps.set_current_operation(running)
			end
			local path = staging_path .. "/" .. one.name
			local function staged_one(why)
				--: is(why, Optional(String))
				--: returns()
				if why then return on_packed(why, {}, nil) end
				local address = disk_file_access.file_address_of_disk_path(path)
				-- Without a version, as nothing else writes there.
				staged[i] = { address = address, versioned_address = address, type_name = one.type_name, name = one.name, value = {}, can = one.can }
				stage(i + 1)
			end
			local running = copy(one, disk_file_access.folder_address_of_disk_path(staging_path), one.name, function(why) staged_one(why) end)
			if not running then return staged_one("“" .. one.name .. "” can't be compressed.") end
			steps.set_current_operation(running)
		end
		stage(1)
		return steps.operation
	end

	local writing = { trashed = files.trashed, inside_at = files.inside_at, carry = files.carry, key = files.key, is_in_trash = files.is_in_trash, put_in_trash = files.put_in_trash, put_back = files.put_back, keep_in_trash = files.keep_in_trash, copy = copy, pack = pack_files and pack or nil } --: is(writing, doing.Files)
	return writing
end

return M
