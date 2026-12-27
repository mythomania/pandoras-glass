-- Data exchange between programs: the clipboard, on some systems the primary selection (pasted with a middle click), and drag and drop. All work the same way: one program offers
-- something in several types, and another reads one of them. Types are MIME types on every system; implementations convert them.
--
--   selections.text(text) -> an Offered of it. text_type(types) -> the best text type among those, or nil
--   selections.read_text(given, fn): fn(text or nil), from within the window's poll
--   selections.from_here(offered, later) -> a Given of something that this program offers. later(fn): calls fn afterwards
local latin1 = require("window.latin1")

-- Offered by this program. types: MIME types, the best first. write(type, give): must call give(bytes) once, now or later; nil if the data isn't available
-- after all. ended(is_taken, is_let_go): of a drag: it's over, and whether anything accepted it. is_let_go: it was let go where nothing is; only desktops that tell say so (Hyprland), on
-- others that ends like a drag that was canceled. On the clipboard: something else is there now.
-- can_move: of a drag of files: other programs may move them if the person asks for that. nil: they may only copy.
-- keeps: the types from which the others can be produced again, for a clipboard history; nil: all of them.
--: Offered = { types = List(String), write = Function({ String, Function({ Optional(String) }, {}) }, {}), ended = Optional(Function({ Boolean, Boolean }, {})), can_move = Optional(Boolean), keeps = Optional(List(String)) }
-- Received from any program. read(type, fn): fn(bytes or nil) from within poll.
-- read_part(type, most, fn) -> stop: the same, but fn(nil) as soon as there are more than `most` bytes; not called after stop(). nil: not supported here.
-- Only for drags: take(type): it would be accepted here, as that type; nil: it wouldn't. done(): everything needed has been read.
-- keys() -> the modifiers held, at the drop those held then, or nil if the desktop doesn't tell; nil: not supported here. can_move() -> whether the program it's from allows moving.
-- shows(verb): "copy", "move" or "link", for the pointer, where the program under it decides about that.
--: Keys = { ctrl = Boolean, shift = Boolean, alt = Boolean }
--: Given = { keys = Optional(Function({}, { Optional(Keys) })), can_move = Optional(Function({}, { Boolean })), shows = Optional(Function({ String }, {})), read_part = Optional(Function({ String, Number, Function({ Optional(String) }, {}) }, { Function({}, {}) })), types = Map(String, Boolean), read = Function({ String, Function({ Optional(String) }, {}) }, {}), take = Function({ Optional(String) }, {}), done = Function({}, {}) }
--: Hear = Function({ Optional(Given) }, {})


local M = {}

-- The text types to offer and to request, best first; STRING is Latin-1.
local TEXT_TYPES = { "text/plain;charset=utf-8", "UTF8_STRING", "text/plain", "TEXT", "STRING" }

local function text_of(text)
	--: is(text, String)
	return { types = TEXT_TYPES, write = function(mime, give) give(mime == "STRING" and latin1.from_utf8(text) or text) end }
end
--: is_function(text_of, { String }, { Offered })

local function text_type(types)
	--: is(types, Map(String, Boolean))
	for _, t in ipairs(TEXT_TYPES) do
		if types[t] then return t end
	end
	return nil
end
--: is_function(text_type, { Map(String, Boolean) }, { Optional(String) })

local function read_text(given, fn)
	--: is(given, Given)
	--: is(fn, Function({ Optional(String) }, {}))
	local mime = text_type(given.types) or TEXT_TYPES[1] or ""
	given.read(mime, function(data)
		if data and mime == "STRING" then data = latin1.to_utf8(data) end
		fn(data)
	end)
end

local function nothing() end

function M.from_here(offered, later)
	--: is(offered, Offered)
	--: is(later, Function({ Function({}, {}) }, {}))
	local types = {} --: is(types, Map(String, Boolean))
	for _, mime in ipairs(offered.types) do types[mime] = true end
	return { types = types, read = function(mime, fn)
		if not types[mime] then return later(function() fn(nil) end) end
		offered.write(mime, function(bytes) later(function() fn(bytes) end) end)
	end, take = nothing, done = nothing }
end
--: is_function(M.from_here, { Offered, Function({ Function({}, {}) }, {}) }, { Given })

M.text, M.text_type, M.read_text = text_of, text_type, read_text

return M
