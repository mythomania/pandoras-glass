-- From lua/times/repeats.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local repeats = require("times.repeats")
local results = require("results")
local call_observer = require("call_observer")

--: Watcher = {  }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.

function kinds.Unit(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(repeats.Unit, repeats.Unit))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Unit(value)
	--: is(value, repeats.Unit)
	--: returns(String)
	return call_observer.quoted(value)
end

function kinds.RepeatedDay(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(repeats.RepeatedDay, repeats.RepeatedDay))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.RepeatedDay(value)
	--: is(value, repeats.RepeatedDay)
	--: returns(String)
	return call_observer.fields("RepeatedDay", call_observer.field("weekday", call_observer.number_text(value.weekday)) .. call_observer.field("nth", call_observer.optional_text(call_observer.number_text)(value.nth)))
end

function kinds.Repeats(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(repeats.Repeats, repeats.Repeats))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Repeats(value)
	--: is(value, repeats.Repeats)
	--: returns(String)
	return call_observer.fields("Repeats", call_observer.field("unit", texts.Unit(value.unit)) .. call_observer.field("every", call_observer.number_text(value.every)) .. call_observer.field("occurrence_count", call_observer.optional_text(call_observer.number_text)(value.occurrence_count)) .. call_observer.field("last_clock", call_observer.optional_text(call_observer.number_text)(value.last_clock)) .. call_observer.field("months", call_observer.list_text(call_observer.number_text)(value.months)) .. call_observer.field("weeks_of_year", call_observer.list_text(call_observer.number_text)(value.weeks_of_year)) .. call_observer.field("days_of_year", call_observer.list_text(call_observer.number_text)(value.days_of_year)) .. call_observer.field("days_of_month", call_observer.list_text(call_observer.number_text)(value.days_of_month)) .. call_observer.field("weekdays", call_observer.list_text(texts.RepeatedDay)(value.weekdays)) .. call_observer.field("hours", call_observer.list_text(call_observer.number_text)(value.hours)) .. call_observer.field("minutes", call_observer.list_text(call_observer.number_text)(value.minutes)) .. call_observer.field("seconds", call_observer.list_text(call_observer.number_text)(value.seconds)) .. call_observer.field("positions", call_observer.list_text(call_observer.number_text)(value.positions)) .. call_observer.field("week_starts_on", call_observer.number_text(value.week_starts_on)))
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
