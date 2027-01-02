-- The trash of the desktop, so that files that are removed here appear there. linux.trash and windows.trash implement it. Paths have the
-- form that files.file_system describes.

local results = require("results")

-- Takes the path in the trash and "", or nil and an error message.
--: TrashedPathCallback = Function({ Optional(String), String }, {})
-- Takes nil, or an error message.
--: TrashCompletionCallback = Function({ Optional(String) }, {})
-- path: Where the item is in the trash.
-- origin: The path that the item had.
-- trashed_at_unix_seconds: nil if unknown.
--: TrashInfo = {
--:   path = String,
--:   origin = String,
--:   trashed_at_unix_seconds = Optional(Number),
--: }
-- In all functions, expected_entity_tag is the entity_tag that the folders.folder.Entry had when the user saw it. They fail if another item
-- is there now. nil: any item.
--
-- move_path_to_trash(path, expected_entity_tag, callback, trash_info): Fails without removing anything if there is no trash. trash_info: Is
--   recorded instead of the path and the current time, to undo restoring an item. nil to record the path and the current time.
-- restore_from_trash(path, destination_path, expected_entity_tag, callback): The destination must be free.
-- add_file_content(path, content, callback): Adds the content as if a file with this path had been removed.
-- delete_permanently(path, expected_entity_tag, callback): If it's canceled while deleting a folder, a part of the folder is deleted.
-- is_in_trash(path): Returns whether the path is in the trash. Items can have other names there.
--
-- These are nil where the trash can't be listed:
-- list_trash_items(callback): Lists the items of every trash that the user has on the volumes that are mounted now. Items without a
--   recorded origin are left out.
-- find_trash_info(path): Returns what was recorded about the item at this path in the trash, or nil if the path isn't an item itself, such
--   as one in a trashed folder.
-- list_trash_folders(): Returns the folders that directly contain the items, to subscribe to their changes.
local Trash = {} --: is_interface(Trash)
function Trash.move_path_to_trash(item_path, expected_entity_tag, on_trashed, recorded_trash_info)
	--: is(item_path, String); is(expected_entity_tag, Optional(String)); is(on_trashed, TrashedPathCallback); is(recorded_trash_info, Optional(TrashInfo))
	--: returns()
end
function Trash.restore_from_trash(trashed_path, destination_path, expected_entity_tag, on_restored)
	--: is(trashed_path, String); is(destination_path, String); is(expected_entity_tag, Optional(String)); is(on_restored, TrashCompletionCallback)
	--: returns()
end
function Trash.add_file_content(file_path, file_content, on_trashed)
	--: is(file_path, String); is(file_content, String); is(on_trashed, TrashedPathCallback)
	--: returns()
end
function Trash.delete_permanently(trashed_path, expected_entity_tag, on_deleted)
	--: is(trashed_path, String); is(expected_entity_tag, String); is(on_deleted, TrashCompletionCallback)
	--: returns(results.Operation)
end
function Trash.is_in_trash(item_path)
	--: is(item_path, String)
	--: returns(Boolean)
end
Trash.list_trash_items = {} --: is_interface_field(Trash.list_trash_items, Optional(Function({ Function({ List(TrashInfo) }, {}) }, {})))
Trash.find_trash_info = {} --: is_interface_field(Trash.find_trash_info, Optional(Function({ String }, { Optional(TrashInfo) })))
Trash.list_trash_folders = {} --: is_interface_field(Trash.list_trash_folders, Optional(Function({}, { List(String) })))

return { Trash = Trash }
