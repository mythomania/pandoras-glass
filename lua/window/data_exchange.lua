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
--: DataSource = { types = List(String), write = Function({ String, Function({ Optional(String) }, {}) }, {}), on_offer_ended = Optional(Function({ Boolean, Boolean }, {})), allows_move = Optional(Boolean), types_to_store = Optional(List(String)) }
-- Received from any program. read(type, fn): fn(bytes or nil) from within poll.
-- read_part(type, most, fn) -> stop: the same, but fn(nil) as soon as there are more than `most` bytes; not called after stop(). nil: not supported here.
-- Only for drags: take(type): it would be accepted here, as that type; nil: it wouldn't. done(): everything needed has been read.
-- keys() -> the modifiers held, at the drop those held then, or nil if the desktop doesn't tell; nil: not supported here. can_move() -> whether the program it's from allows moving.
-- shows(verb): "copy", "move" or "link", for the pointer, where the program under it decides about that.
--: PressedModifiers = { ctrl = Boolean, shift = Boolean, alt = Boolean }
--: DataOffer = { get_pressed_modifiers = Optional(Function({}, { Optional(PressedModifiers) })), is_move_allowed = Optional(Function({}, { Boolean })), set_drop_effect = Optional(Function({ String }, {})), read_with_limit = Optional(Function({ String, Number, Function({ Optional(String) }, {}) }, { Function({}, {}) })), types = Map(String, Boolean), read = Function({ String, Function({ Optional(String) }, {}) }, {}), accept_type = Function({ Optional(String) }, {}), finish_reading = Function({}, {}) }
--: DataOfferCallback = Function({ Optional(DataOffer) }, {})


local M = {}

-- The text types to offer and to request, best first; STRING is Latin-1.
local TEXT_TYPES = { "text/plain;charset=utf-8", "UTF8_STRING", "text/plain", "TEXT", "STRING" }

local function create_text_source(text)
	--: is(text, String)
	--: returns(DataSource)
	return { types = TEXT_TYPES, write = function(media_type, callback) callback(media_type == "STRING" and latin1.from_utf8(text) or text) end }
end

local function find_text_type(types)
	--: is(types, Map(String, Boolean))
	--: returns(Optional(String))
	for _, media_type in ipairs(TEXT_TYPES) do
		if types[media_type] then return media_type end
	end
	return nil
end

local function read_text(data_offer, callback)
	--: is(data_offer, DataOffer)
	--: is(callback, Function({ Optional(String) }, {}))
	--: returns()
	local media_type = find_text_type(data_offer.types) or TEXT_TYPES[1] or ""
	data_offer.read(media_type, function(bytes)
		if bytes and media_type == "STRING" then bytes = latin1.to_utf8(bytes) end
		callback(bytes)
	end)
end

local function do_nothing() end

function M.create_local_offer(data_source, schedule)
	--: is(data_source, DataSource)
	--: is(schedule, Function({ Function({}, {}) }, {}))
	--: returns(DataOffer)
	local types = {} --: is(types, Map(String, Boolean))
	for _, media_type in ipairs(data_source.types) do types[media_type] = true end
	return { types = types, read = function(media_type, callback)
		if not types[media_type] then return schedule(function() callback(nil) end) end
		data_source.write(media_type, function(bytes) schedule(function() callback(bytes) end) end)
	end, accept_type = do_nothing, finish_reading = do_nothing }
end

M.create_text_source, M.find_text_type, M.read_text = create_text_source, find_text_type, read_text

return M
