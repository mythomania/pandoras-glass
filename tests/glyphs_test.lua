-- Glyph outlines from HarfBuzz, their masks, and color glyphs, drawn
-- from the bundled font and the small fonts in tests/fonts (made by
-- tests/fonts/make.py).
local support = ...

local memory, outline, zlib = support.memory, support.outline, support.zlib
local fonts, glyphs = support.fonts(), support.glyphs()

local function font(name) return assert(fonts.face(name == "bundled" and support.BUNDLED or support.test_font(name))) end

local function glyph_of(f, cp) return assert(f.font:glyph(cp)) end

local eq = support.eq

-- Total coverage of a mask, in pixels.
local function ink(m)
	local sum = 0
	for i = 0, m.w * m.h - 1 do sum = sum + m.alpha[i] end
	return sum / 255
end

-- A color glyph's pixel; transparent outside its canvas, which spans only
-- what the glyph paints.
local function pixel(g, x, y)
	if x < 0 or y < 0 or x >= g.w or y >= g.h then return 0, 0, 0, 0 end
	local c = g.px[y * g.w + x]
	return bit.rshift(c, 24), bit.band(bit.rshift(c, 16), 255), bit.band(bit.rshift(c, 8), 255), bit.band(c, 255)
end

local T = {}

-- The crc is of masks a TrueType rasterizer made, so hinting sees TrueType's
-- implied on-curve points as the outline leaves them out.
function T.bundled_masks_unchanged()
	local f = font("bundled")
	local crc = 0
	for _, cp in ipairs({ 0x48, 0x78, 0x67, 0x65e5, 0x672c, 0x51, 0x61 }) do
		for _, px in ipairs({ 12, 13, 22 }) do
			for sub = 0, 3 do
				local m = outline.mask(f, glyph_of(f, cp), px, sub / 4)
				crc = zlib.crc32(crc, ("%d %d %d %d "):format(m.w, m.h, m.left, m.top) .. memory.string(m.alpha, m.w * m.h))
			end
		end
	end
	eq(("0x%08x"):format(crc), "0x30af9c5c", "crc of masks")
end

-- Outlines reaching past the buffer (a clip larger than the glyph's
-- canvas) count as on its edges: left of it they cover the row.
function T.coverage_of_an_outline_past_the_edges()
	local w, h = 4, 3
	local rect = { { { -5, -1, 1 }, { 9, -1, 1 }, { 9, 5, 1 }, { -5, 5, 1 } } }
	local id = function(x) return x end
	local cov = outline.coverage(rect, w, h, id, function(_, y) return y end)
	for i = 0, w * h - 1 do eq(cov[i], 1, "coverage of pixel " .. i) end
	local right = { { { 2, 0, 1 }, { 9, 0, 1 }, { 9, 3, 1 }, { 2, 3, 1 } } }
	cov = outline.coverage(right, w, h, id, function(_, y) return y end)
	for y = 0, h - 1 do
		for x = 0, w - 1 do eq(cov[y * w + x], x >= 2 and 1 or 0, "right half at " .. x .. "," .. y) end
	end
end

function T.implied_points_are_marked()
	local f = font("bundled")
	local implied = 0
	for _, c in ipairs(f.font:outline(glyph_of(f, 0x61))) do
		for i, p in ipairs(c) do
			if p[3] == 3 then
				implied = implied + 1
				local a, b = c[(i - 2) % #c + 1], c[i % #c + 1]
				eq(a[3], 0, "point before an implied one")
				eq(b[3], 0, "point after an implied one")
			end
		end
	end
	assert(implied > 0, "no implied points in a")
end

function T.cff_outlines_are_cubic()
	local f = font("cff.otf")
	local o = assert(f.font:outline(glyph_of(f, 0x4f)))
	eq(#o, 2, "contours of O")
	local cubic = 0
	for _, p in ipairs(o[1]) do
		if p[3] == 2 then cubic = cubic + 1 end
	end
	eq(cubic, 8, "cubic control points of the outer contour")
	-- A ring of radii 300 and 200 units at 100 px per 1000 units:
	-- pi (30^2 - 20^2) pixels.
	local m = outline.mask(f, glyph_of(f, 0x4f), 100, 0)
	local area = math.pi * (30 * 30 - 20 * 20)
	assert(math.abs(ink(m) - area) / area < 0.03, "ring coverage " .. ink(m) .. " for " .. area)
end

function T.variable_outlines_follow_axes()
	local thin = font("var.ttf")
	local bold = assert(fonts.face(support.test_font("var.ttf"), 0, { wght = 900 }))
	assert(thin ~= bold, "faces at different axis values are distinct")
	local function width(f)
		local x0, x1 = math.huge, -math.huge
		for _, p in ipairs(f.font:outline(glyph_of(f, 0x49))[1]) do
			x0, x1 = math.min(x0, p[1]), math.max(x1, p[1])
		end
		return x1 - x0
	end
	eq(width(thin), 100, "bar at wght 100")
	eq(width(bold), 300, "bar at wght 900")
end

function T.colrv1_paints()
	local f = font("colrv1.ttf")
	assert(f.color, "color face")
	local fg = 0xff336699
	local function glyph(ch)
		local g = glyphs.get(f, glyph_of(f, ch:byte()), 100, 0, fg)
		assert(g.px, ch .. " is drawn in color")
		return g
	end
	-- Square glyphs span x 100..900 and y 0..800 units: at 100 px per em,
	-- pixels 10..90 across and 80 tall above the baseline.
	local function at(g, x, y) return pixel(g, x - g.left, g.top - y) end
	local a, r, gg, b = at(glyph("A"), 50, 40)
	eq(a, 255); eq(r, 255); eq(gg, 0); eq(b, 0)
	local B = glyph("B")
	local _, r1, _, b1 = at(B, 15, 40)
	local _, r2, _, b2 = at(B, 85, 40)
	assert(r1 > 200 and b1 < 60 and r2 < 60 and b2 > 200, "linear gradient runs red to blue")
	local C = glyph("C")
	local _, rc, _, bc = at(C, 50, 40)
	local _, re, _, be = at(C, 50, 2)
	assert(rc > 200 and bc < 40 and be > rc - 255 + 150 and re < be, "radial gradient red at the center, blue out")
	local D = glyph("D")
	local _, dr, _, db = at(D, 85, 43)
	local _, _, dg = at(D, 15, 40)
	local _, er, _, eb = at(D, 85, 37)
	assert(dr > 150 and dg > 80 and eb > 150 and er < 100, "sweep runs counter-clockwise from red at 0 degrees")
	local E = glyph("E")
	eq(select(3, at(E, 50, 70)), 128, "translated bar is green")
	eq(select(1, at(E, 50, 40)), 0, "nothing where the bar was")
	local F = glyph("F")
	local fa, fr, fg2, fb = at(F, 50, 40)
	eq(fa, 255); eq(fr + fg2 + fb, 0, "blue multiplied over red")
	eq(select(4, at(F, 50, 70)), 255, "blue over nothing stays blue")
	local _, gr = at(glyph("G"), 50, 40)
	eq(gr, 127, "black at alpha 128 over the nested red square")
	local H = glyphs.get(f, glyph_of(f, 0x48), 100, 0, fg)
	local ha, hr, hg, hb = at(H, 50, 40)
	eq(ha, 255); eq(hr, 0x33); eq(hg, 0x66); eq(hb, 0x99)
	local H2 = glyphs.get(f, glyph_of(f, 0x48), 100, 0, 0xff000000)
	assert(H2 ~= H, "a glyph in the text color is kept per color")
	assert(glyphs.get(f, glyph_of(f, 0x41), 100, 0, 0xff000000) == glyphs.get(f, glyph_of(f, 0x41), 100, 0, fg),
		"a glyph without the text color is kept once")
end

-- The size and the place within a pixel are told apart at fractional sizes.
function T.fractional_sizes_have_their_own_images()
	local f = font("bundled")
	local g = glyph_of(f, 0x48)
	local cache = support.glyphs()
	for quarters = 40, 60 do
		local px = quarters / 4
		for sub = 0, 3 do cache.get(f, g, px, sub / 4, 0) end
	end
	for quarters = 40, 60 do
		local px = quarters / 4
		for sub = 0, 3 do
			local got, want = cache.get(f, g, px, sub / 4, 0), outline.mask(f, g, px, sub / 4)
			eq(got.w .. "x" .. got.h, want.w .. "x" .. want.h, "size at " .. px .. " px, " .. sub .. "/4")
			eq(memory.string(got.alpha, got.w * got.h), memory.string(want.alpha, want.w * want.h), "mask at " .. px .. " px")
		end
	end
end

function T.images_not_used_lately_are_dropped()
	local f = font("bundled")
	local kept = setmetatable({}, { __mode = "k" })
	local cache = support.glyphs(200000)
	local g = glyph_of(f, 0x48)
	local used = cache.get(f, g, 20, 0, 0)
	for cp = 0x4e00, 0x4e00 + 1500 do
		local gid = f.font:glyph(cp)
		if gid then kept[cache.get(f, gid, 40, 0, 0)] = true end
		assert(cache.get(f, g, 20, 0, 0) == used, "an image in use is kept")
	end
	support.collectgarbage()
	support.collectgarbage()
	local n = 0
	for _ in pairs(kept) do n = n + 1 end
	assert(n > 10 and n < 250, n .. " images are kept")
end

return T
