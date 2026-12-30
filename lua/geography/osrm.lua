-- Ways by OSRM (https://project-osrm.org).
--
--   osrm({ connection, by }) -> Ways. connection: services.osrm's. by: what its roads were prepared for, which it doesn't say itself
local osrm = require("services.osrm")
local outcomes = require("services.results_from_responses")
local places = require("geography.geographic_location")
local results = require("results")
local services = require("net.service")

--: Options = { connection = services.Connection, by = OneOf("foot", "bicycle", "car") }

local function position_of(pair)
	--: is(pair, List(Number))
	--: returns(places.Position)
	return { latitude = pair[2] or 0, longitude = pair[1] or 0 }
end

return function(options)
	--: is(options, Options)
	return { by = options.by, find_ways = function(trip, told)
		--: is(trip, places.Trip)
		local pair = ("%.6f,%.6f;%.6f,%.6f"):format(trip.from.longitude, trip.from.latitude, trip.to.longitude, trip.to.latitude)
		return osrm.route(options.connection, { profile = options.by, coordinates = pair, steps = true, geometries = "geojson", overview = "full", alternatives = true }, function(answer, outcome)
			if not answer then return told(outcomes.error_result_from_outcome(outcome, false)) end
			local all = {}
			--: is(all, List(places.Way))
			for i, one in ipairs(answer.routes or {}) do
				local way = { meters = one.distance, seconds = one.duration, line = {}, steps = {} } --: is(way, places.Way)
				for k, pair_of in ipairs(one.geometry.coordinates) do way.line[k] = position_of(pair_of) end
				for _, leg in ipairs(one.legs) do
					for _, step in ipairs(leg.steps) do
						local last, name = way.steps[#way.steps], step.name or ""
						-- It has a step for each turn, also where the road goes on, and one of no length for being there.
						if last and last.road == name then last.meters, last.seconds = last.meters + step.distance, last.seconds + step.duration
						elseif step.distance > 0 then way.steps[#way.steps + 1] = { road = name, meters = step.distance, seconds = step.duration, from = position_of(step.maneuver.location) } end
					end
				end
				all[i] = way
			end
			if #all == 0 then return told(results.failed(answer.message or "no way leads there")) end
			told(results.success(all))
		end)
	end }
end
