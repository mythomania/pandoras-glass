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

--: RgbaImage = { bounds = pixel_buffer.ImageBounds, rgba_values = call_observer.ObservedContent }
--: Watcher = { keeps_content = Optional(Function({ "RgbaImage.rgba_values" }, { Boolean })) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, "RgbaImage.rgba_values")
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.ImageBounds(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(pixel_buffer.ImageBounds, pixel_buffer.ImageBounds))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ImageBounds(value)
	--: is(value, pixel_buffer.ImageBounds)
	--: returns(String)
	return call_observer.format_record("ImageBounds", call_observer.format_field("left_px", call_observer.text_from_number(value.left_px)) .. call_observer.format_field("top_px", call_observer.text_from_number(value.top_px)) .. call_observer.format_field("width_px", call_observer.text_from_number(value.width_px)) .. call_observer.format_field("height_px", call_observer.text_from_number(value.height_px)))
end

function kinds.RgbaImage(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(pixel_buffer.RgbaImage, RgbaImage))
	local function create_observed_value(value)
		--: is(value, pixel_buffer.RgbaImage)
		--: returns(RgbaImage)
		local own = { bounds = value.bounds, rgba_values = call_observer.create_binary_content_wrapper(keeps(watcher, "RgbaImage.rgba_values"), bytes_of_UInt16s).create_observed_value(value.rgba_values) } --: is(own, RgbaImage)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.RgbaImage(value)
	--: is(value, RgbaImage)
	--: returns(String)
	return call_observer.format_record("RgbaImage", call_observer.format_field("bounds", texts.ImageBounds(value.bounds)) .. call_observer.format_field("rgba_values", call_observer.text_from_content(value.rgba_values)))
end

function kinds.RgbaColor(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(pixel_buffer.RgbaColor, pixel_buffer.RgbaColor))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.RgbaColor(value)
	--: is(value, pixel_buffer.RgbaColor)
	--: returns(String)
	return call_observer.format_record("RgbaColor", call_observer.format_field("red", call_observer.text_from_number(value.red)) .. call_observer.format_field("green", call_observer.text_from_number(value.green)) .. call_observer.format_field("blue", call_observer.text_from_number(value.blue)) .. call_observer.format_field("opacity", call_observer.text_from_number(value.opacity)))
end

function kinds.ImageDifference(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(pixel_buffer.ImageDifference, pixel_buffer.ImageDifference))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ImageDifference(value)
	--: is(value, pixel_buffer.ImageDifference)
	--: returns(String)
	return call_observer.format_record("ImageDifference", call_observer.format_field("max_difference", call_observer.text_from_number(value.max_difference)) .. call_observer.format_field("mean_difference", call_observer.text_from_number(value.mean_difference)) .. call_observer.format_field("max_x_px", call_observer.text_from_number(value.max_x_px)) .. call_observer.format_field("max_y_px", call_observer.text_from_number(value.max_y_px)))
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
