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
--: Row = {
--:   key = results.Key(String),
--:   name = String,
--:   properties = List(property.Property),
--:   go_to_step = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))),
--:   undo_from_step = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))),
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

return {}
