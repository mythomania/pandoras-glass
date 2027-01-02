-- Places on Earth, how to get from one to another, and the weather there.
--
--   Position: in degrees, north and east of zero (WGS 84). A place on the map, and nothing that has to be looked up
--   Place: name: what it's called, such as "Tea House", or "". address: how people write where it is. tags: what it is, such as "cafe"
--   Places: find(search, told): the ones that fit best first. near: nil, or where to look first
--     find_at(position, told): what is there; "failed" if nobody knows anything there
--   Ways: find_ways(trip, told): the best first; at least one, or "failed". How somebody goes is up to whoever made it, as it has only roads for that: `by`
--     Way: seconds: how long it takes, without a stop. line: where it goes along. steps: each with the name of the road, or "", and how far to go on it
--   Weather: read_forecast(position, told): Hours one after the other, as far as it goes: the first can be over already
--     Hour: for the time from at_unix_seconds to the next one. sky: "unknown" if it's something else. nil: nobody said. rain_millimeters: with what falls as snow, as water
--
--   place.meters(from, to) -> how far it is, as birds fly
local results = require("results")

local M = {}

--: local Running = results.Operation
--: Position = { latitude = Number, longitude = Number }
--: Place = { name = String, address = String, position = Position, tags = List(String) }
--: PlaceSearch = { words = String, near = Optional(Position) }
local Places = {} --: is_interface(Places)
function Places.find(place_search, on_places_find_result)
	--: is(place_search, PlaceSearch)
	--: is(on_places_find_result, results.ResultCallback(results.ListPage(Place)))
	--: returns(Running)
end
function Places.find_at(geographic_position, on_places_find_at_result)
	--: is(geographic_position, Position)
	--: is(on_places_find_at_result, results.ResultCallback(Place))
	--: returns(Running)
end
--: Trip = { from = Position, to = Position }
--: Step = { road = String, meters = Number, seconds = Number, from = Position }
--: Way = { meters = Number, seconds = Number, line = List(Position), steps = List(Step) }
--: By = OneOf("foot", "bicycle", "car")
local Ways = {} --: is_interface(Ways)
Ways.by = {} --: is_interface_field(Ways.by, By)
function Ways.find_ways(planned_trip, on_ways_find_ways_result)
	--: is(planned_trip, Trip)
	--: is(on_ways_find_ways_result, results.ResultCallback(List(Way)))
	--: returns(Running)
end
--: Sky = OneOf("clear", "cloudy", "fog", "rain", "snow", "thunder", "unknown")
--: Hour = { at_unix_seconds = Number, celsius = Number, rain_millimeters = Optional(Number), wind_meters_per_second = Optional(Number), sky = Sky }
--: Forecast = { made_by = String, hours = List(Hour) }
local Weather = {} --: is_interface(Weather)
function Weather.read_forecast(geographic_position, on_weather_read_forecast_result)
	--: is(geographic_position, Position)
	--: is(on_weather_read_forecast_result, results.ResultCallback(Forecast))
	--: returns(Running)
end

-- On a sphere, which is at most half a percent off.
function M.meters(from, to)
	--: is(from, Position)
	--: is(to, Position)
	--: returns(Number)
	local rad = math.pi / 180
	local a = math.sin((to.latitude - from.latitude) * rad / 2) ^ 2 + math.cos(from.latitude * rad) * math.cos(to.latitude * rad) * math.sin((to.longitude - from.longitude) * rad / 2) ^ 2
	return 2 * 6371008.8 * math.asin(math.min(1, math.sqrt(a)))
end

M.Places, M.Ways, M.Weather = Places, Ways, Weather
M.geographic_location_interface_function_effects = {
	[Places.find] = { changes_nothing_observable = true },
	[Places.find_at] = { changes_nothing_observable = true },
	[Ways.find_ways] = { changes_nothing_observable = true },
	[Weather.read_forecast] = { changes_nothing_observable = true },
}
--: is(M.geographic_location_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
