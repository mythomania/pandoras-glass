-- From lua/places/place.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local place = require("places.place")
local results = require("results")
local watching = require("watching")

--: Places_find = { does = "place.Places.find", on = place.Places, given = place.PlaceSearch, part = Number, result = Optional(results.Result(watching.ObservedListPage(place.Place))) }
--: Places_find_at = { does = "place.Places.find_at", on = place.Places, given = place.Position, result = Optional(results.Result(place.Place)) }
--: Ways_find_ways = { does = "place.Ways.find_ways", on = place.Ways, given = place.Trip, result = Optional(results.Result(List(place.Way))) }
--: Weather_read_forecast = { does = "place.Weather.read_forecast", on = place.Weather, given = place.Position, result = Optional(results.Result(place.Forecast)) }
--: Call = OneOf(Places_find, Places_find_at, Ways_find_ways, Weather_read_forecast)
--: Watcher = { began = watching.CallStartedCallback(Call) }
--: Visitor = { Places = Optional(Function({ place.Places }, {})), Ways = Optional(Function({ place.Ways }, {})), Weather = Optional(Function({ place.Weather }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Places_originals = weak_map() --: is(Places_originals, Map(place.Places, place.Places))
local Ways_originals = weak_map() --: is(Ways_originals, Map(place.Ways, place.Ways))
local Weather_originals = weak_map() --: is(Weather_originals, Map(place.Weather, place.Weather))

function kinds.Position(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(place.Position, place.Position))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Position(value)
	--: is(value, place.Position)
	--: returns(String)
	return watching.fields("Position", watching.field("latitude", watching.number_text(value.latitude)) .. watching.field("longitude", watching.number_text(value.longitude)))
end

function kinds.Place(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(place.Place, place.Place))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Place(value)
	--: is(value, place.Place)
	--: returns(String)
	return watching.fields("Place", watching.field("name", watching.quoted(value.name)) .. watching.field("address", watching.quoted(value.address)) .. watching.field("position", texts.Position(value.position)) .. watching.field("tags", watching.list_text(watching.quoted)(value.tags)))
end

function kinds.PlaceSearch(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(place.PlaceSearch, place.PlaceSearch))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PlaceSearch(value)
	--: is(value, place.PlaceSearch)
	--: returns(String)
	return watching.fields("PlaceSearch", watching.field("words", watching.quoted(value.words)) .. watching.field("near", watching.optional_text(texts.Position)(value.near)))
end

function kinds.Places(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(place.Places, place.Places))
	local function unwrap(value)
		--: is(value, place.Places)
		--: returns(place.Places)
		return Places_originals[value] or value
	end
	local function wrap(value)
		--: is(value, place.Places)
		--: returns(place.Places)
		local own_find = value.find
		local own_find_at = value.find_at
		local kept = {} --: is(kept, List(place.Places))
		local function on() return kept[1] or value end
		local wrapped = {
			find = function(given, told)
			local given_noted = kinds.PlaceSearch(watcher).create_observed_value(given)
			return watching.wrap_list_function(function(own_told) return own_find(kinds.PlaceSearch(watcher).unwrap(given), own_told) end, kinds.Place(watcher), watcher.began, function(part, result)
				local call = { does = "place.Places.find", on = on(), given = given_noted, part = part, result = result } --: is(call, Places_find)
				return call
			end, 1)(told)
		end,
			find_at = function(given, told)
			local given_noted = kinds.Position(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_find_at(kinds.Position(watcher).unwrap(given), own_told) end, kinds.Place(watcher), watcher.began, function(result)
				local call = { does = "place.Places.find_at", on = on(), given = given_noted, result = result } --: is(call, Places_find_at)
				return call
			end)(told)
		end,
		} --: is(wrapped, place.Places)
		kept[1] = wrapped
		Places_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Places(_)
	--: is(_, place.Places)
	--: returns(String)
	return "Places"
end
function walks.Places(value, visitor)
	--: is(value, place.Places)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Places
	if take then take(value) end
end

function kinds.Trip(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(place.Trip, place.Trip))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Trip(value)
	--: is(value, place.Trip)
	--: returns(String)
	return watching.fields("Trip", watching.field("from", texts.Position(value.from)) .. watching.field("to", texts.Position(value.to)))
end

function kinds.Step(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(place.Step, place.Step))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Step(value)
	--: is(value, place.Step)
	--: returns(String)
	return watching.fields("Step", watching.field("road", watching.quoted(value.road)) .. watching.field("meters", watching.number_text(value.meters)) .. watching.field("seconds", watching.number_text(value.seconds)) .. watching.field("from", texts.Position(value.from)))
end

function kinds.Way(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(place.Way, place.Way))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Way(value)
	--: is(value, place.Way)
	--: returns(String)
	return watching.fields("Way", watching.field("meters", watching.number_text(value.meters)) .. watching.field("seconds", watching.number_text(value.seconds)) .. watching.field("line", watching.list_text(texts.Position)(value.line)) .. watching.field("steps", watching.list_text(texts.Step)(value.steps)))
end

function kinds.By(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(place.By, place.By))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.By(value)
	--: is(value, place.By)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.Ways(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(place.Ways, place.Ways))
	local function unwrap(value)
		--: is(value, place.Ways)
		--: returns(place.Ways)
		return Ways_originals[value] or value
	end
	local function wrap(value)
		--: is(value, place.Ways)
		--: returns(place.Ways)
		local own_find_ways = value.find_ways
		local kept = {} --: is(kept, List(place.Ways))
		local function on() return kept[1] or value end
		local wrapped = {
			by = value.by,
			find_ways = function(given, told)
			local given_noted = kinds.Trip(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_find_ways(kinds.Trip(watcher).unwrap(given), own_told) end, watching.list(kinds.Way(watcher)), watcher.began, function(result)
				local call = { does = "place.Ways.find_ways", on = on(), given = given_noted, result = result } --: is(call, Ways_find_ways)
				return call
			end)(told)
		end,
		} --: is(wrapped, place.Ways)
		kept[1] = wrapped
		Ways_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Ways(value)
	--: is(value, place.Ways)
	--: returns(String)
	return watching.fields("Ways", watching.field("by", texts.By(value.by)))
end
function walks.Ways(value, visitor)
	--: is(value, place.Ways)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Ways
	if take then take(value) end
end

function kinds.Sky(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(place.Sky, place.Sky))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Sky(value)
	--: is(value, place.Sky)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.Hour(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(place.Hour, place.Hour))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Hour(value)
	--: is(value, place.Hour)
	--: returns(String)
	return watching.fields("Hour", watching.field("at_unix_seconds", watching.number_text(value.at_unix_seconds)) .. watching.field("celsius", watching.number_text(value.celsius)) .. watching.field("rain_millimeters", watching.optional_text(watching.number_text)(value.rain_millimeters)) .. watching.field("wind_meters_per_second", watching.optional_text(watching.number_text)(value.wind_meters_per_second)) .. watching.field("sky", texts.Sky(value.sky)))
end

function kinds.Forecast(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(place.Forecast, place.Forecast))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Forecast(value)
	--: is(value, place.Forecast)
	--: returns(String)
	return watching.fields("Forecast", watching.field("made_by", watching.quoted(value.made_by)) .. watching.field("hours", watching.list_text(texts.Hour)(value.hours)))
end

function kinds.Weather(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(place.Weather, place.Weather))
	local function unwrap(value)
		--: is(value, place.Weather)
		--: returns(place.Weather)
		return Weather_originals[value] or value
	end
	local function wrap(value)
		--: is(value, place.Weather)
		--: returns(place.Weather)
		local own_read_forecast = value.read_forecast
		local kept = {} --: is(kept, List(place.Weather))
		local function on() return kept[1] or value end
		local wrapped = {
			read_forecast = function(given, told)
			local given_noted = kinds.Position(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_read_forecast(kinds.Position(watcher).unwrap(given), own_told) end, kinds.Forecast(watcher), watcher.began, function(result)
				local call = { does = "place.Weather.read_forecast", on = on(), given = given_noted, result = result } --: is(call, Weather_read_forecast)
				return call
			end)(told)
		end,
		} --: is(wrapped, place.Weather)
		kept[1] = wrapped
		Weather_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Weather(_)
	--: is(_, place.Weather)
	--: returns(String)
	return "Weather"
end
function walks.Weather(value, visitor)
	--: is(value, place.Weather)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Weather
	if take then take(value) end
end

function M.Places(value, watcher)
	--: is(value, place.Places)
	--: is(watcher, Watcher)
	--: returns(place.Places)
	return kinds.Places(watcher).wrap(value)
end

function M.Ways(value, watcher)
	--: is(value, place.Ways)
	--: is(watcher, Watcher)
	--: returns(place.Ways)
	return kinds.Ways(watcher).wrap(value)
end

function M.Weather(value, watcher)
	--: is(value, place.Weather)
	--: is(watcher, Watcher)
	--: returns(place.Weather)
	return kinds.Weather(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "place.Places.find" then
		walks.Places(call.on, visitor)
	elseif call.does == "place.Places.find_at" then
		walks.Places(call.on, visitor)
	elseif call.does == "place.Ways.find_ways" then
		walks.Ways(call.on, visitor)
	else
		walks.Weather(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "place.Places.find" then
		return texts.Places(call.on) .. ": find(" .. texts.PlaceSearch(call.given) .. ", part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Place))(call.result)
	elseif call.does == "place.Places.find_at" then
		return texts.Places(call.on) .. ": find_at(" .. texts.Position(call.given) .. ")" .. watching.result_text(texts.Place)(call.result)
	elseif call.does == "place.Ways.find_ways" then
		return texts.Ways(call.on) .. ": find_ways(" .. texts.Trip(call.given) .. ")" .. watching.result_text(watching.list_text(texts.Way))(call.result)
	else
		return texts.Weather(call.on) .. ": read_forecast(" .. texts.Position(call.given) .. ")" .. watching.result_text(texts.Forecast)(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
