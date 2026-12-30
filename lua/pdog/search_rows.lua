-- What a saved search finds, as a list that can be followed (finding.listing): a row for each thing that the search finds now (pdog.saved_searches makes it).
-- docs/properties.md, "A search saved as a place"
--
--   Listing: as finding.listing's, of these rows. It searches when it's listed, and again when something changed while it's followed
--   Row: key, name, properties: as finding.listing's. The key is made of the thing's path or address, written so that it can be part of an address. name: the thing's name
--     where it is; of a thing that has no path, what the search calls it
--   Properties, one of:
--     path: where the thing is. The thing itself is the file or folder there, with all that a file or folder has
--     address: of a thing that has no path, such as a web address or a row of a list. The thing itself is what is there now (pdog.things_at)
--
-- A row has no functions: what is done with a found thing is done with the thing that it is.
local listing = require("finding.listing")
local property = require("finding.property")
local results = require("results")

--: local Running = results.Operation
--: Row = {
--:   key = results.Key(String),
--:   name = String,
--:   properties = List(property.Property),
--: }
--: extends(Row, listing.Row)
--: Changes = {
--:   rows = List(Row),
--:   gone = List(String),
--: }
--: Listing = {
--:   list = results.ReadOnly(Function({ results.ResultCallback(results.ListPage(Row)) }, { Running })),
--:   find_one = results.ReadOnly(Function({ String, results.ResultCallback(Optional(Row)) }, { Running })),
--:   follow_changes = Optional(results.ReadOnly(Function({ results.Follower(Changes) }, { Running }))),
--: }

return { PATH = "path", AT = "address" }
