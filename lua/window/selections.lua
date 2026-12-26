-- What goes from program to program: the clipboard, on some systems also the primary selection (what middle click pastes), and what is dragged. All are the
-- same: somebody offers something in several types, and somebody else reads one of them. Types are MIME types on every system; its impl knows what they are there.
--
--   selections.text(text) -> an Offered of it. text_type(types) -> the best type of a text among those, or nil
--   selections.read_text(given, fn): fn(text or nil), from within the window's poll
local latin1 = require("window.latin1")

-- What somebody here offers. types: MIME types, the best first. write(type, give): give(bytes) is called once, now or later; nil if there
-- is nothing after all. ended(is_taken): only of what is dragged: it was let go somewhere, or nowhere.
--: Offered = { types = List(String), write = Function({ String, Function({ Optional(String) }, {}) }, {}), ended = Optional(Function({ Boolean }, {})) }
-- What is given from anywhere. read(type, fn): fn(bytes or nil) from within poll.
-- Only of what is dragged: take(type) says that it would be taken here, as that type; nil: it wouldn't. done(): all that was wanted is read.
--: Given = { types = Map(String, Boolean), read = Function({ String, Function({ Optional(String) }, {}) }, {}), take = Function({ Optional(String) }, {}), done = Function({}, {}) }


local M = {}

-- The text types offered and asked for, best first; STRING is Latin-1.
local TEXT_TYPES = { "text/plain;charset=utf-8", "UTF8_STRING", "text/plain", "TEXT", "STRING" }

-- A text, in all the types that programs ask for.
local function text_of(text)
	--: is(text, String)
	return { types = TEXT_TYPES, write = function(mime, give) give(mime == "STRING" and latin1.from_utf8(text) or text) end }
end
--: is_function(text_of, { String }, { Offered })

-- The best text type among those, or nil.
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
