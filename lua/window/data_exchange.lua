-- Data exchange between programs: the clipboard, on some systems the primary selection (pasted with a middle click), and drag and drop. In
-- all of them, one program offers data in several types, and another reads one of these. The types are MIME types on every system; the
-- implementations convert them.
local latin1 = require("window.latin1")

-- Data that this program offers.
-- media_types: MIME types, the best first.
-- provide_data(media_type, callback): Must call callback(bytes) once, immediately or later, or callback(nil) if the data isn't available
--   anymore.
-- on_offer_ended(end_reason): The drag has ended, or the data in the clipboard was replaced.
-- allows_move: For dragged files: other programs may move them if the user asks for it. nil: they may only copy them.
-- media_types_to_store: The types from which a clipboard history can restore the others; nil: all types.
local DataSource = {} --: is_interface(DataSource)
DataSource.media_types = {} --: is_interface_field(DataSource.media_types, List(String))
function DataSource.provide_data(media_type, on_data)
	--: is(media_type, String); is(on_data, Function({ Optional(String) }, {}))
	--: returns()
end
DataSource.on_offer_ended = {} --: is_interface_field(DataSource.on_offer_ended, Optional(Function({ OfferEndReason }, {})))
DataSource.allows_move = {} --: is_interface_field(DataSource.allows_move, Optional(Boolean))
DataSource.media_types_to_store = {} --: is_interface_field(DataSource.media_types_to_store, Optional(List(String)))
-- "accepted": A window, of any program, has taken the dragged data.
-- "dropped outside": It was dropped where there is no window. Only some desktops report this; on others, the reason is "canceled".
--: OfferEndReason = OneOf("accepted", "canceled", "dropped outside", "replaced")
-- "primary": The selected text, which a middle click pastes. Not every system has it.
--: SelectionName = OneOf("clipboard", "primary")
--: PressedModifiers = { is_ctrl_pressed = Boolean, is_shift_pressed = Boolean, is_alt_pressed = Boolean, is_super_pressed = Boolean }
-- Data offered by any program. All callbacks run during the window's poll.
-- read(media_type, callback): Calls callback(bytes), or callback(nil) if it failed.
-- read_with_limit(media_type, max_byte_count, callback): Like read, but calls callback(nil) as soon as there is more data than that.
--   Returns a function that stops reading; the callback isn't called after that. nil if not supported.
-- The rest is only for drags:
-- set_accepted_type(media_type): Tells the source that the data would be accepted here as this type; nil: it wouldn't.
-- finish_reading(): Must be called after a drop, when everything needed was read.
-- get_pressed_modifiers(): Returns the modifiers that are pressed, or after a drop those that were pressed then. Returns nil if the desktop
--   doesn't provide them. nil if not supported.
-- is_move_allowed(): Returns whether the source allows moving the files.
-- set_drop_effect(effect): Sets the effect that the pointer shows, on systems where the program under the pointer determines it.
local DataOffer = {} --: is_interface(DataOffer)
DataOffer.media_types = {} --: is_interface_field(DataOffer.media_types, Map(String, Boolean))
function DataOffer.read(media_type, on_data)
	--: is(media_type, String); is(on_data, Function({ Optional(String) }, {}))
	--: returns()
end
DataOffer.read_with_limit = {} --: is_interface_field(DataOffer.read_with_limit, Optional(Function({ String, Number, Function({ Optional(String) }, {}) }, { Function({}, {}) })))
function DataOffer.set_accepted_type(media_type)
	--: is(media_type, Optional(String))
	--: returns()
end
function DataOffer.finish_reading()
	--: returns()
end
DataOffer.get_pressed_modifiers = {} --: is_interface_field(DataOffer.get_pressed_modifiers, Optional(Function({}, { Optional(PressedModifiers) })))
DataOffer.is_move_allowed = {} --: is_interface_field(DataOffer.is_move_allowed, Optional(Function({}, { Boolean })))
DataOffer.set_drop_effect = {} --: is_interface_field(DataOffer.set_drop_effect, Optional(Function({ DropEffect }, {})))
--: DropEffect = OneOf("copy", "move", "link")
--: DataOfferCallback = Function({ Optional(DataOffer) }, {})

local M = {}

-- The text types to offer and to request, the best first. STRING is Latin-1.
local TEXT_TYPES = { "text/plain;charset=utf-8", "UTF8_STRING", "text/plain", "TEXT", "STRING" }

local function create_text_source(text)
	--: is(text, String)
	--: returns(DataSource)
	return { media_types = TEXT_TYPES, provide_data = function(media_type, callback) callback(media_type == "STRING" and latin1.from_utf8(text) or text) end }
end

-- Returns the best text type in a set of types, or nil.
local function find_text_type(types)
	--: is(types, Map(String, Boolean))
	--: returns(Optional(String))
	for _, media_type in ipairs(TEXT_TYPES) do
		if types[media_type] then return media_type end
	end
	return nil
end

-- Calls callback(text), or callback(nil) if it failed, during the window's poll.
local function read_text(data_offer, callback)
	--: is(data_offer, DataOffer)
	--: is(callback, Function({ Optional(String) }, {}))
	--: returns()
	local media_type = find_text_type(data_offer.media_types) or TEXT_TYPES[1] or ""
	data_offer.read(media_type, function(bytes)
		if bytes and media_type == "STRING" then bytes = latin1.to_utf8(bytes) end
		callback(bytes)
	end)
end

local function do_nothing() end

-- Returns an offer of data that this program provides itself. schedule(callback): Calls the function later.
function M.create_local_offer(data_source, schedule)
	--: is(data_source, DataSource)
	--: is(schedule, Function({ Function({}, {}) }, {}))
	--: returns(DataOffer)
	local types = {} --: is(types, Map(String, Boolean))
	for _, media_type in ipairs(data_source.media_types) do types[media_type] = true end
	return { media_types = types, read = function(media_type, callback)
		if not types[media_type] then return schedule(function() callback(nil) end) end
		data_source.provide_data(media_type, function(bytes) schedule(function() callback(bytes) end) end)
	end, set_accepted_type = do_nothing, finish_reading = do_nothing }
end

M.create_text_source, M.find_text_type, M.read_text = create_text_source, find_text_type, read_text

M.DataSource = DataSource
M.DataOffer = DataOffer

return M
