-- From lua/times/days.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local days = require("times.days")
local results = require("results")
local call_observer = require("call_observer")

--: Watcher = {  }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.

function kinds.Day(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(days.Day, days.Day))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Day(value)
	--: is(value, days.Day)
	--: returns(String)
	return call_observer.format_record("Day", call_observer.format_field("year", call_observer.text_from_number(value.year)) .. call_observer.format_field("month", call_observer.text_from_number(value.month)) .. call_observer.format_field("day", call_observer.text_from_number(value.day)))
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
