-- From lua/places/place.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local place = require("places.place")
local results = require("results")
local watching = require("watching")

--: Places_find = { does = "place.Places.find", on = place.Places, given = place.PlaceSearch, part = Number, result = Optional(results.Result(watching.SomeOf(place.Place))) }
--: Places_find_at = { does = "place.Places.find_at", on = place.Places, given = place.Position, result = Optional(results.Result(place.Place)) }
--: Ways_find_ways = { does = "place.Ways.find_ways", on = place.Ways, given = place.Trip, result = Optional(results.Result(List(place.Way))) }
--: Weather_read_forecast = { does = "place.Weather.read_forecast", on = place.Weather, given = place.Position, result = Optional(results.Result(place.Forecast)) }
--: Call = OneOf(Places_find, Places_find_at, Ways_find_ways, Weather_read_forecast)
--: Watcher = { began = watching.Began(Call) }
--: Visitor = { Places = Optional(Function({ place.Places }, {})), Ways = Optional(Function({ place.Ways }, {})), Weather = Optional(Function({ place.Weather }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Places_originals = weak_map() --: is(Places_originals, Map(place.Places, place.Places))
local Ways_originals = weak_map() --: is(Ways_originals, Map(place.Ways, place.Ways))
local Weather_originals = weak_map() --: is(Weather_originals, Map(place.Weather, place.Weather))

function kinds.Position(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Position, { Watcher }, { watching.Kind(place.Position, place.Position) })
function texts.Position(value)
	--: is(value, place.Position)
	return watching.fields("Position", watching.field("latitude", watching.number_text(value.latitude)) .. watching.field("longitude", watching.number_text(value.longitude)))
end

function kinds.Place(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Place, { Watcher }, { watching.Kind(place.Place, place.Place) })
function texts.Place(value)
	--: is(value, place.Place)
	return watching.fields("Place", watching.field("name", watching.quoted(value.name)) .. watching.field("address", watching.quoted(value.address)) .. watching.field("position", texts.Position(value.position)) .. watching.field("tags", watching.list_text(watching.quoted)(value.tags)))
end

function kinds.PlaceSearch(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.PlaceSearch, { Watcher }, { watching.Kind(place.PlaceSearch, place.PlaceSearch) })
function texts.PlaceSearch(value)
	--: is(value, place.PlaceSearch)
	return watching.fields("PlaceSearch", watching.field("words", watching.quoted(value.words)) .. watching.field("near", watching.optional_text(texts.Position)(value.near)))
end

function kinds.Places(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, place.Places)
		return Places_originals[value] or value
	end
	--: is_function(unwrap, { place.Places }, { place.Places })
	local function wrap(value)
		--: is(value, place.Places)
		local own_find = value.find
		local own_find_at = value.find_at
		local kept = {} --: is(kept, List(place.Places))
		local function on() return kept[1] or value end
		local wrapped = {
			find = function(given, told)
			local given_noted = kinds.PlaceSearch(watcher).note(given)
			return watching.listed(function(own_told) return own_find(kinds.PlaceSearch(watcher).unwrap(given), own_told) end, kinds.Place(watcher), watcher.began, function(part, result)
				local call = { does = "place.Places.find", on = on(), given = given_noted, part = part, result = result } --: is(call, Places_find)
				return call
			end, 1)(told)
		end,
			find_at = function(given, told)
			local given_noted = kinds.Position(watcher).note(given)
			return watching.called(function(own_told) return own_find_at(kinds.Position(watcher).unwrap(given), own_told) end, kinds.Place(watcher), watcher.began, function(result)
				local call = { does = "place.Places.find_at", on = on(), given = given_noted, result = result } --: is(call, Places_find_at)
				return call
			end)(told)
		end,
		} --: is(wrapped, place.Places)
		kept[1] = wrapped
		Places_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { place.Places }, { place.Places })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Places, { Watcher }, { watching.Kind(place.Places, place.Places) })
function texts.Places(_)
	--: is(_, place.Places)
	return "Places"
end
function walks.Places(value, visitor)
	--: is(value, place.Places)
	--: is(visitor, Visitor)
	local take = visitor.Places
	if take then take(value) end
end

function kinds.Trip(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Trip, { Watcher }, { watching.Kind(place.Trip, place.Trip) })
function texts.Trip(value)
	--: is(value, place.Trip)
	return watching.fields("Trip", watching.field("from", texts.Position(value.from)) .. watching.field("to", texts.Position(value.to)))
end

function kinds.Step(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Step, { Watcher }, { watching.Kind(place.Step, place.Step) })
function texts.Step(value)
	--: is(value, place.Step)
	return watching.fields("Step", watching.field("road", watching.quoted(value.road)) .. watching.field("meters", watching.number_text(value.meters)) .. watching.field("seconds", watching.number_text(value.seconds)) .. watching.field("from", texts.Position(value.from)))
end

function kinds.Way(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Way, { Watcher }, { watching.Kind(place.Way, place.Way) })
function texts.Way(value)
	--: is(value, place.Way)
	return watching.fields("Way", watching.field("meters", watching.number_text(value.meters)) .. watching.field("seconds", watching.number_text(value.seconds)) .. watching.field("line", watching.list_text(texts.Position)(value.line)) .. watching.field("steps", watching.list_text(texts.Step)(value.steps)))
end

function kinds.By(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.By, { Watcher }, { watching.Kind(place.By, place.By) })
function texts.By(value)
	--: is(value, place.By)
	return watching.quoted(value)
end

function kinds.Ways(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, place.Ways)
		return Ways_originals[value] or value
	end
	--: is_function(unwrap, { place.Ways }, { place.Ways })
	local function wrap(value)
		--: is(value, place.Ways)
		local own_find_ways = value.find_ways
		local kept = {} --: is(kept, List(place.Ways))
		local function on() return kept[1] or value end
		local wrapped = {
			by = value.by,
			find_ways = function(given, told)
			local given_noted = kinds.Trip(watcher).note(given)
			return watching.called(function(own_told) return own_find_ways(kinds.Trip(watcher).unwrap(given), own_told) end, watching.list(kinds.Way(watcher)), watcher.began, function(result)
				local call = { does = "place.Ways.find_ways", on = on(), given = given_noted, result = result } --: is(call, Ways_find_ways)
				return call
			end)(told)
		end,
		} --: is(wrapped, place.Ways)
		kept[1] = wrapped
		Ways_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { place.Ways }, { place.Ways })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Ways, { Watcher }, { watching.Kind(place.Ways, place.Ways) })
function texts.Ways(value)
	--: is(value, place.Ways)
	return watching.fields("Ways", watching.field("by", texts.By(value.by)))
end
function walks.Ways(value, visitor)
	--: is(value, place.Ways)
	--: is(visitor, Visitor)
	local take = visitor.Ways
	if take then take(value) end
end

function kinds.Sky(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Sky, { Watcher }, { watching.Kind(place.Sky, place.Sky) })
function texts.Sky(value)
	--: is(value, place.Sky)
	return watching.quoted(value)
end

function kinds.Hour(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Hour, { Watcher }, { watching.Kind(place.Hour, place.Hour) })
function texts.Hour(value)
	--: is(value, place.Hour)
	return watching.fields("Hour", watching.field("at_unix_seconds", watching.number_text(value.at_unix_seconds)) .. watching.field("celsius", watching.number_text(value.celsius)) .. watching.field("rain_millimeters", watching.optional_text(watching.number_text)(value.rain_millimeters)) .. watching.field("wind_meters_per_second", watching.optional_text(watching.number_text)(value.wind_meters_per_second)) .. watching.field("sky", texts.Sky(value.sky)))
end

function kinds.Forecast(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Forecast, { Watcher }, { watching.Kind(place.Forecast, place.Forecast) })
function texts.Forecast(value)
	--: is(value, place.Forecast)
	return watching.fields("Forecast", watching.field("made_by", watching.quoted(value.made_by)) .. watching.field("hours", watching.list_text(texts.Hour)(value.hours)))
end

function kinds.Weather(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, place.Weather)
		return Weather_originals[value] or value
	end
	--: is_function(unwrap, { place.Weather }, { place.Weather })
	local function wrap(value)
		--: is(value, place.Weather)
		local own_read_forecast = value.read_forecast
		local kept = {} --: is(kept, List(place.Weather))
		local function on() return kept[1] or value end
		local wrapped = {
			read_forecast = function(given, told)
			local given_noted = kinds.Position(watcher).note(given)
			return watching.called(function(own_told) return own_read_forecast(kinds.Position(watcher).unwrap(given), own_told) end, kinds.Forecast(watcher), watcher.began, function(result)
				local call = { does = "place.Weather.read_forecast", on = on(), given = given_noted, result = result } --: is(call, Weather_read_forecast)
				return call
			end)(told)
		end,
		} --: is(wrapped, place.Weather)
		kept[1] = wrapped
		Weather_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { place.Weather }, { place.Weather })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Weather, { Watcher }, { watching.Kind(place.Weather, place.Weather) })
function texts.Weather(_)
	--: is(_, place.Weather)
	return "Weather"
end
function walks.Weather(value, visitor)
	--: is(value, place.Weather)
	--: is(visitor, Visitor)
	local take = visitor.Weather
	if take then take(value) end
end

function M.Places(value, watcher)
	--: is(value, place.Places)
	--: is(watcher, Watcher)
	return kinds.Places(watcher).wrap(value)
end
--: is_function(M.Places, { place.Places, Watcher }, { place.Places })

function M.Ways(value, watcher)
	--: is(value, place.Ways)
	--: is(watcher, Watcher)
	return kinds.Ways(watcher).wrap(value)
end
--: is_function(M.Ways, { place.Ways, Watcher }, { place.Ways })

function M.Weather(value, watcher)
	--: is(value, place.Weather)
	--: is(watcher, Watcher)
	return kinds.Weather(watcher).wrap(value)
end
--: is_function(M.Weather, { place.Weather, Watcher }, { place.Weather })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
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
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
