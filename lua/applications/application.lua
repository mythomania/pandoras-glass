-- The programs that a desktop has in its menu, and starting one. For what this program has no way of its own for: it comes after everything else (docs/launcher.md).
--
--   Applications: list(told): all that are to be shown. A loss for each that can't be read or run
--   Application: key: by which it's the same one next time. name. about: what it is, such as "Web Browser", or "". words: more that it's found by
--     start(told): done once the system has taken it. Whether it came up, nobody says: it runs apart from this program, and goes on when this one ends
local results = require("results")

--: Application = { key = results.Key(String), name = String, description = String, keywords = List(String), start = Function({ results.ResultCallback(results.NoValue) }, { results.Operation }) }
--: is_data_type(Application)
local Applications = {} --: is_interface(Applications)
Applications.list = {} --: is_interface_field(Applications.list, results.ReadOnly(Function({ results.ResultCallback(results.WithDataLosses(List(Application))) }, { results.Operation })))

return { Applications = Applications }
