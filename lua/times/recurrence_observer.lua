-- From lua/times/recurrence.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local repeats = require("times.recurrence")
local results = require("results")
local call_observer = require("call_observer")

--: Watcher = {  }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.

function kinds.Unit(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(repeats.RecurrenceUnit, repeats.RecurrenceUnit))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Unit(value)
	--: is(value, repeats.RecurrenceUnit)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.RepeatedDay(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(repeats.RecurrenceWeekday, repeats.RecurrenceWeekday))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.RepeatedDay(value)
	--: is(value, repeats.RecurrenceWeekday)
	--: returns(String)
	return call_observer.format_record("RepeatedDay", call_observer.format_field("weekday", call_observer.text_from_number(value.weekday)) .. call_observer.format_field("nth", call_observer.create_optional_formatter(call_observer.text_from_number)(value.nth)))
end

function kinds.Repeats(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(repeats.RecurrenceRule, repeats.RecurrenceRule))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Repeats(value)
	--: is(value, repeats.RecurrenceRule)
	--: returns(String)
	return call_observer.format_record("Repeats", call_observer.format_field("unit", texts.Unit(value.unit)) .. call_observer.format_field("every", call_observer.text_from_number(value.interval)) .. call_observer.format_field("occurrence_count", call_observer.create_optional_formatter(call_observer.text_from_number)(value.occurrence_count)) .. call_observer.format_field("last_clock", call_observer.create_optional_formatter(call_observer.text_from_number)(value.last_clock)) .. call_observer.format_field("months", call_observer.create_list_formatter(call_observer.text_from_number)(value.months)) .. call_observer.format_field("weeks_of_year", call_observer.create_list_formatter(call_observer.text_from_number)(value.weeks_of_year)) .. call_observer.format_field("days_of_year", call_observer.create_list_formatter(call_observer.text_from_number)(value.days_of_year)) .. call_observer.format_field("days_of_month", call_observer.create_list_formatter(call_observer.text_from_number)(value.days_of_month)) .. call_observer.format_field("weekdays", call_observer.create_list_formatter(texts.RepeatedDay)(value.weekdays)) .. call_observer.format_field("hours", call_observer.create_list_formatter(call_observer.text_from_number)(value.hours)) .. call_observer.format_field("minutes", call_observer.create_list_formatter(call_observer.text_from_number)(value.minutes)) .. call_observer.format_field("seconds", call_observer.create_list_formatter(call_observer.text_from_number)(value.seconds)) .. call_observer.format_field("positions", call_observer.create_list_formatter(call_observer.text_from_number)(value.positions)) .. call_observer.format_field("week_starts_on", call_observer.text_from_number(value.week_starts_on)))
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
