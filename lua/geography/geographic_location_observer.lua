-- From lua/geography/geographic_location.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local geographic_location = require("geography.geographic_location")
local results = require("results")
local call_observer = require("call_observer")

--: Places_find = { does = "geographic_location.Places.find", on = geographic_location.Places, given = geographic_location.PlaceSearch, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(geographic_location.Place))) }
--: Places_find_at = { does = "geographic_location.Places.find_at", on = geographic_location.Places, given = geographic_location.Position, result = Optional(results.Result(geographic_location.Place)) }
--: Ways_find_ways = { does = "geographic_location.Ways.find_ways", on = geographic_location.Ways, given = geographic_location.Trip, result = Optional(results.Result(List(geographic_location.Way))) }
--: Weather_read_forecast = { does = "geographic_location.Weather.read_forecast", on = geographic_location.Weather, given = geographic_location.Position, result = Optional(results.Result(geographic_location.Forecast)) }
--: Call = OneOf(Places_find, Places_find_at, Ways_find_ways, Weather_read_forecast)
--: Watcher = { began = call_observer.CallStartedCallback(Call) }
--: Visitor = { Places = Optional(Function({ geographic_location.Places }, {})), Ways = Optional(Function({ geographic_location.Ways }, {})), Weather = Optional(Function({ geographic_location.Weather }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Places_originals = weak_map() --: is(Places_originals, Map(geographic_location.Places, geographic_location.Places))
local Ways_originals = weak_map() --: is(Ways_originals, Map(geographic_location.Ways, geographic_location.Ways))
local Weather_originals = weak_map() --: is(Weather_originals, Map(geographic_location.Weather, geographic_location.Weather))

function kinds.Position(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(geographic_location.Position, geographic_location.Position))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Position(value)
	--: is(value, geographic_location.Position)
	--: returns(String)
	return call_observer.format_record("Position", call_observer.format_field("latitude", call_observer.text_from_number(value.latitude)) .. call_observer.format_field("longitude", call_observer.text_from_number(value.longitude)))
end

function kinds.Place(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(geographic_location.Place, geographic_location.Place))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Place(value)
	--: is(value, geographic_location.Place)
	--: returns(String)
	return call_observer.format_record("Place", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("address", call_observer.quote_text(value.address)) .. call_observer.format_field("position", texts.Position(value.position)) .. call_observer.format_field("tags", call_observer.create_list_formatter(call_observer.quote_text)(value.tags)))
end

function kinds.PlaceSearch(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(geographic_location.PlaceSearch, geographic_location.PlaceSearch))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PlaceSearch(value)
	--: is(value, geographic_location.PlaceSearch)
	--: returns(String)
	return call_observer.format_record("PlaceSearch", call_observer.format_field("words", call_observer.quote_text(value.words)) .. call_observer.format_field("near", call_observer.create_optional_formatter(texts.Position)(value.near)))
end

function kinds.Places(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(geographic_location.Places, geographic_location.Places))
	local function unwrap(value)
		--: is(value, geographic_location.Places)
		--: returns(geographic_location.Places)
		return Places_originals[value] or value
	end
	local function wrap(value)
		--: is(value, geographic_location.Places)
		--: returns(geographic_location.Places)
		local own_find = value.find
		local own_find_at = value.find_at
		local kept = {} --: is(kept, List(geographic_location.Places))
		local function on() return kept[1] or value end
		local wrapped = {
			find = function(given, told)
			local given_noted = kinds.PlaceSearch(watcher).create_observed_value(given)
			return call_observer.wrap_list_function(function(own_told) return own_find(kinds.PlaceSearch(watcher).unwrap(given), own_told) end, kinds.Place(watcher), watcher.began, function(part, result)
				local call = { does = "geographic_location.Places.find", on = on(), given = given_noted, part = part, result = result } --: is(call, Places_find)
				return call
			end, 1)(told)
		end,
			find_at = function(given, told)
			local given_noted = kinds.Position(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_at(kinds.Position(watcher).unwrap(given), own_told) end, kinds.Place(watcher), watcher.began, function(result)
				local call = { does = "geographic_location.Places.find_at", on = on(), given = given_noted, result = result } --: is(call, Places_find_at)
				return call
			end)(told)
		end,
		} --: is(wrapped, geographic_location.Places)
		kept[1] = wrapped
		Places_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Places(_)
	--: is(_, geographic_location.Places)
	--: returns(String)
	return "Places"
end
function walks.Places(value, visitor)
	--: is(value, geographic_location.Places)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Places
	if take then take(value) end
end

function kinds.Trip(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(geographic_location.Trip, geographic_location.Trip))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Trip(value)
	--: is(value, geographic_location.Trip)
	--: returns(String)
	return call_observer.format_record("Trip", call_observer.format_field("from", texts.Position(value.from)) .. call_observer.format_field("to", texts.Position(value.to)))
end

function kinds.Step(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(geographic_location.Step, geographic_location.Step))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Step(value)
	--: is(value, geographic_location.Step)
	--: returns(String)
	return call_observer.format_record("Step", call_observer.format_field("road", call_observer.quote_text(value.road)) .. call_observer.format_field("meters", call_observer.text_from_number(value.meters)) .. call_observer.format_field("seconds", call_observer.text_from_number(value.seconds)) .. call_observer.format_field("from", texts.Position(value.from)))
end

function kinds.Way(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(geographic_location.Way, geographic_location.Way))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Way(value)
	--: is(value, geographic_location.Way)
	--: returns(String)
	return call_observer.format_record("Way", call_observer.format_field("meters", call_observer.text_from_number(value.meters)) .. call_observer.format_field("seconds", call_observer.text_from_number(value.seconds)) .. call_observer.format_field("line", call_observer.create_list_formatter(texts.Position)(value.line)) .. call_observer.format_field("steps", call_observer.create_list_formatter(texts.Step)(value.steps)))
end

function kinds.By(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(geographic_location.By, geographic_location.By))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.By(value)
	--: is(value, geographic_location.By)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Ways(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(geographic_location.Ways, geographic_location.Ways))
	local function unwrap(value)
		--: is(value, geographic_location.Ways)
		--: returns(geographic_location.Ways)
		return Ways_originals[value] or value
	end
	local function wrap(value)
		--: is(value, geographic_location.Ways)
		--: returns(geographic_location.Ways)
		local own_find_ways = value.find_ways
		local kept = {} --: is(kept, List(geographic_location.Ways))
		local function on() return kept[1] or value end
		local wrapped = {
			by = value.by,
			find_ways = function(given, told)
			local given_noted = kinds.Trip(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_ways(kinds.Trip(watcher).unwrap(given), own_told) end, call_observer.create_list_wrapper(kinds.Way(watcher)), watcher.began, function(result)
				local call = { does = "geographic_location.Ways.find_ways", on = on(), given = given_noted, result = result } --: is(call, Ways_find_ways)
				return call
			end)(told)
		end,
		} --: is(wrapped, geographic_location.Ways)
		kept[1] = wrapped
		Ways_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Ways(value)
	--: is(value, geographic_location.Ways)
	--: returns(String)
	return call_observer.format_record("Ways", call_observer.format_field("by", texts.By(value.by)))
end
function walks.Ways(value, visitor)
	--: is(value, geographic_location.Ways)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Ways
	if take then take(value) end
end

function kinds.Sky(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(geographic_location.Sky, geographic_location.Sky))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Sky(value)
	--: is(value, geographic_location.Sky)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Hour(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(geographic_location.Hour, geographic_location.Hour))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Hour(value)
	--: is(value, geographic_location.Hour)
	--: returns(String)
	return call_observer.format_record("Hour", call_observer.format_field("at_unix_seconds", call_observer.text_from_number(value.at_unix_seconds)) .. call_observer.format_field("celsius", call_observer.text_from_number(value.celsius)) .. call_observer.format_field("rain_millimeters", call_observer.create_optional_formatter(call_observer.text_from_number)(value.rain_millimeters)) .. call_observer.format_field("wind_meters_per_second", call_observer.create_optional_formatter(call_observer.text_from_number)(value.wind_meters_per_second)) .. call_observer.format_field("sky", texts.Sky(value.sky)))
end

function kinds.Forecast(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(geographic_location.Forecast, geographic_location.Forecast))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Forecast(value)
	--: is(value, geographic_location.Forecast)
	--: returns(String)
	return call_observer.format_record("Forecast", call_observer.format_field("made_by", call_observer.quote_text(value.made_by)) .. call_observer.format_field("hours", call_observer.create_list_formatter(texts.Hour)(value.hours)))
end

function kinds.Weather(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(geographic_location.Weather, geographic_location.Weather))
	local function unwrap(value)
		--: is(value, geographic_location.Weather)
		--: returns(geographic_location.Weather)
		return Weather_originals[value] or value
	end
	local function wrap(value)
		--: is(value, geographic_location.Weather)
		--: returns(geographic_location.Weather)
		local own_read_forecast = value.read_forecast
		local kept = {} --: is(kept, List(geographic_location.Weather))
		local function on() return kept[1] or value end
		local wrapped = {
			read_forecast = function(given, told)
			local given_noted = kinds.Position(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_read_forecast(kinds.Position(watcher).unwrap(given), own_told) end, kinds.Forecast(watcher), watcher.began, function(result)
				local call = { does = "geographic_location.Weather.read_forecast", on = on(), given = given_noted, result = result } --: is(call, Weather_read_forecast)
				return call
			end)(told)
		end,
		} --: is(wrapped, geographic_location.Weather)
		kept[1] = wrapped
		Weather_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Weather(_)
	--: is(_, geographic_location.Weather)
	--: returns(String)
	return "Weather"
end
function walks.Weather(value, visitor)
	--: is(value, geographic_location.Weather)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Weather
	if take then take(value) end
end

function M.Places(value, watcher)
	--: is(value, geographic_location.Places)
	--: is(watcher, Watcher)
	--: returns(geographic_location.Places)
	return kinds.Places(watcher).wrap(value)
end

function M.Ways(value, watcher)
	--: is(value, geographic_location.Ways)
	--: is(watcher, Watcher)
	--: returns(geographic_location.Ways)
	return kinds.Ways(watcher).wrap(value)
end

function M.Weather(value, watcher)
	--: is(value, geographic_location.Weather)
	--: is(watcher, Watcher)
	--: returns(geographic_location.Weather)
	return kinds.Weather(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "geographic_location.Places.find" then
		walks.Places(call.on, visitor)
	elseif call.does == "geographic_location.Places.find_at" then
		walks.Places(call.on, visitor)
	elseif call.does == "geographic_location.Ways.find_ways" then
		walks.Ways(call.on, visitor)
	else
		walks.Weather(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "geographic_location.Places.find" then
		return texts.Places(call.on) .. ": find(" .. texts.PlaceSearch(call.given) .. ", part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(texts.Place))(call.result)
	elseif call.does == "geographic_location.Places.find_at" then
		return texts.Places(call.on) .. ": find_at(" .. texts.Position(call.given) .. ")" .. call_observer.create_result_formatter(texts.Place)(call.result)
	elseif call.does == "geographic_location.Ways.find_ways" then
		return texts.Ways(call.on) .. ": find_ways(" .. texts.Trip(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Way))(call.result)
	else
		return texts.Weather(call.on) .. ": read_forecast(" .. texts.Position(call.given) .. ")" .. call_observer.create_result_formatter(texts.Forecast)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
