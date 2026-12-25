-- Shows UIs in windows: turns a window's events into those of ui.input, and draws when something is different.
--
--   window.new(system, reader) -> windows; system: what linux.system gives. reader: ui.atspi's, or nil
--   windows:open(options) -> true, or nil and why there is none; also while they run. options: as below
--   windows:copy(text): to the clipboard, from the window that is being used
--   windows:run(): until the person has closed the last of them
local atspi = require("ui.atspi")
local changes = require("things.changes")
local editor = require("text.editor")
local elements = require("ui.elements")
local images = require("text.glyphs")
local inputs = require("ui.input")
local keeping = require("ui.kept")
local text_input = require("window.text_input")
local tree = require("ui.tree")
local typing = require("ui.typing")
local windows = require("window.window")


local ceil, huge, max, min = math.ceil, math.huge, math.max, math.min

local M = {}

--: Wanted = { title = String, width = Number, height = Number, min_width = Optional(Number), min_height = Optional(Number) }
--: System = { now_ms = Function({}, { Number }), glyphs = images.M, open_window = Function({ Wanted }, { Optional(windows.Window), Optional(String) }) }
-- frame(program, close): the program with a title bar, for compositors that draw none. A press on an element there of the
--   role "title bar" moves the window.
-- paused(): the person goes to another window: a good time to save. used(): something was done in it. closed(): the window is gone. log: told what goes wrong.
--: Options = { title = String, person = elements.Person, kept = keeping.Kept, root = Function({ String }, { elements.Element }), frame = Function({ elements.Element, Function({}, {}) }, { elements.Element }), paused = Function({}, {}), used = Optional(Function({}, {})), closed = Function({}, {}), log = Function({ String }, {}) }

-- How far a wheel step scrolls, logical pixels.
local STEP = 108
-- How near to its edge a window without borders of the compositor's is resized.
local EDGE = 6
local BUTTONS = { "left", "middle", "right" }
--: is(BUTTONS, List(String))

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

-- And the window's own for where text is typed.
local function field_of(on)
	--: is(on, editor.Input)
	local r = on.rect
	return { text = on.text, cursor = on.cursor, anchor = on.anchor, rect = { x = r.x, y = r.y, w = r.w, h = r.h },
		multiline = on.multiline, purpose = on.purpose }
end
--: is_function(field_of, { editor.Input }, { windows.Field })

-- show(): draws if there is something to draw. handle(events). waits: whether it has nothing left to draw.
--: Shown = { ui = tree.UI, win = windows.Window, show = Function({}, {}), handle = Function({ List(windows.Event) }, { Boolean }), waits = Function({}, { Boolean }), closed = Function({}, {}) }

local function open_one(system, o)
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
		if win.csd then
			local program = elements.part("program", o.root)
			program.key = nil
			return o.frame(program, close)
		end
		return o.root(given)
	end
	local ui = tree.new({ opens = true, person = o.person, glyphs = system.glyphs, kept = o.kept, root = root,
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
			local under = input:at(x, y)[1]
			local is = under and under.el.is
			if is and is.role == "title bar" then return win:begin_move() end
		end
		if e.down then input:down(x, y, name, { device = "mouse", shift = e.shift, ctrl = e.ctrl, time = e.time })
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
			local steps, across, shift, ctrl = e.steps_y, e.steps_x, win:modifiers()
			local dx, dy = across and across * STEP or e.dx / win.scale, steps and steps * STEP or e.dy / win.scale
			-- As in browsers.
			if shift and dx == 0 then dx, dy = dy, 0 end
			input:wheel(e.x / win.scale, e.y / win.scale, dy, dx, ctrl)
		elseif e.type == "key" then
			input:key({ key = e.key, text = e.text, shift = e.shift, ctrl = e.ctrl, alt = e.alt, super = e.super,
				again = e["repeat"] or false, time = e.time })
		elseif e.type == "ime" then
			local field = input:field()
			if field then
				typing.of(field):ime(update_of(e))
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
		win:set_text_input(field and field_of(typing.of(field):text_input(x * win.scale, y * win.scale, win.scale)) or nil)
	end
	local shown = { ui = ui, win = win, show = show, closed = o.closed,
		handle = function(events)
			for _, e in ipairs(events) do handle(e) end
			if #events > 0 and o.used then o.used() end
			return open
		end,
		-- What hovering changed is drawn with the next frame, which an event announces.
		waits = function() return not (ui.hub.stale and win:ready()) end }
	--: is(shown, Shown)
	return shown, nil
end
--: is_function(open_one, { System, Options }, { Optional(Shown), Optional(String) })

local Windows = {}
Windows.__index = Windows

function M.new(system, reader)
	--: is(system, System)
	--: is(reader, Optional(atspi.Reader))
	local all = {}
	--: is(all, List(Shown))
	return setmetatable({ system = system, reader = reader, all = all, used = nil }, Windows)
end

function Windows:open(o)
	--: is(o, Options)
	local shown, why = open_one(self.system, o)
	if not shown then return nil, why end
	self.all[#self.all + 1] = shown
	if self.reader then self.reader:add(shown.ui, o.title) end
	return true, nil
end
--: is_function(Windows.open, { Windows, Options }, { Optional(Boolean), Optional(String) })

function Windows:copy(text)
	--: is(text, String)
	local win = self.used
	if win then win:set_clipboard("clipboard", text) end
end

function Windows:run()
	while #self.all > 0 do
		local nexts, time = {}, self.system.now_ms()
		--: is(nexts, Map(Number, Number))
		for i, shown in ipairs(self.all) do nexts[i] = shown.ui.hub.kept:timers():run(time) end
		-- What one of them changed, another may show.
		for _, shown in ipairs(self.all) do shown.show() end
		if self.reader then self.reader:sync() end
		-- Waiting for one wakes up for the others too, but not for the times when they have something to do.
		local wait, now = -1, self.system.now_ms()
		for i, shown in ipairs(self.all) do
			local at, next_ms = shown.win:deadline(), nexts[i]
			if not shown.waits() then wait = 0 elseif at or next_ms then
				local left = max(0, ceil(min(at and at - now or huge, next_ms or huge)))
				wait = wait < 0 and left or min(wait, left)
			end
		end
		-- ipairs also comes to those that are opened meanwhile.
		local left = {}
		--: is(left, List(Shown))
		for i, shown in ipairs(self.all) do
			self.used = shown.win
			if shown.handle(shown.win:poll(i == 1 and wait or 0)) then
				left[#left + 1] = shown
			else
				if self.reader then self.reader:remove(shown.ui) end
				shown.closed()
				shown.win:close()
			end
		end
		self.all = left
	end
end

M.Windows = Windows

return M
