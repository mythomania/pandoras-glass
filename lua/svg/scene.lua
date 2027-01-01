-- Converts an SVG document to a scene: groups, shapes and images with computed styles, in which all references are resolved.
-- Animations, scripts, SVG fonts and external resources aren't supported.
local affine = require("draw.affine")
local bounding_box_indexes = require("draw.bounding_box_index")
local harfbuzz = require("text.harfbuzz")
local paths = require("svg.paths")
local css_cascade = require("svg.css_cascade")
local text_layout = require("svg.text_layout")
local tree = require("pages.dom_tree")

local M = {}

--: local Affine = harfbuzz.AffineTransform
--: local Element = tree.Element
--: local Path = paths.SvgPath
--: local Style = css_cascade.SvgStyle
--: local BoundingBox = bounding_box_indexes.BoundingBox
--: SvgGradientStop = { stop_offset = Number, red = Number, green = Number, blue = Number, alpha = Number }
-- uses_bounding_box_units, here and below: Coordinates are fractions of the bounding box (objectBoundingBox) instead of user units.
-- A radial gradient has the end circle gradient_end_x, gradient_end_y, end_radius and the focal circle focal_x, focal_y, start_radius.
--: SvgGradient = { is_radial = Boolean, uses_bounding_box_units = Boolean, transform = Affine, spread_method = String, stops = List(SvgGradientStop), gradient_start_x = Number, gradient_start_y = Number, gradient_end_x = Number, gradient_end_y = Number, end_radius = Number, focal_x = Number, focal_y = Number, start_radius = Number }
--: SvgPattern = { uses_bounding_box_units = Boolean, content_uses_bounding_box_units = Boolean, transform = Affine, x = Number, y = Number, width = Number, height = Number, view_box = Optional(ViewBox), content_nodes = List(SceneNode), clips_overflow = Boolean }
--: ViewBox = { x = Number, y = Number, width = Number, height = Number, preserve_aspect_ratio = String }
--: SvgPaint = { red = Number, green = Number, blue = Number, alpha = Number, gradient = Optional(SvgGradient), pattern = Optional(SvgPattern) }
-- is_non_scaling: Transforms don't change the width (vector-effect: non-scaling-stroke).
--: ShapeStroke = { paint = SvgPaint, stroke_width = Number, line_cap = String, line_join = String, miter_limit = Number, dash_lengths = List(Number), dash_offset = Number, is_non_scaling = Boolean }
-- bounding_box: What objectBoundingBox refers to. For a part of a text, it is that of the whole text. ink_box: What can be painted, with
-- the stroke.
--: SceneShape = { discriminator = "shape", path = Path, bounding_box = BoundingBox, ink_box = BoundingBox, fill = Optional(SvgPaint), is_even_odd = Boolean, stroke = Optional(ShapeStroke), paints_stroke_first = Boolean }
--: SceneImage = { discriminator = "image", data_url = String, x = Number, y = Number, width = Number, height = Number, bounding_box = BoundingBox, ink_box = BoundingBox, is_pixelated = Boolean }
--: ClipPath = { uses_bounding_box_units = Boolean, transform = Affine, content_nodes = List(SceneNode), clip_path = Optional(ClipPath) }
--: SceneMask = { uses_bounding_box_units = Boolean, content_uses_bounding_box_units = Boolean, is_alpha_mask = Boolean, x = Number, y = Number, width = Number, height = Number, content_nodes = List(SceneNode), clip_path = Optional(ClipPath), mask = Optional(SceneMask) }
--: FilterPrimitive = { element_name = String, attributes = Map(String, String), primitive_style = Style, child_elements = List({ child_element_name = String, attributes = Map(String, String) }) }
-- x, y, width, height: The filter region. ink_outset: Set if the output isn't cut off at a region, as for CSS filter functions: how far the
-- filter extends the ink in every direction.
--: SvgFilter = { uses_bounding_box_units = Boolean, content_uses_bounding_box_units = Boolean, x = Number, y = Number, width = Number, height = Number, ink_outset = Optional(Number), filter_primitives = List(FilterPrimitive) }
-- bounding_box, ink_box, overflow_clip_box: In the coordinates of the contents, without `transform`. overflow_clip_box: The viewport at
-- which the contents are cut off.
--: SceneGroup = { discriminator = "group", transform = Affine, content_nodes = List(SceneNode), opacity = Number, blend_mode = String, is_isolated = Boolean, clip_path = Optional(ClipPath), mask = Optional(SceneMask), filters = List(SvgFilter), overflow_clip_box = Optional(BoundingBox), bounding_box = Optional(BoundingBox), ink_box = Optional(BoundingBox) }
--: SceneNode = OneOf(SceneGroup, SceneShape, SceneImage)
-- width, height: The size in pixels that the file states. missing_shaping_requests, missing_image_urls: What create_scene needs and didn't
-- get. It isn't in the scene. unsupported_features: Texts for the user.
--: SvgScene = { width = Number, height = Number, group = SceneGroup, missing_shaping_requests = List(String), missing_image_urls = List(String), unsupported_features = List(String) }
--: local Size = text_layout.UserSpaceSize

-- MAX_NODES: Includes the elements that <use> repeats, because a few of them can create billions.
local MAX_NODES, MAX_REFERENCE_DEPTH = 200000, 60
-- Larger images are reduced to this size.
local MAX_SIDE_PIXELS = 2 ^ 15

local abs, floor, max, min, sqrt = math.abs, math.floor, math.max, math.min, math.sqrt
local IDENTITY = { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 } --: is(IDENTITY, Affine)
local UNBOUNDED_DISTANCE = 1e15
-- Those that svg.filters implements.
local SUPPORTED_FILTER_PRIMITIVES = { feGaussianBlur = true, feOffset = true, feFlood = true, feColorMatrix = true, feMerge = true, feComposite = true, feBlend = true, feDropShadow = true, feComponentTransfer = true, feMorphology = true, feTile = true } --: is(SUPPORTED_FILTER_PRIMITIVES, Set(String))


local function unite_boxes(box, other_box)
	--: is(box, Optional(BoundingBox)); is(other_box, Optional(BoundingBox))
	--: returns(Optional(BoundingBox))
	if not box or not other_box then return box or other_box end
	return { x0 = min(box.x0, other_box.x0), y0 = min(box.y0, other_box.y0), x1 = max(box.x1, other_box.x1), y1 = max(box.y1, other_box.y1) }
end

local function transform_box(transform, box)
	--: is(transform, Affine); is(box, Optional(BoundingBox))
	--: returns(Optional(BoundingBox))
	if not box then return nil end
	local x0, y0, x1, y1 = affine.transform_bounds(transform, box.x0, box.y0, box.x1, box.y1)
	return { x0 = x0, y0 = y0, x1 = x1, y1 = y1 }
end
M.transform_box = transform_box

local function list_child_elements(element)
	--: is(element, Element)
	--: returns(List(Element))
	local child_elements = {} --: is(child_elements, List(Element))
	for _, node in ipairs(element.child_nodes) do
		if node.discriminator == "element" then child_elements[#child_elements + 1] = node else end
	end
	return child_elements
end

local function parse_view_box(element)
	--: is(element, Element)
	--: returns(Optional(ViewBox))
	local numbers = paths.parse_numbers(element.attributes.viewBox or "")
	local x, y, width, height = numbers[1], numbers[2], numbers[3], numbers[4]
	if not x or not y or not width or not height or not (width > 0 and height > 0) then return nil end
	return { x = x, y = y, width = width, height = height, preserve_aspect_ratio = element.attributes.preserveAspectRatio or "" }
end

-- Returns the transform from a viewBox to a viewport of this size, and whether the viewBox can extend beyond the viewport.
local function create_view_box_transform(view_box, width, height)
	--: is(view_box, ViewBox); is(width, Number); is(height, Number)
	--: returns(Affine, Boolean)
	local scale_x, scale_y, preserve_aspect_ratio = width / view_box.width, height / view_box.height, view_box.preserve_aspect_ratio:gsub("^%s*defer%s+", "")
	if preserve_aspect_ratio:find("^%s*none") then return { a = scale_x, b = 0, c = 0, d = scale_y, e = -view_box.x * scale_x, f = -view_box.y * scale_y }, false end
	local is_slice = preserve_aspect_ratio:find("slice", 1, true) ~= nil
	local scale = is_slice and max(scale_x, scale_y) or min(scale_x, scale_y)
	local align_x = preserve_aspect_ratio:find("xMin", 1, true) and 0 or preserve_aspect_ratio:find("xMax", 1, true) and 1 or 0.5
	local align_y = preserve_aspect_ratio:find("YMin", 1, true) and 0 or preserve_aspect_ratio:find("YMax", 1, true) and 1 or 0.5
	return { a = scale, b = 0, c = 0, d = scale, e = (width - view_box.width * scale) * align_x - view_box.x * scale, f = (height - view_box.height * scale) * align_y - view_box.y * scale }, true
end
M.create_view_box_transform = create_view_box_transform

local SHAPE_ELEMENTS = { path = true, rect = true, circle = true, ellipse = true, line = true, polyline = true, polygon = true } --: is(SHAPE_ELEMENTS, Set(String))
local ANIMATION_ELEMENTS = { animate = true, animateTransform = true, animateMotion = true, set = true, animateColor = true } --: is(ANIMATION_ELEMENTS, Set(String))

-- A point at which a marker can be, with the directions of the path before and after it. They aren't normalized, and 0, 0 if there is none.
--: MarkerVertex = { x = Number, y = Number, incoming_x = Number, incoming_y = Number, outgoing_x = Number, outgoing_y = Number }
local function list_marker_vertices(path)
	--: is(path, Path)
	--: returns(List(MarkerVertex))
	local vertices, index, x, y, subpath_start = {}, 1, 0, 0, 1 --: is(vertices, List(MarkerVertex))
	local function add_vertex(vertex_x, vertex_y, start_dx, start_dy, end_dx, end_dy)
		--: is(vertex_x, Number); is(vertex_y, Number); is(start_dx, Number); is(start_dy, Number); is(end_dx, Number); is(end_dy, Number)
		--: returns()
		local previous_vertex = vertices[#vertices]
		if previous_vertex and previous_vertex.outgoing_x == 0 and previous_vertex.outgoing_y == 0 then previous_vertex.outgoing_x, previous_vertex.outgoing_y = start_dx, start_dy end
		vertices[#vertices + 1] = { x = vertex_x, y = vertex_y, incoming_x = end_dx, incoming_y = end_dy, outgoing_x = 0, outgoing_y = 0 }
	end
	while index <= #path do
		local command = path[index] or paths.CLOSE_PATH
		local coordinate_count = paths.COORDINATE_COUNTS[command] or 0
		if command == paths.CLOSE_PATH then
			local first_vertex = vertices[subpath_start]
			if first_vertex then
				local dx, dy = first_vertex.x - x, first_vertex.y - y
				add_vertex(first_vertex.x, first_vertex.y, dx, dy, dx, dy)
				local last_vertex = vertices[#vertices]
				if last_vertex then last_vertex.outgoing_x, last_vertex.outgoing_y = first_vertex.outgoing_x, first_vertex.outgoing_y end
				first_vertex.incoming_x, first_vertex.incoming_y = dx, dy
				x, y = first_vertex.x, first_vertex.y
			end
		else
			local end_x, end_y = path[index + coordinate_count - 1] or 0, path[index + coordinate_count] or 0
			if command == paths.MOVE_TO then
				vertices[#vertices + 1] = { x = end_x, y = end_y, incoming_x = 0, incoming_y = 0, outgoing_x = 0, outgoing_y = 0 }
				subpath_start = #vertices
			elseif command == paths.CURVE_TO then
				local control_x1, control_y1, control_x2, control_y2 = path[index + 1] or 0, path[index + 2] or 0, path[index + 3] or 0, path[index + 4] or 0
				local start_dx, start_dy, end_dx, end_dy = control_x1 - x, control_y1 - y, end_x - control_x2, end_y - control_y2
				if start_dx == 0 and start_dy == 0 then start_dx, start_dy = control_x2 - x, control_y2 - y end
				if end_dx == 0 and end_dy == 0 then end_dx, end_dy = end_x - control_x1, end_y - control_y1 end
				add_vertex(end_x, end_y, start_dx, start_dy, end_dx, end_dy)
			else add_vertex(end_x, end_y, end_x - x, end_y - y, end_x - x, end_y - y) end
			x, y = end_x, end_y
		end
		index = index + 1 + coordinate_count
	end
	return vertices
end

function M.create_scene(svg_element, shaped_texts, image_sizes)
	--: is(svg_element, Element); is(shaped_texts, Map(String, text_layout.ShapedSvgText)); is(image_sizes, Map(String, Size))
	--: returns(SvgScene)
	local style_rules, elements_by_id, reported_features, unsupported_features = css_cascade.collect_style_rules(svg_element), {}, {}, {} --: is(elements_by_id, Map(String, Element)); is(reported_features, Set(String)); is(unsupported_features, List(String))
	local missing_shaping_requests, missing_image_urls, reported_resources, node_count = {}, {}, {}, 0 --: is(missing_shaping_requests, List(String)); is(missing_image_urls, List(String)); is(reported_resources, Set(String))
	local styles_by_element = {} --: is(styles_by_element, Map(Element, Style))
	-- Detects circular references.
	local elements_in_progress, reference_depth = {}, 0 --: is(elements_in_progress, Set(Element))

	local function add_unsupported_feature(feature)
		--: is(feature, String)
		--: returns()
		if not reported_features[feature] then reported_features[feature], unsupported_features[#unsupported_features + 1] = true, feature end
	end
	for _, element in ipairs(tree.list_descendant_elements(svg_element)) do
		local id = element.attributes.id
		if id and not elements_by_id[id] then elements_by_id[id] = element end
		if ANIMATION_ELEMENTS[element.name] then add_unsupported_feature("animations") elseif element.name == "script" then add_unsupported_feature("scripts") end
	end
	if svg_element.attributes.id then elements_by_id[svg_element.attributes.id] = elements_by_id[svg_element.attributes.id] or svg_element end

	local function count_node()
		node_count = node_count + 1
		if node_count > MAX_NODES then error("it has more than " .. MAX_NODES .. " elements, including those that <use> repeats", 0) end
	end
	-- Returns the style by the position in the document, which applies to referenced elements such as gradients.
	local function get_document_style(element)
		--: is(element, Element)
		--: returns(Style)
		local element_style = styles_by_element[element]
		if element_style then return element_style end
		local parent = element.parent
		element_style = css_cascade.compute_style(style_rules, element, parent and parent.name ~= "" and get_document_style(parent) or nil)
		styles_by_element[element] = element_style
		return element_style
	end
	local function find_referenced_element(text)
		--: is(text, Optional(String))
		--: returns(Optional(Element))
		local id = (text or ""):match("^%s*url%(%s*[\"']?#([^\"')]+)[\"']?%s*%)") or (text or ""):match("^%s*#(.+)$")
		return id and elements_by_id[id] or nil
	end
	local function get_font_size_px(style)
		--: is(style, Style)
		--: returns(Number)
		return tonumber(style["font-size"]) or 16
	end

	-- viewport_size: What percentages refer to. context_fill, context_stroke: Those of the element that a marker belongs to.
	--: ContentContext = { viewport_size = Size, context_fill = Optional(SvgPaint), context_stroke = Optional(SvgPaint), is_clip_path = Boolean }
	local create_child_nodes
	local add_element
	local create_paint
	local create_clip_path
	local create_mask

	local function create_context(viewport_size, context_fill, context_stroke, is_clip_path)
		--: is(viewport_size, Size); is(context_fill, Optional(SvgPaint)); is(context_stroke, Optional(SvgPaint)); is(is_clip_path, Boolean)
		--: returns(ContentContext)
		return { viewport_size = viewport_size, context_fill = context_fill, context_stroke = context_stroke, is_clip_path = is_clip_path }
	end
	local function create_svg_paint(red, green, blue, alpha, gradient, pattern)
		--: is(red, Number); is(green, Number); is(blue, Number); is(alpha, Number); is(gradient, Optional(SvgGradient)); is(pattern, Optional(SvgPattern))
		--: returns(SvgPaint)
		return { red = red, green = green, blue = blue, alpha = alpha, gradient = gradient, pattern = pattern }
	end

	local function visit_reference(element, visit)
		--: is(element, Element); is(visit, Function({}, {}))
		--: returns()
		if elements_in_progress[element] or reference_depth >= MAX_REFERENCE_DEPTH then return end
		elements_in_progress[element], reference_depth = true, reference_depth + 1
		visit()
		elements_in_progress[element], reference_depth = nil, reference_depth - 1
	end

	-- Returns the gradient or pattern and those from which it inherits missing attributes through href.
	local function list_template_chain(element)
		--: is(element, Element)
		--: returns(List(Element))
		local chain, current_element = {}, element --: is(chain, List(Element)); is(current_element, Optional(Element))
		while current_element and #chain < 16 do
			chain[#chain + 1] = current_element
			current_element = find_referenced_element(current_element.attributes.href)
		end
		return chain
	end
	local function find_inherited_attribute(chain, name)
		--: is(chain, List(Element)); is(name, String)
		--: returns(Optional(String))
		for _, element in ipairs(chain) do if element.attributes[name] then return element.attributes[name] end end
		return nil
	end

	local cached_gradients = {} --: is(cached_gradients, Map(Element, SvgGradient))
	local function create_gradient(element, context)
		--: is(element, Element); is(context, ContentContext)
		--: returns(SvgGradient)
		local chain, stops = list_template_chain(element), {} --: is(stops, List(SvgGradientStop))
		local cached_gradient = cached_gradients[element]
		if cached_gradient then return cached_gradient end
		for _, template in ipairs(chain) do
			if #stops == 0 then
				local previous_offset = 0
				for _, node in ipairs(list_child_elements(template)) do
					if node.name == "stop" then
						local stop_style = get_document_style(node)
						local red, green, blue, alpha = css_cascade.parse_color(stop_style["stop-color"] or "black", stop_style)
						previous_offset = max(previous_offset, min(1, max(0, css_cascade.parse_number_or_percentage(node.attributes.offset, 0))))
						stops[#stops + 1] = { stop_offset = previous_offset, red = red or 0, green = green or 0, blue = blue or 0, alpha = (alpha or 1) * max(0, min(1, css_cascade.parse_number_or_percentage(stop_style["stop-opacity"], 1))) }
					end
				end
			end
		end
		local uses_bounding_box_units, is_radial = find_inherited_attribute(chain, "gradientUnits") ~= "userSpaceOnUse", element.name == "radialGradient"
		local reference_width, reference_height = uses_bounding_box_units and 1 or context.viewport_size.width, uses_bounding_box_units and 1 or context.viewport_size.height
		local font_size_px = get_font_size_px(get_document_style(element))
		local function parse_gradient_length(name, default_text, percentage_base)
			--: is(name, String); is(default_text, String); is(percentage_base, Number)
			--: returns(Number)
			return css_cascade.parse_length(find_inherited_attribute(chain, name) or default_text, percentage_base, font_size_px) or 0
		end
		local gradient = { is_radial = is_radial, uses_bounding_box_units = uses_bounding_box_units, transform = css_cascade.parse_transform(find_inherited_attribute(chain, "gradientTransform") or get_document_style(element).transform), spread_method = find_inherited_attribute(chain, "spreadMethod") or "pad", stops = stops, gradient_start_x = 0, gradient_start_y = 0, gradient_end_x = 0, gradient_end_y = 0, end_radius = 0, focal_x = 0, focal_y = 0, start_radius = 0 } --: is(gradient, SvgGradient)
		if is_radial then
			gradient.gradient_end_x, gradient.gradient_end_y, gradient.end_radius = parse_gradient_length("cx", "50%", reference_width), parse_gradient_length("cy", "50%", reference_height), parse_gradient_length("r", "50%", sqrt((reference_width * reference_width + reference_height * reference_height) / 2))
			gradient.focal_x, gradient.focal_y, gradient.start_radius = parse_gradient_length("fx", find_inherited_attribute(chain, "cx") or "50%", reference_width), parse_gradient_length("fy", find_inherited_attribute(chain, "cy") or "50%", reference_height), parse_gradient_length("fr", "0", sqrt((reference_width * reference_width + reference_height * reference_height) / 2))
		else gradient.gradient_start_x, gradient.gradient_start_y, gradient.gradient_end_x, gradient.gradient_end_y = parse_gradient_length("x1", "0", reference_width), parse_gradient_length("y1", "0", reference_height), parse_gradient_length("x2", "100%", reference_width), parse_gradient_length("y2", "0", reference_height) end
		if uses_bounding_box_units or not (find_inherited_attribute(chain, "x1") or find_inherited_attribute(chain, "cx") or "0"):find("%%") then cached_gradients[element] = gradient end
		return gradient
	end

	local cached_patterns = {} --: is(cached_patterns, Map(Element, SvgPattern))
	local function create_pattern(element, context)
		--: is(element, Element); is(context, ContentContext)
		--: returns(Optional(SvgPattern))
		local cached_pattern = cached_patterns[element]
		if cached_pattern then return cached_pattern end
		local chain, content_element = list_template_chain(element), nil --: is(content_element, Optional(Element))
		for _, template in ipairs(chain) do
			if not content_element and list_child_elements(template)[1] then content_element = template end
		end
		if not content_element then return nil end
		local content_style, view_box = get_document_style(content_element), nil --: is(view_box, Optional(ViewBox))
		for _, template in ipairs(chain) do view_box = view_box or parse_view_box(template) end
		local uses_bounding_box_units, font_size_px = find_inherited_attribute(chain, "patternUnits") ~= "userSpaceOnUse", get_font_size_px(content_style)
		local reference_width, reference_height = uses_bounding_box_units and 1 or context.viewport_size.width, uses_bounding_box_units and 1 or context.viewport_size.height
		local pattern = { uses_bounding_box_units = uses_bounding_box_units, content_uses_bounding_box_units = not view_box and find_inherited_attribute(chain, "patternContentUnits") == "objectBoundingBox", transform = css_cascade.parse_transform(find_inherited_attribute(chain, "patternTransform") or get_document_style(element).transform),
			x = css_cascade.parse_length(find_inherited_attribute(chain, "x"), reference_width, font_size_px) or 0, y = css_cascade.parse_length(find_inherited_attribute(chain, "y"), reference_height, font_size_px) or 0, width = css_cascade.parse_length(find_inherited_attribute(chain, "width"), reference_width, font_size_px) or 0, height = css_cascade.parse_length(find_inherited_attribute(chain, "height"), reference_height, font_size_px) or 0,
			view_box = view_box, content_nodes = {}, clips_overflow = content_style.overflow ~= "visible" } --: is(pattern, SvgPattern)
		if not (pattern.width > 0 and pattern.height > 0) then return nil end
		local pattern_element, has_content = content_element, false --: is(pattern_element, Element)
		visit_reference(element, function() visit_reference(pattern_element, function() end) pattern.content_nodes, has_content = create_child_nodes(pattern_element, content_style, create_context(view_box and { width = view_box.width, height = view_box.height } or context.viewport_size, nil, nil, false)), true end)
		if not has_content then return nil end
		cached_patterns[element] = pattern
		return pattern
	end

	function create_paint(text, style, alpha, context)
		--: is(text, Optional(String)); is(style, Style); is(alpha, Number); is(context, ContentContext)
		--: returns(Optional(SvgPaint))
		if not text or text == "none" or alpha <= 0 then return nil end
		if text == "context-fill" or text == "context-stroke" then
			local context_paint = context.context_stroke
			if text == "context-fill" then context_paint = context.context_fill end
			return context_paint and create_svg_paint(context_paint.red, context_paint.green, context_paint.blue, context_paint.alpha * alpha, context_paint.gradient, context_paint.pattern) or nil
		end
		if text:find("^%s*url") then
			local element, fallback_text = find_referenced_element(text), text:match("%)%s*(.-)%s*$") or ""
			if element and (element.name == "linearGradient" or element.name == "radialGradient") then
				local gradient = create_gradient(element, context)
				local first_stop = gradient.stops[1]
				if not first_stop then return nil end
				if #gradient.stops == 1 then return create_svg_paint(first_stop.red, first_stop.green, first_stop.blue, first_stop.alpha * alpha, nil, nil) end
				return create_svg_paint(0, 0, 0, alpha, gradient, nil)
			elseif element and element.name == "pattern" then
				local pattern = create_pattern(element, context)
				return pattern and create_svg_paint(0, 0, 0, alpha, nil, pattern) or nil
			end
			if fallback_text == "" or fallback_text == "none" then return nil end
			text = fallback_text
		end
		local red, green, blue, color_alpha = css_cascade.parse_color(text, style)
		if not red or not green or not blue or not color_alpha or color_alpha * alpha <= 0 then return nil end
		return create_svg_paint(red, green, blue, color_alpha * alpha, nil, nil)
	end

	local cached_clip_paths = {} --: is(cached_clip_paths, Map(Element, ClipPath))
	function create_clip_path(text, context)
		--: is(text, Optional(String)); is(context, ContentContext)
		--: returns(Optional(ClipPath))
		if not text or text == "none" then return nil end
		local element = find_referenced_element(text)
		if not element or element.name ~= "clipPath" then return nil end
		local cached_clip_path = cached_clip_paths[element]
		if cached_clip_path then return cached_clip_path end
		local clip_style = get_document_style(element)
		local clip_path = { uses_bounding_box_units = element.attributes.clipPathUnits == "objectBoundingBox", transform = css_cascade.parse_transform(clip_style.transform), content_nodes = {}, clip_path = nil } --: is(clip_path, ClipPath)
		local clip_element = element
		visit_reference(clip_element, function()
			clip_path.content_nodes = create_child_nodes(clip_element, clip_style, create_context(context.viewport_size, nil, nil, true))
			clip_path.clip_path = create_clip_path(clip_style["clip-path"], context)
			cached_clip_paths[clip_element] = clip_path
		end)
		return clip_path
	end

	local cached_masks = {} --: is(cached_masks, Map(Element, SceneMask))
	function create_mask(text, context)
		--: is(text, Optional(String)); is(context, ContentContext)
		--: returns(Optional(SceneMask))
		if not text or text == "none" then return nil end
		local element = find_referenced_element(text)
		if not element or element.name ~= "mask" then return nil end
		local cached_mask = cached_masks[element]
		if cached_mask then return cached_mask end
		local mask_style, attributes = get_document_style(element), element.attributes
		local uses_bounding_box_units = attributes.maskUnits ~= "userSpaceOnUse"
		local reference_width, reference_height, font_size_px = uses_bounding_box_units and 1 or context.viewport_size.width, uses_bounding_box_units and 1 or context.viewport_size.height, get_font_size_px(mask_style)
		local mask = { uses_bounding_box_units = uses_bounding_box_units, content_uses_bounding_box_units = attributes.maskContentUnits == "objectBoundingBox", is_alpha_mask = mask_style["mask-type"] == "alpha", x = css_cascade.parse_length(attributes.x or "-10%", reference_width, font_size_px) or 0, y = css_cascade.parse_length(attributes.y or "-10%", reference_height, font_size_px) or 0,
			width = css_cascade.parse_length(attributes.width or "120%", reference_width, font_size_px) or 0, height = css_cascade.parse_length(attributes.height or "120%", reference_height, font_size_px) or 0, content_nodes = {}, clip_path = nil, mask = nil } --: is(mask, SceneMask)
		local mask_element = element
		visit_reference(mask_element, function()
			mask.content_nodes = create_child_nodes(mask_element, mask_style, create_context(context.viewport_size, nil, nil, false))
			mask.clip_path, mask.mask = create_clip_path(mask_style["clip-path"], context), create_mask(mask_style.mask, context)
			cached_masks[mask_element] = mask
		end)
		return mask
	end

	-- CSS filter functions are converted to the equivalent primitives (Filter Effects, 6.1).
	local function create_filter_primitive(name, attributes, primitive_style)
		--: is(name, String); is(attributes, Map(String, String)); is(primitive_style, Style)
		--: returns(FilterPrimitive)
		local filter_primitive = { element_name = name, attributes = attributes, primitive_style = primitive_style, child_elements = {} } --: is(filter_primitive, FilterPrimitive)
		return filter_primitive
	end
	local function create_filters(text, style, context)
		--: is(text, Optional(String)); is(style, Style); is(context, ContentContext)
		--: returns(List(SvgFilter))
		local filters = {} --: is(filters, List(SvgFilter))
		if not text or text == "none" then return filters end
		local font_size_px = get_font_size_px(style)
		for function_name, bracketed_arguments in text:gmatch("([%a-]+)(%b())") do
			local arguments_text = bracketed_arguments:sub(2, -2)
			if function_name == "url" then
				local element = find_referenced_element("url(" .. arguments_text .. ")")
				-- By the specification, a missing filter hides the element. Browsers ignore the filter instead.
				if element and element.name == "filter" then
					local attributes, primitives = element.attributes, {} --: is(primitives, List(FilterPrimitive))
					local uses_bounding_box_units, filter_style = attributes.filterUnits ~= "userSpaceOnUse", get_document_style(element)
					for _, node in ipairs(list_child_elements(element)) do
						if node.name:sub(1, 2) == "fe" then
							local primitive = create_filter_primitive(node.name, node.attributes, get_document_style(node))
							for _, child in ipairs(list_child_elements(node)) do primitive.child_elements[#primitive.child_elements + 1] = { child_element_name = child.name, attributes = child.attributes } end
							primitives[#primitives + 1] = primitive
							if not SUPPORTED_FILTER_PRIMITIVES[primitive.element_name] then add_unsupported_feature("some filters") end
						end
					end
					local reference_width, reference_height = uses_bounding_box_units and 1 or context.viewport_size.width, uses_bounding_box_units and 1 or context.viewport_size.height
					local region_width, region_height = css_cascade.parse_length(attributes.width or "120%", reference_width, font_size_px) or 0, css_cascade.parse_length(attributes.height or "120%", reference_height, font_size_px) or 0
					-- A negative width is an error whose effect SVG 1.1 (15.5) leaves open. The output isn't cut off then.
					local ink_outset = region_width < 0 and region_height or nil
					filters[#filters + 1] = { uses_bounding_box_units = uses_bounding_box_units, content_uses_bounding_box_units = attributes.primitiveUnits == "objectBoundingBox", x = css_cascade.parse_length(attributes.x or "-10%", reference_width, font_size_px) or 0, y = css_cascade.parse_length(attributes.y or "-10%", reference_height, font_size_px) or 0, width = region_width, height = region_height, ink_outset = ink_outset, filter_primitives = primitives }
				end
			else
				local primitive, ink_outset = nil, 0 --: is(primitive, Optional(FilterPrimitive))
				local srgb_style = { ["color-interpolation-filters"] = "sRGB", color = style.color } --: is(srgb_style, Style)
				if function_name == "blur" then
					local standard_deviation = css_cascade.parse_length(arguments_text, 0, font_size_px) or 0
					primitive, ink_outset = create_filter_primitive("feGaussianBlur", { stdDeviation = tostring(standard_deviation) }, srgb_style), 3 * standard_deviation
				elseif function_name == "drop-shadow" then
					local lengths, color_text = {}, arguments_text --: is(lengths, List(Number))
					for length_text in arguments_text:gmatch("%f[%w.+-][+-]?[%d.]+%a*%f[%s%z]") do
						if #lengths < 3 then
							lengths[#lengths + 1] = css_cascade.parse_length(length_text, 0, font_size_px) or 0
							color_text = color_text:gsub(length_text:gsub("%p", "%%%0"), " ", 1)
						end
					end
					srgb_style["flood-color"] = color_text:match("%S") and color_text:match("^%s*(.-)%s*$") or "currentcolor"
					primitive = create_filter_primitive("feDropShadow", { dx = tostring(lengths[1] or 0), dy = tostring(lengths[2] or 0), stdDeviation = tostring(lengths[3] or 0) }, srgb_style)
					ink_outset = 3 * (lengths[3] or 0) + abs(lengths[1] or 0) + abs(lengths[2] or 0)
				elseif function_name == "grayscale" or function_name == "saturate" or function_name == "sepia" or function_name == "hue-rotate" then
					local amount = css_cascade.parse_number_or_percentage(arguments_text, 1)
					if function_name == "saturate" then primitive = create_filter_primitive("feColorMatrix", { type = "saturate", values = tostring(amount) }, srgb_style)
					elseif function_name == "grayscale" then primitive = create_filter_primitive("feColorMatrix", { type = "saturate", values = tostring(1 - min(1, amount)) }, srgb_style)
					elseif function_name == "hue-rotate" then primitive = create_filter_primitive("feColorMatrix", { type = "hueRotate", values = arguments_text:match("[+-]?[%d.]+") or "0" }, srgb_style)
					else
						local remaining_saturation = 1 - min(1, amount)
						primitive = create_filter_primitive("feColorMatrix", { values = ("%f %f %f 0 0 %f %f %f 0 0 %f %f %f 0 0 0 0 0 1 0"):format(0.393 + 0.607 * remaining_saturation, 0.769 - 0.769 * remaining_saturation, 0.189 - 0.189 * remaining_saturation, 0.349 - 0.349 * remaining_saturation, 0.686 + 0.314 * remaining_saturation, 0.168 - 0.168 * remaining_saturation, 0.272 - 0.272 * remaining_saturation, 0.534 - 0.534 * remaining_saturation, 0.131 + 0.869 * remaining_saturation) }, srgb_style)
					end
				elseif function_name == "brightness" or function_name == "contrast" or function_name == "invert" or function_name == "opacity" then
					local amount = css_cascade.parse_number_or_percentage(arguments_text, 1)
					local slope, intercept, alpha_slope = amount, 0, 1
					if function_name == "contrast" then intercept = 0.5 - 0.5 * amount elseif function_name == "invert" then slope, intercept = 1 - 2 * amount, amount elseif function_name == "opacity" then slope, alpha_slope = 1, amount end
					primitive = create_filter_primitive("feColorMatrix", { values = ("%f 0 0 0 %f 0 %f 0 0 %f 0 0 %f 0 %f 0 0 0 %f 0"):format(slope, intercept, slope, intercept, slope, intercept, alpha_slope) }, srgb_style)
				end
				if primitive then
					filters[#filters + 1] = { uses_bounding_box_units = false, content_uses_bounding_box_units = false, x = 0, y = 0, width = 0, height = 0, ink_outset = ink_outset, filter_primitives = { primitive } }
				end
			end
		end
		return filters
	end

	local function get_length(element, style, name, percentage_base, default_value)
		--: is(element, Element); is(style, Style); is(name, String); is(percentage_base, Number); is(default_value, Number)
		--: returns(Number)
		return css_cascade.parse_length(style[name] or element.attributes[name], percentage_base, get_font_size_px(style)) or default_value
	end

	local function create_shape_path(element, style, viewport_size)
		--: is(element, Element); is(style, Style); is(viewport_size, Size)
		--: returns(Path)
		local name, attributes = element.name, element.attributes
		local viewport_width, viewport_height = viewport_size.width, viewport_size.height
		local diagonal_base = sqrt((viewport_width * viewport_width + viewport_height * viewport_height) / 2)
		if name == "path" then
			local path_property = style.d
			return paths.parse_path_data(path_property and (path_property:match("^path%(%s*[\"'](.-)[\"']%s*%)$") or path_property) or attributes.d or "")
		elseif name == "rect" then
			local width, height = get_length(element, style, "width", viewport_width, 0), get_length(element, style, "height", viewport_height, 0)
			local radius_x, radius_y = get_length(element, style, "rx", viewport_width, -1), get_length(element, style, "ry", viewport_height, -1)
			if not (width > 0 and height > 0) then return {} end
			return paths.create_rectangle_path(get_length(element, style, "x", viewport_width, 0), get_length(element, style, "y", viewport_height, 0), width, height, radius_x >= 0 and radius_x or max(0, radius_y), radius_y >= 0 and radius_y or max(0, radius_x))
		elseif name == "circle" or name == "ellipse" then
			local radius_x, radius_y = 0, 0
			if name == "circle" then
				radius_x = get_length(element, style, "r", diagonal_base, 0)
				radius_y = radius_x
			else
				radius_x, radius_y = get_length(element, style, "rx", viewport_width, -1), get_length(element, style, "ry", viewport_height, -1)
				radius_x, radius_y = radius_x >= 0 and radius_x or radius_y, radius_y >= 0 and radius_y or radius_x
			end
			if not (radius_x > 0 and radius_y > 0) then return {} end
			return paths.create_ellipse_path(get_length(element, style, "cx", viewport_width, 0), get_length(element, style, "cy", viewport_height, 0), radius_x, radius_y)
		elseif name == "line" then return paths.create_polyline_path({ get_length(element, style, "x1", viewport_width, 0), get_length(element, style, "y1", viewport_height, 0), get_length(element, style, "x2", viewport_width, 0), get_length(element, style, "y2", viewport_height, 0) }, false) end
		return paths.create_polyline_path(paths.parse_numbers(attributes.points or ""), name == "polygon")
	end

	local function create_stroke(style, context)
		--: is(style, Style); is(context, ContentContext)
		--: returns(Optional(ShapeStroke))
		if context.is_clip_path then return nil end
		local paint = create_paint(style.stroke, style, max(0, min(1, css_cascade.parse_number_or_percentage(style["stroke-opacity"], 1))), context)
		if not paint then return nil end
		local diagonal_base, font_size_px = sqrt((context.viewport_size.width ^ 2 + context.viewport_size.height ^ 2) / 2), get_font_size_px(style)
		local stroke_width = css_cascade.parse_length(style["stroke-width"] or "1", diagonal_base, font_size_px) or 1
		if not (stroke_width > 0) then return nil end
		local dash_lengths, dash_length_sum = {}, 0 --: is(dash_lengths, List(Number))
		for length_text in (style["stroke-dasharray"] or ""):gmatch("[^%s,]+") do
			local length = css_cascade.parse_length(length_text, diagonal_base, font_size_px)
			if not length or length < 0 or #dash_lengths >= 1000 then
				dash_lengths, dash_length_sum = {}, 0
				break
			end
			dash_lengths[#dash_lengths + 1], dash_length_sum = length, dash_length_sum + length
		end
		if not (dash_length_sum > 0) then dash_lengths = {} end
		return { paint = paint, stroke_width = stroke_width, line_cap = style["stroke-linecap"] or "butt", line_join = style["stroke-linejoin"] or "miter", miter_limit = max(1, css_cascade.parse_number_or_percentage(style["stroke-miterlimit"], 4)), dash_lengths = dash_lengths,
			dash_offset = css_cascade.parse_length(style["stroke-dashoffset"], diagonal_base, font_size_px) or 0, is_non_scaling = style["vector-effect"] == "non-scaling-stroke" }
	end

	local function paints_stroke_first(style)
		--: is(style, Style)
		--: returns(Boolean)
		local paint_order = style["paint-order"] or "normal"
		local fill_position, stroke_position = paint_order:find("fill", 1, true), paint_order:find("stroke", 1, true)
		return stroke_position ~= nil and (not fill_position or stroke_position < fill_position)
	end

	-- reference_box: The bounding box for objectBoundingBox if it isn't that of the path.
	local function create_shape(path, style, context, reference_box)
		--: is(path, Path); is(style, Style); is(context, ContentContext); is(reference_box, Optional(BoundingBox))
		--: returns(Optional(SceneShape))
		local x0, y0, x1, y1 = paths.calculate_bounding_box(path)
		if not x0 or not y0 or not x1 or not y1 or style.visibility == "hidden" or style.visibility == "collapse" then return nil end
		local fill, stroke = nil, create_stroke(style, context) --: is(fill, Optional(SvgPaint))
		if context.is_clip_path then fill = create_svg_paint(0, 0, 0, 1, nil, nil)
		else fill = create_paint(style.fill or "black", style, max(0, min(1, css_cascade.parse_number_or_percentage(style["fill-opacity"], 1))), context) end
		local ink_outset = 0
		if stroke then ink_outset = stroke.is_non_scaling and UNBOUNDED_DISTANCE or stroke.stroke_width / 2 * (stroke.line_join == "miter" and max(1.5, stroke.miter_limit) or 1.5) end
		local fill_rule = style["fill-rule"]
		if context.is_clip_path then fill_rule = style["clip-rule"] end
		count_node()
		local shape = { discriminator = "shape", path = path, bounding_box = reference_box or { x0 = x0, y0 = y0, x1 = x1, y1 = y1 }, ink_box = { x0 = x0 - ink_outset, y0 = y0 - ink_outset, x1 = x1 + ink_outset, y1 = y1 + ink_outset }, fill = fill, is_even_odd = fill_rule == "evenodd",
			stroke = stroke, paints_stroke_first = paints_stroke_first(style) } --: is(shape, SceneShape)
		return shape
	end

	local function create_group(content_nodes, transform)
		--: is(content_nodes, List(SceneNode)); is(transform, Affine)
		--: returns(SceneGroup)
		local bounding_box, ink_box = nil, nil --: is(bounding_box, Optional(BoundingBox)); is(ink_box, Optional(BoundingBox))
		for _, node in ipairs(content_nodes) do
			if node.discriminator == "group" then
				local child_bounding_box, child_ink_box = transform_box(node.transform, node.bounding_box), transform_box(node.transform, node.ink_box)
				bounding_box, ink_box = unite_boxes(bounding_box, child_bounding_box), unite_boxes(ink_box, child_ink_box)
			else bounding_box, ink_box = unite_boxes(bounding_box, node.bounding_box), unite_boxes(ink_box, node.ink_box) end
		end
		local group = { discriminator = "group", transform = transform, content_nodes = content_nodes, opacity = 1, blend_mode = "normal", is_isolated = false, clip_path = nil, mask = nil, filters = {}, overflow_clip_box = nil, bounding_box = bounding_box, ink_box = ink_box } --: is(group, SceneGroup)
		return group
	end
	local function add_group_node(destination, group)
		--: is(destination, List(SceneNode)); is(group, SceneGroup)
		--: returns()
		destination[#destination + 1] = group
	end

	local function add_markers(destination, element, path, style, context, shape)
		--: is(destination, List(SceneNode)); is(element, Element); is(path, Path); is(style, Style); is(context, ContentContext); is(shape, Optional(SceneShape))
		--: returns()
		local start_marker, mid_marker, end_marker = find_referenced_element(style["marker-start"]), find_referenced_element(style["marker-mid"]), find_referenced_element(style["marker-end"])
		if not start_marker and not mid_marker and not end_marker then return end
		local vertices = list_marker_vertices(path)
		local stroke_width = css_cascade.parse_length(style["stroke-width"] or "1", sqrt((context.viewport_size.width ^ 2 + context.viewport_size.height ^ 2) / 2), get_font_size_px(style)) or 1
		local fill, stroke = nil, nil --: is(fill, Optional(SvgPaint)); is(stroke, Optional(SvgPaint))
		if shape then
			fill = shape.fill
			local shape_stroke = shape.stroke
			stroke = shape_stroke and shape_stroke.paint
		end
		local function add_marker(marker, vertex, is_start)
			--: is(marker, Element); is(vertex, MarkerVertex); is(is_start, Boolean)
			--: returns()
			visit_reference(marker, function()
				local marker_style, attributes = get_document_style(marker), marker.attributes
				local view_box, font_size_px = parse_view_box(marker), get_font_size_px(marker_style)
				local marker_width, marker_height = css_cascade.parse_length(attributes.markerWidth or "3", context.viewport_size.width, font_size_px) or 0, css_cascade.parse_length(attributes.markerHeight or "3", context.viewport_size.height, font_size_px) or 0
				if not (marker_width > 0 and marker_height > 0) then return end
				local orient = attributes.orient or "0"
				local angle = math.rad(tonumber(orient:match("^[+-]?[%d.]+")) or 0)
				if orient:find("^auto") then
					local function normalize(x, y)
						--: is(x, Number); is(y, Number)
						--: returns(Number, Number)
						local length = sqrt(x * x + y * y)
						if length == 0 then return 0, 0 end
						return x / length, y / length
					end
					local incoming_x, incoming_y = normalize(vertex.incoming_x, vertex.incoming_y)
					local outgoing_x, outgoing_y = normalize(vertex.outgoing_x, vertex.outgoing_y)
					local x, y = incoming_x + outgoing_x, incoming_y + outgoing_y
					if abs(x) + abs(y) < 1e-9 then x, y = -outgoing_y, outgoing_x end
					angle = math.atan2(y, x)
					if is_start and orient == "auto-start-reverse" then angle = angle + math.pi end
				end
				local marker_scale = attributes.markerUnits == "userSpaceOnUse" and 1 or stroke_width
				local scaled_cosine, scaled_sine = math.cos(angle) * marker_scale, math.sin(angle) * marker_scale
				local vertex_transform = { a = scaled_cosine, b = scaled_sine, c = -scaled_sine, d = scaled_cosine, e = vertex.x, f = vertex.y } --: is(vertex_transform, Affine)
				local view_box_transform = IDENTITY
				if view_box then view_box_transform = create_view_box_transform(view_box, marker_width, marker_height) end
				local reference_x, reference_y = css_cascade.parse_length(attributes.refX or "0", view_box and view_box.width or marker_width, font_size_px) or 0, css_cascade.parse_length(attributes.refY or "0", view_box and view_box.height or marker_height, font_size_px) or 0
				local reference_transform = { a = 1, b = 0, c = 0, d = 1, e = -(view_box_transform.a * reference_x + view_box_transform.e), f = -(view_box_transform.d * reference_y + view_box_transform.f) } --: is(reference_transform, Affine)
				local group = create_group(create_child_nodes(marker, marker_style, create_context(view_box and { width = view_box.width, height = view_box.height } or { width = marker_width, height = marker_height }, fill, stroke, false)), affine.multiply(vertex_transform, affine.multiply(reference_transform, view_box_transform)))
				if marker_style.overflow ~= "visible" and marker_style.overflow ~= "auto" then
					local inverse_transform = paths.invert_with_relative_tolerance(view_box_transform)
					if inverse_transform then group.overflow_clip_box = transform_box(inverse_transform, { x0 = 0, y0 = 0, x1 = marker_width, y1 = marker_height }) end
				end
				add_group_node(destination, group)
			end)
		end
		for i, vertex in ipairs(vertices) do
			local marker = i == 1 and start_marker or i == #vertices and end_marker or i > 1 and i < #vertices and mid_marker or nil
			if i == 1 and not start_marker or i == #vertices and i > 1 and not end_marker then marker = nil end
			if marker then add_marker(marker, vertex, i == 1) end
			if #vertices == 1 and end_marker then add_marker(end_marker, vertex, false) end
		end
	end

	local function add_image(destination, element, style, context)
		--: is(destination, List(SceneNode)); is(element, Element); is(style, Style); is(context, ContentContext)
		--: returns()
		local data_url = element.attributes.href or ""
		if context.is_clip_path or style.visibility == "hidden" then return end
		if not data_url:find("^%s*data:") then
			if data_url ~= "" then add_unsupported_feature("linked images") end
			return
		end
		local image_size = image_sizes[data_url]
		if not image_size then
			if not reported_resources[data_url] then reported_resources[data_url], missing_image_urls[#missing_image_urls + 1] = true, data_url end
			return
		end
		if not (image_size.width > 0 and image_size.height > 0) then return end
		local x, y = get_length(element, style, "x", context.viewport_size.width, 0), get_length(element, style, "y", context.viewport_size.height, 0)
		local width, height = get_length(element, style, "width", context.viewport_size.width, -1), get_length(element, style, "height", context.viewport_size.height, -1)
		if width < 0 then width = height < 0 and image_size.width or height * image_size.width / image_size.height end
		if height < 0 then height = width * image_size.height / image_size.width end
		if not (width > 0 and height > 0) then return end
		local image_transform, can_overflow = create_view_box_transform({ x = 0, y = 0, width = image_size.width, height = image_size.height, preserve_aspect_ratio = element.attributes.preserveAspectRatio or "" }, width, height)
		local image_box = { x0 = 0, y0 = 0, x1 = image_size.width, y1 = image_size.height } --: is(image_box, BoundingBox)
		count_node()
		local image = { discriminator = "image", data_url = data_url, x = 0, y = 0, width = image_size.width, height = image_size.height, bounding_box = image_box, ink_box = image_box, is_pixelated = style["image-rendering"] == "pixelated" or style["image-rendering"] == "crisp-edges" } --: is(image, SceneImage)
		local group = create_group({ image }, affine.multiply({ a = 1, b = 0, c = 0, d = 1, e = x, f = y }, image_transform))
		if can_overflow then
			local inverse_transform = paths.invert_with_relative_tolerance(image_transform)
			if inverse_transform then group.overflow_clip_box = transform_box(inverse_transform, { x0 = 0, y0 = 0, x1 = width, y1 = height }) end
		end
		add_group_node(destination, group)
	end

	local function add_text_shapes(destination, element, style, context)
		--: is(destination, List(SceneNode)); is(element, Element); is(style, Style); is(context, ContentContext)
		--: returns()
		local layout_context = { viewport_size = context.viewport_size, get_font_size_px = get_font_size_px, compute_child_style = function(child, parent) return css_cascade.compute_style(style_rules, child, parent) end, default_language = svg_element.attributes["xml:lang"] or svg_element.attributes.lang or "",
			find_shaped_text = function(shaping_request)
				local shaped_text = shaped_texts[shaping_request]
				if not shaped_text and not reported_resources[shaping_request] then reported_resources[shaping_request], missing_shaping_requests[#missing_shaping_requests + 1] = true, shaping_request end
				return shaped_text
			end,
			find_text_path = function(href)
				local target = find_referenced_element(href)
				if not target or not SHAPE_ELEMENTS[target.name] then return nil end
				return paths.transform_path(create_shape_path(target, get_document_style(target), context.viewport_size), css_cascade.parse_transform(get_document_style(target).transform))
			end } --: is(layout_context, text_layout.TextLayoutContext)
		local styled_outlines = {} --: is(styled_outlines, List(text_layout.StyledOutline))
		if element.name == "foreignObject" then
			local width, height = get_length(element, style, "width", context.viewport_size.width, 0), get_length(element, style, "height", context.viewport_size.height, 0)
			styled_outlines = text_layout.layout_html_text(element, style, get_length(element, style, "x", context.viewport_size.width, 0), get_length(element, style, "y", context.viewport_size.height, 0), width, height, layout_context)
		else styled_outlines = text_layout.layout_text(element, style, layout_context) end
		local text_bounding_box = nil --: is(text_bounding_box, Optional(BoundingBox))
		for _, styled_outline in ipairs(styled_outlines) do text_bounding_box = unite_boxes(text_bounding_box, styled_outline.bounding_box) end
		for _, styled_outline in ipairs(styled_outlines) do
			local shape = create_shape(styled_outline.path, styled_outline.style, context, text_bounding_box)
			if shape then destination[#destination + 1] = shape end
		end
	end

	local function add_use_content(destination, element, style, context)
		--: is(destination, List(SceneNode)); is(element, Element); is(style, Style); is(context, ContentContext)
		--: returns()
		local target = find_referenced_element(element.attributes.href)
		if not target then
			local url = element.attributes.href or ""
			if url ~= "" and url:sub(1, 1) ~= "#" then add_unsupported_feature("linked images") end
			return
		end
		local x, y = get_length(element, style, "x", context.viewport_size.width, 0), get_length(element, style, "y", context.viewport_size.height, 0)
		local target_element, target_nodes = target, {} --: is(target_element, Element); is(target_nodes, List(SceneNode))
		visit_reference(target_element, function()
			if target_element.name == "symbol" or target_element.name == "svg" then
				local target_style = css_cascade.compute_style(style_rules, target_element, style)
				if target_style.display == "none" and target_element.name == "svg" then return end
				local width = get_length(element, style, "width", context.viewport_size.width, get_length(target_element, target_style, "width", context.viewport_size.width, context.viewport_size.width))
				local height = get_length(element, style, "height", context.viewport_size.height, get_length(target_element, target_style, "height", context.viewport_size.height, context.viewport_size.height))
				if not (width > 0 and height > 0) then return end
				local view_box, content_transform = parse_view_box(target_element), IDENTITY
				if view_box then content_transform = create_view_box_transform(view_box, width, height) end
				local group = create_group(create_child_nodes(target_element, target_style, create_context(view_box and { width = view_box.width, height = view_box.height } or { width = width, height = height }, context.context_fill, context.context_stroke, context.is_clip_path)), affine.multiply(css_cascade.parse_transform(target_style.transform), content_transform))
				local inverse_transform = paths.invert_with_relative_tolerance(content_transform)
				if inverse_transform and target_style.overflow ~= "visible" then group.overflow_clip_box = transform_box(inverse_transform, { x0 = 0, y0 = 0, x1 = width, y1 = height }) end
				add_group_node(target_nodes, group)
			else add_element(target_nodes, target_element, style, context) end
		end)
		if #target_nodes == 0 then return end
		if x == 0 and y == 0 then for _, node in ipairs(target_nodes) do destination[#destination + 1] = node end
		else add_group_node(destination, create_group(target_nodes, { a = 1, b = 0, c = 0, d = 1, e = x, f = y })) end
	end

	function add_element(destination, element, parent_style, context)
		--: is(destination, List(SceneNode)); is(element, Element); is(parent_style, Style); is(context, ContentContext)
		--: returns()
		local name = element.name
		if not (SHAPE_ELEMENTS[name] or name == "g" or name == "use" or name == "svg" or name == "text" or name == "image" or name == "a" or name == "switch" or name == "foreignObject") then return end
		if context.is_clip_path and (name == "g" or name == "svg" or name == "switch" or name == "foreignObject") then return end
		local style = css_cascade.compute_style(style_rules, element, parent_style)
		if style.display == "none" then return end
		reference_depth = reference_depth + 1
		if reference_depth > 4 * MAX_REFERENCE_DEPTH then error("its elements are too deep in one another", 0) end
		local content_nodes, overflow_clip_box, content_transform = {}, nil, IDENTITY --: is(content_nodes, List(SceneNode)); is(overflow_clip_box, Optional(BoundingBox))
		if SHAPE_ELEMENTS[name] then
			local path = create_shape_path(element, style, context.viewport_size)
			local shape = create_shape(path, style, context, nil)
			if shape then content_nodes[1] = shape end
			if not context.is_clip_path and (style["marker-start"] or style["marker-mid"] or style["marker-end"]) and (name == "path" or name == "line" or name == "polyline" or name == "polygon") and style.visibility ~= "hidden" then add_markers(content_nodes, element, path, style, context, shape) end
		elseif name == "use" then add_use_content(content_nodes, element, style, context)
		elseif name == "image" then add_image(content_nodes, element, style, context)
		elseif name == "text" or name == "foreignObject" then add_text_shapes(content_nodes, element, style, context)
		elseif name == "svg" then
			local width, height = get_length(element, style, "width", context.viewport_size.width, context.viewport_size.width), get_length(element, style, "height", context.viewport_size.height, context.viewport_size.height)
			local x, y, view_box = get_length(element, style, "x", context.viewport_size.width, 0), get_length(element, style, "y", context.viewport_size.height, 0), parse_view_box(element)
			if width > 0 and height > 0 then
				if view_box then content_transform = create_view_box_transform(view_box, width, height) end
				content_transform = affine.multiply({ a = 1, b = 0, c = 0, d = 1, e = x, f = y }, content_transform)
				local inverse_transform = paths.invert_with_relative_tolerance(content_transform)
				if inverse_transform and style.overflow ~= "visible" then overflow_clip_box = transform_box(inverse_transform, { x0 = x, y0 = y, x1 = x + width, y1 = y + height }) end
				content_nodes = create_child_nodes(element, style, create_context(view_box and { width = view_box.width, height = view_box.height } or { width = width, height = height }, context.context_fill, context.context_stroke, false))
			end
		elseif name == "switch" then
			local chosen_child, has_svg_child = nil, false --: is(chosen_child, Optional(Element))
			for _, node in ipairs(list_child_elements(element)) do if node.name ~= "foreignObject" and node.name ~= "a" then has_svg_child = true end end
			local language = "en"
			for _, node in ipairs(list_child_elements(element)) do
				-- The fallback that draw.io writes for programs without HTML support looks better than the bare text of its <foreignObject>.
				if not chosen_child and not (node.name == "foreignObject" and has_svg_child) then
					local system_language = node.attributes.systemLanguage
					if not system_language or system_language:lower():find(language, 1, true) then chosen_child = node end
				end
			end
			if chosen_child then add_element(content_nodes, chosen_child, style, context) end
		else content_nodes = create_child_nodes(element, style, context) end
		reference_depth = reference_depth - 1
		if #content_nodes == 0 then return end

		local transform = css_cascade.parse_transform(style.transform)
		local origin = style["transform-origin"]
		if origin then
			-- transform-box: fill-box isn't supported.
			local origin_x_text, origin_y_text = origin:match("^%s*(%S+)%s*(%S*)")
			local origin_x, origin_y = css_cascade.parse_length(origin_x_text, context.viewport_size.width, get_font_size_px(style)) or origin_x_text == "center" and context.viewport_size.width / 2 or 0, css_cascade.parse_length(origin_y_text, context.viewport_size.height, get_font_size_px(style)) or (origin_y_text == "" or origin_y_text == "center") and context.viewport_size.height / 2 or 0
			transform = affine.multiply({ a = 1, b = 0, c = 0, d = 1, e = origin_x, f = origin_y }, affine.multiply(transform, { a = 1, b = 0, c = 0, d = 1, e = -origin_x, f = -origin_y }))
		end
		local opacity, blend_mode = context.is_clip_path and 1 or max(0, min(1, css_cascade.parse_number_or_percentage(style.opacity, 1))), style["mix-blend-mode"] or "normal"
		local clip_path, mask, filters = create_clip_path(style["clip-path"], context), nil, {} --: is(mask, Optional(SceneMask)); is(filters, List(SvgFilter))
		if not context.is_clip_path then mask, filters = create_mask(style.mask, context), create_filters(style.filter, style, context) end
		if opacity <= 0 then return end
		local has_no_effects = opacity == 1 and blend_mode == "normal" and not clip_path and not mask and #filters == 0 and style.isolation ~= "isolate"
		local is_identity = transform.a == 1 and transform.b == 0 and transform.c == 0 and transform.d == 1 and transform.e == 0 and transform.f == 0
		if has_no_effects and is_identity and not overflow_clip_box and content_transform == IDENTITY then
			for _, node in ipairs(content_nodes) do destination[#destination + 1] = node end
			return
		end
		count_node()
		local group = create_group(content_nodes, transform)
		if overflow_clip_box or content_transform ~= IDENTITY then
			local content = create_group(content_nodes, content_transform)
			content.overflow_clip_box = overflow_clip_box
			group = create_group({ content }, transform)
		end
		group.opacity, group.blend_mode, group.clip_path, group.mask, group.filters, group.is_isolated = opacity, blend_mode, clip_path, mask, filters, style.isolation == "isolate"
		local bounding_box, ink_box = group.bounding_box, group.ink_box --: is(ink_box, Optional(BoundingBox))
		for _, filter in ipairs(filters) do
			local ink_outset = filter.ink_outset
			if ink_outset then if ink_box then ink_box = { x0 = ink_box.x0 - ink_outset, y0 = ink_box.y0 - ink_outset, x1 = ink_box.x1 + ink_outset, y1 = ink_box.y1 + ink_outset } end
			elseif filter.uses_bounding_box_units then
				if bounding_box then
					local box_width, box_height = bounding_box.x1 - bounding_box.x0, bounding_box.y1 - bounding_box.y0
					ink_box = { x0 = bounding_box.x0 + filter.x * box_width, y0 = bounding_box.y0 + filter.y * box_height, x1 = bounding_box.x0 + (filter.x + filter.width) * box_width, y1 = bounding_box.y0 + (filter.y + filter.height) * box_height }
				end
			else ink_box = { x0 = filter.x, y0 = filter.y, x1 = filter.x + filter.width, y1 = filter.y + filter.height } end
		end
		group.ink_box = ink_box
		add_group_node(destination, group)
	end

	function create_child_nodes(element, style, context)
		--: is(element, Element); is(style, Style); is(context, ContentContext)
		--: returns(List(SceneNode))
		local child_nodes = {} --: is(child_nodes, List(SceneNode))
		for _, node in ipairs(list_child_elements(element)) do add_element(child_nodes, node, style, context) end
		return child_nodes
	end

	local root_style, root_attributes, root_view_box = get_document_style(svg_element), svg_element.attributes, parse_view_box(svg_element)
	local root_font_size_px = get_font_size_px(root_style)
	local function parse_absolute_length(name)
		--: is(name, String)
		--: returns(Optional(Number))
		local text = root_style[name] or root_attributes[name]
		if not text or text:find("%%") then return nil end
		local length = css_cascade.parse_length(text, 0, root_font_size_px)
		return length and length > 0 and length or nil
	end
	local requested_width, requested_height = parse_absolute_length("width"), parse_absolute_length("height")
	if root_view_box then
		requested_width, requested_height = requested_width or requested_height and requested_height * root_view_box.width / root_view_box.height or root_view_box.width, requested_height or requested_width and requested_width * root_view_box.height / root_view_box.width or root_view_box.height
	end
	local unscaled_width, unscaled_height = requested_width or 300, requested_height or 150
	local scale = min(1, MAX_SIDE_PIXELS / max(unscaled_width, unscaled_height))
	local width, height = max(1, floor(unscaled_width * scale + 0.5)), max(1, floor(unscaled_height * scale + 0.5))
	local transform = IDENTITY
	if root_view_box then transform = create_view_box_transform(root_view_box, unscaled_width, unscaled_height) end
	transform = affine.multiply({ a = width / unscaled_width, b = 0, c = 0, d = height / unscaled_height, e = 0, f = 0 }, transform)
	local root_nodes = create_child_nodes(svg_element, root_style, create_context(root_view_box and { width = root_view_box.width, height = root_view_box.height } or { width = unscaled_width, height = unscaled_height }, nil, nil, false))
	local root_group = create_group(root_nodes, transform)
	local opacity = max(0, min(1, css_cascade.parse_number_or_percentage(root_style.opacity, 1)))
	root_group.opacity = opacity
	return { width = width, height = height, group = root_group, missing_shaping_requests = missing_shaping_requests, missing_image_urls = missing_image_urls, unsupported_features = unsupported_features }
end

return M
