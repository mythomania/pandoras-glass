-- From lua/times/repeats.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local repeats = require("times.repeats")
local results = require("results")
local watching = require("watching")

--: Watcher = {  }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.

function kinds.Unit(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(repeats.Unit, repeats.Unit))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Unit(value)
	--: is(value, repeats.Unit)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.RepeatedDay(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(repeats.RepeatedDay, repeats.RepeatedDay))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.RepeatedDay(value)
	--: is(value, repeats.RepeatedDay)
	--: returns(String)
	return watching.fields("RepeatedDay", watching.field("weekday", watching.number_text(value.weekday)) .. watching.field("nth", watching.optional_text(watching.number_text)(value.nth)))
end

function kinds.Repeats(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(repeats.Repeats, repeats.Repeats))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Repeats(value)
	--: is(value, repeats.Repeats)
	--: returns(String)
	return watching.fields("Repeats", watching.field("unit", texts.Unit(value.unit)) .. watching.field("every", watching.number_text(value.every)) .. watching.field("occurrence_count", watching.optional_text(watching.number_text)(value.occurrence_count)) .. watching.field("last_clock", watching.optional_text(watching.number_text)(value.last_clock)) .. watching.field("months", watching.list_text(watching.number_text)(value.months)) .. watching.field("weeks_of_year", watching.list_text(watching.number_text)(value.weeks_of_year)) .. watching.field("days_of_year", watching.list_text(watching.number_text)(value.days_of_year)) .. watching.field("days_of_month", watching.list_text(watching.number_text)(value.days_of_month)) .. watching.field("weekdays", watching.list_text(texts.RepeatedDay)(value.weekdays)) .. watching.field("hours", watching.list_text(watching.number_text)(value.hours)) .. watching.field("minutes", watching.list_text(watching.number_text)(value.minutes)) .. watching.field("seconds", watching.list_text(watching.number_text)(value.seconds)) .. watching.field("positions", watching.list_text(watching.number_text)(value.positions)) .. watching.field("week_starts_on", watching.number_text(value.week_starts_on)))
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
