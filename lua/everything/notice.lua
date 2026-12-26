-- A message in its own small window, for when there's no window to show it next to. It closes on a click, with the shortcut that closes the command palette, and after some time.
--
--   notice.open(options, text, clicked) -> close, or nil and why no window could be opened. clicked: nil: the message is about something in progress, and stays until close() is called
local bindings = require("ui.bindings")
local edged = require("ui.edged")
local elements = require("ui.elements")
local keeping = require("ui.kept")
local seens = require("everything.seen")
local shown = require("ui.shown")
local ui_windows = require("ui.window")

local M = {}

--: Options = { seen = Function({}, { seens.Seen }), bindings = bindings.Bound, windows = ui_windows.Windows, person = elements.Person, now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Number }, {}), log = Function({ String }, {}) }

-- The assumed maximum average width of a letter, the padding, and the height with one line and of each further line, in logical pixels.
local LETTER, AROUND, MOST_WIDE, HIGH, LINE = 10, 64, 720, 72, 26
-- The usual average width of a letter, for how many lines a text takes.
local USUAL = 8.5
local STAYS_MS = 10000

function M.open(o, text, clicked)
	--: is(o, Options); is(text, String); is(clicked, Optional(Function({}, {})))
	local opened, is_over = nil, false --: is(opened, Optional(ui_windows.Opened))
	local function finish()
		if opened and not is_over then opened.close() end
		is_over = true
	end
	--: is_function(finish, {}, {})
	-- The window has to be as high as the text when that wraps: nothing in it scrolls. A long word, such as a path, can break a line early, which the last line is for.
	local wide, lines = 0, 0
	for part in (text .. "\n"):gmatch("([^\n]*)\n") do
		local own = #part * LETTER
		wide, lines = math.max(wide, own), lines + math.max(1, math.ceil(#part * USUAL / (MOST_WIDE - AROUND)))
	end
	if lines > 1 then lines = lines + 1 end
	local kept = keeping.new(nil)
	local window, why = o.windows:open({ title = "Everything", person = o.person, kept = kept, bare = true, floats = true, size = function() return math.min(MOST_WIDE, wide + AROUND), HIGH + (lines - 1) * LINE end, min_w = 120, min_h = 32,
		edge = edged(function()
			local seen = o.seen()
			return seen.line, seen.round.window
		end), frame = function(root) return root end, paused = function() end, log = o.log, root = shown.new({ person = o.person, kept = kept, page = function()
			return { title = "Everything", look = o.seen().unknown, top = {}, main = { kind = "button", key = "go", text = text, press = function()
				if clicked then clicked() end
				finish()
			end } }
		end, pictures = function() return nil end }),
		with = function()
			return { event = function(e)
				if e.type ~= "key" then return false end
				local name = bindings.of_key({ key = e.key, text = e.text, shift = e.shift, ctrl = e.ctrl, alt = e.alt, super = e.super, again = e["repeat"] or false, time = e.time })
				return name ~= nil and bindings.run(o.bindings, { ["palette close"] = bindings.does(finish) }, "palette", name, true, { x = nil, y = nil, is_held = false, on = nil })
			end, after = function() end, show = function() end, is_drawn = function() return true end, next_ms = function() return nil end, close = function() end, field = function() return nil, 0, 0, nil end }
		end, closed = function() is_over = true end })
	if not window then return nil, why or "there is no window" end
	opened = window
	if clicked then o.wake(finish, o.now_ms() + STAYS_MS) end
	return finish
end
--: is_function(M.open, { Options, String, Optional(Function({}, {})) }, { Optional(Function({}, {})), Optional(String) })

return M
