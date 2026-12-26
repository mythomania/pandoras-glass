-- Places, ways and the weather. The town is made up. OSRM really runs with it; Nominatim, Open-Meteo and MET Norway are stand-ins on this machine, made from what their
-- documentation says, and weren't tried for real.
local json = require("web.json")
local made_up_site = require("made_up_site")
local map = require("places.map")
local neighbors = require("neighbors")
local places = require("places.place")
local support = ...
local eq = support.eq

local TOWN = [[<?xml version="1.0" encoding="UTF-8"?><osm version="0.6">
<node id="1" version="1" lat="50.0000" lon="8.0000"/><node id="2" version="1" lat="50.0000" lon="8.0100"/><node id="3" version="1" lat="50.0100" lon="8.0100"/><node id="4" version="1" lat="50.0100" lon="8.0000"/>
<node id="5" version="1" lat="50.0200" lon="8.0200"/><node id="6" version="1" lat="50.0300" lon="8.0200"/>
<node id="7" version="1" lat="49.9950" lon="8.0100"/><way id="15" version="1"><nd ref="2"/><nd ref="7"/><tag k="highway" v="residential"/><tag k="name" v="South End"/></way>
<node id="20" version="1" lat="50.0001" lon="8.0099"><tag k="name" v="Tea House"/><tag k="amenity" v="cafe"/><tag k="addr:street" v="South Street"/><tag k="addr:housenumber" v="5"/><tag k="addr:city" v="Smalltown"/></node>
<node id="21" version="1" lat="50.0101" lon="8.0001"><tag k="name" v="Old Tea House"/><tag k="amenity" v="cafe"/></node>
<way id="10" version="1"><nd ref="1"/><nd ref="2"/><tag k="highway" v="residential"/><tag k="name" v="South Street"/></way>
<way id="11" version="1"><nd ref="2"/><nd ref="3"/><tag k="highway" v="residential"/><tag k="name" v="East Street"/><tag k="oneway" v="yes"/></way>
<way id="12" version="1"><nd ref="1"/><nd ref="4"/><nd ref="3"/><tag k="highway" v="footway"/><tag k="name" v="Long Path"/></way>
<way id="13" version="1"><nd ref="1"/><nd ref="4"/><nd ref="3"/><tag k="highway" v="tertiary"/><tag k="access" v="no"/><tag k="name" v="Works Road"/></way>
<way id="14" version="1"><nd ref="5"/><nd ref="6"/><tag k="highway" v="residential"/><tag k="name" v="Island"/></way>
</osm>]]
local A, B = { latitude = 50, longitude = 8 }, { latitude = 50.01, longitude = 8.01 }

local function connect(world, port, description)
	local read = assert(require("net.openapi").read(assert(json.read(support.read(support.root .. "/data/net/" .. description), 100))))
	return require("net.routes").connect(world.tools, world.to(port), read.about, read.routes, { base = "", headers = {} })
end
local function answer_json(text) return 200, { ["Content-Type"] = "application/json" }, text end
local function town() return assert(map.read(TOWN)) end

-- Places
local PLACES, FIND = {}, {}
function PLACES.places_in_a_map(world) return map.places({ tools = world.tools, map = town() }) end
function PLACES.places_by_nominatim(world)
	local site = made_up_site(world, function(request)
		local house = '{"place_id":1,"lat":"%s","lon":"%s","category":"amenity","type":"cafe","importance":0.1,"name":"%s","display_name":"%s, South Street, Smalltown","boundingbox":[]}'
		local new, old = house:format("50.0001", "8.0099", "Tea House", "Tea House, 5"), house:format("50.0101", "8.0001", "Old Tea House", "Old Tea House")
		if request.target:find("^/reverse") then
			if request.target:find("lat=50.0001", 1, true) then return answer_json(new) end
			return answer_json('{"error":"Unable to geocode"}')
		end
		if not request.target:find("[?&]q=[Tt]ea") then return answer_json("[]") end
		return answer_json("[" .. (request.target:find("viewbox=", 1, true) and old .. "," .. new or new .. "," .. old) .. "]")
	end)
	return require("places.nominatim")({ connection = connect(world, site.port, "nominatim.json"), language = "en" })
end
function FIND.finding(world, own)
	local all = world.value(function(told) return own.find({ words = "tea" }, told) end).items
	eq(#all, 2)
	eq(all[1].name, "Tea House")
	eq(all[1].tags[1], "cafe")
	assert(all[1].address:find("South Street", 1, true), all[1].address)
	assert(math.abs(all[1].position.latitude - 50.0001) < 1e-9)
	eq(world.value(function(told) return own.find({ words = "tea", near = { latitude = 50.01, longitude = 8 } }, told) end).items[1].name, "Old Tea House")
	eq(#world.value(function(told) return own.find({ words = "nowhere" }, told) end).items, 0)
end
function FIND.what_is_there(world, own)
	eq(world.value(function(told) return own.find_at({ latitude = 50.0001, longitude = 8.0099 }, told) end).name, "Tea House")
	eq(world.ask(function(told) return own.find_at({ latitude = 10, longitude = 8 }, told) end).is, "failed")
end

-- Ways
local WAYS, GO = {}, {}
function WAYS.ways_in_a_map(world) return function(by) return map.ways({ tools = world.tools, map = town(), by = by }) end end
function WAYS.ways_by_osrm(world)
	local routed = world.need("osrm-routed", "OSRM")
	local bin = routed:match("^(.*)/")
	return function(by)
		local there, port = world.directory(), world.port()
		there.write("town.osm", TOWN)
		assert(support.run(60, bin .. "/osrm-extract", "-t", "2", "-p", bin .. "/../share/osrm/profiles/" .. by .. ".lua", there.path .. "/town.osm"))
		assert(support.run(60, bin .. "/osrm-contract", "-t", "2", there.path .. "/town.osrm"))
		world.serve(routed, { "-i", "127.0.0.1", "-p", tostring(port), "-t", "2", there.path .. "/town.osrm" }, {}, port)
		return require("places.osrm")({ connection = connect(world, port, "osrm.json"), by = by })
	end
end
local function roads(way)
	local all = {}
	for i, one in ipairs(way.steps) do all[i] = one.road end
	return table.concat(all, ", ")
end
function GO.by_car(world, make)
	local own = make("car")
	eq(own.by, "car")
	local way = world.value(function(told) return own.find_ways({ from = A, to = B }, told) end)[1]
	eq(roads(way), "South Street, East Street")
	assert(math.abs(way.meters - 1827) < 15, way.meters)
	assert(way.seconds > 120 and way.seconds < 600, way.seconds)
	eq(#way.line, 3)
	assert(math.abs(way.line[2].longitude - 8.01) < 1e-4)
	-- Back, the street is one way, and the other road is closed.
	eq(world.ask(function(told) return own.find_ways({ from = B, to = A }, told) end).is, "failed")
	eq(world.ask(function(told) return own.find_ways({ from = A, to = { latitude = 50.03, longitude = 8.02 } }, told) end).is, "failed")
end
function GO.on_foot(world, make)
	local way = world.value(function(told) return make("foot").find_ways({ from = B, to = { latitude = 50.01, longitude = 8 } }, told) end)[1]
	eq(roads(way), "Long Path")
	assert(way.seconds > 400 and way.seconds < 700, way.seconds)
end

-- Weather
local WEATHER, LOOK = {}, {}
function WEATHER.weather_by_open_meteo(world)
	local site = made_up_site(world, function(request)
		assert(request.target:find("latitude=50.12&longitude=8.99", 1, true), request.target)
		return answer_json('{"latitude":50.1,"longitude":9,"hourly_units":{},"hourly":{"time":[1772438400,1772442000,1772445600],"temperature_2m":[4.5,5,null],"precipitation":[9,0.3,0],"wind_speed_10m":[2.5,3,3],"weather_code":[61,95,0]}}')
	end)
	return { site = site, weather = require("places.open_meteo")({ connection = connect(world, site.port, "open-meteo.json"), days = 7 }), made_by = "Open-Meteo.com" }
end
function WEATHER.weather_by_met_norway(world)
	local site = made_up_site(world, function(request)
		assert(request.target:find("lat=50.12&lon=8.99", 1, true), request.target)
		local function at(time, celsius, wind, following) return ('{"time":"%s","data":{"instant":{"details":{"air_temperature":%s,"wind_speed":%s}}%s}}'):format(time, celsius, wind, following) end
		return answer_json('{"type":"Feature","properties":{"meta":{},"timeseries":[' .. at("2026-03-02T08:00:00Z", "4.5", "2.5", ',"next_1_hours":{"summary":{"symbol_code":"lightrain"},"details":{"precipitation_amount":0.3}}') .. ","
			.. at("2026-03-02T09:00:00Z", "5", "3", ',"next_6_hours":{"summary":{"symbol_code":"rainshowersandthunder_day"},"details":{"precipitation_amount":0}}') .. "]}}")
	end)
	return { site = site, weather = require("places.met_norway")({ connection = connect(world, site.port, "met-norway.json") }), made_by = "MET Norway" }
end
function LOOK.forecast(world, own)
	local position = { latitude = 50.123456, longitude = 8.987654 }
	local forecast = world.value(function(told) return own.weather.read_forecast(position, told) end)
	eq(forecast.made_by, own.made_by)
	eq(#forecast.hours, 2)
	local first, second = forecast.hours[1], forecast.hours[2]
	eq(first.at_unix_seconds, 1772438400)
	eq(first.celsius, 4.5)
	eq(first.rain_millimeters, 0.3)
	eq(first.wind_meters_per_second, 2.5)
	eq(first.sky .. " " .. second.sky, "rain thunder")
	own.site.close()
	eq(world.ask(function(told) return own.weather.read_forecast(position, told) end).is, "not now")
end

local watched = require("places.place_watched")
neighbors.add_watched(WEATHER, "weather_by_open_meteo", watched.Weather, "weather")
function PLACES.places_in_a_map_watched(world) return watched.Places(PLACES.places_in_a_map(world), world.watcher) end
function WAYS.ways_in_a_map_watched(world) return function(by) return watched.Ways(WAYS.ways_in_a_map(world)(by), world.watcher) end end

local tests = {}
for _, pair in ipairs({ { PLACES, FIND }, { WAYS, GO }, { WEATHER, LOOK } }) do for name, test in pairs(neighbors.each(support, pair[1], pair[2])) do tests[name] = test end end

function tests.how_far()
	-- Berlin to Hamburg.
	local meters = places.meters({ latitude = 52.52, longitude = 13.405 }, { latitude = 53.5511, longitude = 9.9937 })
	assert(math.abs(meters - 255300) < 1500, meters)
	eq(places.meters(A, A), 0)
	eq(map.read("<a/>"), nil)
	eq(map.read("no map"), nil)
end

return tests
