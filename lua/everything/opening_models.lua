-- Opens models for everything.ways.model in a window. in_page.opening_models is the one for a web page, which gets the frames from the computer.
--
--   opening_models({ path_of, opening, files, set_of }) -> an Opener. path_of(at): everything.disk's. opening: model.opening's. files: everything.model_files'
--     A file without a path, such as one in an archive, is read through everything.reach, and what it names from beside it there
local bars = require("ui.bar")
local cameras = require("model.camera")
local changes = require("things.changes")
local display = require("draw.list")
local elements = require("ui.elements")
local model_opening = require("model.opening")
local model_files = require("everything.model_files")
local file_at = require("everything.file_at")
local reaching = require("everything.reach")
local described = require("web.described")
local thing = require("everything.thing")
local model_way = require("everything.ways.model")
local declared_settings = require("everything.declared_settings")
local raster = require("draw.raster")
local scenes = require("model.scene")
local shown = require("ui.shown")

local floor, max, min = math.floor, math.max, math.min

-- How many of the last frames stay, as the painter may still be showing them.
local KEPT = 3
local LARGEST = 16384
-- A preview is only made of files up to this size (bytes).
local MOST_SMALL = 64 * 1024 * 1024

-- set_of(path): what the settings say of the model at this path ("model"); for one without a path, its address.
--: Options = { path_of = Function({ String }, { Optional(String) }), opening = model_opening.Opening, files = model_files.ModelFiles, set_of = Function({ String }, { declared_settings.Model }) }

local Document = {}
Document.__index = Document
function Document:element(key)
	--: is(key, String)
	return self.make(key)
end
--: is_function(Document.element, { Document, String, Boolean }, { elements.Element })
--: extends(Document, shown.Shown)

local function lacks_of(all)
	--: is(all, List(scenes.Lack))
	local out = {} --: is(out, List(model_way.Lack))
	for i, one in ipairs(all) do out[i] = { text = one.text, is_minor = one.is_minor, is_mark = one.kind == "texture size" } end
	return out
end
--: is_function(lacks_of, { List(scenes.Lack) }, { List(model_way.Lack) })

return function(o)
	--: is(o, Options)
	local function file_of(reach, types, at, part)
		--: is(reach, reaching.Reach); is(types, described.Types); is(at, String); is(part, thing.Thing)
		local path = o.path_of(at)
		if path then return o.files.on_disk(path) end
		return o.files.reached(file_at.of(reach, types, part), function(names, told) file_at.beside(reach, types, at, names, told) end)
	end
	--: is_function(file_of, { reaching.Reach, described.Types, String, thing.Thing }, { model_opening.File })
	local opener = { open = function(around, told)
		local path = o.path_of(around.at()) or around.at()
		o.opening.open(file_of(around.reach, around.types, around.at(), around.part), false, function(model, why)
			if not model then return told(nil, why or "Can't read this model.") end
			local frames, frame, noted, timers = {}, 0, changes.new(), around.kept:timers() --: is(frames, List(raster.Image))
			local function show(done)
				--: is(done, Function({ Optional(model_way.Shown), Optional(String) }, {}))
				model.show(function(now, trouble)
					if not now then return done(nil, trouble) end
					local out = { least = now.least, most = now.most, lacks = lacks_of(now.lacks), changed = now.changed, load = nil, draw = function(projection, w, h, drawn)
						--: is(projection, cameras.Projection); is(w, Number); is(h, Number); is(drawn, Function({ Boolean, Optional(String) }, {}))
						now.draw(projection, w, h, function(image, stops)
							if image then
								frames[#frames + 1] = image
								if #frames > KEPT then table.remove(frames, 1) end
								frame = frame + 1
								noted:wrote("frame")
							end
							drawn(image ~= nil, stops)
						end)
					end } --: is(out, model_way.Shown)
					-- Textures that arrive bring what is missing of them.
					now.changed(function() out.lacks = lacks_of(now.lacks) end)
					done(out, nil)
				end)
			end
			--: is_function(show, { Function({ Optional(model_way.Shown), Optional(String) }, {}) }, {})
			told({ cameras = model.cameras, front = model.scene.front, lacks = lacks_of(model.lacks), show = show, surface = function(is, wants)
				local wanted_w, wanted_h = 0, 0
				local draw = function(list, w, h, _, status)
					noted:read("frame")
					local scale = status.scale or 1
					local device_w, device_h = min(LARGEST, max(1, floor(w * scale + 0.5))), min(LARGEST, max(1, floor(h * scale + 0.5)))
					if device_w ~= wanted_w or device_h ~= wanted_h then
						wanted_w, wanted_h = device_w, device_h
						-- Not while the page is drawn.
						timers:after(0, function() wants(device_w, device_h) end)
					end
					local last = frames[#frames]
					if last and last.w == device_w and last.h == device_h then
						list:image(last, 0, 0, w, h, false)
					elseif last then
						-- A frame of another size, as while the view moves or the window is resized, fills the same place.
						local smaller = display.new()
						smaller:image(last, 0, 0, last.w / scale, last.h / scale, false)
						list:group(smaller, { map = { device_w / last.w, 0, 0, device_h / last.h, 0, 0 } })
					end
				end
				--: is(draw, elements.Draw)
				local document = setmetatable({ bar = bars.new(), is_still = true, searched = nil, make = function(key)
					noted:read("frame")
					local one = { kind = "drawing", key = key, draw = draw, args = { frame }, w = 0, h = 0, is = is() }
					--: is(one, elements.Element)
					return one
				end }, Document)
				--: is(document.make, Function({ String }, { elements.Element }))
				return document
			end, close = model.close }, nil)
		end)
	end, small = function(side, told, of)
		local path, size = o.path_of(of.at) or of.at, of.part.value.size_bytes
		if type(size) ~= "number" or size > MOST_SMALL then return told(nil) end
		o.opening.small(file_of(of.reach, of.types, of.at, of.part), side, false, model_way.opens(o.set_of(path)), function(image) told(image and { picture = image, is_shaped = true } or nil) end)
	end } --: is(opener, model_way.Opener)
	return opener
end
