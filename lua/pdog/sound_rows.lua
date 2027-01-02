-- What gives and takes sound, as a list that can be followed (search.item_list): a row for each tile that the view "Sound connections" has with everything shown
-- (pdog.sound_connections), called as the tile is. It's for finding a thing and seeing what it's connected to; connecting is the view's.
--
--   Listing: as search.item_list's, of these rows (pdog.sound_stream_list makes it). It looks only when what gives and takes sound says that something is
--     different, and only while it's followed. How loud a thing is isn't in a row: that is told many times a second
--   Row: key, name, properties: as search.item_list's. The key is its first thing's, written so that it can be part of an address.
--     disconnect_all_audio(told): ends every connection of its things, one after the other; nil if it has none. What the session's manager connects again by its
--       rules is connected again
--   Properties, of which a row has those that are known:
--     app: what the app is called, of what an app plays or records. kind: "app", "device" or "monitor": what a device that plays is playing, to be recorded
--     direction: "plays": an app that gives sound, a device that takes it. "records": an app that takes sound, a device that gives it.
--       "both": a device that does both, as one row. A monitor has none
--     connected_to: the names of the rows that it gives to or takes from, with ", " between them. is_active: whether sound goes through it now, silence too
--
-- Not a row: what an app put there for its own use ("internal"), such as its level meters, and the end of a remembered connection that isn't there.
local listing = require("search.item_list")
local property = require("search.property")
local results = require("results")

--: local Running = results.Operation
--: local Nothing = results.NoValue
local Row = {} --: is_interface(Row)
Row.key = {} --: is_interface_field(Row.key, results.Key(String))
Row.name = {} --: is_interface_field(Row.name, String)
Row.properties = {} --: is_interface_field(Row.properties, List(property.Property))
Row.disconnect_all_audio = {} --: is_interface_field(Row.disconnect_all_audio, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
--: extends(Row, listing.Row)
--: Changes = {
--:   changed_rows = List(Row),
--:   removed_keys = List(String),
--: }
local Listing = {} --: is_interface(Listing)
function Listing.list(on_sound_listing_list_result)
	--: is(on_sound_listing_list_result, results.ResultCallback(results.ListPage(Row)))
	--: returns(Running)
end
function Listing.find_row_by_key(sound_row_key, on_sound_listing_find_row_by_key_result)
	--: is(sound_row_key, results.Key(String))
	--: is(on_sound_listing_find_row_by_key_result, results.ResultCallback(Optional(Row)))
	--: returns(Running)
end
Listing.subscribe_to_changes = {} --: is_interface_field(Listing.subscribe_to_changes, Optional(Function({ results.EventListener(Changes) }, { Running })))

local sound_rows_interface_function_effects = {
	[Row.disconnect_all_audio] = { is_safe_to_repeat = true },
	[Listing.list] = { changes_nothing_observable = true },
	[Listing.find_row_by_key] = { changes_nothing_observable = true },
	[Listing.subscribe_to_changes] = { changes_nothing_observable = true },
}
--: is(sound_rows_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { Row = Row, Listing = Listing, sound_rows_interface_function_effects = sound_rows_interface_function_effects }
