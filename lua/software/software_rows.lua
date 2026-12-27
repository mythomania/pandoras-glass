-- The installed software of this computer from all of its sources, as a list (finding.listing): a row for each program or package, also where several sources or a
-- desktop entry know the same one. docs/software.md says how they are joined.
--
--   Listing: as finding.listing's, of these rows. Nothing is told between two listings: what is installed is read when it's listed
--   Row: key, name, properties: as finding.listing's. name: what the desktop's menu calls it, where it has one entry there, and the package's name otherwise
--     remove_software(told): removes it through its source. No row has it yet: nothing here changes what is installed (docs/software.md). It is declared so
--       that a row is a thing with an address, as the rows of the other lists are, which the list's view tells rows apart by
--   Properties, of which a row has those that are known:
--     package: the name that its source has for it. version. source: the source's name; one for each source that has it. size_bytes. installed: a time
--     installed_as: "requested": a person asked for it. "dependency": other software needs it. installed_as_guessed: that "requested" is what its source takes
--       to be likely, not what is written down anywhere. note: what it is. origin: where it came from. icon: the path of its icon's file
--   And of a row that was asked for by its key (find_one), as they take more reading:
--     files: where its files are, one path per line. settings: where it keeps its settings. settings_guessed: that this folder was only found by its name
--     needs, needed_by: other rows, one per line as key, a tab and name. running: its processes, one per line as the key that the list of running programs has, a tab
--       and name
--     install, remove, update: what such a change takes with its source: "no": it can't be done through the source. Else words separated by tabs, none if it takes
--       nothing: "privileges", "declaration=WHAT", "restart=program", "restart=session" or "restart=computer"
local listing = require("finding.listing")
local property = require("finding.property")
local results = require("results")

--: local Running = results.Running
--: local Nothing = results.Nothing
--: Row = {
--:   key = results.Key(String),
--:   name = String,
--:   properties = List(property.Property),
--:   remove_software = Optional(Function({ results.Told(Nothing) }, { Running })),
--: }
--: extends(Row, listing.Row)
--: Changes = {
--:   rows = List(Row),
--:   gone = List(String),
--: }
--: Listing = {
--:   list = results.ReadOnly(Function({ results.Told(results.Part(Row)) }, { Running })),
--:   find_one = results.ReadOnly(Function({ String, results.Told(Optional(Row)) }, { Running })),
--:   follow_changes = Optional(results.ReadOnly(Function({ results.Follower(Changes) }, { Running }))),
--: }

return {}
