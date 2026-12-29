-- From lua/times/days.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local days = require("times.days")
local results = require("results")
local watching = require("watching")

--: Watcher = {  }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.

function kinds.Day(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Day, { Watcher }, { watching.Kind(days.Day, days.Day) })
function texts.Day(value)
	--: is(value, days.Day)
	return watching.fields("Day", watching.field("year", watching.number_text(value.year)) .. watching.field("month", watching.number_text(value.month)) .. watching.field("day", watching.number_text(value.day)))
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
