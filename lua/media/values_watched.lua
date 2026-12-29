-- From lua/media/values.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local values = require("media.values")
local results = require("results")
local watching = require("watching")

--: Watcher = {  }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.

function kinds.Point(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Point, { Watcher }, { watching.Kind(values.Point, values.Point) })
function texts.Point(value)
	--: is(value, values.Point)
	return watching.fields("Point", watching.field("at_seconds", watching.number_text(value.at_seconds)) .. watching.field("value", watching.number_text(value.value)) .. watching.field("to_next", watching.quoted(value.to_next)))
end

function kinds.Moving(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Moving, { Watcher }, { watching.Kind(values.Moving, values.Moving) })
function texts.Moving(value)
	--: is(value, values.Moving)
	return watching.fields("Moving", watching.field("points", watching.list_text(texts.Point)(value.points)))
end

function kinds.Value(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Value, { Watcher }, { watching.Kind(values.Value, values.Value) })
function texts.Value(value)
	--: is(value, values.Value)
		if type(value) == "number" then return watching.number_text(value)
		else return texts.Moving(value) end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
