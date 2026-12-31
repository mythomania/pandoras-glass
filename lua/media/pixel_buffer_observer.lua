-- From lua/media/pixel_buffer.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local pixel_buffer = require("media.pixel_buffer")
local results = require("results")
local call_observer = require("call_observer")
local memories = require("bind.memory")
local function bytes_of_UInt16s(values)
	--: is(values, memories.UInt16s)
	--: returns(memories.Bytes)
	return values:bytes()
end

--: Image = { frame = pixel_buffer.Frame, values = call_observer.ObservedContent }
--: Watcher = { keeps_content = Optional(Function({ "Image.values" }, { Boolean })) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, "Image.values")
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.Frame(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(pixel_buffer.Frame, pixel_buffer.Frame))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Frame(value)
	--: is(value, pixel_buffer.Frame)
	--: returns(String)
	return call_observer.format_record("Frame", call_observer.format_field("left_px", call_observer.text_from_number(value.left_px)) .. call_observer.format_field("top_px", call_observer.text_from_number(value.top_px)) .. call_observer.format_field("width_px", call_observer.text_from_number(value.width_px)) .. call_observer.format_field("height_px", call_observer.text_from_number(value.height_px)))
end

function kinds.Image(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(pixel_buffer.Image, Image))
	local function create_observed_value(value)
		--: is(value, pixel_buffer.Image)
		--: returns(Image)
		local own = { frame = value.frame, values = call_observer.create_binary_content_wrapper(keeps(watcher, "Image.values"), bytes_of_UInt16s).create_observed_value(value.values) } --: is(own, Image)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Image(value)
	--: is(value, Image)
	--: returns(String)
	return call_observer.format_record("Image", call_observer.format_field("frame", texts.Frame(value.frame)) .. call_observer.format_field("values", call_observer.text_from_content(value.values)))
end

function kinds.Color(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(pixel_buffer.Color, pixel_buffer.Color))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Color(value)
	--: is(value, pixel_buffer.Color)
	--: returns(String)
	return call_observer.format_record("Color", call_observer.format_field("red", call_observer.text_from_number(value.red)) .. call_observer.format_field("green", call_observer.text_from_number(value.green)) .. call_observer.format_field("blue", call_observer.text_from_number(value.blue)) .. call_observer.format_field("opacity", call_observer.text_from_number(value.opacity)))
end

function kinds.Difference(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(pixel_buffer.Difference, pixel_buffer.Difference))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Difference(value)
	--: is(value, pixel_buffer.Difference)
	--: returns(String)
	return call_observer.format_record("Difference", call_observer.format_field("largest", call_observer.text_from_number(value.largest)) .. call_observer.format_field("mean", call_observer.text_from_number(value.mean)) .. call_observer.format_field("at_x", call_observer.text_from_number(value.at_x)) .. call_observer.format_field("at_y", call_observer.text_from_number(value.at_y)))
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
