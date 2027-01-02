-- Picks a color from the screen. Over this program's own windows, that's the color and the alpha of what they show, before anything is mixed with what's behind. Where that is fully transparent, what's
-- below counts: another own window in the same way, and else the screen, where only the mixed color can be read.
--
--   eyedropper.new(options) -> pick(got). got(color, inside): 0xAARRGGBB, not premultiplied; nil: canceled. inside: the window that has the keyboard and still exists during this call, for the clipboard, or nil. A second call cancels the first one. options:
--     stands(): window.desktop_window_positions' DesktopWindowService, or nil. take_screens(told): the pictures of the screens by name, as of wayland.screen_pictures; nil: not supported
--     pick_elsewhere(told): lets the desktop pick a mixed color with its own means: told(color), or told(nil, why); nil: not supported
--     picture_of: as in pdog.desktop_presentation. style(size): for text (text.layout). colors(): ui.marking_menu's. write(color): as text
--
-- Where the desktop says where windows are and lets a program cover the screen, it covers all screens with their picture until a color is picked. Elsewhere it only works within the program's windows, and a click on
-- something fully transparent there starts pick_elsewhere.
local display = require("draw.display_list")
local elements = require("ui.elements")
local keeping = require("ui.persistent_state")
local layouts = require("text.layout")
local markings = require("ui.marking_menu")
local pixel_images = require("draw.pixel_image")
local places = require("window.window_role")
local raster = require("draw.raster")
local regions = require("draw.region")
local shows = require("ui.window")
local standings = require("window.desktop_window_positions")
local windows = require("window.window")

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

local M = {}

--: local Stand = standings.DesktopWindow
--: local Standing = standings.DesktopSnapshot
--: Pictures = Map(String, pixel_images.PixelImage)
--: extends(layouts.TextLayout, display.RecordableTextLayout)
--: Got = Function({ Optional(Number), Optional(shows.WindowContext) }, {})
--: Told = Function({ Optional(Number), Optional(String) }, {})
--: Options = { windows = shows.Windows, person = elements.UserPreferences, stands = Function({}, { Optional(standings.DesktopWindowService) }), take_screens = Optional(Function({ Function({ Optional(Pictures), Optional(String) }, {}) }, {})),
--:   pick_elsewhere = Optional(Function({ Told }, {})), picture_of = Function({ display.DisplayList, Number, Number, Number }, { raster.Surface }), style = Function({ Number }, { layouts.TextStyle }),
--:   colors = Function({}, { markings.ControlColors }), write = Function({ Number }, { String }), now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), log = Function({ String }, {}), say = Function({ String }, {}) }
--: is_data_type(Options)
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
local FADED_MS = 450
local ANSWER_MS = 2000

local function plain(color)
	--: is(color, Number)
	--: returns(Number)
	local a = floor(color / 2 ^ 24) % 256
	if a == 0 then return 0 end
	local out = a
	for at = 16, 0, -8 do out = out * 256 + min(255, floor(floor(color / 2 ^ at) % 256 * 255 / a + 0.5)) end
	return out
end
local function alpha(color)
	--: is(color, Number)
	--: returns(Number)
	return floor(color / 2 ^ 24) % 256
end
M.plain = plain

local function checkers(list, x, y, w, h)
	--: is(list, display.DisplayList); is(x, Number); is(y, Number); is(w, Number); is(h, Number)
	--: returns()
	list:fill(x, y, w, h, LIGHT)
	for j = 0, ceil(h / SQUARE) - 1 do for i = j % 2, ceil(w / SQUARE) - 1, 2 do list:fill(x + i * SQUARE, y + j * SQUARE, min(SQUARE, w - i * SQUARE), min(SQUARE, h - j * SQUARE), DARK) end end
end

-- Where the view goes: below and to the right of the point, or on the other side if there's no space.
local function box_of(view)
	--: is(view, View)
	--: returns(Number, Number)
	local x, y = view.x + GAP, view.y + GAP
	if x + BOTH > view.w then x = view.x - GAP - BOTH end
	if y + HIGH > view.h then y = view.y - GAP - HIGH end
	return max(0, min(x, view.w - BOTH)), max(0, min(y, view.h - HIGH))
end

local function draw_view(o, list, view)
	--: is(o, Options); is(list, display.DisplayList); is(view, View)
	--: returns()
	local colors, read, left, top = o.colors(), view.read, box_of(view)
	list:round_rect(left, top, BOTH, HIGH, colors.corner_radius_px, colors.background_color, 1, colors.border_color)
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
		list:round_rect(x, y, SWATCH, SWATCH, 0, nil, 1, colors.border_color)
		x = x + SWATCH + PAD
		text, note = o.write(read.color), read.is_mixed and "Mixed color" or nil
	end
	local size = (read and #text <= 12) and LETTERS or SMALL
	local laid, room = layouts.create_layout(text, o.style(size)), left + PAD + SIDE - x
	if laid.width > room then laid = layouts.create_layout(text, o.style(size * room / laid.width)) end
	list:text(laid, x, y + (note and -2 or 4), colors.text_color, nil, colors.text_halo)
	if note then list:text(layouts.create_layout(note, o.style(SMALL)), x, y + SWATCH / 2, colors.secondary_text_color, nil, colors.text_halo) end
end

-- The premultiplied colors around a place of a list: x, y: in logical pixels.
local function around(o, own, x, y)
	--: is(o, Options); is(own, Snapshot); is(x, Number); is(y, Number)
	--: returns(Function({ Number, Number }, { Number }))
	local side, s = 2 * REACH + 1, own.scale
	local out = display.new()
	out:group(own.list, { translation_x = (REACH - floor(x * s)) / s, translation_y = (REACH - floor(y * s)) / s })
	local surface = o.picture_of(out, side, side, s)
	return function(i, j)
		--: is(i, Number); is(j, Number)
		return surface.pixels:get((j + REACH) * surface.stride + i + REACH)
	end
end

local function none(_, _)
	--: is(_, Number); is(_, Number)
	--: returns(Number)
	return 0
end
local function empty()
	--: returns(elements.Element)
	return { discriminator = "drawing", width = 0, height = 0, draw = function() end, draw_arguments = {} }
end

local function snapshot_of(inside)
	--: is(inside, shows.WindowContext)
	--: returns(Optional(Snapshot))
	local list = inside.get_display_list()
	return list and { list = list, scale = inside.window.scale } or nil
end

-- What all ways to pick have in common on one surface: the point, and the keys. look(): reads what is at x, y. done(color, nil)
--: Point = { x = Number, y = Number, is_here = Boolean, drawn = Optional(regions.PixelBounds), is_stale = Boolean }
local function overlay_of(inside, point, view_at, press, cancel, wrap)
	--: is(inside, shows.WindowContext); is(point, Point); is(view_at, Function({ Number, Number }, { View })); is(press, Function({ Number, Number }, {})); is(cancel, Function({}, {}))
	--: is(wrap, Function({ display.DisplayList, Optional(View) }, { display.DisplayList }))
	--: returns(shows.WindowOverlay)
	local win, is_down = inside.window, false
	local function move(x, y)
		--: is(x, Number); is(y, Number)
		--: returns()
		point.x, point.y, point.is_here, point.is_stale = max(0, min(win.device_width - 1, x)), max(0, min(win.device_height - 1, y)), true, true
	end
	local overlay = { uses_pointer = true, choose_cursor_shape = function() return "crosshair" end, on_unhandled_key = function() return false end, is_redraw_needed = function() return point.is_stale end, filter_event = function(e)
		--: is(e, windows.WindowEvent)
		if e.discriminator == "pointer_move" then move(e.x, e.y)
		elseif e.discriminator == "pointer_leave" then point.is_here, point.is_stale = false, true
		elseif e.discriminator == "pointer_button" then
			move(e.x, e.y)
			-- When it's released, so that no other window gets that.
			if e.is_pressed then is_down = e.button == 1
			elseif e.button ~= 1 then cancel()
			elseif is_down then press(point.x, point.y) end
		elseif e.discriminator == "key" then
			local by = e.is_shift_pressed and 10 or 1
			if e.key_name == "escape" then cancel()
			elseif e.key_name == "enter" or e.key_name == "space" then if point.is_here then press(point.x, point.y) end
			elseif e.key_name == "left" then move(point.x - by, point.y) elseif e.key_name == "right" then move(point.x + by, point.y)
			elseif e.key_name == "up" then move(point.x, point.y - by) elseif e.key_name == "down" then move(point.x, point.y + by) end
		elseif e.discriminator == "scroll" or e.discriminator == "touch_down" or e.discriminator == "touch_move" or e.discriminator == "touch_up" or e.discriminator == "text" then return nil
		else return e end
		return nil
	end, draw_over = function(list, changed)
		--: is(list, display.DisplayList); is(changed, List(regions.PixelBounds))
		local all, before, view = {}, point.drawn, nil --: is(all, List(regions.PixelBounds)); is(view, Optional(View))
		for _, one in ipairs(changed) do all[#all + 1] = one end
		if before then all[#all + 1] = before end
		point.drawn, point.is_stale = nil, false
		if point.is_here then
			local s, new = win.scale, view_at(point.x, point.y)
			local x, y = box_of(new)
			local rect = { max(0, floor(x * s) - 1), max(0, floor(y * s) - 1), min(win.device_width, ceil((x + BOTH) * s) + 1), min(win.device_height, ceil((y + HIGH) * s) + 1) } --: is(rect, regions.PixelBounds)
			view, point.drawn, all[#all + 1] = new, rect, rect
		end
		return wrap(list, view), all
	end }
	--: is(overlay, shows.WindowOverlay)
	return overlay
end
local function new_point()
	--: returns(Point)
	return { x = 0, y = 0, is_here = false, drawn = nil, is_stale = false }
end

local PINNED = { discriminator = "pinned", level = "above all", edges = { top = true, right = true, bottom = true, left = true }, reserved_space_mode = { discriminator = "ignores" }, keyboard_focus_mode = "all" } --: is(PINNED, places.PinnedWindow)

-- Over all screens. pictures: nil: only the program's own windows can be read. -> close, or nil and why
local function over_screens(o, standing, pictures, done)
	--: is(o, Options); is(standing, Standing); is(pictures, Optional(Pictures)); is(done, Got)
	--: returns(Optional(Function({}, {})), Optional(String))
	local opened, own, is_over = {}, {}, false --: is(opened, List(shows.WindowContentHandle)); is(own, Map(String, Snapshot))
	for _, inside in ipairs(o.windows:list_window_contexts()) do
		local tag, snapshot = inside.window.tag, snapshot_of(inside)
		if tag and snapshot then own[tag] = snapshot end
	end
	local function close()
		is_over = true
		for _, one in ipairs(opened) do one.close() end
	end
	local function finish(color, inside)
		--: is(color, Optional(Number)); is(inside, Optional(shows.WindowContext))
		--: returns()
		if is_over then return end
		is_over = true
		done(color, inside)
		close()
	end
	-- x, y: in the space that the screens share. The front window of the program that isn't fully transparent there, unless another program's lies above it.
	local function own_at(x, y)
		--: is(x, Number); is(y, Number)
		--: returns(Optional(Function({ Number, Number }, { Number })))
		for i = #standing.windows, 1, -1 do
			local stand = standing.windows[i]
			if stand and x >= stand.x and y >= stand.y and x < stand.x + stand.width and y < stand.y + stand.height then
				local snapshot = stand.tag and own[stand.tag]
				if not snapshot then return nil end
				local pixel = around(o, snapshot, x - stand.x, y - stand.y)
				if alpha(pixel(0, 0)) > 0 then return pixel end
			end
		end
		return nil
	end

	for _, screen in ipairs(standing.screens) do
		local picture, point = pictures and pictures[screen.name] or nil, new_point()
		local where = { discriminator = "pinned", level = PINNED.level, edges = PINNED.edges, reserved_space_mode = PINNED.reserved_space_mode, screen = screen.name, keyboard_focus_mode = "all" } --: is(where, places.PinnedWindow)
		local window, why = o.windows:open_window({ title = "Pick a color", user_preferences = o.person, ui_state = keeping.new(nil), is_undecorated = true, compute_size = function() return screen.width, screen.height end, min_width = 1, min_height = 1, wrap_in_frame = function(root) return root end,
			on_focus_lost = function() end, log = o.log, create_root_element = empty, on_closed = function() finish(nil, nil) end, create_extension = function(inside)
				--: is(inside, shows.WindowContext)
				local win = inside.window
				local function read(x, y)
					--: is(x, Number); is(y, Number)
					--: returns(Optional(Read), Function({ Number, Number }, { Number }))
					local mine = own_at(screen.x + x / win.scale, screen.y + y / win.scale)
					local pixel, seen = mine or none, nil --: is(seen, Optional(Read))
					if mine then seen = { color = plain(mine(0, 0)), is_mixed = false } end
					if picture then
						local by_x, by_y = picture.width / win.device_width, picture.height / win.device_height
						local at_x, at_y = floor(x * by_x), floor(y * by_y)
						pixel = function(i, j)
							local u, v = at_x + i, at_y + j
							return u >= 0 and v >= 0 and u < picture.width and v < picture.height and picture.pixels:get(v * picture.width + u) or 0
						end
						seen = seen or { color = pixel(0, 0), is_mixed = true }
					end
					return seen, pixel
				end
				local shown = display.new()
				inside.set_overlay(overlay_of(inside, point, function(x, y)
					local seen, pixel = read(x, y)
					return { x = x / win.scale, y = y / win.scale, w = win.device_width / win.scale, h = win.device_height / win.scale, read = seen, pixel = pixel, hint = o.pick_elsewhere and "Click for other windows" or "Can't be read" }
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
					if picture then shown:image(picture, 0, 0, win.device_width / win.scale, win.device_height / win.scale, true) end
					if view then draw_view(o, shown, view) end
					return shown
				end))
				return { handle_event = function() return false end, on_unhandled_event = function() end, draw_if_changed = function() end, is_drawn = function() return true end, get_ms_until_next_event = function() return nil end, close = function() end,
					get_focused_text_field = function() return nil, 0, 0, nil end }
			end }, where)
		if not window then
			close()
			return nil, why or "no window can cover the screen"
		end
		opened[#opened + 1] = window
	end
	return close, nil
end

-- Only within the program's windows.
local function in_windows(o, done)
	--: is(o, Options); is(done, Got)
	--: returns(Optional(Function({}, {})))
	local covered, is_over = {}, false --: is(covered, List(shows.WindowContext))
	local function close()
		is_over = true
		for _, inside in ipairs(covered) do inside.set_overlay(nil) end
	end
	local function finish(color, inside)
		--: is(color, Optional(Number)); is(inside, Optional(shows.WindowContext))
		--: returns()
		if is_over then return end
		close()
		done(color, inside)
	end
	for _, inside in ipairs(o.windows:list_window_contexts()) do
		local own, win, point = snapshot_of(inside), inside.window, new_point()
		if not own then continue end
		covered[#covered + 1] = inside
		inside.set_overlay(overlay_of(inside, point, function(x, y)
			local s = win.scale
			local pixel = around(o, own, x / s, y / s)
			local seen = nil --: is(seen, Optional(Read))
			if alpha(pixel(0, 0)) > 0 then seen = { color = plain(pixel(0, 0)), is_mixed = false } end
			return { x = x / s, y = y / s, w = win.device_width / s, h = win.device_height / s, read = seen, pixel = pixel, hint = o.pick_elsewhere and "Click for other windows" or "Transparent" }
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

function M.new(o)
	--: is(o, Options)
	--: returns(Function({ Got }, {}))
	local cancel = nil --: is(cancel, Optional(Function({}, {})))
	return function(got)
		--: is(got, Got)
		local before = cancel
		if before then return before() end
		local is_over, close = false, nil --: is(close, Optional(Function({}, {})))
		local function done(color, inside)
			--: is(color, Optional(Number)); is(inside, Optional(shows.WindowContext))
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
				o.say("This desktop doesn't let apps read the screen")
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
			if not desktop or o.windows:find_window_role_error(PINNED) then return within() end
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
			desktop.read_desktop_snapshot(function(now)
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

return M
