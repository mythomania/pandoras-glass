-- Places of the whole world, from a Nominatim (https://nominatim.org), which searches OpenStreetMap.
--
--   nominatim({ connection, language }) -> Places. connection: services.nominatim's. language: in which names are told if they have several, "en"
-- What somebody looks for, and where they are, it hears. The public one wants a "User-Agent" that says which program asks, and no more than one question a second
-- (https://operations.osmfoundation.org/policies/nominatim/).
local nominatim = require("services.nominatim")
local outcomes = require("services.outcomes")
local places = require("places.place")
local results = require("results")
local services = require("net.service")

--: Options = { connection = services.Connection, language = String }

-- How far around `near` it looks first, in degrees.
local AROUND = 0.2

local function place_of(name, address, latitude, longitude, kind)
	--: is(name, Optional(String))
	--: is(address, Optional(String))
	--: is(latitude, Optional(String))
	--: is(longitude, Optional(String))
	--: is(kind, Optional(String))
	local north, east = tonumber(latitude or ""), tonumber(longitude or "")
	if not north or not east then return nil end
	return { name = name or "", address = address or "", position = { latitude = north, longitude = east }, tags = kind and kind ~= "yes" and { kind } or {} }
end
--: is_function(place_of, { Optional(String), Optional(String), Optional(String), Optional(String), Optional(String) }, { Optional(places.Place) })

return function(options)
	--: is(options, Options)
	return { find = function(search, told)
		--: is(search, places.PlaceSearch)
		local text, near = search.words, search.near
		local box = near and ("%.5f,%.5f,%.5f,%.5f"):format(near.longitude - AROUND, near.latitude + AROUND, near.longitude + AROUND, near.latitude - AROUND) or nil
		return nominatim.search(options.connection, { q = text, format = "jsonv2", limit = 40, viewbox = box, ["accept-language"] = options.language }, function(answer, outcome)
			if not answer then return told(outcomes.trouble(outcome, false)) end
			local all = {}
			--: is(all, List(places.Place))
			for _, one in ipairs(answer) do all[#all + 1] = place_of(one.name, one.display_name, one.lat, one.lon, one.type) end
			told(results.part(all, nil))
		end)
	end, find_at = function(position, told)
		--: is(position, places.Position)
		return nominatim.reverse(options.connection, { lat = position.latitude, lon = position.longitude, format = "jsonv2", ["accept-language"] = options.language }, function(answer, outcome)
			if not answer then return told(outcomes.trouble(outcome, false)) end
			local place = place_of(answer.name, answer.display_name, answer.lat, answer.lon, answer.type)
			if place then told(results.done(place)) else told(results.failed(answer.error or "nothing is known there")) end
		end)
	end }
end
