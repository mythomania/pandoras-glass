-- The clipboard of the whole desktop, for a program that has to know about every copy and to put something back without a window. Its implementations are wayland.selections (data control) and
-- x11.clipboard, which linux.clipboards chooses from.
--
--   SystemClipboard: follow(hear): hear(change) is called with the current state first, and then for each change, also for those made with offer
--     offer(offered): puts it on the clipboard; needs no window and no focus. close()
--   Change: given: what is on it now, nil: it's empty. find_program(told): told(id, is_guess): of the program that copied it, nil if nothing is known. is_guess: it's only the one that had the focus
--
--   clipboards.marked(offered, mark) -> the same with one more type, by which this program recognizes its own copies in what follow reports
local selections = require("window.selections")

local M = {}

--: Change = { given = Optional(selections.Given), find_program = Function({ Function({ Optional(String), Boolean }, {}) }, {}) }
--: Hear = Function({ Change }, {})
--: SystemClipboard = { follow = Function({ Hear }, {}), offer = Function({ selections.Offered }, {}), close = Function({}, {}) }
-- Clipboards: of a desktop. open(can_start_x11) -> the one for programs without focus, or nil where there is none. name_of(id): what the program with that id is called
--: Clipboards = { open = Function({ Boolean }, { Optional(SystemClipboard) }), name_of = Function({ String }, { String }) }

function M.marked(offered, mark)
	--: is(offered, selections.Offered); is(mark, String)
	local types = { unpack(offered.types) } --: is(types, List(String))
	types[#types + 1] = mark
	return { types = types, keeps = offered.keeps, ended = offered.ended, write = function(type_, give)
		if type_ == mark then return give("") end
		offered.write(type_, give)
	end }
end
--: is_function(M.marked, { selections.Offered, String }, { selections.Offered })

return M
