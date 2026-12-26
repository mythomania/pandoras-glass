-- The weather from Open-Meteo (https://open-meteo.com), whose data has to be named where it's shown (CC BY 4.0).
--
--   open_meteo({ connection, days }) -> Weather. connection: services.open_meteo's. days: how many, at most 16
-- It hears of a place only to about a kilometer, which is finer than its forecast.
local json = require("web.json")
local open_meteo = require("services.open_meteo")
local outcomes = require("services.outcomes")
local places = require("places.place")
local results = require("results")
local schema = require("net.schema")
local services = require("net.service")

--: Options = { connection = services.Connection, days = Number }

-- WMO code table 4677, as Open-Meteo uses it.
local function sky_of(code)
	--: is(code, Optional(Number))
	if not code then return "unknown" end
	if code <= 1 then return "clear" end
	if code <= 3 then return "cloudy" end
	if code == 45 or code == 48 then return "fog" end
	if code >= 71 and code <= 77 or code == 85 or code == 86 then return "snow" end
	if code >= 51 and code <= 67 or code >= 80 and code <= 82 then return "rain" end
	return code >= 95 and code <= 99 and "thunder" or "unknown"
end
--: is_function(sky_of, { Optional(Number) }, { OneOf("clear", "cloudy", "fog", "rain", "snow", "thunder", "unknown") })

local function rough(degrees)
	--: is(degrees, Number)
	return math.floor(degrees * 100 + 0.5) / 100
end
--: is_function(rough, { Number }, { Number })

return function(options)
	--: is(options, Options)
	return { read_forecast = function(position, told)
		--: is(position, places.Position)
		return open_meteo.forecast(options.connection, { latitude = rough(position.latitude), longitude = rough(position.longitude), hourly = "temperature_2m,precipitation,wind_speed_10m,weather_code", timeformat = "unixtime", wind_speed_unit = "ms", forecast_days = options.days },
			function(answer, outcome)
				if not answer then return told(outcomes.trouble(outcome, false)) end
				local hours, own = {}, answer.hourly
				--: is(hours, List(places.Hour))
				-- Beyond what a model reaches it has null.
				local function value(list, i)
					--: is(list, Optional(List(json.Json)))
					--: is(i, Number)
					return schema.number(list and list[i])
				end
				--: is_function(value, { Optional(List(json.Json)), Number }, { Optional(Number) })
				for i, at in ipairs(own.time) do
					local celsius = value(own.temperature_2m, i)
					-- Its rain is that of the hour before.
					if celsius then hours[#hours + 1] = { at_unix_seconds = at, celsius = celsius, rain_millimeters = value(own.precipitation, i + 1), wind_meters_per_second = value(own.wind_speed_10m, i), sky = sky_of(value(own.weather_code, i)) } end
				end
				told(results.done({ made_by = "Open-Meteo.com", hours = hours }))
			end)
	end }
end
