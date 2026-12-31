-- Numbers that can change over time, such as a volume or a position.
local M = {}

-- interpolation: how the value changes until the next keyframe. "smoothstep": 3t² − 2t³, slow at both ends. "hold": keeps this value, then
-- jumps.
--: Keyframe = { at_seconds = Number, value = Number, interpolation = OneOf("linear", "smoothstep", "hold") }
-- keyframes: in ascending order of time, at least one. Before the first and after the last, the value is that of the nearest keyframe.
--: KeyframeAnimation = { discriminator = "keyframes", keyframes = List(Keyframe) }
--: AnimatedNumber = OneOf(Number, KeyframeAnimation)

function M.evaluate_at(value, at_seconds)
	--: is(value, AnimatedNumber)
	--: is(at_seconds, Number)
	--: returns(Number)
	if type(value) == "number" then return value end
	local previous = nil
	--: is(previous, Optional(Keyframe))
	for _, keyframe in ipairs(value.keyframes) do
		if at_seconds < keyframe.at_seconds then
			if not previous then return keyframe.value end
			if previous.interpolation == "hold" then return previous.value end
			local share = (at_seconds - previous.at_seconds) / (keyframe.at_seconds - previous.at_seconds)
			if previous.interpolation == "smoothstep" then share = share * share * (3 - 2 * share) end
			return previous.value + (keyframe.value - previous.value) * share
		end
		previous = keyframe
	end
	return previous and previous.value or 0
end

-- Returns a value that is 1 from start_seconds until end_seconds, and 0 before and after.
function M.create_rectangular_pulse(start_seconds, end_seconds)
	--: is(start_seconds, Number)
	--: is(end_seconds, Number)
	--: returns(AnimatedNumber)
	return { discriminator = "keyframes", keyframes = { { at_seconds = start_seconds - 1, value = 0, interpolation = "hold" }, { at_seconds = start_seconds, value = 1, interpolation = "hold" }, { at_seconds = end_seconds, value = 0, interpolation = "hold" } } }
end

-- Returns the error message if the value is invalid, otherwise nil.
function M.find_animation_error(value)
	--: is(value, AnimatedNumber)
	--: returns(Optional(String))
	if type(value) == "number" then return (value ~= value or value == math.huge or value == -math.huge) and "a value has to be a number that can be written" or nil end
	local last_seconds = nil
	--: is(last_seconds, Optional(Number))
	for _, keyframe in ipairs(value.keyframes) do
		if last_seconds and keyframe.at_seconds <= last_seconds then return "the points of a value have to be in the order of their times" end
		if keyframe.value ~= keyframe.value or math.abs(keyframe.value) == math.huge then return "a value has to be a number that can be written" end
		last_seconds = keyframe.at_seconds
	end
	if not last_seconds then return "a value that moves needs a point" end
	return nil
end

return M
