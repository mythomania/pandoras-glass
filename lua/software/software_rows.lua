-- The installed software of this computer from all of its sources, as a list (search.item_list): a row for each program or package, also where several sources or a
-- desktop entry know the same one. docs/software.md says how they are joined.
--
--   Listing: as search.item_list's, of these rows. Nothing is told between two listings: what is installed is read when it's listed
--   Row: key, name, properties: as search.item_list's. name: what the desktop's menu calls it, where it has one entry there, and the package's name otherwise
--     A row has no functions: nothing here changes what is installed (docs/software.md). It has an address all the same, as what a list tells by its key does (web.codec)
--   Properties, of which a row has those that are known:
--     package: the name that its source has for it. version. source: the source's name; one for each source that has it. size_bytes. installed: a time
--     installed_as: "requested": a person asked for it. "dependency": other software needs it. installed_as_guessed: that "requested" is what its source takes
--       to be likely, not what is written down anywhere. note: what it is. origin: where it came from. icon: the path of its icon's file
--   And of a row that was asked for by its key (find_row_by_key), as they take more reading:
--     files: where its files are, one path per line. settings: where it keeps its settings. settings_guessed: that this folder was only found by its name
--     needs, needed_by: other rows, one per line as key, a tab and name. running: its processes, one per line as the key that the list of running programs has, a tab
--       and name
--     install, remove, update: what such a change takes with its source: "no": it can't be done through the source. Else words separated by tabs, none if it takes
--       nothing: "privileges", "declaration=WHAT", "restart=program", "restart=session" or "restart=computer"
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

return {}
