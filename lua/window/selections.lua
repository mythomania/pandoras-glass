-- Data exchange between programs: the clipboard, on some systems the primary selection (pasted with a middle click), and drag and drop. All work the same way: one program offers
-- something in several types, and another reads one of them. Types are MIME types on every system; implementations convert them.
--
--   selections.text(text) -> an Offered of it. text_type(types) -> the best text type among those, or nil
--   selections.read_text(given, fn): fn(text or nil), from within the window's poll
local latin1 = require("window.latin1")

-- Offered by this program. types: MIME types, the best first. write(type, give): must call give(bytes) once, now or later; nil if the data isn't available
-- after all. ended(is_taken): of a drag: it was dropped, and whether anything accepted it. On the clipboard: something else is there now.
--: Offered = { types = List(String), write = Function({ String, Function({ Optional(String) }, {}) }, {}), ended = Optional(Function({ Boolean }, {})) }
-- Received from any program. read(type, fn): fn(bytes or nil) from within poll.
-- Only for drags: take(type): it would be accepted here, as that type; nil: it wouldn't. done(): everything needed has been read.
--: Given = { types = Map(String, Boolean), read = Function({ String, Function({ Optional(String) }, {}) }, {}), take = Function({ Optional(String) }, {}), done = Function({}, {}) }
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

M.text, M.text_type, M.read_text = text_of, text_type, read_text

return M
