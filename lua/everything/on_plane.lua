-- What the Ways for things with a width and a height have in common, such as pictures and films: the thing fills its window, which has its shape, and zooming resizes the window until it fills the screen (ui.plane).
--
--   on_plane.new(around, id, fill_behind) -> { plane, zoom, shape, size, page, pictures, close }, all but `plane` for the View. id: that of the Way
--     fill_behind(background) -> the picture that the settings put behind transparent ones, which has to be stopped; nil: there is never one
--     shape(w, h): of what is visible. size(w, h, whole_w, whole_h, room_w, room_h): at its own size, or as large as there's room for the whole. w, h: of the visible part
--     page(w, h, behind, marks, over, filled): marks, over: ui.plane's, or nil. it has the picture "picture", which the View provides as `large`
--       filled: { of, mode, insets }: it's filled with this picture (picture.filled) instead, in a mode of ui.filling that has nothing to scroll. The scale of the plane is that of the picture then
--     hug(w, h): makes the window as large as all of it is seen in there now, w, h: its size
--     pictures(name): what its page names besides that, for the View. close(): the View is closed
local fillings = require("picture.filled")
local filling = require("ui.filling")
local looks = require("ui.looks")
local paints = require("draw.paint")
local planes = require("ui.plane")
local seens = require("everything.seen")
local things = require("ui.things")
local way = require("everything.way")

-- The minimum size of a window, so that it can still be grabbed, and the maximum size if the screen size is unknown (logical pixels).
local LEAST, USUAL_W, USUAL_H = 24, 1200, 800

local M = {}

--: FillBehind = Function({ seens.Background }, { fillings.Filled })
--: Filled = { of = fillings.Filled, mode = String, insets = Optional(List(Number)) }
--: OnPlane = { pictures = Function({ String }, { Optional(paints.Image) }), close = Function({}, {}), hug = Function({ Number, Number }, {}), plane = planes.Plane, zoom = Function({ Optional(Number) }, {}), shape = Function({ Number, Number }, { Optional(Number) }), size = Function({ Number, Number, Number, Number, Optional(Number), Optional(Number) }, { Number, Number }), page = Function({ Number, Number, String, Optional(List(planes.Mark)), Optional(planes.Over), Optional(Filled) }, { things.Page }) }

function M.new(around, id, fill_behind)
	--: is(around, way.Around); is(id, String); is(fill_behind, Optional(FillBehind))
	local plane = around.kept:plane("picture")
	if plane.fits == "whole" then plane:fit("all") end
	plane:grows_with(around.frame)
	local background, wanted = nil, nil --: is(background, Optional(fillings.Filled)); is(wanted, Optional(seens.Background))
	-- The picture behind it, if the settings name one.
	local function look_behind(so)
		--: is(so, Optional(seens.Background))
		local before, last = background, wanted
		if so and last and so.file == last.file and (so.mode == "mirrored_tile") == (last.mode == "mirrored_tile") or not so and not last then
			wanted = so
			return
		end
		wanted, background = so, so and fill_behind and fill_behind(so) or nil
		if before then before.stop() end
	end
	--: is_function(look_behind, { Optional(seens.Background) }, {})
	local images, fills, says = {}, {}, "" --: is(images, Map(String, paints.Image)); is(fills, List(looks.Picture)); is(says, String)
	-- The same list as long as nothing has changed, since it's drawn again for another one.
	local function fills_of(filled)
		--: is(filled, Optional(Filled))
		local new, now, text = {}, {}, "" --: is(new, List(looks.Picture)); is(now, Map(String, paints.Image))
		local function add(name, of, mode, scale, insets)
			--: is(name, String); is(of, fillings.Filled); is(mode, String); is(scale, Number); is(insets, Optional(List(Number)))
			local image, times = of.image(), mode == "mirrored_tile" and 2 or 1
			if not image then return end
			local edges = filling.is_nine(mode) and filling.insets(insets or of.insets, of.width, of.height) or nil
			now[name] = image
			new[#new + 1] = { kind = "picture", picture = name, mode = mode, scale = scale, size = { of.width * times, of.height * times }, insets = edges }
			text = ("%s%s %s %s %s %s"):format(text, name, mode, tostring(scale), tostring(of.width), tostring(of.height))
			for _, edge in ipairs(edges or {}) do text = text .. " " .. tostring(edge) end
			text = text .. "\n"
		end
		if background and wanted then add("background", background, wanted.mode, wanted.scale, wanted.insets) end
		if filled then add("filled", filled.of, filled.mode, plane:shows(), filled.insets) end
		if text ~= says or now.background ~= images.background or now.filled ~= images.filled then images, fills, says = now, new, text end
		return #fills > 0 and fills or nil
	end
	--: is_function(fills_of, { Optional(Filled) }, { Optional(List(looks.Picture)) })
	return { plane = plane, zoom = function(by) if by then plane:by(by) else plane:be_original() end end, shape = function(w, h)
		-- If only a part of it is visible, the window can have any aspect ratio.
		if plane:is_part() then return nil end
		return w / h
	end, size = function(w, h, whole_w, whole_h, room_w, room_h)
		-- A part keeps the scale that it had within the whole.
		local scale = math.min(1, (room_w or USUAL_W) / whole_w, (room_h or USUAL_H) / whole_h)
		return math.max(LEAST, math.floor(w * scale + 0.5)), math.max(LEAST, math.floor(h * scale + 0.5))
	end, hug = function(w, h)
		local frame = around.frame
		if not frame then return end
		frame.after(0, function()
			frame.reshape(function(room)
				local own = plane.room
				local by = math.min(own.w / w, own.h / h, room.w / w, room.h / h)
				local wide, high = math.max(LEAST, math.floor(w * by + 0.5)), math.max(LEAST, math.floor(h * by + 0.5))
				if own.w - wide <= 1 and own.h - high <= 1 then return nil end
				return { x = 0, y = 0, w = wide, h = high }
			end, function() end)
		end)
	end, pictures = function(name) return images[name] end, close = function() look_behind(nil) end, page = function(w, h, behind, marks, over, filled)
		--: is(marks, Optional(List(planes.Mark))); is(over, Optional(planes.Over)); is(filled, Optional(Filled))
		local name = around.thing.name
		look_behind(behind == "picture" and around.seen(id, around.thing).background or nil)
		-- One unit, so that there's never anything to scroll.
		if filled then w, h = 1, 1 end
		return { title = name, look = around.seen(id, around.thing).picture(behind, around.tried_background()), top = {}, main = { kind = "plane", key = "picture", label = name, w = w, h = h, picture = not filled and "picture" or nil, fills = fills_of(filled), plane = plane, over = over, marks = marks, press = around.click } }
	end }
end
--: is_function(M.new, { way.Around, String, Optional(FillBehind) }, { OnPlane })

return M
