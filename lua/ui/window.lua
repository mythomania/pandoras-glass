-- Shows a UI in a window: turns the window's events into those of ui.input, and draws when something is different.
--
--   window.run(system, options): until the person closes the window; -> true, or nil and why there is none
--     system: what linux.system gives. options: as below.
local arrange = require("ui.arrange")
local behaviors = require("ui.behaviors")
local changes = require("things.changes")
local editor = require("text.editor")
local elements = require("ui.elements")
local here = require("ui.here")
local images = require("text.glyphs")
local inputs = require("ui.input")
local keeping = require("ui.kept")
local text_input = require("window.text_input")
local tree = require("ui.tree")
local windows = require("window.window")

local M = {}

--: Wanted = { title = String, width = Number, height = Number, min_width = Optional(Number), min_height = Optional(Number) }
--: System = { now_ms = Function({}, { Number }), glyphs = images.M, open_window = Function({ Wanted }, { Optional(windows.Window), Optional(String) }) }
-- paused(): the person goes to another window, or closes this one: a good time to save. log: told what goes wrong.
--: Options = { title = String, person = elements.Person, kept = keeping.Kept, here = Optional(here.Here), root = Function({ String }, { elements.Element }), paused = Function({}, {}), log = Function({ String }, {}) }

-- How far a wheel step scrolls, logical pixels.
local STEP = 108
-- How near to its edge a window without borders of the compositor's is resized, and how high its title bar is.
local EDGE, BAR = 6, 34
local BUTTONS = { "left", "middle", "right" }
--: is(BUTTONS, List(String))

local function plate(list, w, h, args)
	list:fill(0, 0, w, h, args[1] or 0)
end
--: is(plate, elements.Draw)

local function cross(list, w, h, _, status)
	if status.hovered or status.focused and status.by_key then list:fill(0, 0, w, h, status.pressed and 0xffa9afbb or 0xffc9ced8) end
	local x, y = w / 2, h / 2
	list:stroke({ x - 5, y - 5, x + 5, y + 5 }, 1.5, 0xff20242b)
	list:stroke({ x - 5, y + 5, x + 5, y - 5 }, 1.5, 0xff20242b)
end
--: is(cross, elements.Draw)

local bar_row, window_column, on_plate = arrange.row(8, { 1 }), arrange.column(0, { 0, 1 }), arrange.behind(0, 0)

-- The program below a title bar, for compositors that draw none.
local function framed(o, close)
	--: is(o, Options)
	--: is(close, Function({}, {}))
	local program = elements.part("program", o.root)
	program.key = nil
	local style = o.person.style(14)
	return { kind = "group", arrange = window_column, children = {
		{ kind = "group", arrange = on_plate, children = {
			{ kind = "drawing", draw = plate, args = { 0xffdfe3ea }, w = 0, h = 0 },
			{ kind = "group", arrange = bar_row, children = {
				{ kind = "text", text = "   " .. o.title, style = style, color = 0xff20242b },
				{ kind = "drawing", key = "close window", draw = cross, args = {}, w = BAR + 8, h = BAR,
					is = behaviors.button({ name = "Close", press = close, stays = true }) },
			} },
		} },
		program,
	} }
end
--: is_function(framed, { Options, Function({}, {}) }, { elements.Element })

-- The edge or corner at x, y, or nil.
local function edge_at(x, y, w, h)
	--: is(x, Number)
	--: is(y, Number)
	--: is(w, Number)
	--: is(h, Number)
	local edge = (y < EDGE and "n" or y >= h - EDGE and "s" or "") .. (x < EDGE and "w" or x >= w - EDGE and "e" or "")
	return edge ~= "" and edge or nil
end

-- The editor's own tables for what an input method says.
local function update_of(e)
	--: is(e, text_input.Event)
	local composed, deleted, clauses = e.preedit, e.delete, {}
	--: is(clauses, List(editor.Clause))
	for _, part in ipairs(composed and composed.segments or {}) do
		clauses[#clauses + 1] = { start = part.start, finish = part.finish, style = part.style }
	end
	local update = { commit = e.commit, delete = deleted and { before = deleted.before, after = deleted.after },
		preedit = composed and { text = composed.text, cursor_begin = composed.cursor_begin, segments = clauses } }
	--: is(update, editor.Update)
	return update
end

function M.run(system, o)
	--: is(system, System)
	--: is(o, Options)
	local opened, why = system.open_window({ title = o.title, width = 720, height = 640, min_width = 320, min_height = 240 })
	if not opened then return nil, why end
	local win, open, frame = opened, true, changes.new()
	--: is(win, windows.Window)
	local function close() open = false end
	local function root(given)
		--: is(given, String)
		frame:read("")
		if win.csd then return framed(o, close) end
		return o.root(given)
	end
	local ui = tree.new({ person = o.person, glyphs = system.glyphs, kept = o.kept, here = o.here, root = root,
		w = win.w / win.scale, h = win.h / win.scale, scale = win.scale })
	local input = inputs.new(ui, system.now_ms, {
		set = function(which, text) win:set_clipboard(which, text) end,
		get = function(which, fn) win:get_clipboard(which, fn) end,
	})
	local shape = ""
	-- After a frame, as only then it is known where things are.
	local function show_cursor()
		local hovered = ui.hub.hovered
		local node = hovered and ui.hub.by_path[hovered]
		local is = node and node.el.is
		local edge = win.csd and edge_at(input.x, input.y, ui.w, ui.h)
		local wanted = edge and edge .. "_resize" or is and is.edit and "text" or "default"
		if wanted ~= shape then
			shape = wanted
			win:set_cursor(shape)
		end
	end
	local function button(e)
		--: is(e, windows.PointerButton)
		local x, y, name = e.x / win.scale, e.y / win.scale, BUTTONS[e.button]
		if not name then return end
		if win.csd and e.down and name == "left" then
			local edge = edge_at(x, y, ui.w, ui.h)
			if edge then return win:begin_resize(edge) end
			if y < BAR and #input:at(x, y) == 0 then return win:begin_move() end
		end
		if e.down then input:down(x, y, name, { device = "mouse", shift = e.shift, ctrl = e.ctrl })
		elseif name == "left" then input:up(x, y) end
	end
	local function handle(e)
		--: is(e, windows.Event)
		if e.type == "close" then
			open = false
		elseif e.type == "resize" then
			ui:resize(win.w / win.scale, win.h / win.scale, win.scale)
		elseif e.type == "decoration" then
			frame:wrote("")
		elseif e.type == "focus" then
			ui:set_active(e.focused)
			if not e.focused then o.paused() end
		elseif e.type == "pointer_move" then
			input:move(e.x / win.scale, e.y / win.scale)
			show_cursor()
		elseif e.type == "pointer_leave" then
			input:leave()
		elseif e.type == "pointer_button" then
			button(e)
		elseif e.type == "scroll" then
			local steps = e.steps_y
			input:wheel(e.x / win.scale, e.y / win.scale, steps and steps * STEP or e.dy / win.scale)
		elseif e.type == "key" then
			input:key({ key = e.key, text = e.text, shift = e.shift, ctrl = e.ctrl, alt = e.alt, super = e.super,
				again = e["repeat"] or false })
		elseif e.type == "ime" then
			local field = input:field()
			if field then
				field.editor:ime(update_of(e))
				field:touched()
			end
		else
			-- A frame can be drawn again, or a resize follows.
		end
	end
	local function show()
		ui:update()
		if ui.hub.stale and win:ready() then
			local surface = win:buffer()
			if surface then
				local rects = ui:draw(surface)
				win:present(rects)
				-- Another element may lie under the pointer now.
				input:hover()
				show_cursor()
			end
		end
		for _, message in ipairs(ui:take_errors()) do o.log(message) end
		local field, x, y = input:field()
		win:set_text_input(field and field.editor:text_input(x * win.scale, y * win.scale, win.scale) or nil)
	end
	while open do
		show()
		-- What hovering changed is drawn with the next frame, which an event announces.
		for _, e in ipairs(win:poll(ui.hub.stale and win:ready() and 0 or -1)) do handle(e) end
	end
	o.paused()
	win:close()
	return true
end

return M
