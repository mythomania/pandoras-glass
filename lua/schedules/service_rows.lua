-- The services of this computer, as a list that can be followed (search.item_list): a row for each service that an init system knows, also those that don't run.
--
--   Listing: as search.item_list's, of these rows. It hears of changes only while it's followed
--   Row: key, name, properties: as search.item_list's. The functions are schedules.service's, each nil where it doesn't apply to the service as it is now:
--     start_service: it doesn't run. stop_service: it runs, or is on the way there. restart_service: it runs
--     enable_service, disable_service: whether it's started with the computer, or with the login of its person; they start and stop nothing now. Both nil where that can't be chosen
--   Properties, of which a row has those that are known:
--     note: what it is, as its init system describes it. scope: "system" or "user": whose init system looks after it
--     state: "running", "starting", "stopping", "stopped", "failed", "restarting" (it ended by itself and is started again)
--     starts_with_computer: yes or no. running_since: a time, of one that runs
local listing = require("search.item_list")
local property = require("search.property")
local results = require("results")

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: Row = {
--:   key = results.Key(String),
--:   name = String,
--:   properties = List(property.Property),
--:   start_service = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))),
--:   stop_service = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))),
--:   restart_service = Optional(Function({ results.ResultCallback(Nothing) }, { Running })),
--:   enable_service = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))),
--:   disable_service = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))),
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
