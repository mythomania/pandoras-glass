-- The clipboard of the whole desktop, for a program that has to know about every copy and to put something back without a window. Its implementations are wayland.data_exchange (data control) and
-- x11.clipboard, which linux.clipboards chooses from.
--
--   SystemClipboard: follow(hear): hear(change) is called with the current state first, and then for each change, also for those made with offer
--     offer(offered): puts it on the clipboard; needs no window and no focus. close()
--   Change: given: what is on it now, nil: it's empty. find_program(told): told(id, is_guess): of the program that copied it, nil if nothing is known. is_guess: it's only the one that had the focus
--
--   clipboards.marked(offered, mark) -> the same with one more type, by which this program recognizes its own copies in what follow reports
local selections = require("window.data_exchange")

local M = {}

--: Change = { clipboard_content = Optional(selections.DataOffer), find_program = Function({ Function({ Optional(String), Boolean }, {}) }, {}) }
--: is_data_type(Change)
--: ClipboardChangeCallback = Function({ Change }, {})
local SystemClipboard = {} --: is_interface(SystemClipboard)
function SystemClipboard.follow(on_change)
	--: is(on_change, ClipboardChangeCallback)
	--: returns()
end
function SystemClipboard.offer(data_source)
	--: is(data_source, selections.DataSource)
	--: returns()
end
function SystemClipboard.close()
	--: returns()
end
-- Clipboards: of a desktop. open(can_start_x11) -> the one for programs without focus, or nil where there is none. name_of(id): what the program with that id is called
local Clipboards = {} --: is_interface(Clipboards)
function Clipboards.open(can_start_x11)
	--: is(can_start_x11, Boolean)
	--: returns(Optional(SystemClipboard))
end
function Clipboards.get_app_name(app_id)
	--: is(app_id, String)
	--: returns(String)
end

function M.with_marker_type(offered, mark)
	--: is(offered, selections.DataSource); is(mark, String)
	--: returns(selections.DataSource)
	local types = { unpack(offered.media_types) } --: is(types, List(String))
	types[#types + 1] = mark
	return { media_types = types, media_types_to_store = offered.media_types_to_store, on_offer_ended = offered.on_offer_ended, provide_data = function(type_, give)
		if type_ == mark then return give("") end
		offered.provide_data(type_, give)
	end }
end

M.SystemClipboard = SystemClipboard
M.Clipboards = Clipboards

return M
