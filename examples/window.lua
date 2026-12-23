-- A window with shapes, text in several scripts and a text field that takes
-- typing, input methods, the clipboard and scrolling.
--
--   bin/luajit examples/window.lua
local root = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/.."
package.path = root .. "/lua/?.lua"

local display_list = require("draw.list")
local editor = require("text.editor")
local layout = require("text.layout")
local raster = require("draw.raster")

local cache_home = os.getenv("XDG_CACHE_HOME") or os.getenv("HOME") .. "/.cache"
local sys = require("linux")({
	root = root, app_id = "org.example.Window", shm_name = "example-window",
	font_cache = cache_home .. "/example-window/fonts",
	log = function(message) io.stderr:write(message, "\n") end,
})

local BACKGROUND, PANEL, BORDER, TEXT, ACCENT = 0xff1e2127, 0xff282c34, 0xff4b5263, 0xffe6e6e6, 0xff61afef
local SELECTION, SELECTED = 0xff3e6fb0, 0xffffffff
local PAD, BAR, EDGE, SIZE = 16, 32, 6, 18

local face = assert(sys.fonts.face(root .. "/data/fonts/MPLUS1p-Regular.ttf"))
local style = { fonts = sys.fonts.list({ face }, { system = true }), size = SIZE }

local win = assert(sys.open_window({ title = "Example", width = 720, height = 640, min_width = 320, min_height = 480 }))

local samples = layout.new(table.concat({
	"Latin: The quick brown fox — ﬁne, naïve, Tiếng Việt",
	"Ελληνικά · Русский · ქართული · Հայերեն",
	"العربية: مرحبا بالعالم 123",
	"עברית: שלום עולם",
	"हिन्दी: नमस्ते दुनिया · ไทย: สวัสดีชาวโลก",
	"日本語: こんにちは世界 · 中文: 你好，世界 · 한국어: 안녕하세요",
	"Emoji: 😀 👩‍👩‍👧 🇯🇵 ❤️",
}, "\n"), style)

local field = editor.new({ style = style, multiline = true, now_ms = sys.now_ms })
local box = {} -- the text field's text, logical pixels
local scroll, focused, pointer_x, pointer_y = 0, false, 0, 0
local last_press, presses = { at = -1000 }, 0
local status = layout.new("", style)

local PAGE, FIELD, STATUS = 1, 2, 3
local dirty = { true, true, true }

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
	if y then scroll = math.max(math.min(scroll, y), y + h - box.h) end
	clamp_scroll()
end

local function draw_page(list)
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
	list:fill(box.x, box.y, box.w, box.h, PANEL)
	local shown = field:visible(scroll, scroll + box.h)
	local x, y = box.x, box.y - scroll
	for _, r in ipairs(shown.selection) do list:fill(x + r.x, y + r.y, r.w, r.h, SELECTION) end
	for i = shown.first, shown.last do
		local line = field.layout.lines[i]
		local over = {}
		for _, r in ipairs(shown.selection) do
			if r.line == i then over[#over + 1] = { x = r.x - line.x, y = 0, w = r.w, h = r.h } end
		end
		list:text_line(field.layout, line, x + line.x, y + line.top, TEXT, { color = SELECTED, rects = over })
	end
	for _, r in ipairs(shown.underline) do list:fill(x + r.x, y + r.y + r.h - 3, r.w, 1, TEXT) end
	for _, r in ipairs(shown.highlight) do list:fill(x + r.x, y + r.y + r.h - 4, r.w, 3, TEXT) end
	local cx, cy, ch = field:caret_rect()
	if cx and focused then list:fill(x + cx, y + cy, 1, ch, ACCENT) end
end

local function device(x, y, w, h)
	local s = win.scale
	return { math.max(0, math.floor(x * s)), math.max(0, math.floor(y * s)), math.min(win.w, math.ceil((x + w) * s)),
		math.min(win.h, math.ceil((y + h) * s)) }
end

local function draw(surface)
	local rects = {}
	local function part(r, record)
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

local function say(...)
	status = layout.new(string.format(...), style)
	dirty[STATUS] = true
end

local function edited()
	reveal_caret()
	dirty[FIELD] = true
end

local function tell_input_method()
	if not focused then return win:set_text_input(nil) end
	win:set_text_input(field:text_input(box.x * win.scale, (box.y - scroll) * win.scale, win.scale))
end

local function copy(which)
	local text = field:selected_text()
	if text then win:set_clipboard(which, text) end
end

local function paste(which)
	win:get_clipboard(which, function(text)
		if not text then return end
		field:paste(text)
		edited()
	end)
end

local MOVES = { left = "move_left", right = "move_right", home = "move_line_start", ["end"] = "move_line_end" }
local CTRL_MOVES = { left = "move_word_left", right = "move_word_right", home = "move_start", ["end"] = "move_end" }

local function key(e)
	local move = (e.ctrl and CTRL_MOVES or MOVES)[e.key]
	if move then
		field[move](field, e.shift)
	elseif e.key == "up" or e.key == "down" then
		field:move_lines(e.key == "up" and -1 or 1, e.shift)
	elseif e.key == "page_up" or e.key == "page_down" then
		local lines = math.max(1, math.floor(box.h / field.layout.lines[1].height) - 1)
		field:move_lines(e.key == "page_up" and -lines or lines, e.shift)
	elseif e.key == "backspace" or e.key == "delete" then
		field:delete(e.key == "delete" and 1 or -1, e.ctrl and "word" or "char")
	elseif e.key == "enter" then
		field:paste("\n")
	elseif e.ctrl and e.key == "a" then
		field:select_all()
	elseif e.ctrl and e.key == "c" then
		copy("clipboard")
	elseif e.ctrl and e.key == "x" then
		copy("clipboard")
		if field:selected_text() then field:delete(-1, "char") end
	elseif e.ctrl and e.key == "v" then
		paste("clipboard")
	elseif e.ctrl and e.key == "z" then
		if e.shift then field:redo() else field:undo() end
	elseif e.text and not e.ctrl and not e.alt and not e.super then
		field:type(e.text)
	else
		return
	end
	edited()
	if e.shift then copy("primary") end
end

-- The window's edge under the pointer, where the program draws its own.
local function edge_at(x, y)
	if not win.csd then return nil end
	local w, h = win.w / win.scale, win.h / win.scale
	local name = (y < EDGE and "n" or y >= h - EDGE and "s" or "") .. (x < EDGE and "w" or x >= w - EDGE and "e" or "")
	return name ~= "" and name or nil
end

local function in_box(x, y) return x >= box.x and y >= box.y and x < box.x + box.w and y < box.y + box.h end

local open = true
local handlers = {}

function handlers.close() open = false end

function handlers.resize()
	arrange()
	reveal_caret()
	dirty[PAGE] = true
end
handlers.decoration = handlers.resize

function handlers.focus(e)
	focused = e.focused
	if not focused then field:drop_preedit() end
	dirty[PAGE] = true
end

function handlers.pointer_move(e)
	pointer_x, pointer_y = e.x / win.scale, e.y / win.scale
	local edge = edge_at(pointer_x, pointer_y)
	win:set_cursor(edge and edge .. "_resize" or in_box(pointer_x, pointer_y) and "text" or "default")
	if last_press.held then
		field:drag(pointer_x - box.x, pointer_y - box.y + scroll)
		edited()
	end
end

function handlers.pointer_button(e)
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
		field:press(x - box.x, y - box.y + scroll, ({ "char", "word", "paragraph" })[presses], e.shift)
		if e.button == 2 then paste("primary") end
		edited()
	end
end

function handlers.scroll(e)
	local lines = e.steps_y and e.steps_y * 3 * field.layout.lines[1].height
	scroll = scroll + (lines or e.dy / win.scale)
	clamp_scroll()
	say("scroll: %.1f, %.1f px, %s steps", e.dx, e.dy, tostring(e.steps_y))
	dirty[FIELD] = true
end

function handlers.key(e)
	say("key: %s, text: %s", tostring(e.key), e.text and e.text:gsub("%c", "?") or "none")
	key(e)
end

function handlers.ime(e)
	field:ime(e)
	edited()
end

arrange()
while open do
	if next(dirty) and win:ready() then draw(win:buffer()) end
	for _, e in ipairs(win:poll(-1)) do
		local handler = handlers[e.type]
		if handler then handler(e) end
	end
	tell_input_method()
end
win:close()
if win.dead and win.dead ~= "closed" then io.stderr:write(win.dead, "\n") end
