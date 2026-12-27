-- The everything.stepping of a list that a window shows (everything.list_view), for lists that aren't folders: through its rows in the order and with the filter that the
-- window has at the moment of each step, as such a list sorts itself anew while it's looked at. A folder is stepped through by everything.folder_steps instead, which
-- lists it again and so goes on without the folder's window.
--
--   list_steps.new(o) -> a Stepping. o:
--     order: the view's (list_view's Shown): what is shown, in the order it's shown in
--     at_of(key) -> the address of the row with this key. key_of(at) -> the key of the row at this address; nil: it isn't one of this list
--     name_of(key) -> what the row is called
--     is_closed(): whether the list's window is gone
--
-- It ends with the list's window: after that there is no next item, and it isn't made again after a new start (no `out`).
-- Cost: a step is two lookups in the view's order, O(log rows) each (everything.arranged). Nothing is listed or followed for it.
local list_view = require("everything.list_view")
local stepping = require("everything.stepping")

local M = {}

--: Options = {
--:   order = list_view.Order,
--:   at_of = Function({ String }, { String }),
--:   key_of = Function({ String }, { Optional(String) }),
--:   name_of = Function({ String }, { String }),
--:   is_closed = Function({}, { Boolean }),
--: }

function M.new(o)
	--: is(o, Options)
	local order = o.order
	local function known_at(index)
		--: is(index, Number)
		local key = not o.is_closed() and order.key_at(index) or nil
		return key and { at = o.at_of(key), name = o.name_of(key) } or nil
	end
	--: is_function(known_at, { Number }, { Optional(stepping.Known) })
	-- Where the row is, or would be if the filter didn't hide it or it weren't gone; and whether it's there.
	local function index_of(from)
		--: is(from, stepping.Known)
		local key = not o.is_closed() and o.key_of(from.at) or nil
		local index = key and order.index_of(key) or nil
		return index, index ~= nil and order.key_at(index) == key
	end
	--: is_function(index_of, { stepping.Known }, { Optional(Number), Boolean })
	local own = { step = function(from, by, told)
		local index, is_there = index_of(from)
		-- Of one that is gone, the index is that of the one after it.
		told(index and known_at(is_there and index + by or by > 0 and index or index - 1) or nil)
	end, position = function(from)
		local index, is_there = index_of(from)
		return is_there and index or nil
	end, count = function()
		if o.is_closed() then return nil, false end
		return order.count(), false
	end, go = function(position, told) told(known_at(position)) end, glance = function(position)
		local one = known_at(position)
		return one and one.name
	end } --: is(own, stepping.Stepping)
	return own
end
--: is_function(M.new, { Options }, { stepping.Stepping })

return M
