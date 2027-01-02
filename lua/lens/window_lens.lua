-- A lens inside of one window, as that window's overlay (ui.window). It can't leave it.
--
--   in_window(kind, own) -> Tool: run(inside) shows that lens over the window, in place of another, or closes it if it's there. own(): as lens.new has it, asked each time it opens
local display = require("draw.display_list")
local lenses = require("lens.lens")
local regions = require("draw.region")
local shows = require("ui.window")
local windows = require("window.window")

local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min

-- Its radius, and at most so much of the window's smaller side.
local RADIUS, MOST = 110, 0.35

--: Tool = { id = String, run = Function({ shows.WindowContext }, {}) }
--: is_data_type(Tool)
-- Which lens a window has.
local open_in = weak_map()
--: is(open_in, Map(shows.WindowContext, lenses.LensType))

local function open(inside, kind, own)
	--: is(inside, shows.WindowContext); is(kind, lenses.LensType); is(own, lenses.LensOptions)
	--: returns()
	local win = inside.window
	-- Asked each time, since a window can be resized while it's open.
	local function size()
		--: returns(Number, Number)
		return win.device_width / win.scale, win.device_height / win.scale
	end
	local first_w, first_h = size()
	local lens = lenses.new(kind, first_w / 2, first_h / 2, min(RADIUS, MOST * min(first_w, first_h)), own)
	-- from_x, from_y: where it's held, from its center, while it's dragged. held: how many buttons are down on the content. is_mapped: whether they went down on what the lens shows; that holds until they're up.
	-- is_out: the content was told that the pointer left
	local from_x, from_y, held, is_mapped, is_out = nil, 0, 0, false, false
	--: is(from_x, Optional(Number)); is(from_y, Number); is(held, Number)
	-- The pointer's over the lens; nil: that of the content
	local cursor = nil --: is(cursor, Optional(windows.MouseCursorShape))
	-- As it was drawn last.
	local count, before = -1, nil --: is(count, Number); is(before, Optional(regions.PixelBounds))

	local function device(x0, y0, x1, y1)
		--: is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number)
		--: returns(regions.PixelBounds)
		local s = win.scale
		return { max(0, floor(x0 * s) - 1), max(0, floor(y0 * s) - 1), min(win.device_width, ceil(x1 * s) + 1), min(win.device_height, ceil(y1 * s) + 1) }
	end
	-- Whether that part is the lens's own and not the content's.
	local function is_own(part)
		--: is(part, Optional(String))
		--: returns(Boolean)
		return part ~= nil and (part ~= "inside" or kind.clicks == "none")
	end
	local function is_seen_through(part)
		--: is(part, Optional(String))
		--: returns(Boolean)
		if held > 0 then return is_mapped end
		return part == "inside" and kind.clicks == "shown"
	end
	-- Both in device pixels of the window.
	local function content_at(x, y)
		--: is(x, Number); is(y, Number)
		--: returns(Number, Number)
		local u, v = lens:content_at(x / win.scale, y / win.scale)
		return u * win.scale, v * win.scale
	end
	local function close()
		open_in[inside] = nil
		inside.set_overlay(nil)
	end

	local function move(e)
		--: is(e, windows.PointerMoveEvent)
		--: returns(Optional(windows.WindowEvent))
		local x, y, at_x = e.x / win.scale, e.y / win.scale, from_x
		if at_x then
			local w, h = size()
			lens:move(max(0, min(w, x - at_x)), max(0, min(h, y - from_y)))
			return nil
		end
		local part = lens:part_at(x, y)
		if held == 0 and is_own(part) then
			cursor = part == "rim" and "grab" or part == "inside" and "default" or "pointer"
			if is_out then return nil end
			is_out = true
			return { discriminator = "pointer_leave" }
		end
		is_out, cursor = false, nil
		if is_seen_through(part) then e.x, e.y = content_at(e.x, e.y) end
		return e
	end
	local function button(e)
		--: is(e, windows.PointerButtonEvent)
		--: returns(Optional(windows.WindowEvent))
		local x, y = e.x / win.scale, e.y / win.scale
		if from_x then
			if e.button == 1 and not e.is_pressed then
				from_x, cursor = nil, "grab"
				lens:hold(false)
			end
			return nil
		end
		if e.is_pressed then
			local part = lens:part_at(x, y)
			if held == 0 and is_own(part) then
				if e.button ~= 1 then return nil end
				if part == "rim" then
					from_x, from_y, cursor = x - lens.x, y - lens.y, "grabbing"
					lens:hold(true)
				elseif part == "close" then close()
				elseif part == "larger" then lens:strengthen(1)
				elseif part == "smaller" then lens:strengthen(-1) end
				return nil
			end
			is_mapped = is_seen_through(part)
			held = held + 1
		elseif held == 0 then return nil end
		if is_mapped then e.x, e.y = content_at(e.x, e.y) end
		if not e.is_pressed then held = held - 1 end
		return e
	end
	local function scroll(e)
		--: is(e, windows.PointerScrollEvent)
		--: returns(Optional(windows.WindowEvent))
		local part = lens:part_at(e.x / win.scale, e.y / win.scale)
		if held == 0 and is_own(part) then
			if part ~= "inside" then lens:strengthen(-(e.steps_y or e.delta_y / win.scale / lenses.SCROLLED)) end
			return nil
		end
		if is_seen_through(part) then e.x, e.y = content_at(e.x, e.y) end
		return e
	end

	local overlay = { uses_pointer = true, on_unhandled_key = function() return false end, choose_cursor_shape = function(wanted) return cursor or wanted end, filter_event = function(e)
		--: is(e, windows.WindowEvent)
		if e.discriminator == "key" then
			if not lenses.is_closed_by(e, win) then return e end
			close()
			return nil
		elseif e.discriminator == "pointer_move" then
			if e.popup then return e end
			return move(e)
		elseif e.discriminator == "pointer_button" then
			if e.popup then return e end
			return button(e)
		elseif e.discriminator == "scroll" then
			if e.popup then return e end
			return scroll(e)
		elseif e.discriminator == "drag" then
			if not e.popup and e.drag_phase ~= "leave" and kind.clicks == "shown" and lens:part_at(e.x / win.scale, e.y / win.scale) == "inside" then e.x, e.y = content_at(e.x, e.y) end
			return e
		elseif e.discriminator == "pointer_leave" then
			if e.popup then return e end
			from_x, held, cursor = nil, 0, nil
			lens:hold(false)
			if is_out then return nil end
			return e
		elseif e.discriminator == "resize" then
			local w, h = size()
			lens:move(min(w, lens.x), min(h, lens.y))
			return e
		else return e end
	end, draw_over = function(list, changed)
		--: is(list, display.DisplayList); is(changed, List(regions.PixelBounds))
		local w, h = size()
		local s, all = win.scale, {} --: is(all, List(regions.PixelBounds))
		lens:say(inside.get_pixels_per_unit_at(lens.x * s, lens.y * s))
		for _, one in ipairs(changed) do
			all[#all + 1] = one
			local x0, y0, x1, y1 = lens:box_of((one[1] or 0) / s, (one[2] or 0) / s, (one[3] or 0) / s, (one[4] or 0) / s)
			if x0 then all[#all + 1] = device(x0, y0, x1, y1) end
		end
		local now, was = device(lens:box()), before
		if count ~= lens.count then
			all[#all + 1] = now
			if was then all[#all + 1] = was end
		end
		count, before = lens.count, now
		local out = display.new()
		lens:draw(out, list, w, h)
		return out, all
	end, is_redraw_needed = function() return count ~= lens.count end }
	--: is(overlay, shows.WindowOverlay)
	open_in[inside] = kind
	inside.set_overlay(overlay)
end

return function(kind, own)
	--: is(kind, lenses.LensType); is(own, Function({}, { lenses.LensOptions }))
	local tool = { id = kind.id, run = function(inside)
		if open_in[inside] ~= kind then return open(inside, kind, own()) end
		open_in[inside] = nil
		inside.set_overlay(nil)
	end }
	--: is(tool, Tool)
	return tool
end
