-- The rows of the list of the trash (search.item_list). files.trash_list creates the list.
--
-- Restoring and deleting aren't functions of a row, because they change files: pdog.trash_actions has them.
local item_list = require("search.item_list")
local property = require("search.property")
local results = require("results")

--: local Operation = results.Operation
-- key: Made from the path in the trash, in a form that can be a part of an address.
-- name: The name that the item had. Several rows can have the same.
--: TrashRow = {
--:   key = results.Key(String),
--:   name = String,
--:   properties = List(property.Property),
--: }
--: extends(TrashRow, item_list.Row)
--: TrashRowChanges = {
--:   changed_rows = List(TrashRow),
--:   removed_keys = List(String),
--: }
--: TrashListing = {
--:   list = results.ReadOnly(Function({ results.ResultCallback(results.ListPage(TrashRow)) }, { Operation })),
--:   find_row_by_key = results.ReadOnly(Function({ results.Key(String), results.ResultCallback(Optional(TrashRow)) }, { Operation })),
--:   subscribe_to_changes = Optional(results.ReadOnly(Function({ results.EventListener(TrashRowChanges) }, { Operation }))),
--: }

-- The names of the properties of a row. Unknown ones are omitted.
-- PATH: Where the item is in the trash.
-- ORIGIN: The path that the item had.
-- TRASHED: The time at which it was moved to the trash.
return { PATH = "path", ORIGIN = "original_path", TRASHED = "trashed_at_unix_seconds" }
