-- The steps that can be undone and redone, as a list that can be followed (search.item_list): a row for each step of each open window, and of the text it shows
-- (pdog.history makes it). docs/history.md
--
--   Listing: as search.item_list's, of these rows. It reads the windows' steps only when it's listed, and while it's followed
--   Row: key, name, properties: as search.item_list's. The name says what was done, as Undo names it: "Rename “sea”"
--     go_to_step(told): undoes every step that was done after this one, or redoes this one and those before it, in the order that Undo and Redo take them. nil: it's
--       the last step that is done, or its window can't go there
--     undo_from_step(told): undoes this step and every step done after it. nil: it is undone
--   Properties, of which a row has those that are known:
--     thing: the name of what its window shows. state: "done", "undone", or "failed": it couldn't be undone or redone when that was last tried
--     done_at: when it was done; unknown for typing from before the program started
--     note: why it can't be undone or redone; "Current state" for the last step that is done; "Current state before the last jump"
--     order: sorts steps as they were done, and those of one window as Undo takes them; it has no other meaning
local listing = require("search.item_list")
local property = require("search.property")
local results = require("results")

--: local Running = results.Operation
--: local Nothing = results.NoValue
local Row = {} --: is_interface(Row)
Row.key = {} --: is_interface_field(Row.key, results.Key(String))
Row.name = {} --: is_interface_field(Row.name, String)
Row.properties = {} --: is_interface_field(Row.properties, List(property.Property))
Row.go_to_step = {} --: is_interface_field(Row.go_to_step, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
Row.undo_from_step = {} --: is_interface_field(Row.undo_from_step, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
--: extends(Row, listing.Row)
--: Changes = {
--:   changed_rows = List(Row),
--:   removed_keys = List(String),
--: }
local Listing = {} --: is_interface(Listing)
function Listing.list(on_history_listing_list_result)
	--: is(on_history_listing_list_result, results.ResultCallback(results.ListPage(Row)))
	--: returns(Running)
end
function Listing.find_row_by_key(history_row_key, on_history_listing_find_row_by_key_result)
	--: is(history_row_key, results.Key(String))
	--: is(on_history_listing_find_row_by_key_result, results.ResultCallback(Optional(Row)))
	--: returns(Running)
end
Listing.subscribe_to_changes = {} --: is_interface_field(Listing.subscribe_to_changes, Optional(Function({ results.EventListener(Changes) }, { Running })))

local history_rows_interface_function_effects = {
	[Row.go_to_step] = { is_safe_to_repeat = true },
	[Row.undo_from_step] = { is_safe_to_repeat = true },
	[Listing.list] = { changes_nothing_observable = true },
	[Listing.find_row_by_key] = { changes_nothing_observable = true },
	[Listing.subscribe_to_changes] = { changes_nothing_observable = true },
}
--: is(history_rows_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { Row = Row, Listing = Listing, history_rows_interface_function_effects = history_rows_interface_function_effects }
