-- Shapes, paints and groups (draw.shape, draw.paint, draw.cover, draw.list's shape and group), against
-- counting points and against drawing each part by itself. tests/looks compares them with browsers.
local bit = require("bit")
local layout = require("text.layout")
local list = require("draw.list")
local movables = require("draw.movable")
local paints = require("draw.paint")
local raster = require("draw.raster")
local support = ...

local eq = support.eq
local band, rshift = bit.band, bit.rshift

local W, H = 60, 50
local BLACK, WHITE, NOTHING = 0xff000000, 0xffffffff, 0

local function surface(color)
	local s = raster.new(support.memory, W, H)
	s.px:fill(0, W * H, color)
	return s
end

local function drawn(fn, color, scale)
	local s, l = surface(color or BLACK), list.new()
	fn(l)
	l:replay(s, 0, 0, scale or 1, support.glyphs())
	return s, l
end

local function channel(s, x, y, shift) return band(rshift(s.px:get(y * W + x), shift), 255) end

-- That s is nowhere further than off from want(x, y), 0 to 1, in white on black.
local function near(s, want, off)
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			local is, should = channel(s, x, y, 0) / 255, want(x, y)
			assert(math.abs(is - should) <= off, ("pixel %d,%d: %.3f, expected %.3f"):format(x, y, is, should))
		end
	end
end

-- How much of a pixel lies where inside(x, y) is true, by n x n points in it.
local function counted(inside, n)
	return function(x, y)
		local hits = 0
		for i = 0, n - 1 do
			for j = 0, n - 1 do
				if inside(x + (i + 0.5) / n, y + (j + 0.5) / n) then hits = hits + 1 end
			end
		end
		return hits / (n * n)
	end
end

-- Whether a point lies in a box with corners of radius rx, ry.
local function in_box(x0, y0, x1, y1, rx, ry)
	return function(x, y)
		if x < x0 or x > x1 or y < y0 or y > y1 then return false end
		local dx, dy = math.max(x0 + rx - x, x - x1 + rx, 0) / rx, math.max(y0 + ry - y, y - y1 + ry, 0) / ry
		return dx * dx + dy * dy <= 1
	end
end

local T = {}

function T.a_box_covers_what_lies_in_it()
	local s = drawn(function(l) l:shape({ x = 5, y = 7, w = 40, h = 33, corners = { 15, 9, 15, 9, 15, 9, 15, 9 } }, WHITE) end)
	near(s, counted(in_box(5, 7, 45, 40, 15, 9), 16), 0.02)
end

function T.a_border_is_the_box_without_a_smaller_one()
	local s = drawn(function(l) l:shape({ x = 5, y = 7, w = 40, h = 33, round = 12, border = 5 }, WHITE) end)
	local outer, inner = in_box(5, 7, 45, 40, 12, 12), in_box(10, 12, 40, 35, 7, 7)
	near(s, counted(function(x, y) return outer(x, y) and not inner(x, y) end, 16), 0.02)
end

function T.a_turned_box()
	local angle = 0.4
	local s = drawn(function(l)
		local box = list.new()
		box:shape({ x = 10, y = 12, w = 36, h = 24, round = 8 }, WHITE)
		l:group(box, { map = list.turned(28, 24, angle, 1.1, 0.9) })
	end)
	local inside, c, sn = in_box(10, 12, 46, 36, 8, 8), math.cos(angle), math.sin(angle)
	near(s, counted(function(x, y)
		local dx, dy = x - 28, y - 24
		return inside(28 + (c * dx + sn * dy) / 1.1, 24 + (c * dy - sn * dx) / 0.9)
	end, 16), 0.02)
end

function T.a_path_with_a_hole()
	local s = drawn(function(l)
		l:shape({ path = { { { 5, 5, 1 }, { 50, 10, 1 }, { 20, 45, 1 } }, { { 20, 15, 1 }, { 22, 30, 1 }, { 32, 16, 1 } } } }, WHITE)
	end)
	local function in_triangle(ax, ay, bx, by, cx, cy)
		local function side(px, py, qx, qy, x, y) return (qx - px) * (y - py) - (qy - py) * (x - px) end
		return function(x, y)
			local a, b, c = side(ax, ay, bx, by, x, y), side(bx, by, cx, cy, x, y), side(cx, cy, ax, ay, x, y)
			return a >= 0 and b >= 0 and c >= 0 or a <= 0 and b <= 0 and c <= 0
		end
	end
	local outer, inner = in_triangle(5, 5, 50, 10, 20, 45), in_triangle(20, 15, 22, 30, 32, 16)
	near(s, counted(function(x, y) return outer(x, y) and not inner(x, y) end, 16), 0.03)
end

-- Backgrounds 3, 6.1.2: "each pixel being within 5% of its expected value", which is the
-- Gaussian of half the blur. This one is meant to be exact, so it's held to 1 %.
function T.a_blur_is_a_gaussian()
	local blur = 9
	local s = drawn(function(l) l:shape({ x = 12, y = 14, w = 34, h = 22, round = 10, blur = blur }, WHITE) end)
	local inside, sigma, reach = in_box(12, 14, 46, 36, 10, 10), blur / 2, 14
	-- The box in points of a quarter of a pixel, summed along one direction and then the other.
	local N, weights, total = 4, {}, 0
	for i = -reach * N, reach * N do
		weights[i] = math.exp(-(i / N) ^ 2 / (2 * sigma * sigma))
		total = total + weights[i]
	end
	local across = {}
	for j = -reach * N, (H + reach) * N do
		local row = {}
		for x = 0, W - 1 do
			local sum = 0
			for i = -reach * N, reach * N do
				if inside(x + 0.5 + i / N, (j + 0.5) / N) then sum = sum + weights[i] end
			end
			row[x] = sum / total
		end
		across[j] = row
	end
	near(s, function(x, y)
		local sum, of = 0, 0
		for i = -reach * N, reach * N - 1 do
			local w = math.exp(-((i + 0.5) / N) ^ 2 / (2 * sigma * sigma))
			sum, of = sum + w * across[(y * N + N / 2) + i][x], of + w
		end
		return sum / of
	end, 0.01)
end

function T.a_gradient_mixes_premultiplied()
	local s = drawn(function(l)
		l:shape({ x = 0, y = 0, w = W, h = H }, { kind = "linear", x0 = 0, y0 = 0, x1 = W, y1 = 0, stops = { { 0, 0xffff0000 }, { 1, 0x000000ff } } })
	end, NOTHING)
	for x = 0, W - 1 do
		local solid = 255 * (1 - (x + 0.5) / W)
		assert(math.abs(channel(s, x, 9, 24) - solid) <= 1)
		assert(math.abs(channel(s, x, 9, 16) - solid) <= 1, "red goes as it lets through")
		eq(channel(s, x, 9, 0), 0, "and blue never comes")
	end
end

local function picture(w, h, get)
	local px = support.memory.UInt32s(w * h)
	for y = 0, h - 1 do for x = 0, w - 1 do px:set(y * w + x, get(x, y)) end end
	return { px = px, w = w, h = h }
end

function T.a_picture_as_large_as_it_is_stays_as_it_is()
	local image = picture(9, 7, function(x, y) return 0xff000000 + x * 65536 * 20 + y * 30 end)
	for scale = 1, 2 do
		local s = drawn(function(l)
			l:shape({ x = 4, y = 6, w = 9 / scale, h = 7 / scale }, { kind = "picture", image = image, x = 4, y = 6, w = 9 / scale, h = 7 / scale })
		end, BLACK, scale)
		for y = 0, 6 do
			for x = 0, 8 do eq(bit.tobit(s.px:get((y + 6 * scale) * W + x + 4 * scale)), bit.tobit(image.px:get(y * 9 + x))) end
		end
	end
end

function T.a_picture_made_smaller_is_its_mean()
	local image = picture(80, 60, function(x, y) return (x + y) % 2 == 0 and WHITE or BLACK end)
	local s = drawn(function(l) l:shape({ x = 0, y = 0, w = 20, h = 15 }, { kind = "picture", image = image, x = 0, y = 0, w = 20, h = 15 }) end)
	for y = 0, 14 do for x = 0, 19 do assert(math.abs(channel(s, x, y, 0) - 127.5) < 1) end end
end

function T.a_frame_keeps_its_corners()
	-- Edges of 2 pixels, the middle another color.
	local image = picture(8, 8, function(x, y)
		return (x < 2 or x > 5) and (y < 2 or y > 5) and 0xffff0000 or (x < 2 or x > 5 or y < 2 or y > 5) and 0xff00ff00 or 0xff0000ff
	end)
	local s = drawn(function(l)
		l:shape({ x = 0, y = 0, w = 50, h = 40 }, { kind = "picture", image = image, x = 0, y = 0, w = 50, h = 40, cut = { 2, 2, 2, 2 },
			sides = { 6, 6, 6, 6 } })
	end)
	local function color(x, y) return bit.tohex(s.px:get(y * W + x)) end
	eq(color(5, 5), "ffff0000") eq(color(44, 34), "ffff0000") eq(color(6, 5), "ff00ff00") eq(color(25, 39), "ff00ff00")
	eq(color(6, 6), "ff0000ff") eq(color(43, 33), "ff0000ff")
end

local function overlapping(l)
	l:shape({ x = 5, y = 5, w = 30, h = 30, round = 6 }, 0xffff0000)
	l:shape({ x = 20, y = 15, w = 30, h = 30, round = 6 }, 0x8000ff00)
end

local function group(as, content)
	return function(l)
		local inner = list.new();
		(content or overlapping)(inner)
		l:group(inner, as)
	end
end

-- The largest difference between two surfaces' channels.
local function apart(a, b)
	local most = 0
	for i = 0, W * H - 1 do
		local p, q = a.px:get(i), b.px:get(i)
		for shift = 0, 24, 8 do most = math.max(most, math.abs(band(rshift(p, shift), 255) - band(rshift(q, shift), 255))) end
	end
	return most
end

function T.a_group_is_let_through_as_a_whole()
	-- By way of a surface of its own, which blending inside makes it take, and without.
	local cut = { x = 8, y = 8, w = 35, h = 30, round = 9 }
	local as = { solid = 0.6, cut = cut }
	local direct = drawn(group(as), 0xff406080)
	local layered = drawn(group(as, function(l)
		overlapping(l)
		l:group(list.new(), {})
		local none = list.new()
		none:shape({ x = 58, y = 48, w = 1, h = 1 }, WHITE)
		l:group(none, { blend = "multiply" })
	end), 0xff406080)
	assert(apart(direct, layered) <= 2)
	eq(bit.tohex(direct.px:get(2 * W + 2)), "ff406080")
	assert(math.abs(channel(direct, 10, 20, 16) - (0.6 * 255 + 0.4 * 0x40)) <= 1)
end

function T.what_lets_through_can_be_put_on_something_later()
	-- Drawn onto nothing and that onto a color: as drawn onto the color.
	local function scene(l)
		l:shape({ x = 4, y = 6, w = 40, h = 30, round = 10, blur = 8 }, 0x80000000)
		overlapping(l)
		l:round_rect(12, 12, 30, 20, 5, 0x60ffffff, 2, 0xff102030)
		l:stroke({ 3, 3, 50, 40 }, 3, 0xa0c0a020)
	end
	local alone, onto = drawn(scene, NOTHING), drawn(scene, 0xff80a0c0)
	local under = surface(0xff80a0c0)
	raster.image(under, alone.px, W, H, 0, 0)
	assert(apart(onto, under) <= 3)
end

function T.multiplying()
	local s = drawn(group({ blend = "multiply" }, function(l) l:fill(0, 0, 30, 50, 0xff804020) end), 0xffff8040)
	eq(bit.tohex(s.px:get(0)), "ff802008") eq(bit.tohex(s.px:get(40)), "ffff8040")
	local _, why = attempt(function() group({ blend = "melt" })(list.new()) end)
	assert(why:find("melt"))
end

-- One of each, some within others.
local function everything(image, text)
	return function(l)
		local card = list.new()
		card:shape({ x = 8, y = 10, w = 30, h = 24, round = 6, blur = 9, hole = { x = 8, y = 8, w = 30, h = 24, round = 6 } }, 0x80000000)
		card:shape({ x = 8, y = 8, w = 30, h = 24, corners = { 6, 4, 9, 6, 0, 0, 12, 12 } },
			{ kind = "radial", x = 20, y = 15, rx = 12, ry = 9, stops = { { 0, WHITE }, { 1, 0x80ff8000 } }, repeats = true })
		card:text(text, 9, 9, 0xff203040, { color = 0xffffffff, rects = { { x = 6, y = 0, w = 9, h = 20 } } })
		card:stroke({ 9, 9, 30, 30, 12, 28 }, 2, 0x90ff00ff)
		card:round_rect(20, 20, 15, 9, 4, 0x80ffffff, 1, 0xff000000)
		l:shape({ x = 0, y = 0, w = 60, h = 50 }, { kind = "conic", x = 30, y = 20, angle = 1, stops = { { 0, 0xff80c0ff }, { 1, 0xffffe0a0 } } })
		l:shape({ x = 2, y = 3, w = 50, h = 20 }, { kind = "picture", image = image, x = 5, y = 4, w = 11, h = 13, tiled = true })
		l:group(card, { solid = 0.7, cut = { x = 5, y = 5, w = 32, h = 40, round = 10 } })
		l:group(card, { map = list.turned(23, 20, 0.5, 1.2, 1), blend = "overlay" })
		l:group(card, { map = { 0.8, 0, 0, 0.8, 20.3, 15.6 }, cut = { path = { { { 5, 5, 1 }, { 50, 10, 1 }, { 20, 45, 1 } } } } })
	end
end

function T.a_part_drawn_anew_is_the_same_as_all_of_it()
	local fonts = support.fonts()
	local text = layout.new("Ag fi", { fonts = fonts.list({ assert(fonts.face(support.BUNDLED)) }), size = 13 })
	local image = picture(9, 7, function(x, y) return x == y and 0 or 0xff000000 + x * 65536 * 20 + y * 30 end)
	local l, glyphs = list.new(), support.glyphs()
	everything(image, text)(l)
	for _, scale in ipairs({ 0.7, 1, 1.25 }) do
		local whole, parts = surface(0xff808080), surface(0xff808080)
		l:replay(whole, 0.4, 0, scale, glyphs)
		for y = 0, H - 1, 17 do
			for x = 0, W - 1, 13 do
				raster.clip(parts, x, y, x + 13, y + 17)
				l:replay(parts, 0.4, 0, scale, glyphs)
			end
		end
		eq(apart(whole, parts), 0)
	end
end

function T.a_surface_that_was_drawn_on_is_let_go()
	local alive = setmetatable({}, { __mode = "k" })
	local l = list.new()
	overlapping(l)
	for _ = 1, 3 do
		local s = surface(NOTHING)
		l:replay(s, 0, 0, 1, support.glyphs())
		alive[s] = true
	end
	support.collectgarbage()
	support.collectgarbage()
	eq(next(alive), nil)
end

function T.a_long_list_draws_the_same_as_its_parts()
	local whole, direct = surface(NOTHING), surface(NOTHING)
	local long, parts = list.new(), {}
	for i = 0, 399 do
		local one = list.new()
		for _, l in ipairs({ long, one }) do l:fill(i % 20 * 3, math.floor(i / 20) * 2.5, 2, 2, 0xff000000 + i * 5000) end
		parts[#parts + 1] = one
	end
	for _, s in ipairs({ whole, direct }) do raster.clip(s, 10, 12, 40, 30) end
	long:replay(whole, 1, 1, 1, support.glyphs())
	for _, one in ipairs(parts) do one:replay(direct, 1, 1, 1, support.glyphs()) end
	eq(apart(whole, direct), 0)
	assert(channel(whole, 20, 20, 24) == 255 and channel(whole, 41, 20, 24) == 0)
end

function T.a_group_with_an_origin_is_as_if_drawn_there()
	local inner = list.new()
	overlapping(inner)
	local put, there = surface(NOTHING), surface(NOTHING)
	local l = list.new()
	l:group(inner, { at = { 3.4, 2.7 } })
	l:replay(put, 0, 0, 1.25, support.glyphs())
	inner:replay(there, 3.4, 2.7, 1.25, support.glyphs())
	eq(apart(put, there), 0)
	local _, why = attempt(function() inner:fill(0, 0, 1, 1, WHITE) end)
	assert(why:find("be added to"))
end

function T.what_was_moved_is_at_rest_as_if_drawn_there()
	local inner, movable, l = list.new(), movables.new(), list.new()
	inner:round_rect(4, 4, 20, 12, 3, 0xffff0000, 1, 0xff00ff00)
	l:group(inner, { movable = movable })
	local moving, rest, there = surface(NOTHING), surface(NOTHING), surface(NOTHING)
	movable:put({ 1.5, 0, 0, 1.5, 3.3, 4.6 }, true)
	l:replay(moving, 0, 0, 1, support.glyphs())
	movable:put({ 1.5, 0, 0, 1.5, 3.3, 4.6 }, false)
	l:replay(rest, 0, 0, 1, support.glyphs())
	inner:replay(there, 3.3 / 1.5, 4.6 / 1.5, 1.5, support.glyphs())
	eq(apart(rest, there), 0)
	assert(apart(moving, rest) > 0)
	local x, y = movable:back(9.3, 10.6)
	assert(math.abs(x - 4) < 1e-9 and math.abs(y - 4) < 1e-9)
end

function T.the_bounds_hold_all_of_it()
	local shadow = group({ map = list.turned(30, 25, 0.7, 1, 1) }, function(l)
		l:shape({ x = 25, y = 22, w = 10, h = 6, blur = 6 }, WHITE)
	end)
	local s, l = drawn(shadow, NOTHING)
	local x0, y0, x1, y1 = l:bounds(0, 0, 1)
	assert(x0 > 0 and y0 > 0 and x1 < W and y1 < H, "no more than it needs")
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			if x < x0 or x >= x1 or y < y0 or y >= y1 then eq(s.px:get(y * W + x), 0) end
		end
	end
end

function T.the_colors_of_a_paint_are_made_once()
	local p = { kind = "linear", x0 = 0, y0 = 0, x1 = 60, y1 = 0, stops = { { 0, BLACK }, { 1, WHITE } } }
	local of = paints.new(support.memory)
	local by = { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 }
	eq(of:rows(p, by, 0, W).t, of:rows(p, by, 0, W).t)
end

return T
