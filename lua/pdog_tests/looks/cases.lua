-- What a look can say, once as CSS and once as a display list (draw.display_list), for
-- lua/pdog_tests/by_hand/looks_test.lua to compare. Each case is drawn in a cell of 160 x 160
-- pixels, over white.
--
--   cases(pictures, text) -> { { name, html, draw = function(list) } }
--     pictures: { [name] = { px, w, h } }, which the html
--     knows as name.png; text(string, size): a layout in the font that it calls T
local display = require("draw.display_list")
local shapes = require("draw.shape")
--: DrawCase = Function({ display.DisplayList }, {})

return function(pictures, text)
	local cases = {}
	local function case(name, html, draw)
		--: is(draw, DrawCase)
		cases[#cases + 1] = { name = name, html = html, draw = draw }
	end
	-- An element of 100 x 100 at 30, 30.
	local function box(css, inner)
		return ('<div style="position:absolute;left:30px;top:30px;width:100px;height:100px;box-sizing:border-box;%s">%s</div>')
			:format(css, inner or "")
	end
	local function at(x, y, w, h, css, inner)
		return ('<div style="position:absolute;left:%gpx;top:%gpx;width:%gpx;height:%gpx;box-sizing:border-box;%s">%s</div>')
			:format(x, y, w, h, css, inner or "")
	end
	local BLUE, RED, GREEN, INK = 0xff3060c0, 0xffd03020, 0xff20a050, 0xff20242b
	local function rect(more)
		--: is(more, Optional(shapes.Shape))
		--: returns(shapes.Shape)
		local s = { x = 30, y = 30, width = 100, height = 100 }
		for k, v in pairs(more or {}) do s[k] = v end
		return s
	end
	local function new(draw)
		--: is(draw, DrawCase)
		--: returns(display.DisplayList)
		local l = display.new()
		draw(l)
		return l
	end

	-- Shapes
	case("round corners", box("background:#3060c0;border-radius:12px"), function(l) l:shape(rect({ corner_radius = 12 }), BLUE) end)
	case("a circle", box("background:#3060c0;border-radius:50%"), function(l) l:shape(rect({ corner_radius = 50 }), BLUE) end)
	case("corners of their own", box("background:#3060c0;border-radius:60px 10px 30px 0/30px 40px 20px 0"), function(l)
		l:shape(rect({ corners = { 60, 30, 10, 40, 30, 20, 0, 0 } }), BLUE)
	end)
	case("corners too large", box("background:#3060c0;border-radius:90px 60px 10px 20px"), function(l)
		l:shape(rect({ corners = { 90, 90, 60, 60, 10, 10, 20, 20 } }), BLUE)
	end)
	case("a border", box("border:3px solid #d03020;border-radius:20px;background:#3060c0"), function(l)
		l:shape(shapes.inset_box(rect({ corner_radius = 20 }), 1.5), BLUE)
		l:shape(rect({ corner_radius = 20, border = 3 }), RED)
	end)
	case("a translucent border", box("border:10px solid rgba(208,48,32,.5);border-radius:14px"), function(l)
		l:shape(rect({ corner_radius = 14, border = 10 }), 0x80d03020)
	end)
	case("cut to a polygon", box("background:#3060c0;clip-path:polygon(50% 0,100% 100%,0 70%)"), function(l)
		l:shape({ path = { { { 80, 30, 1 }, { 130, 130, 1 }, { 30, 100, 1 } } } }, BLUE)
	end)
	-- Shadows
	local function shadow(css, blur, dx, dy, spread, round, color, more)
		case("shadow " .. css, box("box-shadow:" .. css .. ";" .. (more or "background:#fff;") .. "border-radius:" .. (round or 0) .. "px"),
			function(l)
				local s = rect(shapes.inset_box({ x = 30 + dx, y = 30 + dy, width = 100, height = 100, corner_radius = round or 0, blur = blur }, -spread))
				s.hole = rect({ corner_radius = round or 0 })
				l:shape(s, color)
			end)
	end
	shadow("0 0 20px #000", 20, 0, 0, 0, 0, 0xff000000)
	shadow("0 4px 12px rgba(0,0,0,.4)", 12, 0, 4, 0, 12, 0x66000000)
	shadow("0 0 3px #000", 3, 0, 0, 0, 0, 0xff000000)
	shadow("0 0 4px #000", 4, 0, 0, 0, 12, 0xff000000)
	shadow("6px 8px 30px 5px #000", 30, 6, 8, 5, 30, 0xff000000)
	shadow("0 0 60px #000", 60, 0, 0, 0, 20, 0xff000000)
	shadow("0 0 0 6px #d03020", 0, 0, 0, 6, 4, RED)
	shadow("8px 8px 0 rgba(0,0,0,.5)", 0, 8, 8, 0, 10, 0x80000000, "background:none;")
	shadow("0 0 20px rgba(0,0,0,.8)", 20, 0, 0, 0, 40, 0xcc000000, "background:none;")
	case("shadow inside", box("box-shadow:inset 0 3px 16px 2px #000;border-radius:16px;background:#fff"), function(l)
		l:shape(rect({ corner_radius = 16, hole = { x = 32, y = 35, width = 96, height = 96, corner_radius = 14, blur = 16 } }), 0xff000000)
	end)
	case("shadow of a circle", box("box-shadow:0 0 24px #000;border-radius:50%;background:#fff"), function(l)
		l:shape(rect({ corner_radius = 50, blur = 24, hole = rect({ corner_radius = 50 }) }), 0xff000000)
	end)
	case("shadow of something thin", at(20, 76, 120, 6, "box-shadow:0 0 20px #000;border-radius:3px;background:#fff"), function(l)
		l:shape({ x = 20, y = 76, width = 120, height = 6, corner_radius = 3, blur = 20, hole = { x = 20, y = 76, width = 120, height = 6, corner_radius = 3 } }, 0xff000000)
	end)
	-- Gradients
	local function gradient(css, paint)
		case(css, box("background:" .. css), function(l) l:shape(rect(), type(paint) == "function" and paint() or paint) end)
	end
	local function linear(angle, stops, repeats)
		local x0, y0, x1, y1 = display.calculate_css_gradient_line(30, 30, 100, 100, angle)
		return { discriminator = "linear", x0 = x0, y0 = y0, x1 = x1, y1 = y1, color_stops = stops, is_repeating = repeats }
	end
	gradient("linear-gradient(#d03020,#3060c0)", linear(math.pi, { { 0, RED }, { 1, BLUE } }))
	gradient("linear-gradient(30deg,#d03020,#20a050 30%,#3060c0)", linear(math.pi / 6, { { 0, RED }, { 0.3, GREEN }, { 1, BLUE } }))
	gradient("linear-gradient(90deg,rgba(208,48,32,1),rgba(48,96,192,0))", linear(math.pi / 2, { { 0, RED }, { 1, 0x003060c0 } }))
	gradient("repeating-linear-gradient(45deg,#d03020 0 10px,#3060c0 10px 20px)", function()
		local l = linear(math.pi / 4, { { 0, RED }, { 0.5, RED }, { 0.5, BLUE }, { 1, BLUE } }, true)
		local d = math.sqrt(2) * 100
		l.x1, l.y1 = l.x0 + (l.x1 - l.x0) * 20 / d, l.y0 + (l.y1 - l.y0) * 20 / d
		return l
	end)
	gradient("radial-gradient(50px 30px at 40px 50px,#fff,#d03020 60%,#20242b)",
		{ discriminator = "radial", x = 70, y = 80, radius_x = 50, radius_y = 30, color_stops = { { 0, 0xffffffff }, { 0.6, RED }, { 1, INK } } })
	gradient("repeating-radial-gradient(circle 20px at 50px 50px,#fff,#3060c0)",
		{ discriminator = "radial", x = 80, y = 80, radius_x = 20, radius_y = 20, color_stops = { { 0, 0xffffffff }, { 1, BLUE } }, is_repeating = true })
	gradient("conic-gradient(from 45deg at 50px 60px,#d03020,#20a050,#3060c0,#d03020)",
		{ discriminator = "conic", x = 80, y = 90, angle = math.pi / 4, color_stops = { { 0, RED }, { 1 / 3, GREEN }, { 2 / 3, BLUE }, { 1, RED } } })
	-- Pictures
	local photo, tile, frame = pictures.photo, pictures.tile, pictures.frame
	case("a picture larger", box("background:url(photo.png) 0 0/100px 100px"), function(l)
		l:shape(rect(), { discriminator = "image", image = photo, x = 30, y = 30, width = 100, height = 100 })
	end)
	case("a picture smaller", box("background:url(photo.png) 0 0/21px 14px no-repeat"), function(l)
		l:shape({ x = 30, y = 30, width = 21, height = 14 }, { discriminator = "image", image = photo, x = 30, y = 30, width = 21, height = 14 })
	end)
	case("a picture a little smaller", box("background:url(photo.png) 0 0/45px 30px no-repeat"), function(l)
		l:shape({ x = 30, y = 30, width = 45, height = 30 }, { discriminator = "image", image = photo, x = 30, y = 30, width = 45, height = 30 })
	end)
	case("a picture that fills", box("background:url(photo.png) center/cover;border-radius:20px"), function(l)
		l:shape(rect({ corner_radius = 20 }), { discriminator = "image", image = photo, x = 5, y = 30, width = 150, height = 100 })
	end)
	case("tiles", box("background:url(tile.png) 5px 7px #20a050"), function(l)
		l:shape(rect(), GREEN)
		l:shape(rect(), { discriminator = "image", image = tile, x = 35, y = 37, width = 16, height = 16, is_tiled = true })
	end)
	case("larger tiles", box("background:url(tile.png) 0 0/25px 25px"), function(l)
		l:shape(rect(), { discriminator = "image", image = tile, x = 30, y = 30, width = 25, height = 25, is_tiled = true })
	end)
	case("a frame of nine", box("border:20px solid transparent;border-image:url(frame.png) 10 fill/20px"), function(l)
		l:shape(rect(), { discriminator = "image", image = frame, x = 30, y = 30, width = 100, height = 100, nine_slice_insets = { 10, 10, 10, 10 },
			nine_slice_border_widths = { 20, 20, 20, 20 } })
	end)
	case("a frame of nine, round", box("border:10px solid transparent;border-image:url(frame.png) 10 fill/10px round"), function(l)
		l:shape(rect(), { discriminator = "image", image = frame, x = 30, y = 30, width = 100, height = 100, nine_slice_insets = { 10, 10, 10, 10 },
			nine_slice_border_widths = { 10, 10, 10, 10 }, is_tiled = true })
	end)
	-- Turned, scaled, moved
	local function moved(name, css, inner_css, map, draw)
		--: is(draw, DrawCase)
		case(name, box("transform:" .. css .. ";" .. inner_css), function(l) l:group(new(draw), { transform = map }) end)
	end
	local about = display.create_rotation_scale_affine
	moved("turned", "rotate(17deg)", "background:#3060c0", about(80, 80, math.rad(17), 1, 1), function(l) l:fill(30, 30, 100, 100, BLUE) end)
	moved("turned, with a border", "rotate(-30deg)", "background:#fff;border:4px solid #d03020;border-radius:16px;box-shadow:0 4px 16px #000",
		about(80, 80, math.rad(-30), 1, 1), function(l)
			-- As browsers do it: what lies under something solid reaches a little below it, so that nothing
			-- shines through where both cover part of a pixel.
			l:shape({ x = 30, y = 34, width = 100, height = 100, corner_radius = 16, blur = 16, hole = shapes.inset_box(rect({ corner_radius = 16 }), 1) }, 0xff000000)
			l:shape(shapes.inset_box(rect({ corner_radius = 16 }), 2), 0xffffffff)
			l:shape(rect({ corner_radius = 16, border = 4 }), RED)
		end)
	moved("larger", "scale(1.27)", "background:#3060c0;border-radius:10px", about(80, 80, 0, 1.27, 1.27), function(l)
		l:shape(rect({ corner_radius = 10 }), BLUE)
	end)
	moved("moved by half a pixel", "translate(.5px,.5px)", "background:#3060c0", { a = 1, b = 0, c = 0, d = 1, e = 0.5, f = 0.5 }, function(l)
		l:fill(30, 30, 100, 100, BLUE)
	end)
	moved("skewed", "matrix(1,.2,-.3,.8,0,0)", "background:linear-gradient(90deg,#d03020,#3060c0)",
		{ a = 1, b = 0.2, c = -0.3, d = 0.8, e = 80 - 80 + 0.3 * 80, f = 80 - 0.2 * 80 - 0.8 * 80 }, function(l) l:shape(rect(), linear(math.pi / 2, { { 0, RED }, { 1, BLUE } })) end)
	moved("a turned picture", "rotate(20deg)", "background:url(photo.png) 0 0/100px 100px", about(80, 80, math.rad(20), 1, 1), function(l)
		l:shape(rect(), { discriminator = "image", image = photo, x = 30, y = 30, width = 100, height = 100 })
	end)
	-- Text
	local function written(name, css, map)
		case(name, '<div style="position:absolute;left:20px;top:60px;font:20px/normal T;color:#20242b;white-space:pre;transform-origin:60px 20px;'
			.. css .. '">Turned text</div>', function(l)
			l:group(new(function(m) m:text(text("Turned text", 20), 20, 60, INK) end), { transform = map })
		end)
	end
	written("text", "", nil)
	written("text, turned", "transform:rotate(-24deg)", about(80, 80, math.rad(-24), 1, 1))
	written("text, larger", "transform:scale(1.4)", about(80, 80, 0, 1.4, 1.4))
	written("text, skewed", "transform:matrix(1,0,-.5,1.5,0,0)", { a = 1, b = 0, c = -0.5, d = 1.5, e = 40, f = -40 })
	-- Groups
	local function two(l)
		--: is(l, display.DisplayList)
		l:shape({ x = 30, y = 30, width = 70, height = 70, corner_radius = 10 }, BLUE)
		l:shape({ x = 60, y = 60, width = 70, height = 70, corner_radius = 10 }, RED)
	end
	local TWO = at(0, 0, 70, 70, "background:#3060c0;border-radius:10px") .. at(30, 30, 70, 70, "background:#d03020;border-radius:10px")
	case("half solid", box("opacity:.5", TWO), function(l) l:group(new(two), { opacity = 0.5 }) end)
	case("half solid in half solid", box("opacity:.5", at(0, 0, 100, 100, "opacity:.5", TWO)), function(l)
		l:group(new(function(m) m:group(new(two), { opacity = 0.5 }) end), { opacity = 0.5 })
	end)
	case("cut to an ellipse", box("clip-path:ellipse(50px 35px)", TWO), function(l)
		l:group(new(two), { clip_shape = { x = 30, y = 45, width = 100, height = 70, corners = { 50, 35, 50, 35, 50, 35, 50, 35 } } })
	end)
	case("cut to round corners", box("overflow:hidden;border-radius:24px", TWO), function(l) l:group(new(two), { clip_shape = rect({ corner_radius = 24 }) }) end)
	for _, mode in ipairs({ "multiply", "screen", "overlay", "darken", "lighten", "color-dodge", "color-burn", "hard-light", "soft-light",
		"difference", "exclusion", "hue", "saturation", "color", "luminosity" }) do
		case(mode, box("background:linear-gradient(90deg,#d03020,#20a050,#3060c0)")
			.. at(20, 50, 120, 60, "mix-blend-mode:" .. mode .. ";background:linear-gradient(rgba(240,200,40,1),rgba(20,60,120,.4))"), function(l)
			l:shape(rect(), linear(math.pi / 2, { { 0, RED }, { 0.5, GREEN }, { 1, BLUE } }))
			l:group(new(function(m)
				m:shape({ x = 20, y = 50, width = 120, height = 60 }, { discriminator = "linear", x0 = 0, y0 = 50, x1 = 0, y1 = 110,
					color_stops = { { 0, 0xfff0c828 }, { 1, 0x66143c78 } } })
			end), { blend_mode = (mode:gsub("-", "_")) })
		end)
	end
	return cases
end
