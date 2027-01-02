-- Shows a window's content with what is behind its menus and panels changed: those are popups, surfaces of their own that are drawn over the window's by the desktop. So the change is drawn into the window, below them.
--
--   behind.new() -> Behind, for one window
--   behind:put(backs) -> whether anything is other than before. backs: where a surface lies over the content, and its effects
--   behind:wrap(list, changed, w, h, scale) -> the list with that, and what has to be drawn again; changed: of the list alone, in device pixels
--
-- What is drawn is kept in the window's own pixels: as long as nothing changes within the reach of the effects, nothing is computed again.
local display = require("draw.display_list")
local effects = require("backdrop.effects")
local kinds = require("backdrop.effect_interface")
local lenses = require("lens.lens")
local regions = require("draw.region")
local shapes = require("draw.shape")

local abs, ceil, floor, max, min, sqrt = math.abs, math.ceil, math.floor, math.max, math.min, math.sqrt

--: local Rect = regions.PixelBounds
-- In logical pixels. round: of its corners
--: BackdropArea = { x = Number, y = Number, width = Number, height = Number, corner_radius_px = Number, effects = List(kinds.Effect) }
--: extends(BackdropArea, kinds.Rect)
--: Known = { back = BackdropArea, key = String }

local M = {}

local Behind = {}
Behind.__index = Behind

function M.new()
	local known, gone = {}, {} --: is(known, List(Known)); is(gone, List(BackdropArea))
	return setmetatable({ known = known, gone = gone, is_new = false }, Behind)
end

function Behind:update_areas(backs)
	--: is(backs, List(BackdropArea))
	--: returns(Boolean)
	local now, is_same = {}, true --: is(now, List(Known))
	for _, one in ipairs(backs) do
		if #one.effects > 0 and one.width > 0 and one.height > 0 then
			now[#now + 1] = { back = one, key = ("%g %g %g %g %g "):format(one.x, one.y, one.width, one.height, one.corner_radius_px) .. effects.key(one.effects) }
			local before = self.known[#now]
			is_same = is_same and before ~= nil and before.key == (now[#now] or before).key
		end
	end
	if is_same and #now == #self.known then return false end
	for _, one in ipairs(self.known) do self.gone[#self.gone + 1] = one.back end
	self.known, self.is_new = now, true
	return true
end

-- Circles become boxes, so that the corners are part of the lens as well.
local function draw_lens(on, content, box, lens, amount)
	--: is(on, display.DisplayList); is(content, display.DisplayList); is(box, kinds.Rect); is(lens, lenses.LensType); is(amount, Number)
	--: returns()
	local a, b = box.width / 2, box.height / 2
	local x, y, r = box.x + a, box.y + b, min(a, b)
	on:distorted_group(content, box, function(px, py)
		local u, v = (px - x) / a, (py - y) / b
		local far, out = sqrt(u * u + v * v), max(abs(u), abs(v))
		if out == 0 then return x, y end
		local by = min(1, out) * r / far
		local s, t = lens.map_to_content(u * by, v * by, r, amount)
		local far_there, out_there = sqrt(s * s + t * t), max(abs(s), abs(t))
		if out_there == 0 then return x, y end
		local back = far_there / out_there / r
		return x + s * back * a, y + t * back * b
	end, false)
	local own = lens.draw
	if not own then return end
	local over = display.new()
	own(over, 0, 0, r, amount)
	on:group(over, { transform = { a = a / r, b = 0, c = 0, d = b / r, e = x, f = y } })
end

-- What the content looks like in that box. The last effect only needs the box, but each one before it also what the next one reaches.
local function changed_of(content, back, edge)
	--: is(content, display.DisplayList); is(back, BackdropArea); is(edge, kinds.Rect)
	--: returns(display.DisplayList)
	local reaches, more = {}, 0 --: is(reaches, List(Number))
	for i = #back.effects, 1, -1 do
		local one = back.effects[i]
		local kind = one and effects.find_effect_type(one.kind)
		reaches[i] = more
		if one and kind and not kind.lens then more = more + kind.reach(one) end
	end
	local now = content
	for i, one in ipairs(back.effects) do
		local kind, by, new = effects.find_effect_type(one.kind), reaches[i] or 0, display.new()
		if not kind then continue end
		local x0, y0, x1, y1 = max(edge.x, back.x - by), max(edge.y, back.y - by), min(edge.x + edge.width, back.x + back.width + by), min(edge.y + edge.height, back.y + back.height + by)
		local box = { x = x0, y = y0, width = x1 - x0, height = y1 - y0 } --: is(box, kinds.Rect)
		local lens, draw = kind.lens, kind.draw
		if lens then draw_lens(new, now, back, lens, one.values.amount or lens.amount_range.default_amount) elseif draw then draw(new, now, box, one, i == 1 and edge or box) end
		now = new
	end
	return now
end

-- How far around the box what lies there counts.
local function reach_of(back)
	--: is(back, BackdropArea)
	--: returns(Number)
	local sum = 0
	for _, one in ipairs(back.effects) do
		local kind = effects.find_effect_type(one.kind)
		if kind then sum = sum + (kind.lens and max(back.width, back.height) or kind.reach(one)) end
	end
	return sum
end

function Behind:wrap(list, changed, w, h, scale)
	--: is(list, display.DisplayList); is(changed, List(Rect)); is(w, Number); is(h, Number); is(scale, Number)
	--: returns(display.DisplayList, List(Rect))
	local out = {} --: is(out, List(Rect))
	for i, one in ipairs(changed) do out[i] = one end
	local function add(x0, y0, x1, y1)
		--: is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number)
		--: returns()
		x0, y0, x1, y1 = max(0, floor(x0) - 1), max(0, floor(y0) - 1), min(w * scale, ceil(x1) + 1), min(h * scale, ceil(y1) + 1)
		if x0 < x1 and y0 < y1 then out[#out + 1] = { x0, y0, x1, y1 } end
	end
	local function all_of(back)
		--: is(back, BackdropArea)
		--: returns()
		add(back.x * scale, back.y * scale, (back.x + back.width) * scale, (back.y + back.height) * scale)
	end
	for _, back in ipairs(self.gone) do all_of(back) end
	for _, one in ipairs(self.known) do
		local back = one.back
		local by, x0, y0, x1, y1 = reach_of(back) * scale, back.x * scale, back.y * scale, (back.x + back.width) * scale, (back.y + back.height) * scale
		if self.is_new then all_of(back) end
		for _, rect in ipairs(changed) do
			local a, b, c, d = max(x0, (rect[1] or 0) - by), max(y0, (rect[2] or 0) - by), min(x1, (rect[3] or 0) + by), min(y1, (rect[4] or 0) + by)
			if a < c and b < d then add(a, b, c, d) end
		end
	end
	self.gone, self.is_new = {}, false
	if #self.known == 0 then return list, out end
	local edge = { x = 0, y = 0, width = w, height = h } --: is(edge, kinds.Rect)
	-- From the content alone, so that one that lies over another isn't changed twice.
	local whole = list
	for _, one in ipairs(self.known) do
		local back, new = one.back, display.new()
		local cut = { x = back.x, y = back.y, width = back.width, height = back.height, corner_radius = back.corner_radius_px, border = nil, hole = nil } --: is(cut, shapes.Shape)
		new:group(whole, { clip_shape = { x = 0, y = 0, width = w, height = h, hole = { x = back.x, y = back.y, width = back.width, height = back.height, corner_radius = back.corner_radius_px } } })
		new:group(changed_of(list, back, edge), { clip_shape = cut })
		whole = new
	end
	return whole, out
end

M.Behind = Behind

return M
