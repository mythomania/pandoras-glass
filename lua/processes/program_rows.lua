-- What runs, as a list that can be followed (search.item_list): a row for each running program, with what it uses now.
--
--   Listing: as search.item_list's, of these rows. It measures only while it's followed, and then tells the rows whose numbers are others than the last time
--   Row: key, name, properties: as search.item_list's. The functions are processes.running_program's, for the program with what it has started:
--     pause, go_on: nil where it can't be paused. ask_to_end, end_now
--   Properties, of which a row has those that are known:
--     command: what it was started with. It can have private things in it. process_number. parent_key: of the one that started it. user_name: whose it is. state: "running", "waiting", "paused", "ended"
--     started_at: a time. processor_share: of one processor since the time before, so 2 is two of them in full. memory_bytes: its own, without what others would have to load anyway
--     read_bytes_per_second, written_bytes_per_second: from and to disks since the time before. read_bytes, written_bytes: since it began
--     started_count: how many programs that it started, or that those started, still run; not there if none
local listing = require("search.item_list")
local property = require("search.property")
local results = require("results")

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: Row = {
--:   key = results.Key(String),
--:   name = String,
--:   properties = List(property.Property),
--:   pause = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))),
--:   go_on = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))),
--:   ask_to_end = results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running })),
--:   end_now = results.Idempotent(results.Destructive(Function({ results.ResultCallback(Nothing) }, { Running }))),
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
