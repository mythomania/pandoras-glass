-- Picks a color from the screen. Over this program's own windows, that's the color and the alpha of what they show, before anything is mixed with what's behind. Where that is fully transparent, what's
-- below counts: another own window in the same way, and else the screen, where only the mixed color can be read.
--
--   eyedropper.new(options) -> pick(got). got(color, inside): 0xAARRGGBB, not premultiplied; nil: canceled. inside: the window that has the keyboard and still exists during this call, for the clipboard, or nil. A second call cancels the first one. options:
--     stands(): window.stands' Stands, or nil. take_screens(told): the pictures of the screens by name, as of wayland.screen_pictures; nil: not supported
--     pick_elsewhere(told): lets the desktop pick a mixed color with its own means: told(color), or told(nil, why); nil: not supported
--     picture_of: as in everything.desktop_presentation. style(size): for text (text.layout). colors(): ui.marking's. write(color): as text
--
-- Where the desktop says where windows are and lets a program cover the screen, it covers all screens with their picture until a color is picked. Elsewhere it only works within the program's windows, and a click on
-- something fully transparent there starts pick_elsewhere.
local display = require("draw.list")
local elements = require("ui.elements")
local keeping = require("ui.kept")
local layouts = require("text.layout")
local markings = require("ui.marking")
local places = require("window.places")
local raster = require("draw.raster")
local regions = require("draw.region")
local shows = require("ui.window")
local standings = require("window.stands")
local windows = require("window.window")

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

local M = {}

--: local Stand = standings.Stand
--: local Standing = standings.Standing
--: Pictures = Map(String, raster.Image)
--: extends(layouts.Layout, display.Layout)
--: Got = Function({ Optional(Number), Optional(shows.Inside) }, {})
--: Told = Function({ Optional(Number), Optional(String) }, {})
--: Options = { windows = shows.Windows, person = elements.Person, stands = Function({}, { Optional(standings.Stands) }), take_screens = Optional(Function({ Function({ Optional(Pictures), Optional(String) }, {}) }, {})),
--:   pick_elsewhere = Optional(Function({ Told }, {})), picture_of = Function({ display.DisplayList, Number, Number, Number }, { raster.Surface }), style = Function({ Number }, { layouts.Wanted }),
--:   colors = Function({}, { markings.Colors }), write = Function({ Number }, { String }), now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), log = Function({ String }, {}), say = Function({ String }, {}) }
-- What a window of the program showed when the picking began, by its tag.
--: Snapshot = { list = display.DisplayList, scale = Number }
-- color: not premultiplied. is_mixed: it includes what's behind. nil: nothing can be read there
--: Read = { color = Number, is_mixed = Boolean }
-- The magnified view. x, y: the point, in logical pixels of the surface that it's drawn on. pixel(i, j): the premultiplied color so many device pixels from the point.
--: View = { x = Number, y = Number, w = Number, h = Number, read = Optional(Read), pixel = Function({ Number, Number }, { Number }), hint = String }

-- The magnified view has 2 * REACH + 1 pixels on each side, each CELL logical pixels large. GAP: between it and the pointer. SQUARE: of the checkerboard behind transparent colors
local REACH, CELL, GAP, PAD, SWATCH, SQUARE = 7, 12, 18, 8, 28, 5
local SIDE = (2 * REACH + 1) * CELL
local LETTERS, SMALL = 15, 12
local BOTH = 2 * PAD + SIDE
local HIGH = SIDE + SWATCH + 3 * PAD
local LIGHT, DARK = 0xffffffff, 0xffc8c8c8
-- What the program has just closed, such as a menu, fades out for this long on some desktops, and would be in the picture.
local FADED_MS = 200
local ANSWER_MS = 2000

local function plain(color)
	--: is(color, Number)
	local a = floor(color / 2 ^ 24) % 256
	if a == 0 then return 0 end
	local out = a
	for at = 16, 0, -8 do out = out * 256 + min(255, floor(floor(color / 2 ^ at) % 256 * 255 / a + 0.5)) end
	return out
end
--: is_function(plain, { Number }, { Number })
local function alpha(color) return floor(color / 2 ^ 24) % 256 end
--: is_function(alpha, { Number }, { Number })
M.plain = plain

local function checkers(list, x, y, w, h)
	--: is(list, display.DisplayList); is(x, Number); is(y, Number); is(w, Number); is(h, Number)
	list:fill(x, y, w, h, LIGHT)
	for j = 0, ceil(h / SQUARE) - 1 do for i = j % 2, ceil(w / SQUARE) - 1, 2 do list:fill(x + i * SQUARE, y + j * SQUARE, min(SQUARE, w - i * SQUARE), min(SQUARE, h - j * SQUARE), DARK) end end
end
--: is_function(checkers, { display.DisplayList, Number, Number, Number, Number }, {})

-- Where the view goes: below and to the right of the point, or on the other side if there's no space.
local function box_of(view)
	--: is(view, View)
	local x, y = view.x + GAP, view.y + GAP
	if x + BOTH > view.w then x = view.x - GAP - BOTH end
	if y + HIGH > view.h then y = view.y - GAP - HIGH end
	return max(0, min(x, view.w - BOTH)), max(0, min(y, view.h - HIGH))
end
--: is_function(box_of, { View }, { Number, Number })

local function draw_view(o, list, view)
	--: is(o, Options); is(list, display.DisplayList); is(view, View)
	local colors, read, left, top = o.colors(), view.read, box_of(view)
	list:round_rect(left, top, BOTH, HIGH, colors.round, colors.fill, 1, colors.line)
	local x, y = left + PAD, top + PAD
	checkers(list, x, y, SIDE, SIDE)
	for j = -REACH, REACH do for i = -REACH, REACH do
		local color = plain(view.pixel(i, j))
		if alpha(color) > 0 then list:fill(x + (i + REACH) * CELL, y + (j + REACH) * CELL, CELL, CELL, color) end
	end end
	-- The one that is picked, recognizable on any color.
	local at_x, at_y = x + REACH * CELL, y + REACH * CELL
	list:round_rect(at_x - 2, at_y - 2, CELL + 4, CELL + 4, 0, nil, 1, 0xff000000)
	list:round_rect(at_x - 1, at_y - 1, CELL + 2, CELL + 2, 0, nil, 1, 0xffffffff)
	y = y + SIDE + PAD
	local text, note = view.hint, nil --: is(note, Optional(String))
	if read then
		checkers(list, x, y, SWATCH, SWATCH)
		list:fill(x, y, SWATCH, SWATCH, read.color)
		list:round_rect(x, y, SWATCH, SWATCH, 0, nil, 1, colors.line)
		x = x + SWATCH + PAD
		text, note = o.write(read.color), read.is_mixed and "Mixed color" or nil
	end
	local size = (read and #text <= 12) and LETTERS or SMALL
	local laid, room = layouts.new(text, o.style(size)), left + PAD + SIDE - x
	if laid.width > room then laid = layouts.new(text, o.style(size * room / laid.width)) end
	list:text(laid, x, y + (note and -2 or 4), colors.ink, nil, colors.halo)
	if note then list:text(layouts.new(note, o.style(SMALL)), x, y + SWATCH / 2, colors.pale, nil, colors.halo) end
end
--: is_function(draw_view, { Options, display.DisplayList, View }, {})

-- The premultiplied colors around a place of a list: x, y: in logical pixels.
local function around(o, own, x, y)
	--: is(o, Options); is(own, Snapshot); is(x, Number); is(y, Number)
	local side, s = 2 * REACH + 1, own.scale
	local out = display.new()
	out:group(own.list, { at = { (REACH - floor(x * s)) / s, (REACH - floor(y * s)) / s } })
	local surface = o.picture_of(out, side, side, s)
	return function(i, j)
		--: is(i, Number); is(j, Number)
		return surface.px:get((j + REACH) * surface.stride + i + REACH)
	end
end
--: is_function(around, { Options, Snapshot, Number, Number }, { Function({ Number, Number }, { Number }) })

local function none(_, _) return 0 end
--: is_function(none, { Number, Number }, { Number })
local function empty() return { kind = "drawing", w = 0, h = 0, draw = function() end, args = {} } end
--: is_function(empty, { String }, { elements.Element })

local function snapshot_of(inside)
	--: is(inside, shows.Inside)
	local list = inside.list()
	return list and { list = list, scale = inside.win.scale } or nil
end
--: is_function(snapshot_of, { shows.Inside }, { Optional(Snapshot) })

-- What all ways to pick have in common on one surface: the point, and the keys. look(): reads what is at x, y. done(color, nil)
--: Point = { x = Number, y = Number, is_here = Boolean, drawn = Optional(regions.Rect), is_stale = Boolean }
local function overlay_of(inside, point, view_at, press, cancel, wrap)
	--: is(inside, shows.Inside); is(point, Point); is(view_at, Function({ Number, Number }, { View })); is(press, Function({ Number, Number }, {})); is(cancel, Function({}, {}))
	--: is(wrap, Function({ display.DisplayList, Optional(View) }, { display.DisplayList }))
	local win, is_down = inside.win, false
	local function move(x, y)
		--: is(x, Number); is(y, Number)
		point.x, point.y, point.is_here, point.is_stale = max(0, min(win.w - 1, x)), max(0, min(win.h - 1, y)), true, true
	end
	--: is_function(move, { Number, Number }, {})
	local overlay = { uses_pointer = true, cursor = function() return "crosshair" end, after = function() return false end, is_stale = function() return point.is_stale end, event = function(e)
		--: is(e, windows.Event)
		if e.type == "pointer_move" then move(e.x, e.y)
		elseif e.type == "pointer_leave" then point.is_here, point.is_stale = false, true
		elseif e.type == "pointer_button" then
			move(e.x, e.y)
			-- When it's released, so that no other window gets that.
			if e.down then is_down = e.button == 1
			elseif e.button ~= 1 then cancel()
			elseif is_down then press(point.x, point.y) end
		elseif e.type == "key" then
			local by = e.shift and 10 or 1
			if e.key == "escape" then cancel()
			elseif e.key == "enter" or e.key == "space" then if point.is_here then press(point.x, point.y) end
			elseif e.key == "left" then move(point.x - by, point.y) elseif e.key == "right" then move(point.x + by, point.y)
			elseif e.key == "up" then move(point.x, point.y - by) elseif e.key == "down" then move(point.x, point.y + by) end
		elseif e.type == "scroll" or e.type == "touch_down" or e.type == "touch_move" or e.type == "touch_up" or e.type == "text" then return nil
		else return e end
		return nil
	end, wrap = function(list, changed)
		--: is(list, display.DisplayList); is(changed, List(regions.Rect))
		local all, before, view = {}, point.drawn, nil --: is(all, List(regions.Rect)); is(view, Optional(View))
		for _, one in ipairs(changed) do all[#all + 1] = one end
		if before then all[#all + 1] = before end
		point.drawn, point.is_stale = nil, false
		if point.is_here then
			local s, new = win.scale, view_at(point.x, point.y)
			local x, y = box_of(new)
			local rect = { max(0, floor(x * s) - 1), max(0, floor(y * s) - 1), min(win.w, ceil((x + BOTH) * s) + 1), min(win.h, ceil((y + HIGH) * s) + 1) } --: is(rect, regions.Rect)
			view, point.drawn, all[#all + 1] = new, rect, rect
		end
		return wrap(list, view), all
	end }
	--: is(overlay, shows.Overlay)
	return overlay
end
--: is_function(overlay_of, { shows.Inside, Point, Function({ Number, Number }, { View }), Function({ Number, Number }, {}), Function({}, {}), Function({ display.DisplayList, Optional(View) }, { display.DisplayList }) }, { shows.Overlay })
local function new_point() return { x = 0, y = 0, is_here = false, drawn = nil, is_stale = false } end
--: is_function(new_point, {}, { Point })

local PINNED = { is = "pinned", level = "above all", edges = { top = true, right = true, bottom = true, left = true }, room = { is = "ignores" }, keyboard = "all" } --: is(PINNED, places.Pinned)

-- Over all screens. pictures: nil: only the program's own windows can be read. -> close, or nil and why
local function over_screens(o, standing, pictures, done)
	--: is(o, Options); is(standing, Standing); is(pictures, Optional(Pictures)); is(done, Got)
	local opened, own, is_over = {}, {}, false --: is(opened, List(shows.Opened)); is(own, Map(String, Snapshot))
	for _, inside in ipairs(o.windows:insides()) do
		local tag, snapshot = inside.win.tag, snapshot_of(inside)
		if tag and snapshot then own[tag] = snapshot end
	end
	local function close()
		is_over = true
		for _, one in ipairs(opened) do one.close() end
	end
	local function finish(color, inside)
		--: is(color, Optional(Number)); is(inside, Optional(shows.Inside))
		if is_over then return end
		is_over = true
		done(color, inside)
		close()
	end
	--: is_function(finish, { Optional(Number), Optional(shows.Inside) }, {})
	-- x, y: in the space that the screens share. The front window of the program that isn't fully transparent there, unless another program's lies above it.
	local function own_at(x, y)
		--: is(x, Number); is(y, Number)
		for i = #standing.windows, 1, -1 do
			local stand = standing.windows[i]
			if stand and x >= stand.x and y >= stand.y and x < stand.x + stand.w and y < stand.y + stand.h then
				local snapshot = stand.tag and own[stand.tag]
				if not snapshot then return nil end
				local pixel = around(o, snapshot, x - stand.x, y - stand.y)
				if alpha(pixel(0, 0)) > 0 then return pixel end
			end
		end
		return nil
	end
	--: is_function(own_at, { Number, Number }, { Optional(Function({ Number, Number }, { Number })) })

	for _, screen in ipairs(standing.screens) do
		local picture, point = pictures and pictures[screen.name] or nil, new_point()
		local where = { is = "pinned", level = PINNED.level, edges = PINNED.edges, room = PINNED.room, screen = screen.name, keyboard = "all" } --: is(where, places.Pinned)
		local window, why = o.windows:open({ title = "Pick a color", person = o.person, kept = keeping.new(nil), bare = true, size = function() return screen.w, screen.h end, min_w = 1, min_h = 1, frame = function(root) return root end,
			paused = function() end, log = o.log, root = empty, closed = function() finish(nil, nil) end, with = function(inside)
				--: is(inside, shows.Inside)
				local win = inside.win
				local function read(x, y)
					--: is(x, Number); is(y, Number)
					local mine = own_at(screen.x + x / win.scale, screen.y + y / win.scale)
					local pixel, seen = mine or none, nil --: is(seen, Optional(Read))
					if mine then seen = { color = plain(mine(0, 0)), is_mixed = false } end
					if picture then
						local by_x, by_y = picture.w / win.w, picture.h / win.h
						local at_x, at_y = floor(x * by_x), floor(y * by_y)
						pixel = function(i, j)
							local u, v = at_x + i, at_y + j
							return u >= 0 and v >= 0 and u < picture.w and v < picture.h and picture.px:get(v * picture.w + u) or 0
						end
						seen = seen or { color = pixel(0, 0), is_mixed = true }
					end
					return seen, pixel
				end
				--: is_function(read, { Number, Number }, { Optional(Read), Function({ Number, Number }, { Number }) })
				local shown = display.new()
				inside.over(overlay_of(inside, point, function(x, y)
					local seen, pixel = read(x, y)
					return { x = x / win.scale, y = y / win.scale, w = win.w / win.scale, h = win.h / win.scale, read = seen, pixel = pixel, hint = o.pick_elsewhere and "Click for other windows" or "Can't be read" }
				end, function(x, y)
					local seen, elsewhere = read(x, y), o.pick_elsewhere
					if seen then return finish(seen.color, inside) end
					if not elsewhere then return end
					is_over = true
					for _, one in ipairs(opened) do one.close() end
					elsewhere(function(color, trouble)
						if trouble then o.say(trouble) end
						done(color, nil)
					end)
				end, function() finish(nil, nil) end, function(_, view)
					shown = display.new()
					if picture then shown:image(picture, 0, 0, win.w / win.scale, win.h / win.scale, true) end
					if view then draw_view(o, shown, view) end
					return shown
				end))
				return { event = function() return false end, after = function() end, show = function() end, is_drawn = function() return true end, next_ms = function() return nil end, close = function() end,
					field = function() return nil, 0, 0, nil end }
			end }, where)
		if not window then
			close()
			return nil, why or "no window can cover the screen"
		end
		opened[#opened + 1] = window
	end
	return close, nil
end
--: is_function(over_screens, { Options, Standing, Optional(Pictures), Got }, { Optional(Function({}, {})), Optional(String) })

-- Only within the program's windows.
local function in_windows(o, done)
	--: is(o, Options); is(done, Got)
	local covered, is_over = {}, false --: is(covered, List(shows.Inside))
	local function close()
		is_over = true
		for _, inside in ipairs(covered) do inside.over(nil) end
	end
	local function finish(color, inside)
		--: is(color, Optional(Number)); is(inside, Optional(shows.Inside))
		if is_over then return end
		close()
		done(color, inside)
	end
	--: is_function(finish, { Optional(Number), Optional(shows.Inside) }, {})
	for _, inside in ipairs(o.windows:insides()) do
		local own, win, point = snapshot_of(inside), inside.win, new_point()
		if not own then continue end
		covered[#covered + 1] = inside
		inside.over(overlay_of(inside, point, function(x, y)
			local s = win.scale
			local pixel = around(o, own, x / s, y / s)
			local seen = nil --: is(seen, Optional(Read))
			if alpha(pixel(0, 0)) > 0 then seen = { color = plain(pixel(0, 0)), is_mixed = false } end
			return { x = x / s, y = y / s, w = win.w / s, h = win.h / s, read = seen, pixel = pixel, hint = o.pick_elsewhere and "Click for other windows" or "Transparent" }
		end, function(x, y)
			local color, elsewhere = around(o, own, x / win.scale, y / win.scale)(0, 0), o.pick_elsewhere
			if alpha(color) > 0 or not elsewhere then return finish(plain(color), inside) end
			close()
			elsewhere(function(picked, trouble)
				if trouble then o.say(trouble) end
				done(picked, nil)
			end)
		end, function() finish(nil, nil) end, function(list, view)
			if not view then return list end
			local out = display.new()
			out:group(list, {})
			draw_view(o, out, view)
			return out
		end))
	end
	if #covered == 0 then return nil end
	return close
end
--: is_function(in_windows, { Options, Got }, { Optional(Function({}, {})) })

function M.new(o)
	--: is(o, Options)
	local cancel = nil --: is(cancel, Optional(Function({}, {})))
	return function(got)
		--: is(got, Got)
		local before = cancel
		if before then return before() end
		local is_over, close = false, nil --: is(close, Optional(Function({}, {})))
		local function done(color, inside)
			--: is(color, Optional(Number)); is(inside, Optional(shows.Inside))
			if is_over then return end
			is_over, cancel = true, nil
			got(color, inside)
		end
		--: is(done, Got)
		cancel = function()
			if close then close() end
			done(nil, nil)
		end
		local function within()
			close = in_windows(o, done)
			if close then return end
			local elsewhere = o.pick_elsewhere
			if not elsewhere then
				o.say("This desktop doesn't let programs read the screen")
				return done(nil, nil)
			end
			elsewhere(function(color, trouble)
				if trouble then o.say(trouble) end
				done(color, nil)
			end)
		end
		o.wake(function()
			if is_over then return end
			local desktop = o.stands()
			if not desktop or o.windows:problem_with(PINNED) then return within() end
			local standing, pictures, waiting = nil, nil, 2 --: is(standing, Optional(Standing)); is(pictures, Optional(Pictures)); is(waiting, Number)
			local function go_on()
				waiting = waiting - 1
				if waiting ~= 0 or is_over then return end
				local now = standing
				if not now then return within() end
				local new, why = over_screens(o, now, pictures, done)
				close = new
				if why then
					o.log("eyedropper: " .. why)
					within()
				end
			end
			o.wake(function()
				if waiting <= 0 then return end
				waiting = 1
				go_on()
			end, o.now_ms() + ANSWER_MS)
			desktop.look(function(now)
				--: is(now, Optional(Standing))
				standing = now
				go_on()
			end)
			local take = o.take_screens
			if not take then return go_on() end
			take(function(all, why)
				--: is(all, Optional(Pictures)); is(why, Optional(String))
				pictures = all
				if why then o.log("eyedropper: " .. why) end
				go_on()
			end)
		end, o.now_ms() + FADED_MS)
	end
end
--: is_function(M.new, { Options }, { Function({ Got }, {}) })

return M
