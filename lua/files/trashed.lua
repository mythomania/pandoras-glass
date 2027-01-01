-- What is in the trash, as a list that can be followed (search.item_list): a row for each item of every trash that the person has, whatever system keeps it
-- (files.trash_list makes it from a files.trash Trash, so the Recycle Bin of Windows is listed by the same rows once windows.trash can list).
--
--   Listing: as search.item_list's, of these rows. It looks at the trash when it's listed, and again whenever one of the trash's folders changes while it's followed
--   Row: key, name, properties: as search.item_list's. The key is made of the item's path in the trash, written so that it can be part of an address.
--     name: the name that the item had where it was, which several rows can have
--   Properties, of which a row has those that are known:
--     path: where the item is now, in the trash. The item itself is the file or folder there, with all that a file or folder has
--     original_path: where it was. trashed_at_unix_seconds: when it was moved to the trash
--
-- Putting back and deleting aren't functions of a row: they are changes to files, which what changes files does (pdog.undoable_actions), so that they can be undone with the others.
local listing = require("search.item_list")
local property = require("search.property")
local results = require("results")

--: local Running = results.Operation
--: Row = {
--:   key = results.Key(String),
--:   name = String,
--:   properties = List(property.Property),
--: }
--: extends(Row, listing.Row)
--: Changes = {
--:   changed_rows = List(Row),
--:   removed_keys = List(String),
--: }
--: Listing = {
--:   list = results.ReadOnly(Function({ results.ResultCallback(results.ListPage(Row)) }, { Running })),
--:   find_row_by_key = results.ReadOnly(Function({ results.Key(String), results.ResultCallback(Optional(Row)) }, { Running })),
--:   subscribe_to_changes = Optional(results.ReadOnly(Function({ results.EventListener(Changes) }, { Running }))),
--: }

return { PATH = "path", ORIGIN = "original_path", TRASHED = "trashed_at_unix_seconds" }
