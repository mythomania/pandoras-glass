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
local TrashListing = {} --: is_interface(TrashListing)
function TrashListing.list(on_trash_listing_list_result)
	--: is(on_trash_listing_list_result, results.ResultCallback(results.ListPage(TrashRow)))
	--: returns(Operation)
end
function TrashListing.find_row_by_key(trash_row_key, on_trash_listing_find_row_by_key_result)
	--: is(trash_row_key, results.Key(String))
	--: is(on_trash_listing_find_row_by_key_result, results.ResultCallback(Optional(TrashRow)))
	--: returns(Operation)
end
TrashListing.subscribe_to_changes = {} --: is_interface_field(TrashListing.subscribe_to_changes, Optional(Function({ results.EventListener(TrashRowChanges) }, { Operation })))

-- The names of the properties of a row. Unknown ones are omitted.
-- PATH: Where the item is in the trash.
-- ORIGIN: The path that the item had.
-- TRASHED: The time at which it was moved to the trash.

local trash_rows_interface_function_effects = {
	[TrashListing.list] = { changes_nothing_observable = true },
	[TrashListing.find_row_by_key] = { changes_nothing_observable = true },
	[TrashListing.subscribe_to_changes] = { changes_nothing_observable = true },
}
--: is(trash_rows_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { PATH = "path", ORIGIN = "original_path", TRASHED = "trashed_at_unix_seconds", TrashListing = TrashListing, trash_rows_interface_function_effects = trash_rows_interface_function_effects }
