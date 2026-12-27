-- A list of things that aren't files, for showing it as a folder is shown: what a Folder has for reading, with properties in place of files.
--
--   Listing:
--     list(told): all of it, as it is now
--     find_one(key, told): the row with this key; nil: there is none now
--     follow_changes(follower): rows that are new or have other properties, and the keys of those that are gone, together as they happened. After `started` with
--       can_have_missed_some, list again. nil: it can only be listed again. A listing may measure only while somebody follows it
--   Row:
--     key: the same one for the same thing in every listing and change, and never that of another. name: for people
--     properties: finding.property's, the unit at the end of each name (memory_bytes). What is unknown isn't among them. parent_key: the key of the row that this one belongs under
--
-- A kind of list has a Row of its own with the functions of its things, which extends this one, and a Changes and a Listing of those (running.program_rows). They are no Listing of this
-- file for the checker, as a list of rows of a kind could get a row of another put into it; what shows lists reads them as carried, where they are the same.
local property = require("finding.property")
local results = require("results")

--: local Running = results.Running
--: Row = {
--:   key = results.Key(String),
--:   name = String,
--:   properties = List(property.Property),
--: }
--: Changes = {
--:   rows = List(Row),
--:   gone = List(String),
--: }
--: Listing = {
--:   list = results.ReadOnly(Function({ results.Told(results.Part(Row)) }, { Running })),
--:   find_one = results.ReadOnly(Function({ String, results.Told(Optional(Row)) }, { Running })),
--:   follow_changes = Optional(results.ReadOnly(Function({ results.Follower(Changes) }, { Running }))),
--: }

return { PARENT = "parent_key" }
