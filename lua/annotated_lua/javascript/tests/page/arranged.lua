-- Where the arrangements of ui.layout_functions put random children, as text. lua/annotated_lua/javascript/tests runs it in LuaJIT and in a page,
-- where it has to say the same.
local arrange = require("ui.layout_functions")
local bars = require("ui.bar")
local controls = require("ui.control")
local elements = require("ui.elements")
local places = require("ui.scroll_position")

local M = {}

local function dice(seed)
	--: is(seed, Number)
	--: returns(Function({ Number }, { Number }))
	local state = seed
	-- A whole number from 1 to n.
	return function(n)
		--: is(n, Number)
		state = state * 16807 % 2147483647
		return state % n + 1
	end
end

local Child = {}
Child.__index = Child

function Child:measure_intrinsic_widths() return self.narrow, self.narrow + self.wide end
function Child:get_min_and_empty_width()
	--: returns(Optional(Number), Number)
	if self.high % 2 == 0 then return self.narrow, 0 end
	return nil, 0
end
function Child:measure(w, h)
	--: is(w, Number)
	--: is(h, Optional(Number))
	--: returns(Number, Number)
	local own = math.min(w, self.narrow + self.wide)
	return own, h or self.high + math.floor(200 / math.max(1, own)) * 7
end
function Child:get_content_height()
	--: returns(Optional(Number))
	return nil
end
function Child:set_position(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	self.said[#self.said + 1] = self.name .. ":" .. self.shown(x) .. "," .. self.shown(y)
end

--: extends(Child, elements.LayoutChild)

-- To a millionth, so that all that counts is seen, and both languages write it the same way.
local function shown(n)
	--: is(n, Number)
	--: returns(String)
	return ("%d"):format(math.floor(n * 1e6 + 0.5))
end

function M.run(seed, count, line)
	--: is(seed, Number)
	--: is(count, Number)
	--: is(line, Function({ String }, {}))
	--: returns()
	local roll = dice(seed)
	for step = 1, count do
		local said = {}
		--: is(said, List(String))
		local function child(narrow, wide, high, name)
			--: is(narrow, Number)
			--: is(wide, Number)
			--: is(high, Number)
			--: is(name, String)
			--: returns(Child)
			return setmetatable({ narrow = narrow, wide = wide, high = high, name = name, said = said, shown = shown }, Child)
		end
		local children, shares = {}, {}
		--: is(children, List(elements.LayoutChild))
		--: is(shares, List(Number))
		for i = 1, roll(6) do
			children[#children + 1] = child(roll(40), roll(90) - 1, roll(30), ("%d"):format(i))
			shares[#shares + 1] = roll(3) - 1
		end
		local items = { count = #children, get_child = function(i) return children[i] or child(1, 1, 1, "?") end }
		--: is(items, elements.LayoutChildren)
		local room = { width = roll(300) + roll(7) / 7, height = roll(3) > 1 and roll(200) or nil, is_right_to_left = roll(3) == 1 }
		--: is(room, elements.AvailableSpace)
		local which = roll(5)
		local w, h = 0, 0
		if which == 1 then
			w, h = arrange.create_column_layout(roll(9), roll(2) == 1 and shares or nil).place_children(items, room)
		elseif which == 2 then
			local row = arrange.create_row_layout(roll(9), roll(2) == 1 and shares or nil)
			local narrow, wide = row.measure_intrinsic_widths(items)
			said[#said + 1] = shown(narrow) .. "-" .. shown(wide)
			w, h = row.place_children(items, room)
		elseif which == 3 then
			w, h = arrange.create_padded_layout(roll(9), roll(9)).place_children(items, room)
		elseif which == 4 then
			w, h = arrange.scrolling_list_layout.place_visible_items(items, room, roll(8), roll(700) - 350)
		else
			local tiles = arrange.create_scrolling_grid_layout(roll(4) > 1 and 20 + roll(50) or nil, roll(9) - 1, roll(9), roll(9))
			local many = { count = 57, get_child = function(i) return child(20, 20, 20, ("%d"):format(i)) end }
			--: is(many, elements.LayoutChildren)
			w, h = tiles.place_visible_items(many, room, roll(57), roll(100) - 50)
			local by = tiles.find_item_delta_for_key
			local key = ({ "left", "right", "up", "down", "page_up", "page_down" })[roll(6)] or "left"
			local far = by and by(key, room, roll(20), roll(58) - 1, 57)
			said[#said + 1] = far and shown(far) or "stays"
		end
		local box = { x = roll(200), y = roll(200), width = roll(90), height = roll(20) }
		--: is(box, controls.Box)
		local one = child(roll(100), roll(200), roll(150), "group")
		arrange.place_below(one, box, room)
		arrange.place_beside(one, box, room)
		arrange.create_placement_at_point(roll(50), roll(50))(one, box, room)

		local from = roll(1000) / 1001
		local start, size = bars.compute_thumb_extent(from, math.min(1, from + roll(50) / 100), roll(300), 20)
		local place = places.new(roll(2) == 1 and { item_key = nil, item_index = roll(3), item_offset_px = roll(3) - 2 } or nil)
		local at = place:get_scroll_anchor()
		line(table.concat({ ("%d"):format(step), shown(w), shown(h), shown(start), shown(size), place:is_at_start() and "start" or "on the way",
			shown(at.item_index), shown(at.item_offset_px), table.concat(said, " ") }, "|"))
	end
end

return M
