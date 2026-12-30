-- From lua/media/images.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local images = require("media.images")
local results = require("results")
local watching = require("watching")
local memories = require("bind.memory")
local function bytes_of_UInt16s(values)
	--: is(values, memories.UInt16s)
	--: returns(memories.Bytes)
	return values:bytes()
end

--: Image = { frame = images.Frame, values = watching.Content }
--: Watcher = { keeps_content = Optional(Function({ "Image.values" }, { Boolean })) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, "Image.values")
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.Frame(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(images.Frame, images.Frame))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Frame(value)
	--: is(value, images.Frame)
	--: returns(String)
	return watching.fields("Frame", watching.field("left_px", watching.number_text(value.left_px)) .. watching.field("top_px", watching.number_text(value.top_px)) .. watching.field("width_px", watching.number_text(value.width_px)) .. watching.field("height_px", watching.number_text(value.height_px)))
end

function kinds.Image(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(images.Image, Image))
	local function create_observed_value(value)
		--: is(value, images.Image)
		--: returns(Image)
		local own = { frame = value.frame, values = watching.content_in_memory(keeps(watcher, "Image.values"), bytes_of_UInt16s).create_observed_value(value.values) } --: is(own, Image)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Image(value)
	--: is(value, Image)
	--: returns(String)
	return watching.fields("Image", watching.field("frame", texts.Frame(value.frame)) .. watching.field("values", watching.content_text(value.values)))
end

function kinds.Color(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(images.Color, images.Color))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Color(value)
	--: is(value, images.Color)
	--: returns(String)
	return watching.fields("Color", watching.field("red", watching.number_text(value.red)) .. watching.field("green", watching.number_text(value.green)) .. watching.field("blue", watching.number_text(value.blue)) .. watching.field("opacity", watching.number_text(value.opacity)))
end

function kinds.Difference(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(images.Difference, images.Difference))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Difference(value)
	--: is(value, images.Difference)
	--: returns(String)
	return watching.fields("Difference", watching.field("largest", watching.number_text(value.largest)) .. watching.field("mean", watching.number_text(value.mean)) .. watching.field("at_x", watching.number_text(value.at_x)) .. watching.field("at_y", watching.number_text(value.at_y)))
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
