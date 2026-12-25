-- A window with shapes, text in several scripts and a text field that takes
-- typing, input methods, the clipboard and scrolling. It is started by
-- examples/run.lua, which calls what this returns with linux.lua's sys, the fonts
-- for its text, and where to report what goes wrong.
local display_list = require("draw.list")
local edits = require("text.edit")
local editor = require("text.editor")
local layout = require("text.layout")
local images = require("text.glyphs")
local raster = require("draw.raster")
local region = require("draw.region")
local text_input = require("window.text_input")
local windows = require("window.window")

--: extends(layout.Layout, display_list.Layout)
--: extends(layout.Rect, display_list.Rect)

local BACKGROUND, PANEL, BORDER, TEXT, ACCENT = 0xff1e2127, 0xff282c34, 0xff4b5263, 0xffe6e6e6, 0xff61afef
local SELECTION, SELECTED = 0xff3e6fb0, 0xffffffff
local PAD, BAR, EDGE, SIZE = 16, 32, 6, 18

--: Wanted = { title = String, width = Number, height = Number, min_width = Optional(Number), min_height = Optional(Number) }
--: System = { now_ms = Function({}, { Number }), glyphs = images.M, open_window = Function({ Wanted }, { Optional(windows.Window), Optional(String) }) }

local function run(sys, fonts, log)
	--: is(sys, System)
	--: is(fonts, layout.Fonts)
	--: is(log, Function({ String }, {}))
	local style = { fonts = fonts, size = SIZE }
	--: is(style, layout.Wanted)

	local opened, why = sys.open_window({ title = "Example", width = 720, height = 640, min_width = 320, min_height = 480 })
	if not opened then return log(why or "there is no window") end
	local win = opened
	--: is(win, windows.Window)

	local samples = layout.new(table.concat({
		"Latin: The quick brown fox — ﬁne, naïve, Tiếng Việt",
		"Ελληνικά · Русский · ქართული · Հայերեն",
		"العربية: مرحبا بالعالم 123",
		"עברית: שלום עולם",
		"हिन्दी: नमस्ते दुनिया · ไทย: สวัสดีชาวโลก",
		"日本語: こんにちは世界 · 中文: 你好，世界 · 한국어: 안녕하세요",
		"Emoji: 😀 👩‍👩‍👧 🇯🇵 ❤️",
	}, "\n"), style)

	local field = editor.new(edits.new({ multiline = true, now_ms = sys.now_ms }), style)
	local box = { x = 0, y = 0, w = 0, h = 0 } -- the text field's text, logical pixels
	local scroll, focused, pointer_x, pointer_y = 0, false, 0, 0
	local last_press, presses = { at = -1000, x = 0, y = 0, held = false }, 0
	local status = layout.new("", style)

	local PAGE, FIELD, STATUS = 1, 2, 3
	local dirty = { true, true, true }
	--: is(dirty, Map(Number, Boolean))

	local function top() return win.csd and BAR or 0 end

	local function arrange()
		local w, h = win.w / win.scale, win.h / win.scale
		samples:set_width(w - 2 * PAD)
		local y = top() + 90 + samples.height + PAD
		box = { x = PAD + 8, y = y + 8, w = math.max(1, w - 2 * PAD - 16), h = math.max(40, h - y - PAD - 40) }
		field:set_width(box.w)
	end

	local function clamp_scroll()
		scroll = math.max(0, math.min(scroll, field.layout.height - box.h))
	end

	local function reveal_caret()
		local _, y, h = field:caret_rect()
		if y and h then scroll = math.max(math.min(scroll, y), y + h - box.h) end
		clamp_scroll()
	end

	local function draw_page(list)
		--: is(list, display_list.DisplayList)
		local w, h = win.w / win.scale, win.h / win.scale
		list:fill(0, 0, w, h, BACKGROUND)
		local y = top()
		if win.csd then
			list:fill(0, 0, w, BAR, PANEL)
			list:text(layout.new("Example", style), PAD, 3, TEXT)
			list:stroke({ w - 22, 10, w - 10, 22 }, 2, TEXT)
			list:stroke({ w - 10, 10, w - 22, 22 }, 2, TEXT)
		end
		list:fill(PAD, y + PAD, 60, 60, 0xffe06c75)
		list:fill(PAD + 30, y + PAD + 30, 40, 40, 0x8098c379)
		list:round_rect(PAD + 90, y + PAD, 100, 60, 14, PANEL, 3, ACCENT)
		list:round_rect(PAD + 210, y + PAD, 60, 60, 30, 0xffe5c07b)
		local wave = {}
		for i = 0, 60 do
			wave[2 * i + 1], wave[2 * i + 2] = PAD + 290 + i * 2, y + PAD + 30 + 25 * math.sin(i / 5)
		end
		list:stroke(wave, 4, 0xffc678dd)
		list:stroke({ PAD + 430, y + PAD + 30, PAD + 430, y + PAD + 30 }, 16, ACCENT)
		list:text(samples, PAD, y + 90, TEXT)
		list:round_rect(box.x - 8, box.y - 8, box.w + 16, box.h + 16, 8, PANEL, focused and 2 or 1, focused and ACCENT or BORDER)
	end

	local function draw_field(list)
		--: is(list, display_list.DisplayList)
		list:fill(box.x, box.y, box.w, box.h, PANEL)
		local shown = field:visible(scroll, scroll + box.h)
		local x, y = box.x, box.y - scroll
		for _, r in ipairs(shown.selection) do list:fill(x + r.x, y + r.y, r.w, r.h, SELECTION) end
		for i = shown.first, shown.last do
			local line, over = field.layout.lines[i], {}
			if not line then break end
			--: is(over, List(display_list.Rect))
			for _, r in ipairs(shown.selection) do
				if r.line == i then over[#over + 1] = { x = r.x - line.x, y = 0, w = r.w, h = r.h } end
			end
			list:text_line(field.layout, line, x + line.x, y + line.top, TEXT, { color = SELECTED, rects = over })
		end
		for _, r in ipairs(shown.underline) do list:fill(x + r.x, y + r.y + r.h - 3, r.w, 1, TEXT) end
		for _, r in ipairs(shown.highlight) do list:fill(x + r.x, y + r.y + r.h - 4, r.w, 3, TEXT) end
		local cx, cy, ch = field:caret_rect()
		if cx and cy and ch and focused then list:fill(x + cx, y + cy, 1, ch, ACCENT) end
	end

	local function device(x, y, w, h)
		local s = win.scale
		return { math.max(0, math.floor(x * s)), math.max(0, math.floor(y * s)), math.min(win.w, math.ceil((x + w) * s)),
			math.min(win.h, math.ceil((y + h) * s)) }
	end
	--: is_function(device, { Number, Number, Number, Number }, { region.Rect })

	local function draw(surface)
		--: is(surface, raster.Surface)
		local rects = {}
		--: is(rects, List(region.Rect))
		local function part(r, record)
			--: is(r, region.Rect)
			--: is(record, Function({ display_list.DisplayList }, {}))
			local list = display_list.new()
			record(list)
			raster.clip(surface, r[1], r[2], r[3], r[4])
			list:replay(surface, 0, 0, win.scale, sys.glyphs)
			raster.clip(surface, 0, 0, win.w, win.h)
			rects[#rects + 1] = r
		end
		local w, h = win.w / win.scale, win.h / win.scale
		if dirty[PAGE] then part(device(0, 0, w, h), draw_page) end
		if dirty[PAGE] or dirty[FIELD] then part(device(box.x, box.y, box.w, box.h), draw_field) end
		if dirty[PAGE] or dirty[STATUS] then
			part(device(0, h - 40, w, 40), function(list)
				list:fill(0, h - 40, w, 40, BACKGROUND)
				list:text(status, PAD, h - 34, BORDER)
			end)
		end
		dirty = {}
		win:present(rects)
	end

	local function say(text)
		--: is(text, String)
		status = layout.new(text, style)
		dirty[STATUS] = true
	end

	local function edited()
		reveal_caret()
		dirty[FIELD] = true
	end

	local function tell_input_method()
		if not focused then return win:set_text_input(nil) end
		local on = field:text_input(box.x * win.scale, (box.y - scroll) * win.scale, win.scale)
		local r = on.rect
		win:set_text_input({ text = on.text, cursor = on.cursor, anchor = on.anchor, multiline = on.multiline, purpose = on.purpose,
			rect = { x = r.x, y = r.y, w = r.w, h = r.h } })
	end

	local function copy(which)
		--: is(which, String)
		local text = field.on:selected_text()
		if text then win:set_clipboard(which, text) end
	end

	local function paste(which)
		--: is(which, String)
		win:get_clipboard(which, function(text)
			if not text then return end
			field.on:paste(text)
			edited()
		end)
	end

	--: Move = Function({ Boolean }, {})
	local MOVES = {
		left = function(extend) field:move_left(extend) end,
		right = function(extend) field:move_right(extend) end,
		home = function(extend) field:move_line_start(extend) end,
		["end"] = function(extend) field:move_line_end(extend) end,
	}
	--: is(MOVES, Map(String, Move))
	local CTRL_MOVES = {
		left = function(extend) field:move_word_left(extend) end,
		right = function(extend) field:move_word_right(extend) end,
		home = function(extend) field:move_start(extend) end,
		["end"] = function(extend) field:move_end(extend) end,
	}
	--: is(CTRL_MOVES, Map(String, Move))

	local function line_height()
		local line = field.layout.lines[1]
		return line and line.height or SIZE
	end

	local function key(e)
		--: is(e, windows.Key)
		local move = (e.ctrl and CTRL_MOVES or MOVES)[e.key or ""]
		if move then
			move(e.shift)
		elseif e.key == "up" or e.key == "down" then
			field:move_lines(e.key == "up" and -1 or 1, e.shift)
		elseif e.key == "page_up" or e.key == "page_down" then
			local lines = math.max(1, math.floor(box.h / line_height()) - 1)
			field:move_lines(e.key == "page_up" and -lines or lines, e.shift)
		elseif e.key == "backspace" or e.key == "delete" then
			field:delete(e.key == "delete" and 1 or -1, e.ctrl and "word" or "char")
		elseif e.key == "enter" then
			field.on:paste("\n")
		elseif e.ctrl and e.key == "a" then
			field.on:select_all()
		elseif e.ctrl and e.key == "c" then
			copy("clipboard")
		elseif e.ctrl and e.key == "x" then
			copy("clipboard")
			if field.on:selected_text() then field:delete(-1, "char") end
		elseif e.ctrl and e.key == "v" then
			paste("clipboard")
		elseif e.ctrl and e.key == "z" then
			if e.shift then field.on:redo() else field.on:undo() end
		elseif e.text and not e.ctrl and not e.alt and not e.super then
			field.on:type(e.text)
		else
			return
		end
		edited()
		if e.shift then copy("primary") end
	end

	-- The window's edge under the pointer, where the program draws its own.
	local function edge_at(x, y)
		--: is(x, Number)
		--: is(y, Number)
		if not win.csd then return nil end
		local w, h = win.w / win.scale, win.h / win.scale
		local name = (y < EDGE and "n" or y >= h - EDGE and "s" or "") .. (x < EDGE and "w" or x >= w - EDGE and "e" or "")
		return name ~= "" and name or nil
	end

	local function in_box(x, y)
		--: is(x, Number)
		--: is(y, Number)
		return x >= box.x and y >= box.y and x < box.x + box.w and y < box.y + box.h
	end

	local open = true
	local UNITS = { "char", "word", "paragraph" }
	--: is(UNITS, List(String))

	local function moved(e)
		--: is(e, windows.PointerMove)
		pointer_x, pointer_y = e.x / win.scale, e.y / win.scale
		local edge = edge_at(pointer_x, pointer_y)
		win:set_cursor(edge and edge .. "_resize" or in_box(pointer_x, pointer_y) and "text" or "default")
		if last_press.held then
			field:drag(pointer_x - box.x, pointer_y - box.y + scroll)
			edited()
		end
	end

	local function pressed(e)
		--: is(e, windows.PointerButton)
		local x, y = e.x / win.scale, e.y / win.scale
		if not e.down then
			if last_press.held then copy("primary") end
			last_press.held = false
			return
		end
		local edge = edge_at(x, y)
		if e.button == 1 and edge then
			win:begin_resize(edge)
		elseif e.button == 1 and y < top() then
			if x >= win.w / win.scale - BAR then open = false else win:begin_move() end
		elseif in_box(x, y) then
			local now = sys.now_ms()
			local again = now - last_press.at < 400 and math.abs(x - last_press.x) < 4 and math.abs(y - last_press.y) < 4
			presses = again and presses % 3 + 1 or 1
			last_press = { at = now, x = x, y = y, held = e.button == 1 }
			field:press(x - box.x, y - box.y + scroll, UNITS[presses] or "char", e.shift)
			if e.button == 2 then paste("primary") end
			edited()
		end
	end

	local function scrolled(e)
		--: is(e, windows.Scroll)
		local steps = e.steps_y
		scroll = scroll + (steps and steps * 3 * line_height() or e.dy / win.scale)
		clamp_scroll()
		say(("scroll: %.1f, %.1f px, %s steps"):format(e.dx, e.dy, steps and tostring(steps) or "no"))
		dirty[FIELD] = true
	end

	-- The editor's own tables for what an input method says.
	local function composed(e)
		--: is(e, text_input.Event)
		local preedit, deleted, clauses = e.preedit, e.delete, {}
		--: is(clauses, List(editor.Clause))
		for _, part in ipairs(preedit and preedit.segments or {}) do
			clauses[#clauses + 1] = { start = part.start, finish = part.finish, style = part.style }
		end
		local update = { commit = e.commit, delete = deleted and { before = deleted.before, after = deleted.after },
			preedit = preedit and { text = preedit.text, cursor_begin = preedit.cursor_begin, segments = clauses } }
		--: is(update, editor.Update)
		field:ime(update)
		edited()
	end

	local function handle(e)
		--: is(e, windows.Event)
		if e.type == "close" then
			open = false
		elseif e.type == "resize" or e.type == "decoration" then
			arrange()
			reveal_caret()
			dirty[PAGE] = true
		elseif e.type == "focus" then
			focused = e.focused
			if not focused then field:drop_preedit() end
			dirty[PAGE] = true
		elseif e.type == "pointer_move" then moved(e)
		elseif e.type == "pointer_button" then pressed(e)
		elseif e.type == "scroll" then scrolled(e)
		elseif e.type == "key" then
			local text = e.text
			say(("key: %s, text: %s"):format(e.key or "none", text and text:gsub("%c", "?") or "none"))
			key(e)
		elseif e.type == "ime" then composed(e)
		else
			-- A frame can be drawn again, or the pointer left.
		end
	end

	arrange()
	while open do
		local surface = nil
		--: is(surface, Optional(raster.Surface))
		if next(dirty) and win:ready() then surface = win:buffer() end
		if surface then draw(surface) end
		for _, e in ipairs(win:poll(-1)) do handle(e) end
		tell_input_method()
	end
	win:close()
	local dead = win.dead
	if dead and dead ~= "closed" then log(dead) end
end

return run
