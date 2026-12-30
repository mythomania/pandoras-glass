-- From lua/media/animated_values.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local animated_values = require("media.animated_values")
local results = require("results")
local call_observer = require("call_observer")

--: Watcher = {  }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.

function kinds.Point(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(animated_values.Point, animated_values.Point))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Point(value)
	--: is(value, animated_values.Point)
	--: returns(String)
	return call_observer.fields("Point", call_observer.field("at_seconds", call_observer.number_text(value.at_seconds)) .. call_observer.field("value", call_observer.number_text(value.value)) .. call_observer.field("to_next", call_observer.quoted(value.to_next)))
end

function kinds.Moving(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(animated_values.Moving, animated_values.Moving))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Moving(value)
	--: is(value, animated_values.Moving)
	--: returns(String)
	return call_observer.fields("Moving", call_observer.field("points", call_observer.list_text(texts.Point)(value.points)))
end

function kinds.Value(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(animated_values.Value, animated_values.Value))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Value(value)
	--: is(value, animated_values.Value)
	--: returns(String)
		if type(value) == "number" then return call_observer.number_text(value)
		else return texts.Moving(value) end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
