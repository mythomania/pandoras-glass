-- pdog.undoable_actions's Files, for what is on another computer, which does it there (pdog.remote_files).
--
--   files_there(folder_change_json_codecs, remote_files_json_codecs, reach, files_at, removed_at, find_item_containing_folder) -> Files. files_at: the address of the RemoteFiles. removed_at: of the folder with what they have moved to the trash
local texts = require("unicode.text_operations")
local doing = require("pdog.undoable_actions")
local containing_folders = require("pdog.find_item_containing_folder")
local json = require("web.json")
local reaching = require("pdog.resource_client")
local results = require("results")
local thing = require("pdog.resource")
local json_list_filtering = require("web.json_list_filtering")
--: local json_codec_types = require("web.json_codec_types")

--: local Json = json.Json

--: local folders = require("folders.folder")

local INVALID_RESPONSE = "Invalid response."

return function(folder_change_json_codecs, remote_files_json_codecs, reach, files_at, removed_at, find_item_containing_folder)
	--: is(folder_change_json_codecs, json_codec_types.FolderChangeJsonCodecs); is(remote_files_json_codecs, json_codec_types.RemoteFilesJsonCodecs); is(reach, reaching.ResourceClient); is(files_at, String); is(removed_at, String); is(find_item_containing_folder, containing_folders.FindItemContainingFolder)
	-- A folder as a parameter, which needs the address with the version.
	local function given_folder(at, told)
		--: is(at, String); is(told, Function({ Optional(folders.Folder), String }, {}))
		--: returns()
		reach.find_resource(at, function(found)
			if found.discriminator ~= "done" then return told(nil, results.error_message_from_result(found)) end
			local is_read, folder = pcall(function() return folder_change_json_codecs.folder_json_codec.read(found.value.value) end)
			if not is_read then return told(nil, INVALID_RESPONSE) end
			told(folder, "")
		end)
	end

	local function put_in_trash(one, told)
		--: is(one, thing.Resource); is(told, doing.Put)
		--: returns()
		local folder_at, name = thing.split_entry_address(one.address)
		if not folder_at or not name then return told(nil, "Only items in a folder can be moved to the trash.") end
		given_folder(folder_at, function(folder, why)
			if folder == nil then return told(nil, why) end
			local request = remote_files_json_codecs.move_to_trash_request_json_codec.write({ folder = folder, name = name, entity_tag = thing.find_entity_tag(one) or "" }, "")
			reach.call(files_at, "put_in_trash", request, function(put)
				if put.discriminator ~= "done" then return told(nil, results.error_message_from_result(put)) end
				local is_read, trashed_name = pcall(function() return remote_files_json_codecs.move_to_trash_result_json_codec.read(put.value.value).name end)
				if not is_read then return told(nil, INVALID_RESPONSE) end
				told(thing.in_folder(reach, removed_at, trashed_name), "")
			end)
		end)
	end

	local function copy(one, folder_at, name, told)
		--: is(one, thing.Resource); is(folder_at, String); is(name, String); is(told, doing.Copied)
		--: returns(Optional(results.Operation))
		local from_at, own_name = thing.split_entry_address(one.address)
		if not from_at or not own_name then return nil end
		local steps = results.create_operation_sequence_with_progress()
		given_folder(from_at, function(from, why)
			if from == nil then return told(why, {}, nil) end
			given_folder(thing.strip_version(folder_at), function(to, trouble)
				if to == nil then return told(trouble, {}, nil) end
				if steps.is_canceled() then return told("Copying was stopped.", {}, nil) end
				local request = remote_files_json_codecs.remote_copy_request_json_codec.write({ folder = from, name = own_name, entity_tag = thing.find_entity_tag(one) or "", to = to, to_name = name }, "")
				local running = reach.call(files_at, "copy", request, function(copied)
					if copied.discriminator ~= "done" then return told(results.error_message_from_result(copied), {}, name .. ".part") end
					local function is_data_loss(item)
						--: is(item, Json)
						--: returns(Boolean)
						return (pcall(function() return remote_files_json_codecs.data_loss_json_codec.read(item) end))
					end
					local is_read, losses = pcall(function() return remote_files_json_codecs.remote_copy_result_json_codec.read(json_list_filtering.remove_unreadable_list_items(copied.value.value, { is_data_loss })).losses end)
					if not is_read then return told(INVALID_RESPONSE, {}, nil) end
					told(nil, losses, nil)
				end)
				local follow = running.subscribe_to_progress
				if follow then follow(steps.report_progress) end
				steps.set_current_operation(running)
			end)
		end)
		return steps.operation
	end

	local files = { trashed = function() return nil end, key = function(at) return at end, is_in_trash = function(at) return texts.starts_with(at, removed_at .. "/") end, put_in_trash = put_in_trash, put_back = function(one, folder, _, name, told)
		local request = folder_change_json_codecs.folder_entry_destination_json_codec.write({ folder = folder, name = name }, "")
		reach.call(one.versioned_address, "move_to", request, function(moved) told(moved.discriminator ~= "done" and results.error_message_from_result(moved) or nil) end)
	end, keep_in_trash = function(_, _, told) told("The content can't be moved to the trash from here.") end, inside_at = function() return nil end, copy = copy, carry = function() return nil end, find_item_containing_folder = find_item_containing_folder } --: is(files, doing.Files)
	return files
end
