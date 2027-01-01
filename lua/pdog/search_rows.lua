-- What a saved search finds, as a list that can be followed (search.item_list): a row for each thing that the search finds now (pdog.saved_searches makes it).
-- docs/properties.md, "A search saved as a place"
--
--   Listing: as search.item_list's, of these rows. It searches when it's listed, and again when something changed while it's followed
--   Row: key, name, properties: as search.item_list's. The key is made of the thing's path or address, written so that it can be part of an address. name: the thing's name
--     where it is; of a thing that has no path, what the search calls it
--   Properties, one of:
--     path: where the thing is. The thing itself is the file or folder there, with all that a file or folder has
--     address: of a thing that has no path, such as a web address or a row of a list. The thing itself is what is there now (pdog.address_resolution)
--
-- A row has no functions: what is done with a found thing is done with the thing that it is.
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

return { PATH = "path", AT = "address" }
