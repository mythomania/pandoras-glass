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
--: Places = { find = results.ReadOnly(Function({ PlaceSearch, results.ResultCallback(results.ListPage(Place)) }, { Running })), find_at = results.ReadOnly(Function({ Position, results.ResultCallback(Place) }, { Running })) }
--: Trip = { from = Position, to = Position }
--: Step = { road = String, meters = Number, seconds = Number, from = Position }
--: Way = { meters = Number, seconds = Number, line = List(Position), steps = List(Step) }
--: By = OneOf("foot", "bicycle", "car")
--: Ways = { by = By, find_ways = results.ReadOnly(Function({ Trip, results.ResultCallback(List(Way)) }, { Running })) }
--: Sky = OneOf("clear", "cloudy", "fog", "rain", "snow", "thunder", "unknown")
--: Hour = { at_unix_seconds = Number, celsius = Number, rain_millimeters = Optional(Number), wind_meters_per_second = Optional(Number), sky = Sky }
--: Forecast = { made_by = String, hours = List(Hour) }
--: Weather = { read_forecast = results.ReadOnly(Function({ Position, results.ResultCallback(Forecast) }, { Running })) }

-- On a sphere, which is at most half a percent off.
function M.meters(from, to)
	--: is(from, Position)
	--: is(to, Position)
	--: returns(Number)
	local rad = math.pi / 180
	local a = math.sin((to.latitude - from.latitude) * rad / 2) ^ 2 + math.cos(from.latitude * rad) * math.cos(to.latitude * rad) * math.sin((to.longitude - from.longitude) * rad / 2) ^ 2
	return 2 * 6371008.8 * math.asin(math.min(1, math.sqrt(a)))
end

return M
