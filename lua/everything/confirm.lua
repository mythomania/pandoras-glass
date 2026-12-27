-- Asks before something that can't be undone, in a small window: a question, what will happen, and two buttons. Closing the window means no.
--
--   confirm.open(options, { question, about, yes, run }) -> nil, or why there's no window. yes: what the button says that does it, a verb. no: what the other says; nil: Cancel. run(): it was pressed.
--     is_destructive: "yes" is in the color `danger`
--     field: a line to type into, above the buttons: label; is_password: what is typed isn't shown. Enter in it is "yes". typed(text): called before run() with what it has
--     other: a third button for another way to go on: its text, run() when it was pressed, and is_destructive as for "yes"; nil: there are two
--     about: a text, or a function that is called again when something it reads changes. is_ready(): nil or false: "yes" can't be pressed yet, likewise. closed(): the window is gone, after run() if that was called
local bindings = require("ui.bindings")
local edged = require("ui.edged")
local elements = require("ui.elements")
local keeping = require("ui.kept")
local seens = require("everything.seen")
local shown = require("ui.shown")
local things = require("ui.things")
local ui_windows = require("ui.window")

local M = {}

--: Field = { label = String, is_password = Boolean }
--: Options = { now_ms = Optional(Function({}, { Number })), seen = Function({}, { seens.Seen }), bindings = bindings.Bound, windows = ui_windows.Windows, person = elements.Person, log = Function({ String }, {}) }
--: Other = {
--:   text = String,
--:   is_destructive = Optional(Boolean),
--:   run = Function({}, {}),
--: }
--: Asked = { field = Optional(Field), typed = Optional(Function({ String }, {})), other = Optional(Other), is_destructive = Optional(Boolean), is_ready = Optional(Function({}, { Boolean })), closed = Optional(Function({}, {})), question = String, about = OneOf(String, Function({}, { String })), yes = String, no = Optional(String), run = Function({}, {}) }

local WIDE, HIGH = 460, 290

function M.open(o, asked)
	--: is(o, Options); is(asked, Asked)
	local opened, is_over = nil, false --: is(opened, Optional(ui_windows.Opened))
	-- Once, however it ends: by a button, a key, or from outside.
	local function over(is_agreed, run)
		--: is(is_agreed, Boolean); is(run, Optional(Function({}, {})))
		if is_over then return end
		is_over = true
		if opened then opened.close() end
		if run then run() elseif is_agreed then asked.run() end
		if asked.closed then asked.closed() end
	end
	local function finish() over(false) end
	local kept = keeping.new(nil)
	local wanted, now_ms = asked.field, o.now_ms
	local field = wanted and now_ms and kept:field("answer", { password = wanted.is_password, now_ms = now_ms }) or nil
	-- Typing goes there from the start.
	if field then field:ask() end
	local function agree()
		local typed = asked.typed
		if field and typed then typed(field:text()) end
		over(true)
	end
	local window, why = o.windows:open({ title = asked.question, person = o.person, kept = kept, bare = true, floats = true, size = function() return WIDE, HIGH end, min_w = 280, min_h = 120,
		edge = edged(function()
			local seen = o.seen()
			return seen.line, seen.round.window
		end), frame = function(root) return root end, paused = function() end, log = o.log, root = shown.new({ person = o.person, kept = kept, page = function()
			local about, is_ready, other = asked.about, asked.is_ready, asked.other
			local buttons = {
				{ kind = "button", key = "no", text = asked.no or "Cancel", press = finish },
				{ kind = "button", key = "yes", states = asked.is_destructive and { "destructive" } or nil, text = asked.yes, off = is_ready ~= nil and not is_ready(), press = function()
					agree()
				end },
			} --: is(buttons, List(things.Thing))
			if other then buttons[3] = { kind = "button", key = "other", states = other.is_destructive and { "destructive" } or nil, text = other.text, press = function() over(true, other.run) end } end
			local children = {
				{ kind = "heading", key = "question", text = asked.question },
				{ kind = "text", key = "about", text = type(about) == "string" and about or type(about) ~= "string" and about() or "" },
			} --: is(children, List(things.Thing))
			if field and wanted then children[3] = { kind = "field", key = "answer", label = wanted.label, field = field, done = function(how) if how == "enter" then agree() end end } end
			children[#children + 1] = { kind = "group", key = "buttons", look = { lay = { kind = "across", gap = 0.5 } }, children = buttons }
			return { title = asked.question, look = o.seen().table(1), top = {}, main = { kind = "group", key = "all", look = { across = 1, down = 1, lay = { kind = "down", gap = 0.75 } }, children = children } }
		end, pictures = function() return nil end }),
		with = function()
			return { event = function(e)
				if e.type ~= "key" then return false end
				local name = bindings.of_key({ key = e.key, text = e.text, shift = e.shift, ctrl = e.ctrl, alt = e.alt, super = e.super, again = e["repeat"] or false, time = e.time })
				return name ~= nil and bindings.run(o.bindings, { ["palette close"] = bindings.does(finish) }, "palette", name, true, { x = nil, y = nil, is_held = false, on = nil })
			end, after = function() end, show = function() end, is_drawn = function() return true end, next_ms = function() return nil end, close = function() end, field = function() return nil, 0, 0, nil end }
		end, closed = finish })
	if not window then
		finish()
		return why or "there is no window"
	end
	opened = window
	return nil
end
--: is_function(M.open, { Options, Asked }, { Optional(String) })

return M
