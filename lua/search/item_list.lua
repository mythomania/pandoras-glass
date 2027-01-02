-- A list of items that aren't files, with what is needed to show it like a folder.
--
-- Each kind of list has its own Row type, which extends this one with the functions of its items, and its own ListChanges and Listing types
-- (see processes.program_rows). The type checker doesn't accept those as this file's Listing, because a Row of another kind could be put
-- into their lists. Code that shows any list treats their values as opaque.
local property = require("search.property")
local results = require("results")

--: local Operation = results.Operation
-- key: Identifies the item in all listings and changes. Never refers to another item. name: For the user interface.
-- properties: Unknown values are omitted. The property PARENT_KEY_PROPERTY_NAME has the key of the parent row.
--: Row = {
--:   key = results.Key(String),
--:   name = String,
--:   properties = List(property.Property),
--: }
-- changed_rows: Rows that are new or whose properties have changed. removed_keys: The keys of rows that are no longer in the list, whatever became of the items.
--: ListChanges = {
--:   changed_rows = List(Row),
--:   removed_keys = List(String),
--: }
-- find_row_by_key(key, callback): Calls back with nil if there is no such row now.
-- subscribe_to_changes(listener): Reports changes that happened together as one event. After "started" with can_have_missed_events, list again.
--   nil if the source doesn't report changes. A source may measure values only while it has a listener.
local Listing = {} --: is_interface(Listing)
function Listing.list(on_item_listing_list_result)
	--: is(on_item_listing_list_result, results.ResultCallback(results.ListPage(Row)))
	--: returns(Operation)
end
function Listing.find_row_by_key(item_row_key, on_item_listing_find_row_by_key_result)
	--: is(item_row_key, results.Key(String))
	--: is(on_item_listing_find_row_by_key_result, results.ResultCallback(Optional(Row)))
	--: returns(Operation)
end
Listing.subscribe_to_changes = {} --: is_interface_field(Listing.subscribe_to_changes, Optional(Function({ results.EventListener(ListChanges) }, { Operation })))

local item_list_interface_function_effects = {
	[Listing.list] = { changes_nothing_observable = true },
	[Listing.find_row_by_key] = { changes_nothing_observable = true },
	[Listing.subscribe_to_changes] = { changes_nothing_observable = true },
}
--: is(item_list_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { PARENT_KEY_PROPERTY_NAME = "parent_key", Listing = Listing, item_list_interface_function_effects = item_list_interface_function_effects }
