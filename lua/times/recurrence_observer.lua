-- From lua/times/recurrence.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local recurrence = require("times.recurrence")
local results = require("results")
local call_observer = require("call_observer")

--: Watcher = {  }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.

function kinds.RecurrenceUnit(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(recurrence.RecurrenceUnit, recurrence.RecurrenceUnit))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.RecurrenceUnit(value)
	--: is(value, recurrence.RecurrenceUnit)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.RecurrenceWeekday(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(recurrence.RecurrenceWeekday, recurrence.RecurrenceWeekday))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.RecurrenceWeekday(value)
	--: is(value, recurrence.RecurrenceWeekday)
	--: returns(String)
	return call_observer.format_record("RecurrenceWeekday", call_observer.format_field("weekday", call_observer.text_from_number(value.weekday)) .. call_observer.format_field("nth", call_observer.create_optional_formatter(call_observer.text_from_number)(value.nth)))
end

function kinds.RecurrenceRule(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(recurrence.RecurrenceRule, recurrence.RecurrenceRule))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.RecurrenceRule(value)
	--: is(value, recurrence.RecurrenceRule)
	--: returns(String)
	return call_observer.format_record("RecurrenceRule", call_observer.format_field("unit", texts.RecurrenceUnit(value.unit)) .. call_observer.format_field("interval", call_observer.text_from_number(value.interval)) .. call_observer.format_field("occurrence_count", call_observer.create_optional_formatter(call_observer.text_from_number)(value.occurrence_count)) .. call_observer.format_field("last_clock", call_observer.create_optional_formatter(call_observer.text_from_number)(value.last_clock)) .. call_observer.format_field("months", call_observer.create_list_formatter(call_observer.text_from_number)(value.months)) .. call_observer.format_field("weeks_of_year", call_observer.create_list_formatter(call_observer.text_from_number)(value.weeks_of_year)) .. call_observer.format_field("days_of_year", call_observer.create_list_formatter(call_observer.text_from_number)(value.days_of_year)) .. call_observer.format_field("days_of_month", call_observer.create_list_formatter(call_observer.text_from_number)(value.days_of_month)) .. call_observer.format_field("weekdays", call_observer.create_list_formatter(texts.RecurrenceWeekday)(value.weekdays)) .. call_observer.format_field("hours", call_observer.create_list_formatter(call_observer.text_from_number)(value.hours)) .. call_observer.format_field("minutes", call_observer.create_list_formatter(call_observer.text_from_number)(value.minutes)) .. call_observer.format_field("seconds", call_observer.create_list_formatter(call_observer.text_from_number)(value.seconds)) .. call_observer.format_field("set_positions", call_observer.create_list_formatter(call_observer.text_from_number)(value.set_positions)) .. call_observer.format_field("week_starts_on", call_observer.text_from_number(value.week_starts_on)))
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
