-- A list of things that aren't files, for showing it as a folder is shown: what a Folder has for reading, with properties in place of files.
--
--   Listing:
--     list(told): all of it, as it is now
--     find_one(key, told): the row with this key; nil: there is none now
--     follow_changes(follower): rows that are new or have other properties, and the keys of those that are gone, together as they happened. After `started` with
--       can_have_missed_events, list again. nil: it can only be listed again. A listing may measure only while somebody follows it
--   Row:
--     key: the same one for the same thing in every listing and change, and never that of another. name: for people
--     properties: search.property's, the unit at the end of each name (memory_bytes). What is unknown isn't among them. parent_key: the key of the row that this one belongs under
--
-- A kind of list has a Row of its own with the functions of its things, which extends this one, and a Changes and a Listing of those (processes.program_rows). They are no Listing of this
-- file for the checker, as a list of rows of a kind could get a row of another put into it; what shows lists reads them as carried, where they are the same.
local property = require("search.property")
local results = require("results")

--: local Operation = results.Operation
--: Row = {
--:   key = results.Key(String),
--:   name = String,
--:   properties = List(property.Property),
--: }
--: ListChanges = {
--:   rows = List(Row),
--:   deleted_keys = List(String),
--: }
--: Listing = {
--:   list = results.ReadOnly(Function({ results.ResultCallback(results.ListPage(Row)) }, { Operation })),
--:   find_one = results.ReadOnly(Function({ String, results.ResultCallback(Optional(Row)) }, { Operation })),
--:   follow_changes = Optional(results.ReadOnly(Function({ results.EventListener(ListChanges) }, { Operation }))),
--: }

return { PARENT_KEY_PROPERTY_NAME = "parent_key" }
