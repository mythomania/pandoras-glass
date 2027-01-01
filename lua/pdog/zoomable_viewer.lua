-- What the Ways for things with a width and a height have in common, such as pictures and films: the thing fills its window, which has its shape, and zooming resizes the window until it fills the screen (ui.zoomable_plane).
--
--   on_plane.new(around, id, fill_behind) -> { plane, zoom, shape, size, page, pictures, close }, all but `plane` for the View. id: that of the Way
--     fill_behind(background) -> the picture that the settings put behind transparent ones, which has to be stopped; nil: there is never one
--     shape(w, h): of what is visible. size(w, h, whole_w, whole_h, room_w, room_h): at its own size, or as large as there's room for the whole. w, h: of the visible part
--     page(w, h, behind, marks, over, filled): marks, over: ui.zoomable_plane's, or nil. it has the picture "picture", which the View provides as `large`
--       filled: { of, mode, insets }: it's filled with this picture (image.background_pixels) instead, in a mode of ui.object_fit that has nothing to scroll. The scale of the plane is that of the picture then
--     hug(w, h): makes the window as large as all of it is seen in there now, w, h: its size
--     pictures(name): what its page names besides that, for the View. close(): the View is closed
local fillings = require("image.background_pixels")
local filling = require("ui.object_fit")
local looks = require("ui.style_sheets")
local pixel_images = require("draw.pixel_image")
local planes = require("ui.zoomable_plane")
local seens = require("pdog.theme")
local things = require("ui.page_description")
local way = require("pdog.viewer")

-- The minimum size of a window, so that it can still be grabbed, and the maximum size if the screen size is unknown (logical pixels).
local LEAST, USUAL_W, USUAL_H = 24, 1200, 800

local M = {}

--: FillBehind = Function({ seens.Background }, { fillings.BackgroundImage })
--: Filled = { of = fillings.BackgroundImage, mode = String, insets = Optional(List(Number)) }
--: OnPlane = { pictures = Function({ String }, { Optional(pixel_images.PixelImage) }), close = Function({}, {}), hug = Function({ Number, Number }, {}), plane = planes.PlaneView, zoom = Function({ Optional(Number) }, {}), shape = Function({ Number, Number }, { Optional(Number) }), size = Function({ Number, Number, Number, Number, Optional(Number), Optional(Number) }, { Number, Number }), page = Function({ Number, Number, String, Optional(List(planes.PlaneMark)), Optional(planes.PlaneOverlay), Optional(Filled) }, { things.Page }) }

function M.new(around, id, fill_behind)
	--: is(around, way.ViewerContext); is(id, String); is(fill_behind, Optional(FillBehind))
	--: returns(OnPlane)
	local plane = around.kept:get_plane_view("picture")
	if plane.fit_mode == "whole" then plane:set_fit_mode("all") end
	plane:set_resizable_window(around.frame)
	local background, wanted = nil, nil --: is(background, Optional(fillings.BackgroundImage)); is(wanted, Optional(seens.Background))
	-- The picture behind it, if the settings name one.
	local function look_behind(so)
		--: is(so, Optional(seens.Background))
		--: returns()
		local before, last = background, wanted
		if so and last and so.file == last.file and (so.mode == "mirrored_tile") == (last.mode == "mirrored_tile") or not so and not last then
			wanted = so
			return
		end
		wanted, background = so, so and fill_behind and fill_behind(so) or nil
		if before then before.release() end
	end
	local images, fills, says = {}, {}, "" --: is(images, Map(String, pixel_images.PixelImage)); is(fills, List(looks.PictureLayer)); is(says, String)
	-- The same list as long as nothing has changed, since it's drawn again for another one.
	local function fills_of(filled)
		--: is(filled, Optional(Filled))
		--: returns(Optional(List(looks.PictureLayer)))
		local new, now, text = {}, {}, "" --: is(new, List(looks.PictureLayer)); is(now, Map(String, pixel_images.PixelImage))
		local function add(name, of, mode, scale, insets)
			--: is(name, String); is(of, fillings.BackgroundImage); is(mode, String); is(scale, Number); is(insets, Optional(List(Number)))
			--: returns()
			local image, times = of.get_image(), mode == "mirrored_tile" and 2 or 1
			if not image then return end
			local edges = filling.is_nine_patch(mode) and filling.normalize_slice_insets(insets or of.nine_patch_insets, of.width, of.height) or nil
			now[name] = image
			new[#new + 1] = { discriminator = "picture", picture_name = name, fit_mode = mode, scale = scale, natural_size = { of.width * times, of.height * times }, slice_insets_px = edges }
			text = ("%s%s %s %s %s %s"):format(text, name, mode, tostring(scale), tostring(of.width), tostring(of.height))
			for _, edge in ipairs(edges or {}) do text = text .. " " .. tostring(edge) end
			text = text .. "\n"
		end
		if background and wanted then add("background", background, wanted.mode, wanted.scale, wanted.insets) end
		if filled then add("filled", filled.of, filled.mode, plane:get_scale(), filled.insets) end
		if text ~= says or now.background ~= images.background or now.filled ~= images.filled then images, fills, says = now, new, text end
		return #fills > 0 and fills or nil
	end
	return { plane = plane, zoom = function(by) if by then plane:zoom_by(by) else plane:reset_zoom() end end, shape = function(w, h)
		-- If only a part of it is visible, the window can have any aspect ratio.
		if plane:is_partly_visible() then return nil end
		return w / h
	end, size = function(w, h, whole_w, whole_h, room_w, room_h)
		-- A part keeps the scale that it had within the whole.
		local scale = math.min(1, (room_w or USUAL_W) / whole_w, (room_h or USUAL_H) / whole_h)
		return math.max(LEAST, math.floor(w * scale + 0.5)), math.max(LEAST, math.floor(h * scale + 0.5))
	end, hug = function(w, h)
		local frame = around.frame
		if not frame then return end
		frame.schedule_after(0, function()
			frame.move_and_resize(function(room)
				local own = plane.view_size
				local by = math.min(own.width / w, own.height / h, room.width / w, room.height / h)
				local wide, high = math.max(LEAST, math.floor(w * by + 0.5)), math.max(LEAST, math.floor(h * by + 0.5))
				if own.width - wide <= 1 and own.height - high <= 1 then return nil end
				return { x = 0, y = 0, width = wide, height = high }
			end, function() end)
		end)
	end, pictures = function(name) return images[name] end, close = function() look_behind(nil) end, page = function(w, h, behind, marks, over, filled)
		--: is(marks, Optional(List(planes.PlaneMark))); is(over, Optional(planes.PlaneOverlay)); is(filled, Optional(Filled))
		local name = around.resource.name
		look_behind(behind == "picture" and around.get_theme(id, around.resource).background or nil)
		-- One unit, so that there's never anything to scroll.
		if filled then w, h = 1, 1 end
		return { title = name, style_sheet = around.get_theme(id, around.resource).picture(behind, around.tried_background()), header_elements = {}, main_element = { discriminator = "plane", key = "picture", accessible_name = name, content_width = w, content_height = h, picture_name = not filled and "picture" or nil, background_images = fills_of(filled), plane_view = plane, overlay = over, marks = marks, on_press = around.click } }
	end }
end

return M
