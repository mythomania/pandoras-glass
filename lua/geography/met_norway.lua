-- The weather from the Norwegian Meteorological Institute, for the whole world (https://api.met.no), whose data has to be named where it's shown (CC BY 4.0).
--
--   met_norway({ connection }) -> Weather. connection: services.met_norway's, with a "User-Agent" that says which program asks and whom to write to, or it's refused
-- After about two days there is only one for each six hours. It hears of a place only to about a kilometer.
local met_norway = require("services.met_norway")
local outcomes = require("services.results_from_responses")
local places = require("geography.geographic_location")
local results = require("results")
local services = require("net.service")
local rfc3339 = require("services.rfc3339")

--: Options = { connection = services.Connection }

-- https://github.com/metno/weathericons: "lightrainshowersandthunder_day" and others.
local SKIES = { { "thunder", "thunder" }, { "snow", "snow" }, { "sleet", "snow" }, { "rain", "rain" }, { "fog", "fog" }, { "cloudy", "cloudy" }, { "clearsky", "clear" }, { "fair", "clear" } }
--: is(SKIES, List({ String, OneOf("clear", "cloudy", "fog", "rain", "snow", "thunder", "unknown") }))
local function sky_of(symbol)
	--: is(symbol, Optional(String))
	--: returns(OneOf("clear", "cloudy", "fog", "rain", "snow", "thunder", "unknown"))
	for _, one in ipairs(SKIES) do if symbol and symbol:find(one[1], 1, true) then return one[2] end end
	return "unknown"
end

local function rough(degrees)
	--: is(degrees, Number)
	--: returns(Number)
	return math.floor(degrees * 100 + 0.5) / 100
end

return function(options)
	--: is(options, Options)
	return { read_forecast = function(position, told)
		--: is(position, places.Position)
		return met_norway.compact(options.connection, { lat = rough(position.latitude), lon = rough(position.longitude) }, function(answer, outcome)
			if not answer then return told(outcomes.error_result_from_outcome(outcome, false)) end
			local hours = {}
			--: is(hours, List(places.Hour))
			for _, one in ipairs(answer.properties.timeseries) do
				local at, now = rfc3339.unix_seconds_from_timestamp(one.time), one.data.instant
				local details, following = now and now.details, one.data.next_1_hours or one.data.next_6_hours
				local celsius = details and details.air_temperature
				if at and details and celsius then
					local amount, summary = following and following.details, following and following.summary
					hours[#hours + 1] = { at_unix_seconds = at, celsius = celsius, rain_millimeters = amount and amount.precipitation_amount, wind_meters_per_second = details.wind_speed, sky = sky_of(summary and summary.symbol_code) }
				end
			end
			told(results.success({ made_by = "MET Norway", hours = hours }))
		end)
	end }
end
