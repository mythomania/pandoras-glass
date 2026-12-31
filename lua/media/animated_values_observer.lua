-- From lua/media/animated_values.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local animated_values = require("media.animated_values")
local results = require("results")
local call_observer = require("call_observer")

--: Watcher = {  }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.

function kinds.Keyframe(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(animated_values.Keyframe, animated_values.Keyframe))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Keyframe(value)
	--: is(value, animated_values.Keyframe)
	--: returns(String)
	return call_observer.format_record("Keyframe", call_observer.format_field("at_seconds", call_observer.text_from_number(value.at_seconds)) .. call_observer.format_field("value", call_observer.text_from_number(value.value)) .. call_observer.format_field("interpolation", call_observer.quote_text(value.interpolation)))
end

function kinds.KeyframeAnimation(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(animated_values.KeyframeAnimation, animated_values.KeyframeAnimation))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.KeyframeAnimation(value)
	--: is(value, animated_values.KeyframeAnimation)
	--: returns(String)
	return call_observer.format_record("KeyframeAnimation", call_observer.format_field("keyframes", call_observer.create_list_formatter(texts.Keyframe)(value.keyframes)))
end

function kinds.AnimatedNumber(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(animated_values.AnimatedNumber, animated_values.AnimatedNumber))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.AnimatedNumber(value)
	--: is(value, animated_values.AnimatedNumber)
	--: returns(String)
		if type(value) == "number" then return call_observer.text_from_number(value)
		else return texts.KeyframeAnimation(value) end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
