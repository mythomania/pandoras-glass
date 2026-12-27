-- What an SVG file shows, with all references followed: groups, shapes, pictures. svg.painting draws it, at any size.
--
--   scene.read(root, shaped, images) -> a Scene. root: of svg.markup
--     shaped: texts as outlines, by their key (scene.key), and images: how large the pictures in it are, by their address. What it needs and doesn't have yet is in `texts` and `pictures` of the Scene, and isn't shown
--   scene.key(families, weight, is_italic, language, text): scene.unkey(key) -> the same five
--
-- Not in it: animations, scripts, fonts in SVG, and everything outside of the file. `lacks` says which of that the file has.
local affine = require("draw.affine")
local harfbuzz = require("text.harfbuzz")
local paths = require("svg.paths")
local style = require("svg.style")
local texts = require("svg.texts")
local tree = require("pages.tree")

local M = {}

--: local Affine = harfbuzz.Affine
--: local Element = tree.Element
--: local Path = paths.Path
--: local Style = style.Style
--: local Box = texts.Box
--: Stop = { at = Number, r = Number, g = Number, b = Number, a = Number }
-- is_box: its numbers are parts of the box of what is painted. Linear: from x1, y1 to x2, y2. Radial: around x2, y2 with radius r, from fx, fy with radius fr
--: Gradient = { is_radial = Boolean, is_box = Boolean, transform = Affine, spread = String, stops = List(Stop), x1 = Number, y1 = Number, x2 = Number, y2 = Number, r = Number, fx = Number, fy = Number, fr = Number }
-- view: the viewBox and preserveAspectRatio. is_content_box: also what is in it is in parts of the box
--: Pattern = { is_box = Boolean, is_content_box = Boolean, transform = Affine, x = Number, y = Number, w = Number, h = Number, view = Optional(View), nodes = List(Node), is_clipped = Boolean }
--: View = { x = Number, y = Number, w = Number, h = Number, keep = String }
--: Paint = { r = Number, g = Number, b = Number, a = Number, gradient = Optional(Gradient), pattern = Optional(Pattern) }
-- is_fixed: as wide on the screen whatever the transforms are
--: Stroke = { paint = Paint, width = Number, cap = String, join = String, limit = Number, dashes = List(Number), offset = Number, is_fixed = Boolean }
-- box: of what `objectBoundingBox` means, which is the whole text for a part of one
--: Shape = { is = "shape", path = Path, box = Box, ink = Box, fill = Optional(Paint), is_even_odd = Boolean, stroke = Optional(Stroke), is_stroke_first = Boolean }
--: Image = { is = "image", address = String, x = Number, y = Number, w = Number, h = Number, box = Box, ink = Box, is_sharp = Boolean }
--: Clip = { is_box = Boolean, transform = Affine, nodes = List(Node), clip = Optional(Clip) }
--: Mask = { is_box = Boolean, is_content_box = Boolean, is_alpha = Boolean, x = Number, y = Number, w = Number, h = Number, nodes = List(Node), clip = Optional(Clip), mask = Optional(Mask) }
-- One step of a filter: its name, its attributes, what says the color, and the elements in it
--: Primitive = { name = String, attributes = Map(String, String), style = Style, parts = List({ name = String, attributes = Map(String, String) }) }
--: Filter = { is_box = Boolean, is_content_box = Boolean, x = Number, y = Number, w = Number, h = Number, steps = List(Primitive) }
-- box, ink: in its own units, before `transform`. frame: what is outside of it isn't shown
--: Group = { is = "group", transform = Affine, nodes = List(Node), opacity = Number, blend = String, is_isolated = Boolean, clip = Optional(Clip), mask = Optional(Mask), filters = List(Filter), frame = Optional(Box), box = Optional(Box), ink = Optional(Box) }
--: Node = OneOf(Group, Shape, Image)
-- view: takes its units to pixels
--: Scene = { width = Number, height = Number, group = Group, texts = List(String), pictures = List(String), lacks = List(String) }
--: local Size = texts.Size

-- With what <use> repeats, as a few of them can stand for billions.
local MOST_NODES, DEEPEST = 200000, 60
-- The longest side of a picture (pixels): what is larger is shown smaller.
local LONGEST = 2 ^ 15

local abs, floor, max, min, sqrt = math.abs, math.floor, math.max, math.min, math.sqrt
local SAME = { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 } --: is(SAME, Affine)
local EVERYWHERE = 1e15
-- The steps of filters that svg.filters does.
M.FILTERS = { feGaussianBlur = true, feOffset = true, feFlood = true, feColorMatrix = true, feMerge = true, feComposite = true, feBlend = true, feDropShadow = true, feComponentTransfer = true, feMorphology = true, feTile = true } --: is(M.FILTERS, Set(String))

M.key, M.unkey = texts.key, texts.unkey

local function joined(a, b)
	--: is(a, Optional(Box)); is(b, Optional(Box))
	if not a or not b then return a or b end
	return { x0 = min(a.x0, b.x0), y0 = min(a.y0, b.y0), x1 = max(a.x1, b.x1), y1 = max(a.y1, b.y1) }
end
--: is_function(joined, { Optional(Box), Optional(Box) }, { Optional(Box) })

local function mapped(by, box)
	--: is(by, Affine); is(box, Optional(Box))
	if not box then return nil end
	local x0, y0, x1, y1 = affine.around(by, box.x0, box.y0, box.x1, box.y1)
	return { x0 = x0, y0 = y0, x1 = x1, y1 = y1 }
end
--: is_function(mapped, { Affine, Optional(Box) }, { Optional(Box) })
M.mapped = mapped

local function elements_of(element)
	--: is(element, Element)
	local out = {} --: is(out, List(Element))
	for _, node in ipairs(element.nodes) do
		if node.is == "element" then out[#out + 1] = node else end
	end
	return out
end
--: is_function(elements_of, { Element }, { List(Element) })

local function view_of(element)
	--: is(element, Element)
	local n = paths.numbers(element.attributes.viewBox or "")
	local x, y, w, h = n[1], n[2], n[3], n[4]
	if not x or not y or not w or not h or not (w > 0 and h > 0) then return nil end
	return { x = x, y = y, w = w, h = h, keep = element.attributes.preserveAspectRatio or "" }
end
--: is_function(view_of, { Element }, { Optional(View) })

-- What takes a viewBox into w by h. The second: whether something of it can be outside.
local function fitted(view, w, h)
	--: is(view, View); is(w, Number); is(h, Number)
	local sx, sy, keep = w / view.w, h / view.h, view.keep:gsub("^%s*defer%s+", "")
	if keep:find("^%s*none") then return { a = sx, b = 0, c = 0, d = sy, e = -view.x * sx, f = -view.y * sy }, false end
	local is_slice = keep:find("slice", 1, true) ~= nil
	local by = is_slice and max(sx, sy) or min(sx, sy)
	local x = keep:find("xMin", 1, true) and 0 or keep:find("xMax", 1, true) and 1 or 0.5
	local y = keep:find("YMin", 1, true) and 0 or keep:find("YMax", 1, true) and 1 or 0.5
	return { a = by, b = 0, c = 0, d = by, e = (w - view.w * by) * x - view.x * by, f = (h - view.h * by) * y - view.y * by }, true
end
--: is_function(fitted, { View, Number, Number }, { Affine, Boolean })
M.fitted = fitted

local SHAPES = { path = true, rect = true, circle = true, ellipse = true, line = true, polyline = true, polygon = true } --: is(SHAPES, Set(String))
local MOVES = { animate = true, animateTransform = true, animateMotion = true, set = true, animateColor = true } --: is(MOVES, Set(String))

-- Where markers are: each point of the path, and the directions from which it comes and to which it goes.
--: Corner = { x = Number, y = Number, from_x = Number, from_y = Number, to_x = Number, to_y = Number }
local function corners_of(path)
	--: is(path, Path)
	local all, at, x, y, start = {}, 1, 0, 0, 1 --: is(all, List(Corner))
	local function add(px, py, dx, dy, ex, ey)
		--: is(px, Number); is(py, Number); is(dx, Number); is(dy, Number); is(ex, Number); is(ey, Number)
		local last = all[#all]
		if last and last.to_x == 0 and last.to_y == 0 then last.to_x, last.to_y = dx, dy end
		all[#all + 1] = { x = px, y = py, from_x = ex, from_y = ey, to_x = 0, to_y = 0 }
	end
	while at <= #path do
		local kind = path[at] or paths.CLOSE
		local count = paths.COUNTS[kind] or 0
		if kind == paths.CLOSE then
			local first = all[start]
			if first then
				local dx, dy = first.x - x, first.y - y
				add(first.x, first.y, dx, dy, dx, dy)
				local last = all[#all]
				if last then last.to_x, last.to_y = first.to_x, first.to_y end
				first.from_x, first.from_y = dx, dy
				x, y = first.x, first.y
			end
		else
			local to_x, to_y = path[at + count - 1] or 0, path[at + count] or 0
			if kind == paths.MOVE then
				all[#all + 1] = { x = to_x, y = to_y, from_x = 0, from_y = 0, to_x = 0, to_y = 0 }
				start = #all
			elseif kind == paths.CURVE then
				local ax, ay, bx, by = path[at + 1] or 0, path[at + 2] or 0, path[at + 3] or 0, path[at + 4] or 0
				local dx, dy, ex, ey = ax - x, ay - y, to_x - bx, to_y - by
				if dx == 0 and dy == 0 then dx, dy = bx - x, by - y end
				if ex == 0 and ey == 0 then ex, ey = to_x - ax, to_y - ay end
				add(to_x, to_y, dx, dy, ex, ey)
			else add(to_x, to_y, to_x - x, to_y - y, to_x - x, to_y - y) end
			x, y = to_x, to_y
		end
		at = at + 1 + count
	end
	return all
end
--: is_function(corners_of, { Path }, { List(Corner) })

function M.read(root, shaped, images)
	--: is(root, Element); is(shaped, Map(String, texts.Shaped)); is(images, Map(String, Size))
	local sheets, by_id, lacking, lacks = style.sheets(root), {}, {}, {} --: is(by_id, Map(String, Element)); is(lacking, Set(String)); is(lacks, List(String))
	local wanted_texts, wanted_pictures, has_asked, count = {}, {}, {}, 0 --: is(wanted_texts, List(String)); is(wanted_pictures, List(String)); is(has_asked, Set(String))
	local styles = {} --: is(styles, Map(Element, Style))
	-- What is being read, so that nothing is in itself.
	local reading, depth = {}, 0 --: is(reading, Set(Element))

	local function lack(what)
		--: is(what, String)
		if not lacking[what] then lacking[what], lacks[#lacks + 1] = true, what end
	end
	for _, one in ipairs(tree.all(root)) do
		local id = one.attributes.id
		if id and not by_id[id] then by_id[id] = one end
		if MOVES[one.name] then lack("animations") elseif one.name == "script" then lack("scripts") end
	end
	if root.attributes.id then by_id[root.attributes.id] = by_id[root.attributes.id] or root end

	local function new_node()
		count = count + 1
		if count > MOST_NODES then error("it has more than " .. MOST_NODES .. " elements, including those that <use> repeats", 0) end
	end
	-- As it's in the file, for what is only referred to.
	local function style_of(element)
		--: is(element, Element)
		local own = styles[element]
		if own then return own end
		local parent = element.parent
		own = style.of(sheets, element, parent and parent.name ~= "" and style_of(parent) or nil)
		styles[element] = own
		return own
	end
	--: is_function(style_of, { Element }, { Style })
	local function referred(text)
		--: is(text, Optional(String))
		local id = (text or ""):match("^%s*url%(%s*[\"']?#([^\"')]+)[\"']?%s*%)") or (text or ""):match("^%s*#(.+)$")
		return id and by_id[id] or nil
	end
	--: is_function(referred, { Optional(String) }, { Optional(Element) })
	local function font_px(own)
		--: is(own, Style)
		return tonumber(own["font-size"]) or 16
	end
	--: is_function(font_px, { Style }, { Number })

	-- view: how large 100 % is.
	--: Around = { view = Size, fill = Optional(Paint), stroke = Optional(Paint), is_clip = Boolean }
	local nodes_of
	local add_node
	local paint_of
	local clip_of
	local mask_of

	local function around_of(view, fill, stroke, is_clip)
		--: is(view, Size); is(fill, Optional(Paint)); is(stroke, Optional(Paint)); is(is_clip, Boolean)
		return { view = view, fill = fill, stroke = stroke, is_clip = is_clip }
	end
	--: is_function(around_of, { Size, Optional(Paint), Optional(Paint), Boolean }, { Around })
	local function painted(r, g, b, a, gradient, pattern)
		--: is(r, Number); is(g, Number); is(b, Number); is(a, Number); is(gradient, Optional(Gradient)); is(pattern, Optional(Pattern))
		return { r = r, g = g, b = b, a = a, gradient = gradient, pattern = pattern }
	end
	--: is_function(painted, { Number, Number, Number, Number, Optional(Gradient), Optional(Pattern) }, { Paint })

	local function inside(element, read)
		--: is(element, Element); is(read, Function({}, {}))
		if reading[element] or depth >= DEEPEST then return end
		reading[element], depth = true, depth + 1
		read()
		reading[element], depth = nil, depth - 1
	end
	--: is_function(inside, { Element, Function({}, {}) }, {})

	-- Gradients and patterns take what they don't say from the one that they refer to.
	local function chain(element)
		--: is(element, Element)
		local all, one = {}, element --: is(all, List(Element)); is(one, Optional(Element))
		while one and #all < 16 do
			all[#all + 1] = one
			one = referred(one.attributes.href)
		end
		return all
	end
	--: is_function(chain, { Element }, { List(Element) })
	local function said(all, name)
		--: is(all, List(Element)); is(name, String)
		for _, one in ipairs(all) do if one.attributes[name] then return one.attributes[name] end end
		return nil
	end
	--: is_function(said, { List(Element), String }, { Optional(String) })

	local gradients = {} --: is(gradients, Map(Element, Gradient))
	local function gradient_of(element, around)
		--: is(element, Element); is(around, Around)
		local all, stops = chain(element), {} --: is(stops, List(Stop))
		local known = gradients[element]
		if known then return known end
		for _, one in ipairs(all) do
			if #stops == 0 then
				local last = 0
				for _, node in ipairs(elements_of(one)) do
					if node.name == "stop" then
						local own = style_of(node)
						local r, g, b, a = style.color(own["stop-color"] or "black", own)
						last = max(last, min(1, max(0, style.number(node.attributes.offset, 0))))
						stops[#stops + 1] = { at = last, r = r or 0, g = g or 0, b = b or 0, a = (a or 1) * max(0, min(1, style.number(own["stop-opacity"], 1))) }
					end
				end
			end
		end
		local is_box, is_radial = said(all, "gradientUnits") ~= "userSpaceOnUse", element.name == "radialGradient"
		local w, h = is_box and 1 or around.view.w, is_box and 1 or around.view.h
		local px = font_px(style_of(element))
		local function length(name, usual, base)
			--: is(name, String); is(usual, String); is(base, Number)
			return style.length(said(all, name) or usual, base, px) or 0
		end
		--: is_function(length, { String, String, Number }, { Number })
		local out = { is_radial = is_radial, is_box = is_box, transform = style.transform(said(all, "gradientTransform") or style_of(element).transform), spread = said(all, "spreadMethod") or "pad", stops = stops, x1 = 0, y1 = 0, x2 = 0, y2 = 0, r = 0, fx = 0, fy = 0, fr = 0 } --: is(out, Gradient)
		if is_radial then
			out.x2, out.y2, out.r = length("cx", "50%", w), length("cy", "50%", h), length("r", "50%", sqrt((w * w + h * h) / 2))
			out.fx, out.fy, out.fr = length("fx", said(all, "cx") or "50%", w), length("fy", said(all, "cy") or "50%", h), length("fr", "0", sqrt((w * w + h * h) / 2))
		else out.x1, out.y1, out.x2, out.y2 = length("x1", "0", w), length("y1", "0", h), length("x2", "100%", w), length("y2", "0", h) end
		if is_box or not (said(all, "x1") or said(all, "cx") or "0"):find("%%") then gradients[element] = out end
		return out
	end
	--: is_function(gradient_of, { Element, Around }, { Gradient })

	local patterns = {} --: is(patterns, Map(Element, Pattern))
	local function pattern_of(element, around)
		--: is(element, Element); is(around, Around)
		local known = patterns[element]
		if known then return known end
		local all, with = chain(element), nil --: is(with, Optional(Element))
		for _, one in ipairs(all) do
			if not with and elements_of(one)[1] then with = one end
		end
		if not with then return nil end
		local own, view = style_of(with), nil --: is(view, Optional(View))
		for _, one in ipairs(all) do view = view or view_of(one) end
		local is_box, px = said(all, "patternUnits") ~= "userSpaceOnUse", font_px(own)
		local w, h = is_box and 1 or around.view.w, is_box and 1 or around.view.h
		local out = { is_box = is_box, is_content_box = not view and said(all, "patternContentUnits") == "objectBoundingBox", transform = style.transform(said(all, "patternTransform") or style_of(element).transform),
			x = style.length(said(all, "x"), w, px) or 0, y = style.length(said(all, "y"), h, px) or 0, w = style.length(said(all, "width"), w, px) or 0, h = style.length(said(all, "height"), h, px) or 0,
			view = view, nodes = {}, is_clipped = own.overflow ~= "visible" } --: is(out, Pattern)
		if not (out.w > 0 and out.h > 0) then return nil end
		local source, is_read = with, false --: is(source, Element)
		inside(element, function() inside(source, function() end) out.nodes, is_read = nodes_of(source, own, around_of(view and { w = view.w, h = view.h } or around.view, nil, nil, false)), true end)
		if not is_read then return nil end
		patterns[element] = out
		return out
	end
	--: is_function(pattern_of, { Element, Around }, { Optional(Pattern) })

	function paint_of(text, own, alpha, around)
		--: is(text, Optional(String)); is(own, Style); is(alpha, Number); is(around, Around)
		if not text or text == "none" or alpha <= 0 then return nil end
		if text == "context-fill" or text == "context-stroke" then
			local other = around.stroke
			if text == "context-fill" then other = around.fill end
			return other and painted(other.r, other.g, other.b, other.a * alpha, other.gradient, other.pattern) or nil
		end
		if text:find("^%s*url") then
			local element, rest = referred(text), text:match("%)%s*(.-)%s*$") or ""
			if element and (element.name == "linearGradient" or element.name == "radialGradient") then
				local gradient = gradient_of(element, around)
				local first = gradient.stops[1]
				if not first then return nil end
				if #gradient.stops == 1 then return painted(first.r, first.g, first.b, first.a * alpha, nil, nil) end
				return painted(0, 0, 0, alpha, gradient, nil)
			elseif element and element.name == "pattern" then
				local pattern = pattern_of(element, around)
				return pattern and painted(0, 0, 0, alpha, nil, pattern) or nil
			end
			if rest == "" or rest == "none" then return nil end
			text = rest
		end
		local r, g, b, a = style.color(text, own)
		if not r or not g or not b or not a or a * alpha <= 0 then return nil end
		return painted(r, g, b, a * alpha, nil, nil)
	end
	--: is_function(paint_of, { Optional(String), Style, Number, Around }, { Optional(Paint) })

	local clips = {} --: is(clips, Map(Element, Clip))
	function clip_of(text, around)
		--: is(text, Optional(String)); is(around, Around)
		if not text or text == "none" then return nil end
		local element = referred(text)
		if not element or element.name ~= "clipPath" then return nil end
		local known = clips[element]
		if known then return known end
		local own = style_of(element)
		local out = { is_box = element.attributes.clipPathUnits == "objectBoundingBox", transform = style.transform(own.transform), nodes = {}, clip = nil } --: is(out, Clip)
		local source = element
		inside(source, function()
			out.nodes = nodes_of(source, own, around_of(around.view, nil, nil, true))
			out.clip = clip_of(own["clip-path"], around)
			clips[source] = out
		end)
		return out
	end
	--: is_function(clip_of, { Optional(String), Around }, { Optional(Clip) })

	local masks = {} --: is(masks, Map(Element, Mask))
	function mask_of(text, around)
		--: is(text, Optional(String)); is(around, Around)
		if not text or text == "none" then return nil end
		local element = referred(text)
		if not element or element.name ~= "mask" then return nil end
		local known = masks[element]
		if known then return known end
		local own, at = style_of(element), element.attributes
		local is_box = at.maskUnits ~= "userSpaceOnUse"
		local w, h, px = is_box and 1 or around.view.w, is_box and 1 or around.view.h, font_px(own)
		local out = { is_box = is_box, is_content_box = at.maskContentUnits == "objectBoundingBox", is_alpha = own["mask-type"] == "alpha", x = style.length(at.x or "-10%", w, px) or 0, y = style.length(at.y or "-10%", h, px) or 0,
			w = style.length(at.width or "120%", w, px) or 0, h = style.length(at.height or "120%", h, px) or 0, nodes = {}, clip = nil, mask = nil } --: is(out, Mask)
		local source = element
		inside(source, function()
			out.nodes = nodes_of(source, own, around_of(around.view, nil, nil, false))
			out.clip, out.mask = clip_of(own["clip-path"], around), mask_of(own.mask, around)
			masks[source] = out
		end)
		return out
	end
	--: is_function(mask_of, { Optional(String), Around }, { Optional(Mask) })

	-- CSS's functions as the steps that they stand for (Filter Effects, 6.1).
	local function primitive(name, attributes, own)
		--: is(name, String); is(attributes, Map(String, String)); is(own, Style)
		local out = { name = name, attributes = attributes, style = own, parts = {} } --: is(out, Primitive)
		return out
	end
	--: is_function(primitive, { String, Map(String, String), Style }, { Primitive })
	local function filters_of(text, own, around)
		--: is(text, Optional(String)); is(own, Style); is(around, Around)
		local out = {} --: is(out, List(Filter))
		if not text or text == "none" then return out end
		local px = font_px(own)
		for name, bracketed in text:gmatch("([%a-]+)(%b())") do
			local content = bracketed:sub(2, -2)
			if name == "url" then
				local element = referred("url(" .. content .. ")")
				-- One that isn't there hides what refers to it, by the standard. Browsers show it.
				if element and element.name == "filter" then
					local at, steps = element.attributes, {} --: is(steps, List(Primitive))
					local is_box, its = at.filterUnits ~= "userSpaceOnUse", style_of(element)
					for _, node in ipairs(elements_of(element)) do
						if node.name:sub(1, 2) == "fe" then
							local step = primitive(node.name, node.attributes, style_of(node))
							for _, part in ipairs(elements_of(node)) do step.parts[#step.parts + 1] = { name = part.name, attributes = part.attributes } end
							steps[#steps + 1] = step
							if not M.FILTERS[step.name] then lack("some filters") end
						end
					end
					local w, h = is_box and 1 or around.view.w, is_box and 1 or around.view.h
					out[#out + 1] = { is_box = is_box, is_content_box = at.primitiveUnits == "objectBoundingBox", x = style.length(at.x or "-10%", w, px) or 0, y = style.length(at.y or "-10%", h, px) or 0, w = style.length(at.width or "120%", w, px) or 0, h = style.length(at.height or "120%", h, px) or 0, steps = steps }
				end
			else
				local step, far = nil, 0 --: is(step, Optional(Primitive))
				local srgb = { ["color-interpolation-filters"] = "sRGB", color = own.color } --: is(srgb, Style)
				if name == "blur" then
					local by = style.length(content, 0, px) or 0
					step, far = primitive("feGaussianBlur", { stdDeviation = tostring(by) }, srgb), 3 * by
				elseif name == "drop-shadow" then
					local n, color = {}, content --: is(n, List(Number))
					for word in content:gmatch("%f[%w.+-][+-]?[%d.]+%a*%f[%s%z]") do
						if #n < 3 then
							n[#n + 1] = style.length(word, 0, px) or 0
							color = color:gsub(word:gsub("%p", "%%%0"), " ", 1)
						end
					end
					srgb["flood-color"] = color:match("%S") and color:match("^%s*(.-)%s*$") or "currentcolor"
					step = primitive("feDropShadow", { dx = tostring(n[1] or 0), dy = tostring(n[2] or 0), stdDeviation = tostring(n[3] or 0) }, srgb)
					far = 3 * (n[3] or 0) + abs(n[1] or 0) + abs(n[2] or 0)
				elseif name == "grayscale" or name == "saturate" or name == "sepia" or name == "hue-rotate" then
					local by = style.number(content, 1)
					if name == "saturate" then step = primitive("feColorMatrix", { type = "saturate", values = tostring(by) }, srgb)
					elseif name == "grayscale" then step = primitive("feColorMatrix", { type = "saturate", values = tostring(1 - min(1, by)) }, srgb)
					elseif name == "hue-rotate" then step = primitive("feColorMatrix", { type = "hueRotate", values = content:match("[+-]?[%d.]+") or "0" }, srgb)
					else
						local s = 1 - min(1, by)
						step = primitive("feColorMatrix", { values = ("%f %f %f 0 0 %f %f %f 0 0 %f %f %f 0 0 0 0 0 1 0"):format(0.393 + 0.607 * s, 0.769 - 0.769 * s, 0.189 - 0.189 * s, 0.349 - 0.349 * s, 0.686 + 0.314 * s, 0.168 - 0.168 * s, 0.272 - 0.272 * s, 0.534 - 0.534 * s, 0.131 + 0.869 * s) }, srgb)
					end
				elseif name == "brightness" or name == "contrast" or name == "invert" or name == "opacity" then
					local by = style.number(content, 1)
					local slope, over, a = by, 0, 1
					if name == "contrast" then over = 0.5 - 0.5 * by elseif name == "invert" then slope, over = 1 - 2 * by, by elseif name == "opacity" then slope, a = 1, by end
					step = primitive("feColorMatrix", { values = ("%f 0 0 0 %f 0 %f 0 0 %f 0 0 %f 0 %f 0 0 0 %f 0"):format(slope, over, slope, over, slope, over, a) }, srgb)
				end
				if step then
					out[#out + 1] = { is_box = false, is_content_box = false, x = 0, y = 0, w = -1, h = far, steps = { step } }
				end
			end
		end
		return out
	end
	--: is_function(filters_of, { Optional(String), Style, Around }, { List(Filter) })

	local function length_of(element, own, name, base, usual)
		--: is(element, Element); is(own, Style); is(name, String); is(base, Number); is(usual, Number)
		return style.length(own[name] or element.attributes[name], base, font_px(own)) or usual
	end
	--: is_function(length_of, { Element, Style, String, Number, Number }, { Number })

	local function path_of(element, own, view)
		--: is(element, Element); is(own, Style); is(view, Size)
		local name, at = element.name, element.attributes
		local w, h = view.w, view.h
		local both = sqrt((w * w + h * h) / 2)
		if name == "path" then
			local css = own.d
			return paths.read(css and (css:match("^path%(%s*[\"'](.-)[\"']%s*%)$") or css) or at.d or "")
		elseif name == "rect" then
			local wide, high = length_of(element, own, "width", w, 0), length_of(element, own, "height", h, 0)
			local rx, ry = length_of(element, own, "rx", w, -1), length_of(element, own, "ry", h, -1)
			if not (wide > 0 and high > 0) then return {} end
			return paths.rectangle(length_of(element, own, "x", w, 0), length_of(element, own, "y", h, 0), wide, high, rx >= 0 and rx or max(0, ry), ry >= 0 and ry or max(0, rx))
		elseif name == "circle" or name == "ellipse" then
			local rx, ry = 0, 0
			if name == "circle" then
				rx = length_of(element, own, "r", both, 0)
				ry = rx
			else
				rx, ry = length_of(element, own, "rx", w, -1), length_of(element, own, "ry", h, -1)
				rx, ry = rx >= 0 and rx or ry, ry >= 0 and ry or rx
			end
			if not (rx > 0 and ry > 0) then return {} end
			return paths.ellipse(length_of(element, own, "cx", w, 0), length_of(element, own, "cy", h, 0), rx, ry)
		elseif name == "line" then return paths.lines({ length_of(element, own, "x1", w, 0), length_of(element, own, "y1", h, 0), length_of(element, own, "x2", w, 0), length_of(element, own, "y2", h, 0) }, false) end
		return paths.lines(paths.numbers(at.points or ""), name == "polygon")
	end
	--: is_function(path_of, { Element, Style, Size }, { Path })

	local function stroke_of(own, around)
		--: is(own, Style); is(around, Around)
		if around.is_clip then return nil end
		local paint = paint_of(own.stroke, own, max(0, min(1, style.number(own["stroke-opacity"], 1))), around)
		if not paint then return nil end
		local both, px = sqrt((around.view.w ^ 2 + around.view.h ^ 2) / 2), font_px(own)
		local width = style.length(own["stroke-width"] or "1", both, px) or 1
		if not (width > 0) then return nil end
		local dashes, sum = {}, 0 --: is(dashes, List(Number))
		for one in (own["stroke-dasharray"] or ""):gmatch("[^%s,]+") do
			local length = style.length(one, both, px)
			if not length or length < 0 or #dashes >= 1000 then
				dashes, sum = {}, 0
				break
			end
			dashes[#dashes + 1], sum = length, sum + length
		end
		if not (sum > 0) then dashes = {} end
		return { paint = paint, width = width, cap = own["stroke-linecap"] or "butt", join = own["stroke-linejoin"] or "miter", limit = max(1, style.number(own["stroke-miterlimit"], 4)), dashes = dashes,
			offset = style.length(own["stroke-dashoffset"], both, px) or 0, is_fixed = own["vector-effect"] == "non-scaling-stroke" }
	end
	--: is_function(stroke_of, { Style, Around }, { Optional(Stroke) })

	local function is_stroke_first(own)
		--: is(own, Style)
		local order = own["paint-order"] or "normal"
		local fill, stroke = order:find("fill", 1, true), order:find("stroke", 1, true)
		return stroke ~= nil and (not fill or stroke < fill)
	end
	--: is_function(is_stroke_first, { Style }, { Boolean })

	-- box: what a paint in parts of the box means, if it isn't its own.
	local function shape_of(path, own, around, box)
		--: is(path, Path); is(own, Style); is(around, Around); is(box, Optional(Box))
		local x0, y0, x1, y1 = paths.box(path)
		if not x0 or not y0 or not x1 or not y1 or own.visibility == "hidden" or own.visibility == "collapse" then return nil end
		local fill, stroke = nil, stroke_of(own, around) --: is(fill, Optional(Paint))
		if around.is_clip then fill = painted(0, 0, 0, 1, nil, nil)
		else fill = paint_of(own.fill or "black", own, max(0, min(1, style.number(own["fill-opacity"], 1))), around) end
		local far = 0
		if stroke then far = stroke.is_fixed and EVERYWHERE or stroke.width / 2 * (stroke.join == "miter" and max(1.5, stroke.limit) or 1.5) end
		local rule = own["fill-rule"]
		if around.is_clip then rule = own["clip-rule"] end
		new_node()
		local out = { is = "shape", path = path, box = box or { x0 = x0, y0 = y0, x1 = x1, y1 = y1 }, ink = { x0 = x0 - far, y0 = y0 - far, x1 = x1 + far, y1 = y1 + far }, fill = fill, is_even_odd = rule == "evenodd",
			stroke = stroke, is_stroke_first = is_stroke_first(own) } --: is(out, Shape)
		return out
	end
	--: is_function(shape_of, { Path, Style, Around, Optional(Box) }, { Optional(Shape) })

	local function group_of(nodes, transform)
		--: is(nodes, List(Node)); is(transform, Affine)
		local box, ink = nil, nil --: is(box, Optional(Box)); is(ink, Optional(Box))
		for _, node in ipairs(nodes) do
			if node.is == "group" then
				local its_box, its_ink = mapped(node.transform, node.box), mapped(node.transform, node.ink)
				box, ink = joined(box, its_box), joined(ink, its_ink)
			else box, ink = joined(box, node.box), joined(ink, node.ink) end
		end
		local out = { is = "group", transform = transform, nodes = nodes, opacity = 1, blend = "normal", is_isolated = false, clip = nil, mask = nil, filters = {}, frame = nil, box = box, ink = ink } --: is(out, Group)
		return out
	end
	--: is_function(group_of, { List(Node), Affine }, { Group })
	local function add_group(out, group)
		--: is(out, List(Node)); is(group, Group)
		out[#out + 1] = group
	end

	local function markers_of(out, element, path, own, around, shape)
		--: is(out, List(Node)); is(element, Element); is(path, Path); is(own, Style); is(around, Around); is(shape, Optional(Shape))
		local first, middle, last = referred(own["marker-start"]), referred(own["marker-mid"]), referred(own["marker-end"])
		if not first and not middle and not last then return end
		local corners = corners_of(path)
		local width = style.length(own["stroke-width"] or "1", sqrt((around.view.w ^ 2 + around.view.h ^ 2) / 2), font_px(own)) or 1
		local fill, stroke = nil, nil --: is(fill, Optional(Paint)); is(stroke, Optional(Paint))
		if shape then
			fill = shape.fill
			local line = shape.stroke
			stroke = line and line.paint
		end
		local function put(marker, corner, is_start)
			--: is(marker, Element); is(corner, Corner); is(is_start, Boolean)
			inside(marker, function()
				local its, at = style_of(marker), marker.attributes
				local view, px = view_of(marker), font_px(its)
				local w, h = style.length(at.markerWidth or "3", around.view.w, px) or 0, style.length(at.markerHeight or "3", around.view.h, px) or 0
				if not (w > 0 and h > 0) then return end
				local orient = at.orient or "0"
				local angle = math.rad(tonumber(orient:match("^[+-]?[%d.]+")) or 0)
				if orient:find("^auto") then
					local function unit(x, y)
						--: is(x, Number); is(y, Number)
						local size = sqrt(x * x + y * y)
						if size == 0 then return 0, 0 end
						return x / size, y / size
					end
					--: is_function(unit, { Number, Number }, { Number, Number })
					local ax, ay = unit(corner.from_x, corner.from_y)
					local bx, by = unit(corner.to_x, corner.to_y)
					local x, y = ax + bx, ay + by
					if abs(x) + abs(y) < 1e-9 then x, y = -by, bx end
					angle = math.atan2(y, x)
					if is_start and orient == "auto-start-reverse" then angle = angle + math.pi end
				end
				local size = at.markerUnits == "userSpaceOnUse" and 1 or width
				local co, si = math.cos(angle) * size, math.sin(angle) * size
				local place = { a = co, b = si, c = -si, d = co, e = corner.x, f = corner.y } --: is(place, Affine)
				local fits = SAME
				if view then fits = fitted(view, w, h) end
				local rx, ry = style.length(at.refX or "0", view and view.w or w, px) or 0, style.length(at.refY or "0", view and view.h or h, px) or 0
				local move = { a = 1, b = 0, c = 0, d = 1, e = -(fits.a * rx + fits.e), f = -(fits.d * ry + fits.f) } --: is(move, Affine)
				local group = group_of(nodes_of(marker, its, around_of(view and { w = view.w, h = view.h } or { w = w, h = h }, fill, stroke, false)), affine.times(place, affine.times(move, fits)))
				if its.overflow ~= "visible" and its.overflow ~= "auto" then
					local back = paths.inverse(fits)
					if back then group.frame = mapped(back, { x0 = 0, y0 = 0, x1 = w, y1 = h }) end
				end
				add_group(out, group)
			end)
		end
		--: is_function(put, { Element, Corner, Boolean }, {})
		for i, corner in ipairs(corners) do
			local marker = i == 1 and first or i == #corners and last or i > 1 and i < #corners and middle or nil
			if i == 1 and not first or i == #corners and i > 1 and not last then marker = nil end
			if marker then put(marker, corner, i == 1) end
			if #corners == 1 and last then put(last, corner, false) end
		end
	end

	local function add_picture(out, element, own, around)
		--: is(out, List(Node)); is(element, Element); is(own, Style); is(around, Around)
		local address = element.attributes.href or ""
		if around.is_clip or own.visibility == "hidden" then return end
		if not address:find("^%s*data:") then
			if address ~= "" then lack("linked images") end
			return
		end
		local size = images[address]
		if not size then
			if not has_asked[address] then has_asked[address], wanted_pictures[#wanted_pictures + 1] = true, address end
			return
		end
		if not (size.w > 0 and size.h > 0) then return end
		local x, y = length_of(element, own, "x", around.view.w, 0), length_of(element, own, "y", around.view.h, 0)
		local w, h = length_of(element, own, "width", around.view.w, -1), length_of(element, own, "height", around.view.h, -1)
		if w < 0 then w = h < 0 and size.w or h * size.w / size.h end
		if h < 0 then h = w * size.h / size.w end
		if not (w > 0 and h > 0) then return end
		local by, can_leave = fitted({ x = 0, y = 0, w = size.w, h = size.h, keep = element.attributes.preserveAspectRatio or "" }, w, h)
		local box = { x0 = 0, y0 = 0, x1 = size.w, y1 = size.h } --: is(box, Box)
		new_node()
		local image = { is = "image", address = address, x = 0, y = 0, w = size.w, h = size.h, box = box, ink = box, is_sharp = own["image-rendering"] == "pixelated" or own["image-rendering"] == "crisp-edges" } --: is(image, Image)
		local group = group_of({ image }, affine.times({ a = 1, b = 0, c = 0, d = 1, e = x, f = y }, by))
		if can_leave then
			local back = paths.inverse(by)
			if back then group.frame = mapped(back, { x0 = 0, y0 = 0, x1 = w, y1 = h }) end
		end
		add_group(out, group)
	end

	local function add_text(out, element, own, around)
		--: is(out, List(Node)); is(element, Element); is(own, Style); is(around, Around)
		local place = { view = around.view, font_px = font_px, style = function(one, parent) return style.of(sheets, one, parent) end, language = root.attributes["xml:lang"] or root.attributes.lang or "",
			find = function(key)
				local found = shaped[key]
				if not found and not has_asked[key] then has_asked[key], wanted_texts[#wanted_texts + 1] = true, key end
				return found
			end,
			path = function(href)
				local target = referred(href)
				if not target or not SHAPES[target.name] then return nil end
				return paths.moved(path_of(target, style_of(target), around.view), style.transform(style_of(target).transform))
			end } --: is(place, texts.Place)
		local pieces = {} --: is(pieces, List(texts.Piece))
		if element.name == "foreignObject" then
			local w, h = length_of(element, own, "width", around.view.w, 0), length_of(element, own, "height", around.view.h, 0)
			pieces = texts.boxed(element, own, length_of(element, own, "x", around.view.w, 0), length_of(element, own, "y", around.view.h, 0), w, h, place)
		else pieces = texts.placed(element, own, place) end
		-- Parts of its box are parts of the whole text.
		local box = nil --: is(box, Optional(Box))
		for _, piece in ipairs(pieces) do box = joined(box, piece.box) end
		for _, piece in ipairs(pieces) do
			local shape = shape_of(piece.path, piece.style, around, box)
			if shape then out[#out + 1] = shape end
		end
	end

	local function add_use(out, element, own, around)
		--: is(out, List(Node)); is(element, Element); is(own, Style); is(around, Around)
		local target = referred(element.attributes.href)
		if not target then
			local address = element.attributes.href or ""
			if address ~= "" and address:sub(1, 1) ~= "#" then lack("linked images") end
			return
		end
		local x, y = length_of(element, own, "x", around.view.w, 0), length_of(element, own, "y", around.view.h, 0)
		local shown, found = target, {} --: is(shown, Element); is(found, List(Node))
		inside(shown, function()
			if shown.name == "symbol" or shown.name == "svg" then
				local its = style.of(sheets, shown, own)
				if its.display == "none" and shown.name == "svg" then return end
				local w = length_of(element, own, "width", around.view.w, length_of(shown, its, "width", around.view.w, around.view.w))
				local h = length_of(element, own, "height", around.view.h, length_of(shown, its, "height", around.view.h, around.view.h))
				if not (w > 0 and h > 0) then return end
				local view, by = view_of(shown), SAME
				if view then by = fitted(view, w, h) end
				local group = group_of(nodes_of(shown, its, around_of(view and { w = view.w, h = view.h } or { w = w, h = h }, around.fill, around.stroke, around.is_clip)), affine.times(style.transform(its.transform), by))
				local back = paths.inverse(by)
				if back and its.overflow ~= "visible" then group.frame = mapped(back, { x0 = 0, y0 = 0, x1 = w, y1 = h }) end
				add_group(found, group)
			else add_node(found, shown, own, around) end
		end)
		if #found == 0 then return end
		if x == 0 and y == 0 then for _, one in ipairs(found) do out[#out + 1] = one end
		else add_group(out, group_of(found, { a = 1, b = 0, c = 0, d = 1, e = x, f = y })) end
	end

	-- element in what is around it, whose style is `parent`.
	function add_node(out, element, parent, around)
		--: is(out, List(Node)); is(element, Element); is(parent, Style); is(around, Around)
		local name = element.name
		if not (SHAPES[name] or name == "g" or name == "use" or name == "svg" or name == "text" or name == "image" or name == "a" or name == "switch" or name == "foreignObject") then return end
		if around.is_clip and (name == "g" or name == "svg" or name == "switch" or name == "foreignObject") then return end
		local own = style.of(sheets, element, parent)
		if own.display == "none" then return end
		depth = depth + 1
		if depth > 4 * DEEPEST then error("its elements are too deep in one another", 0) end
		local found, frame, inner = {}, nil, SAME --: is(found, List(Node)); is(frame, Optional(Box))
		if SHAPES[name] then
			local path = path_of(element, own, around.view)
			local shape = shape_of(path, own, around, nil)
			if shape then found[1] = shape end
			if not around.is_clip and (own["marker-start"] or own["marker-mid"] or own["marker-end"]) and (name == "path" or name == "line" or name == "polyline" or name == "polygon") and own.visibility ~= "hidden" then markers_of(found, element, path, own, around, shape) end
		elseif name == "use" then add_use(found, element, own, around)
		elseif name == "image" then add_picture(found, element, own, around)
		elseif name == "text" or name == "foreignObject" then add_text(found, element, own, around)
		elseif name == "svg" then
			local w, h = length_of(element, own, "width", around.view.w, around.view.w), length_of(element, own, "height", around.view.h, around.view.h)
			local x, y, view = length_of(element, own, "x", around.view.w, 0), length_of(element, own, "y", around.view.h, 0), view_of(element)
			if w > 0 and h > 0 then
				if view then inner = fitted(view, w, h) end
				inner = affine.times({ a = 1, b = 0, c = 0, d = 1, e = x, f = y }, inner)
				local back = paths.inverse(inner)
				if back and own.overflow ~= "visible" then frame = mapped(back, { x0 = x, y0 = y, x1 = x + w, y1 = y + h }) end
				found = nodes_of(element, own, around_of(view and { w = view.w, h = view.h } or { w = w, h = h }, around.fill, around.stroke, false))
			end
		elseif name == "switch" then
			local chosen, has_other = nil, false --: is(chosen, Optional(Element))
			for _, node in ipairs(elements_of(element)) do if node.name ~= "foreignObject" and node.name ~= "a" then has_other = true end end
			local language = "en"
			for _, node in ipairs(elements_of(element)) do
				-- What draw.io writes for programs that don't know HTML is more like what it means than its text alone.
				if not chosen and not (node.name == "foreignObject" and has_other) then
					local wants = node.attributes.systemLanguage
					if not wants or wants:lower():find(language, 1, true) then chosen = node end
				end
			end
			if chosen then add_node(found, chosen, own, around) end
		else found = nodes_of(element, own, around) end
		depth = depth - 1
		if #found == 0 then return end

		local transform = style.transform(own.transform)
		local origin = own["transform-origin"]
		if origin then
			-- Only as lengths, or as words about the box, with transform-box: fill-box not known.
			local a, b = origin:match("^%s*(%S+)%s*(%S*)")
			local ox, oy = style.length(a, around.view.w, font_px(own)) or a == "center" and around.view.w / 2 or 0, style.length(b, around.view.h, font_px(own)) or (b == "" or b == "center") and around.view.h / 2 or 0
			transform = affine.times({ a = 1, b = 0, c = 0, d = 1, e = ox, f = oy }, affine.times(transform, { a = 1, b = 0, c = 0, d = 1, e = -ox, f = -oy }))
		end
		local opacity, blend = around.is_clip and 1 or max(0, min(1, style.number(own.opacity, 1))), own["mix-blend-mode"] or "normal"
		local clip, mask, filters = clip_of(own["clip-path"], around), nil, {} --: is(mask, Optional(Mask)); is(filters, List(Filter))
		if not around.is_clip then mask, filters = mask_of(own.mask, around), filters_of(own.filter, own, around) end
		if opacity <= 0 then return end
		local is_plain = opacity == 1 and blend == "normal" and not clip and not mask and #filters == 0 and own.isolation ~= "isolate"
		local is_same = transform.a == 1 and transform.b == 0 and transform.c == 0 and transform.d == 1 and transform.e == 0 and transform.f == 0
		if is_plain and is_same and not frame and inner == SAME then
			for _, one in ipairs(found) do out[#out + 1] = one end
			return
		end
		new_node()
		local group = group_of(found, transform)
		if frame or inner ~= SAME then
			local content = group_of(found, inner)
			content.frame = frame
			group = group_of({ content }, transform)
		end
		group.opacity, group.blend, group.clip, group.mask, group.filters, group.is_isolated = opacity, blend, clip, mask, filters, own.isolation == "isolate"
		-- What a filter makes can go further than what it's made of.
		local box, ink = group.box, group.ink --: is(ink, Optional(Box))
		for _, filter in ipairs(filters) do
			if filter.w < 0 then if ink then ink = { x0 = ink.x0 - filter.h, y0 = ink.y0 - filter.h, x1 = ink.x1 + filter.h, y1 = ink.y1 + filter.h } end
			elseif filter.is_box then
				if box then
					local w, h = box.x1 - box.x0, box.y1 - box.y0
					ink = { x0 = box.x0 + filter.x * w, y0 = box.y0 + filter.y * h, x1 = box.x0 + (filter.x + filter.w) * w, y1 = box.y0 + (filter.y + filter.h) * h }
				end
			else ink = { x0 = filter.x, y0 = filter.y, x1 = filter.x + filter.w, y1 = filter.y + filter.h } end
		end
		group.ink = ink
		add_group(out, group)
	end
	--: is_function(add_node, { List(Node), Element, Style, Around }, {})

	function nodes_of(element, own, around)
		--: is(element, Element); is(own, Style); is(around, Around)
		local out = {} --: is(out, List(Node))
		for _, node in ipairs(elements_of(element)) do add_node(out, node, own, around) end
		return out
	end
	--: is_function(nodes_of, { Element, Style, Around }, { List(Node) })

	local own, at, view = style_of(root), root.attributes, view_of(root)
	local px = font_px(own)
	local function side(name)
		--: is(name, String)
		local text = own[name] or at[name]
		if not text or text:find("%%") then return nil end
		local length = style.length(text, 0, px)
		return length and length > 0 and length or nil
	end
	--: is_function(side, { String }, { Optional(Number) })
	local w, h = side("width"), side("height")
	if view then
		w, h = w or h and h * view.w / view.h or view.w, h or w and w * view.h / view.w or view.h
	end
	local wide, high = w or 300, h or 150
	local by = min(1, LONGEST / max(wide, high))
	local width, height = max(1, floor(wide * by + 0.5)), max(1, floor(high * by + 0.5))
	local transform = SAME
	if view then transform = fitted(view, wide, high) end
	transform = affine.times({ a = width / wide, b = 0, c = 0, d = height / high, e = 0, f = 0 }, transform)
	local nodes = nodes_of(root, own, around_of(view and { w = view.w, h = view.h } or { w = wide, h = high }, nil, nil, false))
	local group = group_of(nodes, transform)
	local opacity = max(0, min(1, style.number(own.opacity, 1)))
	group.opacity = opacity
	return { width = width, height = height, group = group, texts = wanted_texts, pictures = wanted_pictures, lacks = lacks }
end
--: is_function(M.read, { Element, Map(String, texts.Shaped), Map(String, Size) }, { Scene })

return M
