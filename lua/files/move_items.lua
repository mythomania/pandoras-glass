-- Moves items by path, for implementations of files.trash. Returns a function that moves an item to a path that has to be free on the same
-- file system. It takes the source path, the destination path, the entity tag that the item must have (nil: any), and a callback, which
-- receives nil or an error message.
local folder = require("folders.folder")
local file_system = require("files.file_system")
local paths = require("path")
local results = require("results")

--: Options = { get_folder = Function({ String }, { folder.Folder }), files = file_system.FileSystem }
--: is_data_type(Options)

local function get_file_name(path)
	--: is(path, String)
	--: returns(String)
	return path:match("[^/]*$") or path
end

local function create_item_mover(o)
	--: is(o, Options)
	--: returns(Function({ String, String, Optional(String), Function({ Optional(String) }, {}) }, {}))
	local function move_item(source_path, destination_path, expected_entity_tag, callback)
		--: is(source_path, String); is(destination_path, String); is(expected_entity_tag, Optional(String))
		--: is(callback, Function({ Optional(String) }, {}))
		--: returns()
		folder.get_entry_if_unchanged(o.get_folder(paths.dirname(source_path)), get_file_name(source_path), expected_entity_tag, function(entry_result)
			if entry_result.discriminator ~= "done" then return callback(results.error_message_from_result(entry_result)) end
			local entry, destination = entry_result.value, { folder = o.get_folder(paths.dirname(destination_path)), name = get_file_name(destination_path) } --: is(destination, folder.EntryDestination)
			if entry.discriminator == "file" and entry.move_to then entry.move_to(destination, function(move_result) callback(move_result.discriminator ~= "done" and results.error_message_from_result(move_result) or nil) end)
			elseif entry.discriminator == "folder" and entry.move_to then entry.move_to(destination, function(move_result) callback(move_result.discriminator ~= "done" and results.error_message_from_result(move_result) or nil) end)
			else
				local is_renamed, error_message = o.files.rename_without_replacing(source_path, destination_path)
				callback(not is_renamed and (error_message or "it can't be moved") or nil)
			end
		end)
	end
	return move_item
end

return create_item_mover
