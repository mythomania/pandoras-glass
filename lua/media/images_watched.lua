-- From lua/media/images.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local images = require("media.images")
local results = require("results")
local watching = require("watching")
local memories = require("bind.memory")
local function bytes_of_UInt16s(values)
	--: is(values, memories.UInt16s)
	return values:bytes()
end

--: Image = { frame = images.Frame, values = watching.Content }
--: Watcher = { keeps_content = Optional(Function({ "Image.values" }, { Boolean })) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, "Image.values")
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.Frame(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Frame, { Watcher }, { watching.Kind(images.Frame, images.Frame) })
function texts.Frame(value)
	--: is(value, images.Frame)
	return watching.fields("Frame", watching.field("left_px", watching.number_text(value.left_px)) .. watching.field("top_px", watching.number_text(value.top_px)) .. watching.field("width_px", watching.number_text(value.width_px)) .. watching.field("height_px", watching.number_text(value.height_px)))
end

function kinds.Image(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, images.Image)
		local own = { frame = value.frame, values = watching.content_in_memory(keeps(watcher, "Image.values"), bytes_of_UInt16s).note(value.values) } --: is(own, Image)
		return own
	end
	--: is_function(note, { images.Image }, { Image })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Image, { Watcher }, { watching.Kind(images.Image, Image) })
function texts.Image(value)
	--: is(value, Image)
	return watching.fields("Image", watching.field("frame", texts.Frame(value.frame)) .. watching.field("values", watching.content_text(value.values)))
end

function kinds.Color(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Color, { Watcher }, { watching.Kind(images.Color, images.Color) })
function texts.Color(value)
	--: is(value, images.Color)
	return watching.fields("Color", watching.field("red", watching.number_text(value.red)) .. watching.field("green", watching.number_text(value.green)) .. watching.field("blue", watching.number_text(value.blue)) .. watching.field("opacity", watching.number_text(value.opacity)))
end

function kinds.Difference(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Difference, { Watcher }, { watching.Kind(images.Difference, images.Difference) })
function texts.Difference(value)
	--: is(value, images.Difference)
	return watching.fields("Difference", watching.field("largest", watching.number_text(value.largest)) .. watching.field("mean", watching.number_text(value.mean)) .. watching.field("at_x", watching.number_text(value.at_x)) .. watching.field("at_y", watching.number_text(value.at_y)))
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
