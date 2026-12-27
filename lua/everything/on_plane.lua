-- What the Ways for things with a width and a height have in common, such as pictures and films: the thing fills its window, which has its shape, and zooming resizes the window until it fills the screen (ui.plane).
--
--   on_plane.new(around, id) -> { plane, zoom, shape, size, page }, all but `plane` for the View. id: that of the Way
--     shape(w, h): of what is visible. size(w, h, whole_w, whole_h, room_w, room_h): at its own size, or as large as there's room for the whole. w, h: of the visible part
--     page(w, h, behind, marks, over): marks, over: ui.plane's, or nil. it has the picture "picture", which the View provides as `large`
local planes = require("ui.plane")
local things = require("ui.things")
local way = require("everything.way")

-- The minimum size of a window, so that it can still be grabbed, and the maximum size if the screen size is unknown (logical pixels).
local LEAST, USUAL_W, USUAL_H = 24, 1200, 800

local M = {}

--: OnPlane = { plane = planes.Plane, zoom = Function({ Optional(Number) }, {}), shape = Function({ Number, Number }, { Optional(Number) }), size = Function({ Number, Number, Number, Number, Optional(Number), Optional(Number) }, { Number, Number }), page = Function({ Number, Number, String, Optional(List(planes.Mark)), Optional(planes.Over) }, { things.Page }) }

function M.new(around, id)
	--: is(around, way.Around); is(id, String)
	local plane = around.kept:plane("picture")
	if plane.fits == "whole" then plane:fit("all") end
	plane:grows_with(around.frame)
	return { plane = plane, zoom = function(by) if by then plane:by(by) else plane:be_original() end end, shape = function(w, h)
		-- If only a part of it is visible, the window can have any aspect ratio.
		if plane:is_part() then return nil end
		return w / h
	end, size = function(w, h, whole_w, whole_h, room_w, room_h)
		-- A part keeps the scale that it had within the whole.
		local scale = math.min(1, (room_w or USUAL_W) / whole_w, (room_h or USUAL_H) / whole_h)
		return math.max(LEAST, math.floor(w * scale + 0.5)), math.max(LEAST, math.floor(h * scale + 0.5))
	end, page = function(w, h, behind, marks, over)
		--: is(marks, Optional(List(planes.Mark))); is(over, Optional(planes.Over))
		local name = around.thing.name
		return { title = name, look = around.seen(id, around.thing).picture(behind), top = {}, main = { kind = "plane", key = "picture", label = name, w = w, h = h, picture = "picture", plane = plane, over = over, marks = marks, press = around.click } }
	end }
end
--: is_function(M.new, { way.Around, String }, { OnPlane })

return M
