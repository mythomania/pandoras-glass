-- The squares view of a list: each thing is a rectangle whose area is a number of it, with what it contains inside it. A squarified treemap: Bruls, Huizing, van Wijk,
-- "Squarified Treemaps" (2000). It shows one thing that contains others, its root, filling the view.
--
--   squares.new({ areas, plane, choice, list, rule, label, written, letter, changed, open, size, root }) -> a Squares
--     areas: what there is, by key ("": all of it):
--       area(key) -> size: its number, with what it contains. has_inside: it can contain others. smaller_count, smaller_size: what is directly in it that has no key of its own. nil: unknown
--       children(key) -> the keys directly in it, the largest first. parent(key) -> nil for "". name(key). enter(key): it's the root now. version(): another one when anything is different
--     plane, choice, list: of ui.persistent_state and ui.list; the choice has the keys of the selected. rule(name): the look with this name: "square_inside" for what contains others,
--       "square" for what doesn't, "square_more" for all that is too small to show. label: what all of it is called. written(size): a size for people.
--       letter: how wide a character in a rectangle is on average (logical pixels)
--     changed(): it looks different now. open(key): a double click. size(): how large the view is before it was shown (logical pixels)
--     root: the key of the root to begin with; nil: ""
--   Squares:
--     thing() -> the ui.page_description Plane
--     go_into(): the root is the thing directly in it that leads to the target. go_out(): the root is what contains it. -> whether it changed. Neither changes the selection
--       The target is a selected thing below the root; without one, the thing under the pointer, which stays the target from the first step until the pointer has moved
--       REST logical pixels or a button is pressed, though other things come under the pointer as the root changes
--     keep_still(is_still): while true, nothing moves because of what `areas` says
--     root() -> its key. pointed() -> the key of the thing under the pointer, or nil. key_of(path_part) -> the key of the thing that a mark with this key is about
--     leave(): the plane is used for something else
--
-- What is laid out is bounded by the view's area: things smaller than LEAST_AREA aren't, and what contains others shows them from INSIDE on its shorter side.
local choices = require("ui.choice")
local lists = require("ui.list")
local looks = require("ui.style_sheets")
local planes = require("ui.zoomable_plane")
local texts = require("unicode.text_operations")
local things = require("ui.page_description")

local M = {}

--: Area = {
--:   size = Number,
--:   has_inside = Boolean,
--:   smaller_count = Number,
--:   smaller_size = Number,
--: }
local Areas = {} --: is_interface(Areas)
function Areas.area(area_key)
	--: is(area_key, String)
	--: returns(Optional(Area))
end
function Areas.children(area_key)
	--: is(area_key, String)
	--: returns(List(String))
end
function Areas.parent(area_key)
	--: is(area_key, String)
	--: returns(Optional(String))
end
function Areas.name(area_key)
	--: is(area_key, String)
	--: returns(String)
end
function Areas.enter(area_key)
	--: is(area_key, String)
	--: returns()
end
function Areas.version()
	--: returns(Number)
end

--: Options = {
--:   areas = Areas,
--:   plane = planes.PlaneView,
--:   choice = choices.ListSelection,
--:   list = lists.ListBox,
--:   rule = Function({ String }, { looks.StyleRule }),
--:   label = String,
--:   written = Function({ Number }, { String }),
--:   letter = Number,
--:   changed = Function({}, {}),
--:   open = Function({ String }, {}),
--:   size = Function({}, { Number, Number }),
--:   root = Optional(String),
--: }
--: is_data_type(Options)
--: Squares = {
--:   thing = Function({}, { things.PageElement }),
--:   go_into = Function({}, { Boolean }),
--:   go_out = Function({}, { Boolean }),
--:   keep_still = Function({ Boolean }, {}),
--:   root = Function({}, { String }),
--:   pointed = Function({}, { Optional(String) }),
--:   key_of = Function({ String }, { String }),
--:   leave = Function({}, {}),
--: }
-- One rectangle while it's laid out: size: its share of the room, in square units. count: of a `more`, how many things it stands for.
--: Laid = {
--:   key = String,
--:   size = Number,
--:   is_more = Boolean,
--:   count = Number,
--:   x = Number,
--:   y = Number,
--:   w = Number,
--:   h = Number,
--: }
-- A rectangle that is shown: of: the key of the thing it's about, which for a `more` is what contains them.
--: Rect = {
--:   key = String,
--:   of = String,
--:   look = String,
--:   text = String,
--:   x = Number,
--:   y = Number,
--:   w = Number,
--:   h = Number,
--: }
--: Pin = {
--:   key = String,
--:   x = Number,
--:   y = Number,
--: }

-- Logical pixels. INSIDE: the shorter side from which on a thing shows what it contains. HEAD: the room for its own name above that; EDGE: around it.
-- LEAST_AREA: square pixels below which a thing isn't laid out. WORDS_W, WORDS_H: the least room for a name.
local INSIDE, HEAD, EDGE, LEAST_AREA, WORDS_W, WORDS_H = 24, 16, 2, 36, 36, 14
-- How far the pointer moves before the thing under it counts again (logical pixels): as far as a press may move and stay a click (pdog.drop_preview).
local REST = 8
-- What ends the key of the rectangle for all that is too small in a thing. No name has a "/".
local MORE = "//more"
local TARGET = { "target" } --: is(TARGET, List(String))

local floor, max, min = math.floor, math.max, math.min

-- Gives each a place in x, y, w, h. all: the largest first, and their sizes add up to w * h.
local function squarify(all, x, y, w, h)
	--: is(all, List(Laid)); is(x, Number); is(y, Number); is(w, Number); is(h, Number)
	--: returns()
	local i, n = 1, #all
	while i <= n do
		local short, first = min(w, h), all[i]
		if short <= 0 or not first then return end
		-- A row along the shorter side takes things while its worst aspect ratio gets better.
		local sum, worst, j = 0, math.huge, i
		while j <= n do
			local one = all[j]
			if not one then break end
			local with = sum + one.size
			local now = max(short * short * first.size / (with * with), with * with / (short * short * max(one.size, 1e-9)))
			if j > i and now > worst then break end
			sum, worst, j = with, now, j + 1
		end
		local thick, at = sum / short, w >= h and y or x
		for k = i, j - 1 do
			local one = all[k]
			if not one then break end
			local long = one.size / max(thick, 1e-9)
			if w >= h then one.x, one.y, one.w, one.h = x, at, thick, long else one.x, one.y, one.w, one.h = at, y, long, thick end
			at = at + long
		end
		if w >= h then x, w = x + thick, w - thick else y, h = y + thick, h - thick end
		i = j
	end
end

function M.new(o)
	--: is(o, Options)
	--: returns(Squares)
	local areas, plane, choice = o.areas, o.plane, o.choice
	local root = o.root or ""
	-- shown: the rectangles, those inside after what contains them. made: what they were made for; nil: they are to be made again.
	local shown, made, is_still = {}, nil, false --: is(shown, List(Rect)); is(made, Optional(String))
	-- pointer: where it was last, in units of the plane. over: the key of the thing there. pin: the target that stays while the pointer rests, and where the pointer was then (logical pixels).
	local pointer, over, pin = nil, nil, nil --: is(pointer, Optional({ x = Number, y = Number, unit = Number })); is(over, Optional(String)); is(pin, Optional(Pin))

	local function is_below(key, above)
		--: is(key, String); is(above, String)
		--: returns(Boolean)
		return key ~= above and (above == "" or texts.starts_with(key, above .. "/"))
	end
	-- What is written in a rectangle this wide: the name and the size, or the name alone where both have no room. How wide a text is is a guess from o.letter.
	local function fitted(name, size, wide)
		--: is(name, String); is(size, String); is(wide, Number)
		--: returns(String)
		local both = size ~= "" and name .. " · " .. size or name
		return texts.utf8_byte_count(both) * o.letter <= wide - 2 * EDGE and both or name
	end
	local function lay(key, x, y, w, h)
		--: is(key, String); is(x, Number); is(y, Number); is(w, Number); is(h, Number)
		--: returns()
		local area = areas.area(key)
		if not area or w < 1 or h < 1 then return end
		local all, sum = {}, 0 --: is(all, List(Laid))
		local kids = areas.children(key)
		for _, kid in ipairs(kids) do
			local own = areas.area(kid)
			if own and own.size > 0 then
				all[#all + 1] = { key = kid, size = own.size, is_more = false, count = 0, x = 0, y = 0, w = 0, h = 0 }
				sum = sum + own.size
			end
		end
		local total = max(area.size, sum)
		if total <= 0 then return end
		local each = w * h / total
		-- The largest come first, so all after the first that is too small are too small.
		local seen, kept = 0, 0
		for i, one in ipairs(all) do
			if one.size * each < LEAST_AREA then break end
			seen, kept = i, kept + one.size
		end
		for i = #all, seen + 1, -1 do table.remove(all, i) end
		local rest = total - kept
		if rest * each >= LEAST_AREA then
			local more, at = { key = key .. MORE, size = rest, is_more = true, count = area.smaller_count + #kids - seen, x = 0, y = 0, w = 0, h = 0 }, #all + 1 --: is(more, Laid)
			while at > 1 and (all[at - 1] or more).size < rest do at = at - 1 end
			table.insert(all, at, more)
		else each = w * h / max(kept, 1e-9) end
		for _, one in ipairs(all) do one.size = one.size * each end
		squarify(all, x, y, w, h)
		for _, one in ipairs(all) do
			local left, top = floor(one.x + 0.5), floor(one.y + 0.5)
			local wide, high = floor(one.x + one.w + 0.5) - left, floor(one.y + one.h + 0.5) - top
			if wide < 1 or high < 1 then continue end
			local own = not one.is_more and areas.area(one.key) or nil
			local has_inside = own ~= nil and own.has_inside
			local shows_inside = has_inside and min(wide, high) >= INSIDE
			local text = ""
			-- A thing that shows what it contains has its name above that, or not at all.
			if wide >= WORDS_W and high >= WORDS_H and (not shows_inside or high >= INSIDE + HEAD) then
				if one.is_more then text = fitted(one.count == 1 and "1 smaller item" or one.count .. " smaller items", "", wide) elseif own then text = fitted(areas.name(one.key), o.written(own.size), wide) end
			end
			local rect = { key = one.key, of = one.is_more and key or one.key, look = one.is_more and "square_more" or has_inside and "square_inside" or "square", text = text, x = left, y = top, w = wide, h = high } --: is(rect, Rect)
			shown[#shown + 1] = rect
			if shows_inside then
				local head = high >= INSIDE + HEAD and HEAD or EDGE
				lay(one.key, left + EDGE, top + head, wide - 2 * EDGE, high - head - EDGE)
			end
		end
	end
	-- The innermost thing at a place of the plane.
	local function key_at(x, y)
		--: is(x, Number); is(y, Number)
		--: returns(Optional(String))
		for i = #shown, 1, -1 do
			local one = shown[i]
			if one and x >= one.x and y >= one.y and x < one.x + one.w and y < one.y + one.h then return one.of end
		end
		return nil
	end
	-- The room: as the plane was shown last, so that a unit of it is a logical pixel.
	local function room()
		--: returns(Number, Number)
		local now = plane.view_size
		if now.width >= 1 and now.height >= 1 then return floor(now.width), floor(now.height) end
		local w, h = o.size()
		return max(1, floor(w)), max(1, floor(h))
	end
	local function look_under()
		local at = pointer
		over = at and key_at(at.x, at.y) or nil
	end
	local function make()
		--: returns(Number, Number)
		-- A root that is gone, as after measuring again: the nearest that is there.
		while root ~= "" and not areas.area(root) do root = areas.parent(root) or "" end
		local w, h = room()
		local sign = root .. "\0" .. w .. " " .. h .. "\0" .. areas.version()
		if made == sign or made and is_still and texts.starts_with(made, root .. "\0" .. w .. " " .. h .. "\0") then return w, h end
		made, shown = sign, {}
		local area = areas.area(root)
		if area then
			local all = { key = root == "" and "/" or root, of = root, look = "square_inside", text = fitted(root == "" and o.label or o.label .. "/" .. root, o.written(area.size), w), x = 0, y = 0, w = w, h = h } --: is(all, Rect)
			shown[1] = all
			lay(root, EDGE, HEAD, w - 2 * EDGE, h - HEAD - EDGE)
		end
		look_under()
		return w, h
	end
	local function target()
		--: returns(Optional(String))
		local active = choice.active_key
		if active and choice:is_key_selected(active) and is_below(active, root) then return active end
		local first = nil --: is(first, Optional(String))
		for key in pairs(choice:get_selected_key_set()) do if is_below(key, root) and (not first or key < first) then first = key end end
		if first then return first end
		local held, at = pin, pointer
		if held then return held.key end
		make()
		local now = over
		if not now or not at then return nil end
		pin = { key = now, x = at.x / at.unit, y = at.y / at.unit }
		return now
	end
	local function point(at)
		--: is(at, planes.PlanePointerEvent)
		--: returns()
		local held, was = pin, over
		pointer = { x = at.x, y = at.y, unit = at.units_per_pixel }
		look_under()
		local is_moved = held ~= nil and (at.x / at.units_per_pixel - held.x) ^ 2 + (at.y / at.units_per_pixel - held.y) ^ 2 >= REST * REST
		if is_moved then pin = nil end
		if is_moved or was ~= over and not pin then o.changed() end
	end
	local hand = { on_pointer_down = function(at)
		point(at)
		if pin then
			pin = nil
			o.changed()
		end
		if at.button ~= "left" then return end
		local key = over
		if not key or key == root then
			choice:set_selected_keys({})
		elseif at.is_ctrl_pressed then
			choice:toggle_key(key)
		else
			choice:set_selected_keys_and_activate_first({ key })
			choice:set_active_key(key)
			if at.press_count == 2 then o.open(key) end
		end
		o.changed()
	end, on_pointer_move = point, on_pointer_up = function() end, cancel_stroke = function() return false end, get_cursor_shape = function(at)
		if at then point(at) end
		return nil
	end } --: is(hand, planes.PlaneTool)

	local own = { thing = function()
		-- Asked so that this is made again once the plane has another room.
		plane:get_scale()
		if plane.tool ~= hand then
			plane:set_tool(hand)
			plane:set_fit_mode("all")
		end
		local w, h = make()
		local marks, lit = {}, pin and pin.key or over --: is(marks, List(planes.PlaneMark))
		for i, one in ipairs(shown) do
			marks[i] = { key = one.key, style_rule = o.rule(one.look), state_names = lit ~= nil and one.key == lit and lit ~= root and TARGET or nil, x = one.x, y = one.y, width = one.w, height = one.h, text = one.text }
		end
		local thing = { discriminator = "plane", key = "squares", style_rule = o.rule("squares"), accessible_name = o.label, content_width = w, content_height = h, plane_view = plane, marks = marks, list_box = o.list } --: is(thing, things.PageElement)
		return thing
	end, go_into = function()
		local to = target()
		if not to or not is_below(to, root) then return false end
		local rest = root == "" and to or texts.strip_prefix(to, root .. "/") or ""
		local name = rest:match("^[^/]+")
		local next_root = name and (root == "" and name or root .. "/" .. name)
		local area = next_root and areas.area(next_root)
		if not next_root or not area or not area.has_inside then return false end
		root = next_root
		areas.enter(root)
		made = nil
		o.changed()
		return true
	end, go_out = function()
		local above = areas.parent(root)
		if not above then return false end
		-- Going in again leads back to where it was, unless something says where to.
		if not target() then
			local at = pointer
			pin = at and { key = root, x = at.x / at.unit, y = at.y / at.unit } or nil
		end
		root = above
		areas.enter(root)
		made = nil
		o.changed()
		return true
	end, keep_still = function(now)
		if now == is_still then return end
		is_still = now
		if not now then o.changed() end
	end, root = function() return root end, pointed = function() return over end, key_of = function(part)
		if part == "/" then return "" end
		for _, one in ipairs(shown) do if one.key == part then return one.of end end
		return part
	end, leave = function()
		if plane.tool == hand then plane:set_tool(nil) end
		pin, pointer, over, made = nil, nil, nil, nil
	end } --: is(own, Squares)
	return own
end

return M
