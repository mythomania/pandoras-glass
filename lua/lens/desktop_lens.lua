-- A lens across all windows of this program, on desktops that tell where those are (window.desktop_window_positions) and let a program pin something to the screen (window.window_role). Elsewhere it stays inside of one window (lens.window_lens).
--
--   over_windows({ windows, stands, person, now_ms, wake, log, own }, kind) -> Tool: run(inside) opens it over that window, or closes it if it's open. own(): as lens.window_lens has it
--
-- It lies above all windows, in a window of its own on each screen that it reaches: as small as the lens, or as large as the screen where the desktop would animate its moves. It shows the content of this program's windows, in the order in which they lie. Everywhere else it's clear and lets the pointer
-- through: over other programs and the background. Beside another program's window it also shows what that hides of ours. This program's popups stay as they are, and get the pointer themselves. The windows leave out what lies under it, since most of them aren't opaque, and it would be seen twice.
--
-- When the desktop doesn't answer, or not as expected, it goes on inside of one window, and stays with that until the program ends.
local display = require("draw.display_list")
local elements = require("ui.elements")
local in_window = require("lens.window_lens")
local keeping = require("ui.persistent_state")
local lenses = require("lens.lens")
local places = require("window.window_role")
local popups = require("window.popup")
local regions = require("draw.region")
local shows = require("ui.window")
local standings = require("window.desktop_window_positions")
local windows = require("window.window")

local abs, ceil, floor, max, min = math.abs, math.ceil, math.floor, math.max, math.min

--: local Screen = standings.DesktopScreen
--: local Stand = standings.DesktopWindow
--: local Standing = standings.DesktopSnapshot
--: Options = { windows = shows.Windows, get_desktop_window_service = Function({}, { Optional(standings.DesktopWindowService) }), person = elements.UserPreferences, now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Number }, {}), log = Function({ String }, {}), get_lens_options = Function({}, { lenses.LensOptions }) }
--: is_data_type(Options)
-- Its window on one screen. x, y: where the top left of that is. at_x, at_y: of the lens's box, as it was drawn last. dirty: what of the lens is to be drawn again. count: of the lens, as it was drawn last. taken: where it gets the pointer, as text
--: Pane = { screen = Screen, opened = Optional(shows.WindowContentHandle), inside = Optional(shows.WindowContext), x = Number, y = Number, at_x = Number, at_y = Number, dirty = List(standings.DesktopWindow), count = Number, taken = String, is_stale = Boolean }
-- What a window leaves out: a circle around x, y in it, as it's to be and as it was drawn last. is_in: whether that reaches into it. stand: nil: it isn't visible
--: Hole = { is_in = Boolean, x = Number, y = Number, drawn_x = Optional(Number), drawn_y = Number, stand = Optional(Stand), list = Optional(display.DisplayList) }
--: Popup = { box = Stand, list = display.DisplayList, x = Number, y = Number }
--: Target = { inside = shows.WindowContext, tag = String }

local RADIUS = 110
-- No desktop tells of every move, so it's asked again: so often while something moves, and otherwise (ms).
local MOVING_MS, RESTING_MS = 16, 100
-- So long it waits for an answer (ms). The pointer may be so far from where the desktop says it is (logical pixels), since it goes on moving meanwhile; and so often it may be farther in a row.
local ANSWER_MS, NEAR, MOST_WRONG = 1000, 60, 3
-- The pointer is let through in squares so large.
local CELL = 4
-- More than any screen.
local FAR = 1e5

local function contains(box, x, y)
	--: is(box, Stand); is(x, Number); is(y, Number)
	--: returns(Boolean)
	return x >= box.x and y >= box.y and x < box.x + box.width and y < box.y + box.height
end

-- What of a isn't in b.
local function without(a, b)
	--: is(a, Stand); is(b, Stand)
	--: returns(List(Stand))
	local x0, y0, x1, y1 = max(a.x, b.x), max(a.y, b.y), min(a.x + a.width, b.x + b.width), min(a.y + a.height, b.y + b.height)
	if x0 >= x1 or y0 >= y1 then return { a } end
	local left = {} --: is(left, List(Stand))
	local function add(x, y, w, h)
		--: is(x, Number); is(y, Number); is(w, Number); is(h, Number)
		--: returns()
		if w > 0 and h > 0 then left[#left + 1] = { tag = nil, x = x, y = y, width = w, height = h } end
	end
	add(a.x, a.y, a.width, y0 - a.y)
	add(a.x, y1, a.width, a.y + a.height - y1)
	add(a.x, y0, x0 - a.x, y1 - y0)
	add(x1, y0, a.x + a.width - x1, y1 - y0)
	return left
end

local function without_hole(list, box)
	--: is(list, display.DisplayList); is(box, Stand)
	--: returns(display.DisplayList)
	local new = display.new()
	new:group(list, { clip_shape = { x = -FAR, y = -FAR, width = 2 * FAR, height = 2 * FAR, hole = { x = box.x, y = box.y, width = box.width, height = box.height } } })
	return new
end

local function is_same(a, b)
	--: is(a, Standing); is(b, Standing)
	--: returns(Boolean)
	if #a.windows ~= #b.windows or #a.screens ~= #b.screens then return false end
	for i, one in ipairs(a.windows) do
		local other = b.windows[i]
		if not other or one.tag ~= other.tag or one.x ~= other.x or one.y ~= other.y or one.width ~= other.width or one.height ~= other.height then return false end
	end
	for i, one in ipairs(a.screens) do
		local other = b.screens[i]
		if not other or one.name ~= other.name or one.x ~= other.x or one.y ~= other.y or one.width ~= other.width or one.height ~= other.height then return false end
	end
	return true
end

local function empty()
	--: returns(elements.Element)
	return { discriminator = "drawing", width = 0, height = 0, draw = function() end, draw_arguments = {} }
end

-- closed(): it's gone. failed(why, inside): it can't go on, and is gone; inside: the window that it was over, if there is one. -> close
local function open(o, kind, desktop, first, x, y, closed, failed)
	--: is(o, Options); is(kind, lenses.LensType); is(desktop, standings.DesktopWindowService); is(first, Standing); is(x, Number); is(y, Number); is(closed, Function({}, {})); is(failed, Function({ String, Optional(shows.WindowContext) }, {}))
	--: returns(Function({}, {}))
	local lens, standing = lenses.new(kind, x, y, RADIUS, o.get_lens_options()), first --: is(standing, Standing)
	local panes, holes = {}, {} --: is(panes, Map(String, Pane)); is(holes, Map(shows.WindowContext, Hole))
	-- mine: the windows of this program by tag. clear: where the lens shows what is really there. above: the popups that lie under the lens. Both let the pointer through. shown: the content, made again when it's nil.
	local mine, clear, clear_text, above, shown = {}, {}, "", {}, nil --: is(mine, Map(String, shows.WindowContext)); is(clear, List(Stand)); is(above, List(Popup)); is(shown, Optional(display.DisplayList))
	-- asked_at: when the desktop was asked what it hasn't answered. wrong: how often in a row the pointer wasn't where it should be
	local look_at, asked_at, is_over, wrong = 0, nil, false, 0 --: is(look_at, Number); is(asked_at, Optional(Number)); is(wrong, Number)
	-- The pointer. from_x, from_y: where the lens is held, from its center, while it's dragged. target: the window that has the pointer through the lens. held: how many buttons are down on that.
	-- press: which gaps count while a button is held, where that is so. at_x, at_y: where it is. cursor: the lens's own, nil: the target's
	local from_x, from_y, target, held, press, origin, at_x, at_y, cursor = nil, 0, nil, 0, nil, nil, 0, 0, "default"
	--: is(from_x, Optional(Number)); is(from_y, Number); is(target, Optional(Target)); is(held, Number); is(press, Optional(windows.PinnedWindowOrigin)); is(origin, Optional(windows.PinnedWindowOrigin)); is(cursor, Optional(windows.MouseCursorShape))

	local function stale(dirty)
		--: is(dirty, Optional(Stand))
		--: returns()
		for _, pane in pairs(panes) do
			pane.is_stale = true
			if dirty then pane.dirty[#pane.dirty + 1] = dirty else pane.count = -1 end
		end
	end

	-- What the lens shows ------------------------------------------------------------------

	local function is_pane(inside)
		--: is(inside, shows.WindowContext)
		--: returns(Boolean)
		for _, pane in pairs(panes) do if pane.inside == inside then return true end end
		return false
	end
	local function look_at_mine()
		--: returns(Number)
		mine = {}
		local count = 0
		for _, inside in ipairs(o.windows:list_window_contexts()) do
			local tag = inside.window.tag
			if not is_pane(inside) then count = count + 1 end
			if tag then mine[tag] = inside end
		end
		return count
	end
	local function mine_of(stand)
		--: is(stand, Stand)
		--: returns(Optional(shows.WindowContext))
		return stand.tag and mine[stand.tag] or nil
	end

	local function look_at_clear()
		local new, text = {}, "" --: is(new, List(Stand))
		local function is_reached(box)
			--: is(box, Stand)
			--: returns(Boolean)
			return box.x < lens.x + lens.r and box.y < lens.y + lens.r and box.x + box.width > lens.x - lens.r and box.y + box.height > lens.y - lens.r
		end
		local over, is_same_over = {}, true --: is(over, List(Popup))
		for i, stand in ipairs(standing.windows) do
			local inside = mine_of(stand)
			local boxes = {} --: is(boxes, List(Stand))
			if inside then
				for _, one in ipairs(desktop.has_popups_above_pinned_windows and {} or inside.window:list_visible_popups()) do
					local box = { tag = nil, x = stand.x + one.box.x, y = stand.y + one.box.y, width = one.box.width, height = one.box.height } --: is(box, Stand)
					if is_reached(box) then
						local before = above[#over + 1]
						is_same_over = is_same_over and before ~= nil and before.list == one.display_list and before.box.x == box.x and before.box.y == box.y
						over[#over + 1] = { box = box, list = one.display_list, x = stand.x + one.x, y = stand.y + one.y }
					end
				end
			else
				boxes = { stand }
				for k = i + 1, #standing.windows do
					local above = standing.windows[k]
					if above and mine_of(above) then
						local left = {} --: is(left, List(Stand))
						for _, box in ipairs(boxes) do for _, part in ipairs(without(box, above)) do left[#left + 1] = part end end
						boxes = left
					end
				end
			end
			for _, box in ipairs(boxes) do
				if is_reached(box) then
					new[#new + 1] = box
					text = text .. ("%d %d %d %d;"):format(box.x, box.y, box.width, box.height)
				end
			end
		end
		clear = new
		is_same_over = is_same_over and #over == #above
		above = over
		if text ~= clear_text or not is_same_over then
			clear_text = text
			stale(nil)
		end
	end
	local function is_clear(x, y)
		--: is(x, Number); is(y, Number)
		--: returns(Boolean)
		for _, box in ipairs(clear) do if contains(box, x, y) then return true end end
		for _, popup in ipairs(above) do if contains(popup.box, x, y) then return true end end
		return false
	end

	-- The front one of this program's windows at a point of the content, or nil.
	local function window_at(x, y)
		--: is(x, Number); is(y, Number)
		--: returns(Optional(shows.WindowContext), Optional(Stand))
		for i = #standing.windows, 1, -1 do
			local stand = standing.windows[i]
			local inside = stand and contains(stand, x, y) and mine_of(stand) or nil
			if inside then return inside, stand end
		end
		return nil, nil
	end

	-- All windows of this program, in the space that the screens share.
	local function content()
		--: returns(display.DisplayList)
		local old = shown
		if old then return old end
		local all = display.new()
		for _, stand in ipairs(standing.windows) do
			local inside = mine_of(stand)
			local list = inside and inside.get_display_list()
			if list then all:group(list, { translation_x = stand.x, translation_y = stand.y, clip_rect = { x = 0, y = 0, width = stand.width, height = stand.height } }) end
		end
		shown = all
		return all
	end

	local function close()
		if is_over then return end
		is_over = true
		for inside in pairs(holes) do inside.set_overlay(nil) end
		holes = {}
		for _, pane in pairs(panes) do if pane.opened then pane.opened.close() end end
		closed()
	end
	local function fail(why)
		--: is(why, String)
		--: returns()
		if is_over then return end
		local inside = window_at(lens.x, lens.y)
		if not inside then for _, one in pairs(mine) do inside = one end end
		close()
		failed(why, inside)
	end

	-- What the windows leave out ------------------------------------------------------------

	local function hole_in(inside, hole)
		--: is(inside, shows.WindowContext); is(hole, Hole)
		--: returns(shows.WindowOverlay)
		local r = lens:covers()
		local function around(x, y)
			--: is(x, Number); is(y, Number)
			--: returns(regions.PixelBounds)
			local s, win = inside.window.scale, inside.window
			return { max(0, floor((x - r) * s) - 1), max(0, floor((y - r) * s) - 1), min(win.device_width, ceil((x + r) * s) + 1), min(win.device_height, ceil((y + r) * s) + 1) }
		end
		local overlay = { uses_pointer = false, on_unhandled_key = function(e)
			--: is(e, windows.KeyPressEvent)
			if e.key_name ~= "escape" then return false end
			close()
			return true
		end, choose_cursor_shape = function(wanted) return wanted end, filter_event = function(e)
			--: is(e, windows.WindowEvent)
			-- In a window that it isn't over, only when nothing there has a use for the key.
			if not hole.is_in or e.discriminator ~= "key" or not lenses.is_closed_by(e, inside.window) then return e end
			close()
			return nil
		end, is_redraw_needed = function() return hole.x ~= hole.drawn_x or hole.y ~= hole.drawn_y end,
			draw_over = function(list, changed)
				--: is(list, display.DisplayList); is(changed, List(regions.PixelBounds))
				local s, all, was_x = inside.window.scale, {}, hole.drawn_x --: is(all, List(regions.PixelBounds))
				for _, one in ipairs(changed) do all[#all + 1] = one end
				if list ~= hole.list then
					hole.list, shown = list, nil
					local stand = hole.stand
					for _, one in ipairs(stand and changed or {}) do
						if not stand then break end
						stale({ tag = nil, x = stand.x + (one[1] or 0) / s, y = stand.y + (one[2] or 0) / s, width = ((one[3] or 0) - (one[1] or 0)) / s, height = ((one[4] or 0) - (one[2] or 0)) / s })
					end
				end
				if was_x ~= hole.x or hole.drawn_y ~= hole.y then
					if was_x then all[#all + 1] = around(was_x, hole.drawn_y) end
					all[#all + 1] = around(hole.x, hole.y)
				end
				hole.drawn_x, hole.drawn_y = hole.x, hole.y
				local seen = {} --: is(seen, List(regions.PixelBounds))
				for _, one in ipairs(all) do if (one[1] or 0) < (one[3] or 0) and (one[2] or 0) < (one[4] or 0) then seen[#seen + 1] = one end end
				if not hole.is_in then return list, seen end
				local out = display.new()
				out:group(list, { clip_shape = { x = 0, y = 0, width = inside.window.device_width / s, height = inside.window.device_height / s, hole = { x = hole.x - r, y = hole.y - r, width = 2 * r, height = 2 * r, corner_radius = r } } })
				return out, seen
			end }
		--: is(overlay, shows.WindowOverlay)
		return overlay
	end

	-- Every window of this program has one, also where the lens isn't, so that Escape closes it in all of them.
	local function look_at_holes()
		local by_tag, there, r = {}, {}, lens:covers() --: is(by_tag, Map(String, Stand)); is(there, Set(shows.WindowContext))
		for _, stand in ipairs(standing.windows) do if stand.tag then by_tag[stand.tag] = stand end end
		for tag, inside in pairs(mine) do
			there[inside] = true
			local stand = by_tag[tag]
			-- Beside the window, all places are the same.
			local x, y, is_in = -FAR, -FAR, false
			if stand and stand.x < lens.x + r and stand.y < lens.y + r and stand.x + stand.width > lens.x - r and stand.y + stand.height > lens.y - r then x, y, is_in = lens.x - stand.x, lens.y - stand.y, true end
			local hole = holes[inside]
			if hole then hole.x, hole.y, hole.is_in, hole.stand = x, y, is_in, stand
			else
				local new = { x = x, y = y, is_in = is_in, drawn_x = nil, drawn_y = 0, stand = stand, list = nil } --: is(new, Hole)
				holes[inside] = new
				inside.set_overlay(hole_in(inside, new))
			end
		end
		-- It has been closed.
		for inside in pairs(holes) do if not there[inside] then holes[inside] = nil end end
	end

	-- Its windows -------------------------------------------------------------------------------

	-- In logical pixels, whole ones, since the gaps of what is pinned are.
	local function corner()
		--: returns(Number, Number)
		local x0, y0 = lens:box()
		return floor(x0), floor(y0)
	end
	local function side_of()
		--: returns(Number)
		local x0, _, x1 = lens:box()
		return ceil(x1 - x0) + 1
	end
	local side = side_of()

	local function moved()
		look_at_clear()
		look_at_holes()
		for _, pane in pairs(panes) do pane.is_stale = true end
	end

	-- Where its window begins: at the lens's box, or if moving it would be animated, at the corner of the screen, which it then covers.
	local function begins(screen)
		--: is(screen, Screen)
		--: returns(Number, Number)
		if desktop.animates_gap_changes then return screen.x, screen.y end
		return corner()
	end

	-- What of its window gets the pointer.
	local function taken(pane)
		--: is(pane, Pane)
		--: returns(List(display.LogicalRect), String)
		local rects, text = {}, {} --: is(rects, List(display.LogicalRect)); is(text, List(String))
		local box_x, box_y = corner()
		local left, top = box_x - pane.x, box_y - pane.y
		for y = 0, side - 1, CELL do
			local start = nil --: is(start, Optional(Number))
			for x = 0, side + CELL - 1, CELL do
				local gx, gy = box_x + x + CELL / 2, box_y + y + CELL / 2
				local part, is_in = x < side and lens:part_at(gx, gy) or nil, false
				if part == "inside" then
					if kind.clicks ~= "through" and not is_clear(gx, gy) then
						local u, v = lens:content_at(gx, gy)
						-- Where a window of this program is left out, a click mustn't hit that.
						is_in = window_at(u, v) ~= nil or window_at(gx, gy) ~= nil
					end
				else is_in = part ~= nil end
				if is_in and not start then start = x
				elseif start and not is_in then
					rects[#rects + 1] = { x = left + start, y = top + y, width = x - start, height = CELL }
					text[#text + 1] = ("%d %d %d"):format(left + start, top + y, left + x)
					start = nil
				end
			end
		end
		return rects, table.concat(text, ";")
	end

	local function draw(pane, win)
		--: is(pane, Pane); is(win, windows.Window)
		--: returns(display.DisplayList, List(regions.PixelBounds))
		local screen, changed = pane.screen, {} --: is(changed, List(regions.PixelBounds))
		-- What is at the center says how large it is.
		local under, stand = window_at(lens.x, lens.y)
		lens:say(under and stand and under.get_pixels_per_unit_at((lens.x - stand.x) * under.window.scale, (lens.y - stand.y) * under.window.scale))
		local x, y = begins(screen)
		local at_x, at_y = corner()
		if x ~= pane.x or y ~= pane.y then changed = { { 0, 0, win.device_width, win.device_height } }
		elseif pane.count ~= lens.count or at_x ~= pane.at_x or at_y ~= pane.at_y then
			local s = win.scale
			local function add(from_x, from_y)
				--: is(from_x, Number); is(from_y, Number)
				--: returns()
				local one = { max(0, floor((from_x - x) * s)), max(0, floor((from_y - y) * s)), min(win.device_width, ceil((from_x - x + side) * s)), min(win.device_height, ceil((from_y - y + side) * s)) } --: is(one, regions.PixelBounds)
				if (one[1] or 0) < (one[3] or 0) and (one[2] or 0) < (one[4] or 0) then changed[#changed + 1] = one end
			end
			add(pane.at_x, pane.at_y)
			if at_x ~= pane.at_x or at_y ~= pane.at_y then add(at_x, at_y) end
		else
			for _, box in ipairs(pane.dirty) do
				local x0, y0, x1, y1 = lens:box_of(box.x, box.y, box.x + box.width, box.y + box.height)
				local s = win.scale
				if x0 then changed[#changed + 1] = { max(0, floor((x0 - x) * s) - 1), max(0, floor((y0 - y) * s) - 1), min(win.device_width, ceil((x1 - x) * s) + 1), min(win.device_height, ceil((y1 - y) * s) + 1) } end
			end
		end
		pane.count, pane.x, pane.y, pane.at_x, pane.at_y, pane.dirty, pane.is_stale = lens.count, x, y, at_x, at_y, {}, false
		win:set_pinned_gaps(x - screen.x, y - screen.y)
		local rects, text = taken(pane)
		if text ~= pane.taken then
			pane.taken = text
			win:set_input_region(rects)
		end
		local all = display.new()
		lens:draw_through(all, content())
		for _, box in ipairs(clear) do all = without_hole(all, box) end
		if #above > 0 then
			local popups_in = display.new()
			for _, popup in ipairs(above) do popups_in:group(popup.list, { translation_x = popup.x, translation_y = popup.y }) end
			lens:cut_to(all, popups_in)
		end
		lens:draw_frame(all)
		local out = display.new()
		-- Some desktops show it beyond its screen, where the window on the next one is as well.
		out:group(all, { translation_x = -x, translation_y = -y, clip_rect = { x = screen.x, y = screen.y, width = screen.width, height = screen.height } })
		return out, changed
	end

	-- The pointer ----------------------------------------------------------------------------------

	local function let_go()
		local old = target
		target, held = nil, 0
		if old then old.inside.dispatch_event({ discriminator = "pointer_leave" }) end
	end
	local function aim(inside, tag)
		--: is(inside, Optional(shows.WindowContext)); is(tag, Optional(String))
		--: returns()
		local old = target
		if old and old.inside == inside then return end
		let_go()
		if inside and tag then target = { inside = inside, tag = tag } end
	end
	-- Where that is in the target, in its device pixels. Also beside it, while a button is held.
	local function place_in(to)
		--: is(to, Target)
		--: returns(Number, Number)
		local u, v = lens:content_at(at_x, at_y)
		for _, stand in ipairs(standing.windows) do
			if stand.tag == to.tag then return (u - stand.x) * to.inside.window.scale, (v - stand.y) * to.inside.window.scale end
		end
		return 0, 0
	end

	-- Where the pointer is, by the place of it in one of the windows of the lens.
	local function point(pane, win, x, y)
		--: is(pane, Pane); is(win, windows.Window); is(x, Number); is(y, Number)
		--: returns()
		local from = press or origin
		at_x, at_y = pane.screen.x + (from and from.left or 0) + x / win.scale, pane.screen.y + (from and from.top or 0) + y / win.scale
	end
	-- What it's over, and who is told.
	local function look_under()
		if held > 0 then return end
		local part = lens:part_at(at_x, at_y)
		if part == "inside" and kind.clicks == "shown" and not is_clear(at_x, at_y) then
			local inside, stand = window_at(lens:content_at(at_x, at_y))
			aim(inside, stand and stand.tag)
			cursor = not inside and "default" or nil
		else
			aim(nil, nil)
			cursor = part == "rim" and "grab" or part and part ~= "inside" and "pointer" or "default"
		end
	end
	local function drag_to(x, y)
		--: is(x, Number); is(y, Number)
		--: returns()
		-- Its center stays on a screen.
		local best_x, best_y, best = lens.x, lens.y, FAR
		for _, s in ipairs(standing.screens) do
			local nx, ny = max(s.x, min(s.x + s.width - 1, x)), max(s.y, min(s.y + s.height - 1, y))
			local far = abs(nx - x) + abs(ny - y)
			if far < best then best_x, best_y, best = nx, ny, far end
		end
		lens:move(best_x, best_y)
		moved()
	end
	local function button(e)
		--: is(e, windows.PointerButtonEvent)
		--: returns()
		local part, to = lens:part_at(at_x, at_y), target
		if from_x then
			if e.button == 1 and not e.is_pressed then
				from_x, press, cursor = nil, nil, "grab"
				lens:hold(false)
				moved()
			end
			return
		end
		if e.is_pressed and held == 0 and not to then
			if e.button ~= 1 or not part then return end
			if part == "rim" then
				from_x, from_y, cursor = at_x - lens.x, at_y - lens.y, "grabbing"
				lens:hold(true)
				if desktop.has_press_relative_pointer_positions then press = origin end
			elseif part == "close" then close()
			elseif part == "larger" or part == "smaller" then
				lens:strengthen(part == "larger" and 1 or -1)
				moved()
			end
			return
		end
		if not to then return end
		if e.is_pressed then
			if held == 0 then
				if desktop.has_press_relative_pointer_positions then press = origin end
				desktop.focus_window(to.tag, at_x, at_y)
			end
			held = held + 1
		elseif held == 0 then return end
		local x, y = place_in(to)
		to.inside.dispatch_event({ discriminator = "pointer_button", button = e.button, is_pressed = e.is_pressed, x = x, y = y, time_ms = e.time_ms, is_shift_pressed = e.is_shift_pressed, is_ctrl_pressed = e.is_ctrl_pressed, is_alt_pressed = e.is_alt_pressed, is_super_pressed = e.is_super_pressed, popup = nil })
		if not e.is_pressed then
			held = held - 1
			if held == 0 then
				press = nil
				look_under()
			end
		end
	end
	local function event(pane, win, e)
		--: is(pane, Pane); is(win, windows.Window); is(e, windows.WindowEvent)
		--: returns(Optional(windows.WindowEvent))
		-- Its window gets what had already come before it closes.
		if is_over then return e end
		if e.discriminator == "pointer_move" then
			origin = e.origin or origin
			point(pane, win, e.x, e.y)
			local held_at = from_x
			if held_at then
				drag_to(at_x - held_at, at_y - from_y)
				return nil
			end
			look_under()
			local to = target
			if to then
				local x, y = place_in(to)
				to.inside.dispatch_event({ discriminator = "pointer_move", x = x, y = y, time_ms = e.time_ms, popup = nil, origin = nil })
			end
			return nil
		elseif e.discriminator == "pointer_button" then
			point(pane, win, e.x, e.y)
			button(e)
			return nil
		elseif e.discriminator == "scroll" then
			point(pane, win, e.x, e.y)
			local to = target
			if to then
				local x, y = place_in(to)
				-- By how the pointer's device counts, which is in the pixels of this window.
				local by = to.inside.window.scale / win.scale
				to.inside.dispatch_event({ discriminator = "scroll", x = x, y = y, delta_x = e.delta_x * by, delta_y = e.delta_y * by, steps_x = e.steps_x, steps_y = e.steps_y, source = e.source, has_ended_x = e.has_ended_x, has_ended_y = e.has_ended_y, time_ms = e.time_ms, popup = nil })
			elseif lens:part_at(at_x, at_y) ~= "inside" then
				lens:strengthen(-(e.steps_y or e.delta_y / win.scale / lenses.SCROLLED))
				moved()
			end
			return nil
		elseif e.discriminator == "pointer_leave" then
			from_x, press, cursor = nil, nil, "default"
			lens:hold(false)
			moved()
			let_go()
			return nil
		elseif e.discriminator == "drag" then
			if e.drag_phase == "leave" then
				let_go()
				return nil
			end
			point(pane, win, e.x, e.y)
			look_under()
			local to = target
			if to then
				local x, y = place_in(to)
				to.inside.dispatch_event({ discriminator = "drag", drag_phase = e.drag_phase, data_offer = e.data_offer, x = x, y = y, popup = nil })
			elseif e.drag_phase == "drop" then e.data_offer.finish_reading()
			else e.data_offer.set_accepted_type(nil) end
			return nil
		elseif e.discriminator == "close" then
			close()
			return e
		else
			-- All that is drawn anew after a resize anyway.
			return e
		end
	end

	-- All the time ------------------------------------------------------------------------------------

	local on_show = nil --: is(on_show, Optional(Function({}, {})))

	local function open_on(screen)
		--: is(screen, Screen)
		--: returns()
		local gx, gy = begins(screen)
		local at_x, at_y = corner()
		local w, h = side, side
		if desktop.animates_gap_changes then w, h = screen.width, screen.height end
		local new = { screen = screen, opened = nil, inside = nil, x = gx, y = gy, at_x = at_x, at_y = at_y, dirty = {}, count = -1, taken = "", is_stale = true } --: is(new, Pane)
		local name = screen.name
		panes[name] = new
		local pane = panes[name]
		local where = { discriminator = "pinned", level = "above all", edges = { top = true, right = false, bottom = false, left = true }, gaps = { top = gy - screen.y, right = 0, bottom = 0, left = gx - screen.x },
			width = w, height = h, reserved_space_mode = { discriminator = "ignores" }, screen = screen.name, keyboard_focus_mode = "never" }
		--: is(where, places.PinnedWindow)
		local opened, why = o.windows:open_window({ title = kind.label, user_preferences = o.person, ui_state = keeping.new(nil), is_undecorated = true, compute_size = function() return w, h end, min_width = 1, min_height = 1, wrap_in_frame = function(root) return root end,
			on_focus_lost = function() end, log = o.log, create_root_element = empty, on_closed = function()
				panes[screen.name] = nil
				if not next(panes) then close() end
			end, create_extension = function(inside)
				--: is(inside, shows.WindowContext)
				local win = inside.window
				pane.inside = inside
				local overlay = { uses_pointer = true, choose_cursor_shape = function(wanted)
					local to = target
					return cursor or to and to.inside.get_cursor_shape() or wanted
				end, on_unhandled_key = function() return false end, filter_event = function(e) return event(pane, win, e) end, draw_over = function() return draw(pane, win) end, is_redraw_needed = function() return pane.is_stale end }
				--: is(overlay, shows.WindowOverlay)
				inside.set_overlay(overlay)
				return { handle_event = function() return false end, on_unhandled_event = function() end, draw_if_changed = function() if on_show then on_show() end end, is_drawn = function() return true end, get_ms_until_next_event = function() return max(0, look_at - o.now_ms()) end,
					close = function() end, get_focused_text_field = function() return nil, 0, 0, nil end }
			end }, where)
		pane.opened = opened
		if not opened then fail(why or "the lens has no window") end
	end

	-- While it's dragged, whether the pointer is where the lens thinks it is.
	local function look_at_pointer()
		local ask = desktop.read_pointer_position
		if not ask or not from_x then return end
		local before_x, before_y = at_x, at_y
		ask(function(x, y)
			if is_over or not from_x then return end
			local function is_near(u, v)
				--: is(u, Number); is(v, Number)
				--: returns(Boolean)
				return x ~= nil and abs(x - u) <= NEAR and abs(y - v) <= NEAR
			end
			wrong = (is_near(before_x, before_y) or is_near(at_x, at_y)) and 0 or wrong + 1
			if wrong >= MOST_WRONG then fail("the pointer isn't where the lens expects it") end
		end)
	end
	local function look()
		asked_at = o.now_ms()
		look_at = asked_at + ANSWER_MS
		look_at_pointer()
		desktop.read_desktop_snapshot(function(now)
			asked_at = nil
			look_at = o.now_ms() + RESTING_MS
			if is_over then return end
			if not now then return fail("the desktop doesn't say where its windows are") end
			if is_same(now, standing) then return end
			look_at = o.now_ms() + MOVING_MS
			standing, shown = now, nil
			look_at_mine()
			moved()
			stale(nil)
		end)
	end

	local function step()
		if is_over then return end
		if look_at_mine() == 0 then return close() end
		look_at_clear()
		look_at_holes()
		-- Its content changed the pointer.
		local to = target
		if to and not cursor then for _, pane in pairs(panes) do if pane.inside then pane.inside.set_cursor_shape(to.inside.get_cursor_shape()) end end end
		local asked = asked_at
		if asked and o.now_ms() - asked >= ANSWER_MS then return fail("the desktop doesn't answer") end
		if not asked and o.now_ms() >= look_at then
			look()
			if is_over then return end
		end
		local x0, y0, x1, y1 = lens:box()
		for _, screen in ipairs(standing.screens) do
			local is_on, pane = x0 < screen.x + screen.width and x1 > screen.x and y0 < screen.y + screen.height and y1 > screen.y, panes[screen.name]
			if is_on and not pane then
				open_on(screen)
				if is_over then return end
			-- The one with the pointer has to stay as long as a button is held.
			elseif pane and not is_on and not from_x and held == 0 and pane.opened then pane.opened.close() end
		end
	end
	on_show = step
	look_at_mine()
	step()
	return close
end

local PINNED = { discriminator = "pinned", level = "above all", edges = { top = true, right = false, bottom = false, left = true }, reserved_space_mode = { discriminator = "ignores" }, keyboard_focus_mode = "never" } --: is(PINNED, places.PinnedWindow)

return function(o, kind)
	--: is(o, Options); is(kind, lenses.LensType)
	local inner = in_window(kind, o.get_lens_options)
	local close = nil --: is(close, Optional(Function({}, {})))
	-- is_inside: it has failed once, and stays inside of windows.
	local is_asked, is_inside = false, false
	local function go_inside(why, inside)
		--: is(why, String); is(inside, Optional(shows.WindowContext))
		--: returns()
		o.log("the lens stays inside of one window: " .. why)
		is_inside = true
		if inside then inner.run(inside) end
	end
	local tool = { id = kind.id, run = function(inside)
		local old = close
		if old then return old() end
		local desktop, tag = o.get_desktop_window_service(), inside.window.tag
		if is_asked then return end
		if is_inside or not desktop or not tag or o.windows:find_window_role_error(PINNED) then return inner.run(inside) end
		is_asked = true
		o.schedule(function()
			if not is_asked then return end
			is_asked = false
			go_inside("the desktop doesn't answer", inside)
		end, o.now_ms() + ANSWER_MS)
		desktop.read_desktop_snapshot(function(standing)
			if not is_asked then return end
			is_asked = false
			for _, stand in ipairs(standing and standing.windows or {}) do
				if standing and stand.tag == tag then
					local is_over = false
					local new = open(o, kind, desktop, standing, stand.x + stand.width / 2, stand.y + stand.height / 2, function() close, is_over = nil, true end, go_inside)
					if not is_over then close = new end
					return
				end
			end
			go_inside("the desktop doesn't say where this window is", inside)
		end)
	end }
	--: is(tool, in_window.Tool)
	return tool
end
