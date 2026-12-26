-- How the windows of things are shown on the desktop (everything.presentation): the window shows only the thing, without a frame. Its name, messages and drag handle are beside it (ui.beside), in
-- separate surfaces, and its actions are in a marking menu (ui.marking).
--
--   new({ windows, person, bindings, hands, tools, blurs, picture_of, now_ms, log }) -> a Presentation
--     hands: descriptions of the gestures on a control for users, by command id. tools: actions that work on the drawn window, such as a lens
--     blurs(can): whether the desktop can blur what is behind a window. picture_of(list, w, h, scale): draws a display list on the CPU, w by h device pixels
local arranges = require("ui.arrange")
local besides = require("ui.beside")
local bindings = require("ui.bindings")
local changes = require("things.changes")
local controls = require("ui.control")
local desktop_palette = require("everything.desktop_palette")
local edged = require("ui.edged")
local elements = require("ui.elements")
local filled = require("draw.filled")
local json = require("web.json")
local keeping = require("ui.kept")
local lists = require("draw.list")
local markings = require("ui.marking")
local nears = require("ui.near")
local placed = require("window.placed")
local planes = require("ui.plane")
local popups = require("window.popup")
local presentations = require("everything.presentation")
local raster = require("draw.raster")
local shown = require("ui.shown")
local typing = require("ui.typing")
local ui_windows = require("ui.window")
local windows = require("window.window")

--: extends(planes.Within, windows.Within)
--: extends(presentations.Box, besides.Box)
--: extends(presentations.Size, ui_windows.Size)
--: extends(presentations.Passing, ui_windows.Passing)
--: extends(ui_windows.Box, presentations.Box)
--: Tool = { id = String, run = Function({ ui_windows.Inside }, {}) }
--: Options = { windows = ui_windows.Windows, person = elements.Person, bindings = bindings.Bound, hands = Map(String, String), tools = List(Tool), blurs = Function({ Boolean }, {}), picture_of = Function({ lists.DisplayList, Number, Number, Number }, { raster.Surface }), now_ms = Function({}, { Number }), log = Function({ String }, {}) }

-- SETTLED_MS: delay after the last change before the input region is recomputed. EDGES: width of the resize border, as in ui.window (logical pixels). MOST_PLACES: maximum number of rectangles in the input region;
-- compositors add them one at a time, at a cost that grows with the number already there.
local SETTLED_MS, EDGES, MOST_PLACES = 150, 6, 1000

local function plate(list, w, h, args)
	list:round_rect(0, 0, w, h, args[3] or 0, args[1], 1, args[2])
end
--: is(plate, elements.Draw)

-- Six dots, the usual sign for something that can be dragged.
local function dots(list, w, h, args, status)
	list:round_rect(0, 0, w, h, args[5] or 0, status.hovered and args[4] or args[1], 1, args[2])
	for i = 0, 2 do
		for k = 0, 1 do
			if (args[6] or 0) > 0 then list:round_rect(w / 2 - 6 + k * 7, h / 2 - 9 + i * 6, 5, 5, 2.5, args[6]) end
			list:round_rect(w / 2 - 5 + k * 7, h / 2 - 8 + i * 6, 3, 3, 1.5, args[3])
		end
	end
end
--: is(dots, elements.Draw)

local PADDED = { widths = function(children)
	local narrow, wide = children.at(2):widths()
	return narrow + 20, wide + 20
end, place = function(children, room)
	local inner = children.at(2)
	local _, h = inner:measure(room.w - 20, nil)
	inner:put(10, 5)
	children.at(1):measure(room.w, h + 10)
	children.at(1):put(0, 0)
	return room.w, h + 10
end } --: is(PADDED, elements.Arrange)

local function wide(least)
	--: is(least, Number)
	return { widths = function() return least, least end, place = function(children, room)
		local w, h = children.at(1):measure(room.w, nil)
		children.at(1):put(0, 0)
		return w, h
	end }
end
--: is_function(wide, { Number }, { elements.Arrange })
local WIDE, WIDE_PATH = wide(260), wide(560)

-- As in ui.beside. raw: the bindings decide what a gesture on it does. at: it belongs to a box in the window.
--: Stand = { side = String, raw = Boolean, make = Function({ String }, { elements.Element }) }
local SIDES = { top = { "top", "top" }, right = { "right", "right" }, bottom = { "bottom", "bottom" }, left = { "left", "left" }, top_right = { "top_right", "bottom_right" }, bottom_left = { "bottom_left", "bottom_right" }, over_bottom = { "bottom", "top" }, bottom_end = { "bottom_right", "bottom_left" } }
--: is(SIDES, Map(String, List(String)))

local function open_window(o, options)
	--: is(o, Options); is(options, presentations.Options)
	local person, view, noted, beside_kept = o.person, options.view, changes.new(), keeping.new(nil)
	local inside, beside, menu, opened = nil, nil, nil, nil
	--: is(inside, Optional(ui_windows.Inside)); is(beside, Optional(besides.Beside)); is(menu, Optional(markings.Menu)); is(opened, Optional(ui_windows.Opened))
	local stays_here = false
	-- taken: what the current input region was computed from. wants_taken, wanted_since: the same for the next one, and since when it's unchanged.
	local taken, wants_taken, wanted_since = "", "", 0
	local places, had_edges = nil, false --: is(places, Optional(List(popups.Rect)))
	local function colors_now() return options.seen().colors end
	--: is_function(colors_now, {}, { markings.Colors })
	local function control(id)
		--: is(id, String)
		for _, one in ipairs(options.controls()) do if one.id == id then return one end end
		return nil
	end
	--: is_function(control, { String }, { Optional(presentations.Control) })
	local function nothing() return { kind = "drawing", w = 1, h = 1, draw = function() end, args = {} } end
	--: is_function(nothing, {}, { elements.Element })

	-- Beside the window ---------------------------------------------------------------------------------------------

	local on_control = nil --: is(on_control, Optional(String))
	-- The gestures on a control, according to the bindings.
	local function hint_of(key)
		--: is(key, String)
		local word, out = key:match("^%a+") or key, {}
		--: is(out, List(String))
		for _, how in ipairs({ "drag", "click" }) do
			for _, one in ipairs(o.bindings.by_press["thing " .. word .. ":" .. how] or {}) do out[#out + 1] = o.hands[one.id] end
		end
		return table.concat(out, " · ")
	end
	--: is_function(hint_of, { String }, { String })
	local function text_near(text, is_role)
		--: is(text, String)
		--: is(is_role, controls.Is)
		local colors = colors_now()
		return { kind = "group", arrange = PADDED, is = is_role, children = { { kind = "drawing", w = 0, h = 0, draw = plate, args = { colors.fill, colors.line, colors.round } }, { kind = "text", text = text, style = person.style(14), color = colors.ink, halo = colors.halo, whole = true } } }
	end
	--: is_function(text_near, { String, controls.Is }, { elements.Element })
	local function handle()
		noted:read("on")
		local now, colors = control("handle"), colors_now()
		if not now then return nothing() end
		local dotted = { kind = "drawing", w = 26, h = 30, draw = dots, args = { colors.fill, colors.line, colors.pale, colors.active, colors.round, colors.halo and colors.halo.color or 0 }, is = { role = "button", name = now.label, cursor = "grab" } } --: is(dotted, elements.Element)
		if on_control ~= "handle" then return dotted end
		return { kind = "group", arrange = arranges.row(4), children = { dotted, text_near(hint_of("handle"), { role = "tooltip", name = hint_of("handle") }) } }
	end
	--: is_function(handle, { String }, { elements.Element })
	local function name_near()
		noted:read("on")
		local now, colors, on = control("name"), colors_now(), on_control
		if not now then return nothing() end
		local lines = { { kind = "text", text = now.label, style = person.style(14), color = colors.ink, halo = colors.halo, whole = true } } --: is(lines, List(elements.Element))
		local function line(text)
			--: is(text, String)
			lines[#lines + 1] = { kind = "text", text = text, style = person.style(12), color = colors.pale, halo = colors.halo, whole = true }
		end
		for _, text in ipairs(now.lines) do line(text) end
		if on == "name" and now.more then line(now.more) end
		if on and on ~= "handle" then line(hint_of(on)) end
		return { kind = "group", arrange = PADDED, is = { role = "button", name = now.label, cursor = "text" }, children = { { kind = "drawing", w = 0, h = 0, draw = plate, args = { colors.fill, colors.line, colors.round } }, { kind = "group", arrange = arranges.column(2), children = lines } } }
	end
	--: is_function(name_near, { String }, { elements.Element })
	local function said_near()
		local now = control("said")
		if not now then return nothing() end
		return text_near(now.label, { role = "status", name = now.label })
	end
	--: is_function(said_near, { String }, { elements.Element })
	local function typed_near()
		local now = control("typed")
		local on, done = now and now.field, now and now.done
		if not now or not on or not done then return nothing() end
		local style, colors = person.style(15), colors_now()
		local ed = typing.wear(on, style)
		local field = { kind = "text", key = "field", text = on.on:text(), style = style, color = colors.ink, halo = colors.halo, editor = ed, stamp = on:shown(), selection = colors.marked, selection_line = colors.marked_line, caret = colors.ink,
			is = typing.edit({ name = now.label, field = on, done = function(how)
				if how == "left" then return end
				local text = on:text()
				done(how == "enter" and text ~= "" and text or nil)
			end }) } --: is(field, elements.Element)
		return { kind = "group", arrange = PADDED, children = { { kind = "drawing", w = 0, h = 0, draw = plate, args = { colors.fill, colors.line, colors.round } },
			{ kind = "group", arrange = now.is_wide and WIDE_PATH or WIDE, children = { { kind = "group", arrange = arranges.column(4), children = { { kind = "text", text = now.label, style = person.style(12), color = colors.pale, halo = colors.halo, whole = true }, field } } } } } }
	end
	--: is_function(typed_near, { String }, { elements.Element })
	local function apply_near()
		local now, hint = control("apply"), bindings.shown(o.bindings, "apply")
		if not now then return nothing() end
		return text_near(hint and now.label .. "  " .. hint or now.label, { role = "button", name = now.label, cursor = "pointer" })
	end
	--: is_function(apply_near, { String }, { elements.Element })
	local STANDS = { name = { side = "bottom_left", raw = true, make = name_near }, said = { side = "bottom_left", raw = false, make = said_near }, typed = { side = "bottom_left", raw = false, make = typed_near },
		handle = { side = "top_right", raw = true, make = handle }, apply = { side = "bottom_end", raw = true, make = apply_near } } --: is(STANDS, Map(String, Stand))
	local function stand()
		local out = {} --: is(out, List(besides.Control))
		for _, one in ipairs(options.controls()) do
			local how = STANDS[one.id]
			if how then out[#out + 1] = { key = one.id, side = one.at and "over_bottom" or how.side, at = one.at, make = how.make, raw = how.raw, is_kept = one.is_kept } end
		end
		return out
	end
	--: is_function(stand, {}, { List(besides.Control) })

	local function with(given)
		--: is(given, ui_windows.Inside)
		inside = given
		local win = given.win
		local function open_near(root, place, pointer)
			--: is(root, Function({ String }, { elements.Element }))
			--: is(place, nears.Place)
			--: is(pointer, Optional(nears.Pointer))
			local near, why = nears.open({ win = win, person = person, now_ms = given.now_ms, kept = beside_kept:under("near " .. tostring(root)), root = root, place = place, cursor = given.cursor, pointer = pointer })
			if why and why ~= "what it belongs to isn't shown yet" then o.log(why) end
			return near
		end
		--: is_function(open_near, { Function({ String }, { elements.Element }), nears.Place, Optional(nears.Pointer) }, { Optional(nears.Near) })
		local marks = markings.new({ person = person, colors = colors_now, now_ms = given.now_ms, open = function(root, x, y, pointer)
			return open_near(root, { rect = { x = x * win.scale, y = y * win.scale, w = 1, h = 1 }, anchor = "center", gravity = "center", adjust = { "slide_x", "slide_y" } }, pointer)
		end })
		menu = marks
		local shown_now = besides.new({ controls = stand, now_ms = given.now_ms, open = function(control, pointer)
			local at, box, scale = SIDES[control.side] or {}, control.at, win.scale
			return open_near(control.make, { rect = box and { x = box.x * scale, y = box.y * scale, w = box.w * scale, h = box.h * scale } or { x = 0, y = 0, w = win.w, h = win.h }, anchor = at[1] or "bottom", gravity = at[2] or "bottom", adjust = { "slide_x", "slide_y" } }, pointer)
		end, told = function(what, key, x, y)
			local word = key:match("^%a+") or key
			if what == "enter" or what == "leave" then
				if what == "enter" then on_control = key elseif on_control == key then on_control = nil end
				return noted:wrote("on")
			end
			local event = { x = x, y = y, is_held = false, on = key } --: is(event, bindings.Event)
			if what == "click" or what == "drag" then
				local is_taken = options.press(word .. ":" .. what, false, event)
				-- From here on, the compositor has the pointer. If the window is moved in another way instead, the pressed element has to stay, because removing it would count as releasing the button.
				if what == "drag" and is_taken and beside and not stays_here then beside:let_go() end
				stays_here = false
			end
		end })
		beside = shown_now
		-- Transparent parts of a picture let the pointer through. While the controls are shown, the resize border takes it, too. Recomputed after SETTLED_MS without changes, but immediately when the whole window or the
		-- border is affected.
		local function take_pointer()
			local takes = view.takes
			local w, h = math.floor(win.w / win.scale), math.floor(win.h / win.scale)
			local where = takes and not marks:is_open() and not given.is_over() and takes(w, h) or nil
			local has_edges = shown_now.are_shown
			local now = where and (where.says or ("%d %d %d"):format(given.drawn(), w, h)) or ""
			if now ~= wants_taken then wants_taken, wanted_since = now, o.now_ms() end
			local is_new = wants_taken ~= taken and (not where or o.now_ms() >= wanted_since + SETTLED_MS)
			if not is_new and (has_edges == had_edges or not places) then return end
			had_edges = has_edges
			if is_new then
				taken = wants_taken
				if not where then places = nil
				elseif where.rects then places = where.rects()
				elseif where.is_part then
					local all = {} --: is(all, List(popups.Rect))
					for _, one in ipairs(given.boxes(where.is_part)) do
						local x0, y0, x1, y1 = math.max(0, math.floor(one.x)), math.max(0, math.floor(one.y)), math.min(w, math.ceil(one.x + one.w)), math.min(h, math.ceil(one.y + one.h))
						if x1 > x0 and y1 > y0 then all[#all + 1] = { x = x0, y = y0, w = x1 - x0, h = y1 - y0 } end
					end
					places = all
				else
					local list = given.list()
					places = list and filled(o.picture_of(list, win.w, win.h, win.scale), win.scale, MOST_PLACES)
				end
			end
			local rects = nil --: is(rects, Optional(List(popups.Rect)))
			if places then
				local all = {} --: is(all, List(popups.Rect))
				for i, one in ipairs(places) do all[i] = one end
				rects = all
			end
			if rects and has_edges then
				local rects = rects
				local function add(x, y, wide, high)
					local one = { x = x, y = y, w = wide, h = high } --: is(one, popups.Rect)
					rects[#rects + 1] = one
				end
				--: is_function(add, { Number, Number, Number, Number }, {})
				add(0, 0, w, EDGES)
				add(0, h - EDGES, w, EDGES)
				add(0, 0, EDGES, h)
				add(w - EDGES, 0, EDGES, h)
			end
			win:takes(rects)
		end
		--: is_function(take_pointer, {}, {})
		local size = ""
		local function key_event(e)
			--: is(e, windows.Key)
			local key = { key = e.key, text = e.text, shift = e.shift, ctrl = e.ctrl, alt = e.alt, super = e.super, again = e["repeat"] or false, time = e.time }
			--: is(key, controls.Key)
			local name, by_text = bindings.of_key(key), bindings.of_text(key)
			local event = { x = nil, y = nil, is_held = false, on = nil } --: is(event, bindings.Event)
			if marks:is_open() then
				if name then bindings.run(o.bindings, marks:commands(), "menu", name, false, event) end
				return true
			end
			local near = control("typed") and shown_now:near("typed")
			if near then
				if not near:key(key) and name then options.press(name, true, event) end
				return true
			end
			if not given.input:field() and given.input:uses(key) then return false end
			-- Typing hides the controls, so that they don't cover the text.
			if key.text and not key.ctrl then shown_now:hide() end
			local is_in_text = given.input:field() ~= nil
			return name ~= nil and options.press(name, is_in_text, event) or by_text ~= nil and options.press(by_text, is_in_text, event)
		end
		--: is_function(key_event, { windows.Key }, { Boolean })
		-- Scrolling with a modifier counts as one press per step. Touchpads send many small steps, which are added up to this distance (logical pixels).
		local WHEEL_STEP, turned = 60, 0
		local function wheel_event(e)
			--: is(e, windows.Scroll)
			local shift, ctrl, alt, super = win:modifiers()
			local x, y, steps = e.x / win.scale, e.y / win.scale, e.steps_y
			if not (ctrl or alt or super) or given.input:zooms(x, y) then
				turned = 0
				return false
			end
			turned = turned + (steps or e.dy / win.scale / WHEEL_STEP)
			local name = bindings.of_key({ key = turned < 0 and "wheel:up" or "wheel:down", text = nil, shift = shift, ctrl = ctrl, alt = alt, super = super, again = false, time = 0 })
			if not name or #(o.bindings.by_press["thing " .. name] or {}) == 0 then return false end
			local event = { x = x, y = y, is_held = false, on = nil } --: is(event, bindings.Event)
			while math.abs(turned) >= 1 do
				turned = turned - (turned < 0 and -1 or 1)
				options.press(name, given.input:field() ~= nil, event)
			end
			return true
		end
		--: is_function(wheel_event, { windows.Scroll }, { Boolean })
		return { event = function(e)
			if e.type == "resize" and not e.popup then
				local now = ("%d %d"):format(e.w, e.h)
				if now ~= size then
					size = now
					marks:close()
					shown_now:moved()
				end
				return false
			elseif e.type == "key" then return key_event(e)
			elseif e.type == "scroll" and not e.popup and not marks:is_open() then return wheel_event(e)
			elseif e.type == "focus" then
				if e.focused then
					options.came_forward()
				else
					marks:close()
					shown_now:over(false)
				end
				return false
			elseif e.type == "pointer_move" and not e.popup then
				local x, y = e.x / win.scale, e.y / win.scale
				if marks:is_open() then
					marks:move(x, y)
					return true
				end
				shown_now:over(true)
				return false
			elseif e.type == "pointer_leave" and not e.popup then
				shown_now:over(false)
				return false
			elseif e.type == "pointer_button" and not e.popup then
				local x, y, event = e.x / win.scale, e.y / win.scale, nil
				--: is(event, Optional(bindings.Event))
				if marks:is_open() then
					if e.down then marks:press(x, y) else marks:release(x, y) end
					return true
				end
				if not e.down then return false end
				if e.button == 1 and options.picks(given.at(x, y)) then return true end
				event = { x = x, y = y, is_held = true, on = nil }
				return e.button == 3 and options.press("right:down", false, event)
			end
			local near = marks.near
			if near and near:event(e) then
				if near.gone then marks:close() end
				return true
			end
			return shown_now:event(e)
		end, after = function() end, show = function()
			marks:wait()
			local near = marks.near
			if near then near:show() end
			shown_now:show()
			take_pointer()
		end, is_drawn = function()
			local near = marks.near
			return (not near or near:is_drawn()) and shown_now:is_drawn()
		end, next_ms = function()
			local least = nil --: is(least, Optional(Number))
			for _, one in ipairs({ marks:next_ms() or math.huge, shown_now:next_ms() or math.huge, marks.near and marks.near:next_ms() or math.huge, wants_taken ~= taken and math.max(0, wanted_since + SETTLED_MS - o.now_ms()) or math.huge }) do
				if one < (least or math.huge) then least = one end
			end
			return least
		end, close = function()
			marks:close()
			shown_now:close()
		end, field = function()
			local near = control("typed") and shown_now:near("typed")
			if not near then return nil, 0, 0, nil end
			local field, x, y = near:field()
			return field, x, y, near.popup
		end }
	end
	--: is_function(with, { ui_windows.Inside }, { ui_windows.With })

	-- The window -----------------------------------------------------------------------------------------------------

	local remembered = options.remembered
	local id, place = remembered.session, placed.read(remembered.place)
	local window, why = o.windows:open({ title = options.title, person = person, kept = options.kept, bare = true, floats = true, size = view.size, first = options.first, session = { id = type(id) == "string" and id or nil, began = function(new)
			options.remember("session", new)
		end, place = place, moved = function(now) options.remember("place", placed.out(now)) end, restored = function(workspace) if workspace then options.restored(workspace) end end }, shape = view.shape and function()
			local win = inside and inside.win
			if win then
				local shift, ctrl, alt, super = win:modifiers()
				for name, is_held in pairs({ shift = shift, ctrl = ctrl, alt = alt, super = super }) do
					if is_held and bindings.has(o.bindings, "any shape", "resize", name) then return nil end
				end
			end
			return view.shape and view.shape()
		end or nil, min_w = 24, min_h = 24, with = with,
		edge = edged(function()
			local seen = options.seen()
			return view.is_paper and seen.line or nil, view.is_shaped and view.is_shaped() and 0 or seen.round.window
		end), behind = function(can, is_free)
			o.blurs(can)
			local seen, win = options.seen(), inside and inside.win
			if win then win:edgeless(view.is_shaped ~= nil and view.is_shaped()) end
			if not view.is_paper or seen.window >= 1 or not seen.blurs.window then return nil end
			return is_free and seen.round.window or 0
		end, frame = function(root) return root end, paused = options.used, used = options.used, log = o.log,
		root = shown.new({ person = person, kept = options.kept, page = options.page, large = view.large, pictures = view.pictures, documents = view.documents }),
		passing = options.passing, closed = function(lost) options.closed(lost ~= nil) end })
	if not window then return nil, why end
	opened = window
	local tools = {} --: is(tools, List(presentations.Tool))
	for i, tool in ipairs(o.tools) do tools[i] = { id = tool.id, run = function() if inside then tool.run(inside) end end } end
	return { close = window.close, forget = window.forget, go_to = window.go_to, come_forward = window.come_forward, set_title = window.set_title, size = window.size, reshape = window.reshape, copy = window.copy, copied = window.copied,
		clipboard = function() return inside and inside.win:given("clipboard") end, at = function(x, y) return inside and inside.at(x, y) or {} end, box = function(is_it) return inside and inside.box(is_it) end,
		open_menu = function(x, y, is_held, items, _, chosen)
			if beside then beside:hide() end
			if menu then menu:open(x, y, is_held, items, chosen) end
		end, hide_controls = function()
			local now = beside
			if not now or not now.are_shown then return false end
			now:hide()
			return true
		end, move = function()
			local win = inside and inside.win
			stays_here = win ~= nil and not win:begin_move()
			return win ~= nil
		end, drag = function(offered, on)
			local near = on and beside and beside:near(on)
			return inside ~= nil and inside.drag(offered, near and near.popup or nil)
		end, tools = tools }, nil
end
--: is_function(open_window, { Options, presentations.Options }, { Optional(presentations.Window), Optional(String) })

return function(o)
	--: is(o, Options)
	return { REMEMBERED = { "session", "place" }, open_palette = desktop_palette({ windows = o.windows, person = o.person, bindings = o.bindings, blurs = o.blurs, log = o.log }), open = function(options) return open_window(o, options) end }
end
