-- Color glyphs (COLRv0 and COLRv1 paint graphs, CBDT and sbix PNG
-- bitmaps) rendered from HarfBuzz's paint operations
-- (system.harfbuzz's Font:paint) into premultiplied pixels. Fills,
-- gradients and images are composited source-over onto the current group
-- within the current clip; groups are composited onto the one below with
-- their mode, per the W3C Compositing and Blending spec that COLRv1
-- refers to. Clip shapes go through text.outline's coverage.
--
--   paint(memory, outline, png) -> { glyph }; memory: system.memory;
--     outline: text.outline's functions; png: draw.png's
local bit = require("bit")

local floor, ceil, min, max, abs, sqrt, atan2, pi =
	math.floor, math.ceil, math.min, math.max, math.abs, math.sqrt, math.atan2, math.pi
local band, rshift, lshift, bor = bit.band, bit.rshift, bit.lshift, bit.bor

-- Affine maps { a, b, c, d, e, f }: x' = a x + c y + e, y' = b x + d y + f.
local function compose(m, n)
	return {
		m[1] * n[1] + m[3] * n[2], m[2] * n[1] + m[4] * n[2],
		m[1] * n[3] + m[3] * n[4], m[2] * n[3] + m[4] * n[4],
		m[1] * n[5] + m[3] * n[6] + m[5], m[2] * n[5] + m[4] * n[6] + m[6],
	}
end

local function invert(m)
	local det = m[1] * m[4] - m[2] * m[3]
	if det == 0 then return nil end
	local a, b, c, d = m[4] / det, -m[2] / det, -m[3] / det, m[1] / det
	return { a, b, c, d, -(a * m[5] + c * m[6]), -(b * m[5] + d * m[6]) }
end

-- Separable blend functions B(Cb, Cs) on unpremultiplied components.
local function hard_light(cb, cs)
	if cs <= 0.5 then return cb * 2 * cs end
	local s = 2 * cs - 1
	return cb + s - cb * s
end
local blend = {
	multiply = function(cb, cs) return cb * cs end,
	screen = function(cb, cs) return cb + cs - cb * cs end,
	overlay = function(cb, cs) return hard_light(cs, cb) end,
	darken = min,
	lighten = max,
	color_dodge = function(cb, cs)
		if cb == 0 then return 0 end
		if cs >= 1 then return 1 end
		return min(1, cb / (1 - cs))
	end,
	color_burn = function(cb, cs)
		if cb >= 1 then return 1 end
		if cs <= 0 then return 0 end
		return 1 - min(1, (1 - cb) / cs)
	end,
	hard_light = hard_light,
	soft_light = function(cb, cs)
		if cs <= 0.5 then return cb - (1 - 2 * cs) * cb * (1 - cb) end
		local d = cb <= 0.25 and ((16 * cb - 12) * cb + 4) * cb or sqrt(cb)
		return cb + (2 * cs - 1) * (d - cb)
	end,
	difference = function(cb, cs) return abs(cb - cs) end,
	exclusion = function(cb, cs) return cb + cs - 2 * cb * cs end,
}

-- Non-separable modes on unpremultiplied colors.
local function lum(r, g, b) return 0.3 * r + 0.59 * g + 0.11 * b end
local function clip_color(r, g, b)
	local l = lum(r, g, b)
	local n, x = min(r, g, b), max(r, g, b)
	if n < 0 then
		r, g, b = l + (r - l) * l / (l - n), l + (g - l) * l / (l - n), l + (b - l) * l / (l - n)
	end
	if x > 1 then
		r, g, b = l + (r - l) * (1 - l) / (x - l), l + (g - l) * (1 - l) / (x - l), l + (b - l) * (1 - l) / (x - l)
	end
	return r, g, b
end
local function set_lum(r, g, b, l)
	local d = l - lum(r, g, b)
	return clip_color(r + d, g + d, b + d)
end
local function sat(r, g, b) return max(r, g, b) - min(r, g, b) end
local function set_sat(r, g, b, s)
	local c = { r, g, b }
	local order = { 1, 2, 3 }
	table.sort(order, function(i, j) return c[i] < c[j] end)
	local lo, mid, hi = order[1], order[2], order[3]
	local out = { 0, 0, 0 }
	if c[hi] > c[lo] then
		out[mid] = (c[mid] - c[lo]) * s / (c[hi] - c[lo])
		out[hi] = s
	end
	return out[1], out[2], out[3]
end
local hsl = {
	hsl_hue = function(br, bg, bb, sr, sg, sb)
		local r, g, b = set_sat(sr, sg, sb, sat(br, bg, bb))
		return set_lum(r, g, b, lum(br, bg, bb))
	end,
	hsl_saturation = function(br, bg, bb, sr, sg, sb)
		local r, g, b = set_sat(br, bg, bb, sat(sr, sg, sb))
		return set_lum(r, g, b, lum(br, bg, bb))
	end,
	hsl_color = function(br, bg, bb, sr, sg, sb) return set_lum(sr, sg, sb, lum(br, bg, bb)) end,
	hsl_luminosity = function(br, bg, bb, sr, sg, sb) return set_lum(br, bg, bb, lum(sr, sg, sb)) end,
}

-- Porter-Duff operators: the source and backdrop factors Fa, Fb from the
-- source and backdrop alphas.
local porter_duff = {
	clear = function() return 0, 0 end,
	src = function() return 1, 0 end,
	dest = function() return 0, 1 end,
	src_over = function(as) return 1, 1 - as end,
	dest_over = function(_, ab) return 1 - ab, 1 end,
	src_in = function(_, ab) return ab, 0 end,
	dest_in = function(as) return 0, as end,
	src_out = function(_, ab) return 1 - ab, 0 end,
	dest_out = function(as) return 0, 1 - as end,
	src_atop = function(as, ab) return ab, 1 - as end,
	dest_atop = function(as, ab) return 1 - ab, as end,
	xor = function(as, ab) return 1 - ab, 1 - as end,
	plus = function() return 1, 1 end,
}

-- Composites layer src onto dst (n pixels) with mode.
local function composite(dst, src, n, mode)
	local pd = porter_duff[mode]
	local sep, non = blend[mode], hsl[mode]
	for i = 0, n - 1 do
		local o = i * 4
		local sr, sg, sb, sa = src[o], src[o + 1], src[o + 2], src[o + 3]
		local br, bg, bb, ba = dst[o], dst[o + 1], dst[o + 2], dst[o + 3]
		if pd then
			local fa, fb = pd(sa, ba)
			dst[o] = min(1, sr * fa + br * fb)
			dst[o + 1] = min(1, sg * fa + bg * fb)
			dst[o + 2] = min(1, sb * fa + bb * fb)
			dst[o + 3] = min(1, sa * fa + ba * fb)
		elseif sa > 0 then
			-- co = cs (1 - ab) + cb (1 - as) + as ab B(Cb, Cs)
			local r, g, b
			local ur, ug, ub = sr / sa, sg / sa, sb / sa
			local vr, vg, vb = 0, 0, 0
			if ba > 0 then vr, vg, vb = br / ba, bg / ba, bb / ba end
			if sep then
				r, g, b = sep(vr, ur), sep(vg, ug), sep(vb, ub)
			else
				r, g, b = non(vr, vg, vb, ur, ug, ub)
			end
			local k = sa * ba
			dst[o] = sr * (1 - ba) + br * (1 - sa) + k * r
			dst[o + 1] = sg * (1 - ba) + bg * (1 - sa) + k * g
			dst[o + 2] = sb * (1 - ba) + bb * (1 - sa) + k * b
			dst[o + 3] = sa + ba - k
		end
	end
end

-- Color lines: stops { offset, r, g, b, a (0..255), fg } evaluated at t
-- after extending, interpolated premultiplied.
local function resolve_stops(stops, fg)
	local out = {}
	for i, s in ipairs(stops) do
		local r, g, b, a = s.r, s.g, s.b, s.a / 255
		if s.fg then
			r, g, b = fg.r, fg.g, fg.b
			a = a * fg.a
		end
		out[i] = { s.offset, r / 255 * a, g / 255 * a, b / 255 * a, a }
	end
	table.sort(out, function(p, q) return p[1] < q[1] end)
	return out
end

local function extend_t(t, t0, t1, mode)
	if mode == "pad" or t1 <= t0 then return t end
	local span = t1 - t0
	local u = (t - t0) / span
	if mode == "repeat" then
		return t0 + (u - floor(u)) * span
	end
	local k = u % 2
	if k > 1 then k = 2 - k end
	return t0 + k * span
end

local function stop_color(stops, t, mode)
	local n = #stops
	if n == 0 then return 0, 0, 0, 0 end
	t = extend_t(t, stops[1][1], stops[n][1], mode)
	if t <= stops[1][1] then
		local s = stops[1]
		return s[2], s[3], s[4], s[5]
	end
	if t >= stops[n][1] then
		local s = stops[n]
		return s[2], s[3], s[4], s[5]
	end
	for i = 2, n do
		local b = stops[i]
		if t <= b[1] then
			local a = stops[i - 1]
			local f = b[1] > a[1] and (t - a[1]) / (b[1] - a[1]) or 1
			return a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f, a[4] + (b[4] - a[4]) * f, a[5] + (b[5] - a[5]) * f
		end
	end
	local s = stops[n]
	return s[2], s[3], s[4], s[5]
end

-- Bilinear sample of level img at (u, v) in its pixels (centers at +0.5),
-- transparent outside: premultiplied r, g, b, a in 0..1.
local function sample(img, u, v)
	u, v = u - 0.5, v - 0.5
	local x0, y0 = floor(u), floor(v)
	local fx, fy = u - x0, v - y0
	local r, g, b, a = 0, 0, 0, 0
	for dy = 0, 1 do
		for dx = 0, 1 do
			local x, y = x0 + dx, y0 + dy
			if x >= 0 and y >= 0 and x < img.w and y < img.h then
				local wgt = (dx == 1 and fx or 1 - fx) * (dy == 1 and fy or 1 - fy)
				local c = img.px[y * img.w + x]
				a = a + rshift(c, 24) * wgt
				r = r + band(rshift(c, 16), 255) * wgt
				g = g + band(rshift(c, 8), 255) * wgt
				b = b + band(c, 255) * wgt
			end
		end
	end
	return r / 255, g / 255, b / 255, a / 255
end

return function(memory, outline, png)
	local M = {}

	-- A layer: premultiplied r, g, b, a floats (0..1) per pixel.
	local function layer(n)
		return memory.floats(n * 4)
	end

	-- Images: a decoded image { w, h, px } and its box-filtered halvings, so
	-- sampling at any reduction reads a level within a factor of two.
	local function mip_levels(img)
		local levels = { img }
		local cur = img
		while cur.w > 1 or cur.h > 1 do
			local w, h = max(1, floor(cur.w / 2)), max(1, floor(cur.h / 2))
			local px = memory.pixels(w * h)
			for y = 0, h - 1 do
				for x = 0, w - 1 do
					local r, g, b, a = 0, 0, 0, 0
					local cnt = 0
					for dy = 0, 1 do
						for dx = 0, 1 do
							local sx, sy = min(cur.w - 1, x * 2 + dx), min(cur.h - 1, y * 2 + dy)
							local c = cur.px[sy * cur.w + sx]
							a = a + rshift(c, 24)
							r = r + band(rshift(c, 16), 255)
							g = g + band(rshift(c, 8), 255)
							b = b + band(c, 255)
							cnt = cnt + 1
						end
					end
					px[y * w + x] = bor(lshift(floor(a / cnt + 0.5), 24), lshift(floor(r / cnt + 0.5), 16),
						lshift(floor(g / cnt + 0.5), 8), floor(b / cnt + 0.5))
				end
			end
			cur = { w = w, h = h, px = px }
			levels[#levels + 1] = cur
		end
		return levels
	end

	local function decode_image(bytes, w, h, format)
		if format == "png " then return png.decode(bytes) end
		if format == "BGRA" and w > 0 and h > 0 and #bytes >= w * h * 4 then
			-- Premultiplied BGRA rows, top to bottom: uint32 0xAARRGGBB in
			-- little-endian memory.
			local px = memory.pixels(w * h)
			local p = memory.view(bytes)
			for i = 0, w * h - 1 do
				local o = i * 4
				px[i] = bor(lshift(p[o + 3], 24), lshift(p[o + 2], 16), lshift(p[o + 1], 8), p[o])
			end
			return { w = w, h = h, px = px }
		end
		return nil
	end

	-- The color glyph gid of face (text.fonts) at px pixels per
	-- em, its origin dx pixels right of a whole pixel, with fg (0xAARRGGBB)
	-- the text color: { w, h, left, top, px, fg } with px uint32_t[w * h]
	-- premultiplied 0xAARRGGBB, left and top as text.outline's
	-- mask has them, and fg true when the result depends on fg. nil when
	-- the glyph has no color data that can be painted.
	function M.glyph(face, gid, px, dx, fg)
		local ops = face.font:paint(gid, 0)
		if not ops or #ops == 0 then return nil end
		local fgc = {
			r = band(rshift(fg, 16), 255), g = band(rshift(fg, 8), 255), b = band(fg, 255), a = rshift(fg, 24) / 255,
		}
		local s = px / face.units
		local e = face.font:glyph_extents(gid)
		if not e or e.width == 0 or e.height == 0 then return { w = 0, h = 0, left = 0, top = 0 } end
		local left = floor(e.x_bearing * s + dx) - 1
		local top = ceil(e.y_bearing * s) + 1
		local w = ceil((e.x_bearing + e.width) * s + dx) + 1 - left
		local h = top - floor((e.y_bearing + e.height) * s) + 1
		local n = w * h
		-- Font units (y up) to the canvas (pixels, y down).
		local base = { s, 0, 0, -s, dx - left, top }
		local xforms = { base }
		local clips = {}
		local full = memory.floats(n)
		for i = 0, n - 1 do full[i] = 1 end
		local clip = full
		local groups = { layer(n) }
		local dst = groups[1]
		local used_fg = false

		local function shape_clip(contours, m)
			local cov = outline.coverage(contours, w, h,
				function(x, y) return m[1] * x + m[3] * y + m[5] end,
				function(x, y) return m[2] * x + m[4] * y + m[6] end)
			for i = 0, n - 1 do cov[i] = cov[i] * clip[i] end
			return cov
		end

		-- Composites, source-over, color(x, y) (font coordinates of the pixel
		-- center under the current transform) masked by the clip.
		local function fill(color)
			local inv = invert(xforms[#xforms])
			if not inv then return end
			for y = 0, h - 1 do
				for x = 0, w - 1 do
					local i = y * w + x
					local c = clip[i]
					if c > 0 then
						local cx, cy = x + 0.5, y + 0.5
						local fx, fy = inv[1] * cx + inv[3] * cy + inv[5], inv[2] * cx + inv[4] * cy + inv[6]
						local r, g, b, a = color(fx, fy)
						if a > 0 then
							r, g, b, a = r * c, g * c, b * c, a * c
							local o = i * 4
							local ia = 1 - a
							dst[o] = r + dst[o] * ia
							dst[o + 1] = g + dst[o + 1] * ia
							dst[o + 2] = b + dst[o + 2] * ia
							dst[o + 3] = a + dst[o + 3] * ia
						end
					end
				end
			end
		end

		for _, op in ipairs(ops) do
			local kind = op[1]
			if kind == "push_transform" then
				xforms[#xforms + 1] = compose(xforms[#xforms], { op[2], op[3], op[4], op[5], op[6], op[7] })
			elseif kind == "pop_transform" then
				if #xforms > 1 then xforms[#xforms] = nil end
			elseif kind == "push_clip_glyph" then
				clips[#clips + 1] = clip
				clip = shape_clip(face.font:outline(op[2]) or {}, xforms[#xforms])
			elseif kind == "push_clip_rect" then
				clips[#clips + 1] = clip
				local x0, y0, x1, y1 = op[2], op[3], op[4], op[5]
				clip = shape_clip({ { { x0, y0, 1 }, { x1, y0, 1 }, { x1, y1, 1 }, { x0, y1, 1 } } }, xforms[#xforms])
			elseif kind == "push_clip_path" then
				clips[#clips + 1] = clip
				clip = shape_clip(op[2], xforms[#xforms])
			elseif kind == "pop_clip" then
				clip = clips[#clips] or full
				clips[#clips] = nil
			elseif kind == "color" then
				local c = op[2]
				local r, g, b, a = c.r, c.g, c.b, c.a / 255
				if c.fg then
					used_fg = true
					r, g, b, a = fgc.r, fgc.g, fgc.b, a * fgc.a
				end
				r, g, b = r / 255 * a, g / 255 * a, b / 255 * a
				fill(function() return r, g, b, a end)
			elseif kind == "linear" or kind == "radial" or kind == "sweep" then
				for _, st in ipairs(op[2]) do
					if st.fg then used_fg = true end
				end
				local stops, mode = resolve_stops(op[2], fgc), op[3]
				if kind == "linear" then
					local x0, y0, x1, y1, x2, y2 = op[4], op[5], op[6], op[7], op[8], op[9]
					-- p1 moved along p0p2 until p0p1 is perpendicular to it
					-- (COLRv1 PaintLinearGradient).
					local qx, qy = x2 - x0, y2 - y0
					local q1x, q1y = x1 - x0, y1 - y0
					local qq = qx * qx + qy * qy
					local k = qq > 0 and (q1x * qx + q1y * qy) / qq or 0
					local dx_, dy_ = q1x - k * qx, q1y - k * qy
					local dd = dx_ * dx_ + dy_ * dy_
					if dd > 0 then
						fill(function(x, y)
							return stop_color(stops, ((x - x0) * dx_ + (y - y0) * dy_) / dd, mode)
						end)
					end
				elseif kind == "radial" then
					local cx0, cy0, r0, cx1, cy1, r1 = op[4], op[5], op[6], op[7], op[8], op[9]
					local cdx, cdy, dr = cx1 - cx0, cy1 - cy0, r1 - r0
					local a = cdx * cdx + cdy * cdy - dr * dr
					fill(function(x, y)
						-- The largest t with r(t) >= 0 whose circle passes
						-- through the point (two-point conical gradient).
						local pdx, pdy = x - cx0, y - cy0
						local b = pdx * cdx + pdy * cdy + r0 * dr
						local c = pdx * pdx + pdy * pdy - r0 * r0
						local t
						if abs(a) < 1e-9 then
							if b == 0 then return 0, 0, 0, 0 end
							t = c / (2 * b)
							if r0 + t * dr < 0 then return 0, 0, 0, 0 end
						else
							local disc = b * b - a * c
							if disc < 0 then return 0, 0, 0, 0 end
							local sq = sqrt(disc)
							local t1, t2 = (b + sq) / a, (b - sq) / a
							if t1 < t2 then t1, t2 = t2, t1 end
							if r0 + t1 * dr >= 0 then
								t = t1
							elseif r0 + t2 * dr >= 0 then
								t = t2
							else
								return 0, 0, 0, 0
							end
						end
						return stop_color(stops, t, mode)
					end)
				else
					local cx, cy, a0, a1 = op[4], op[5], op[6], op[7]
					if a1 ~= a0 then
						fill(function(x, y)
							local ang = atan2(y - cy, x - cx)
							if ang < 0 then ang = ang + 2 * pi end
							return stop_color(stops, (ang - a0) / (a1 - a0), mode)
						end)
					end
				end
			elseif kind == "image" then
				local ext = op[6]
				local img = ext and ext.width ~= 0 and ext.height ~= 0 and decode_image(op[2], op[3], op[4], op[5])
				if img then
					local levels = mip_levels(img)
					local m = xforms[#xforms]
					-- Image pixels per canvas pixel along x, to pick a level.
					local scale = img.w / (abs(ext.width) * sqrt(m[1] * m[1] + m[2] * m[2]))
					local lv = 1
					while lv < #levels and scale >= 2 do
						lv = lv + 1
						scale = scale / 2
					end
					local im = levels[lv]
					local xb, yb, ew, eh = ext.x_bearing, ext.y_bearing, ext.width, ext.height
					fill(function(x, y)
						return sample(im, (x - xb) / ew * im.w, (y - yb) / eh * im.h)
					end)
				end
			elseif kind == "push_group" then
				dst = layer(n)
				groups[#groups + 1] = dst
			elseif kind == "pop_group" then
				if #groups > 1 then
					local src = groups[#groups]
					groups[#groups] = nil
					dst = groups[#groups]
					composite(dst, src, n, op[2])
				end
			end
		end
		local out = memory.pixels(n)
		for i = 0, n - 1 do
			local o = i * 4
			local a = min(1, max(0, dst[o + 3]))
			local function ch(v) return floor(min(a, max(0, v)) * 255 + 0.5) end
			out[i] = bor(lshift(floor(a * 255 + 0.5), 24), lshift(ch(dst[o]), 16), lshift(ch(dst[o + 1]), 8), ch(dst[o + 2]))
		end
		return { w = w, h = h, left = left, top = top, px = out, fg = used_fg }
	end

	return M
end
