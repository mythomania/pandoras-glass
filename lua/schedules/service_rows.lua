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
local Row = {} --: is_interface(Row)
Row.key = {} --: is_interface_field(Row.key, results.Key(String))
Row.name = {} --: is_interface_field(Row.name, String)
Row.properties = {} --: is_interface_field(Row.properties, List(property.Property))
Row.start_service = {} --: is_interface_field(Row.start_service, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
Row.stop_service = {} --: is_interface_field(Row.stop_service, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
Row.restart_service = {} --: is_interface_field(Row.restart_service, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
Row.enable_service = {} --: is_interface_field(Row.enable_service, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
Row.disable_service = {} --: is_interface_field(Row.disable_service, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
--: extends(Row, listing.Row)
--: Changes = {
--:   changed_rows = List(Row),
--:   removed_keys = List(String),
--: }
local Listing = {} --: is_interface(Listing)
function Listing.list(on_service_listing_list_result)
	--: is(on_service_listing_list_result, results.ResultCallback(results.ListPage(Row)))
	--: returns(Running)
end
function Listing.find_row_by_key(service_row_key, on_service_listing_find_row_by_key_result)
	--: is(service_row_key, results.Key(String))
	--: is(on_service_listing_find_row_by_key_result, results.ResultCallback(Optional(Row)))
	--: returns(Running)
end
Listing.subscribe_to_changes = {} --: is_interface_field(Listing.subscribe_to_changes, Optional(Function({ results.EventListener(Changes) }, { Running })))

local service_rows_interface_function_effects = {
	[Row.start_service] = { is_safe_to_repeat = true },
	[Row.stop_service] = { is_safe_to_repeat = true },
	[Row.enable_service] = { is_safe_to_repeat = true },
	[Row.disable_service] = { is_safe_to_repeat = true },
	[Listing.list] = { changes_nothing_observable = true },
	[Listing.find_row_by_key] = { changes_nothing_observable = true },
	[Listing.subscribe_to_changes] = { changes_nothing_observable = true },
}
--: is(service_rows_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { Row = Row, Listing = Listing, service_rows_interface_function_effects = service_rows_interface_function_effects }
