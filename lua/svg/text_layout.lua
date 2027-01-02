-- Lays out the texts of an SVG file (SVG 2, 11) and returns them as outlines. The shaped texts come from outside, because the process that
-- renders the file has no fonts. Vertical writing isn't supported.
local affine = require("draw.affine")
local bounding_box_indexes = require("draw.bounding_box_index")
local harfbuzz = require("text.harfbuzz")
local paths = require("svg.paths")
local css_cascade = require("svg.css_cascade")
local tree = require("pages.dom_tree")

local M = {}

--: local Element = tree.Element
--: local Path = paths.SvgPath
--: local Style = css_cascade.SvgStyle
-- At font size 1, relative to the baseline, with y pointing down. text_position: The first byte of its characters in the text, from 1.
--: SvgGlyph = { text_position = Number, advance = Number, x_offset = Number, y_offset = Number, outline = Path }
--: ShapedSvgText = { glyphs = List(SvgGlyph), ascent = Number, descent = Number, x_height = Number }
--: local BoundingBox = bounding_box_indexes.BoundingBox
--: StyledOutline = { path = Path, style = Style, bounding_box = BoundingBox }
--: UserSpaceSize = { width = Number, height = Number }
-- viewport_size: What percentages refer to. find_shaped_text(shaping_request): Returns nil if the text hasn't been shaped yet.
-- find_text_path(href): Returns the path of the element that a <textPath> refers to.
--: TextLayoutContext = { viewport_size = UserSpaceSize, default_language = String, get_font_size_px = Function({ Style }, { Number }), compute_child_style = Function({ Element, Optional(Style) }, { Style }), find_shaped_text = Function({ String }, { Optional(ShapedSvgText) }), find_text_path = Function({ Optional(String) }, { Optional(Path) }) }
--: is_data_type(TextLayoutContext)

local cos, max, min, sin, sqrt = math.cos, math.max, math.min, math.sin, math.sqrt
local FIELD_SEPARATOR = "\31"

-- Encodes a text that is shaped as a whole. The parameters must not contain "\31", except for the text.
local function encode_shaping_request(families, weight, is_italic, language, text)
	--: is(families, String); is(weight, Number); is(is_italic, Boolean); is(language, String); is(text, String)
	--: returns(String)
	return table.concat({ families, ("%d"):format(weight), is_italic and "1" or "0", language, text }, FIELD_SEPARATOR)
end

function M.decode_shaping_request(shaping_request)
	--: is(shaping_request, String)
	--: returns(String, Number, Boolean, String, String)
	local families, weight, italic_flag, language, text = shaping_request:match("^([^\31]*)\31(%d+)\31([01])\31([^\31]*)\31(.*)$")
	return families or "", tonumber(weight) or 400, italic_flag == "1", language or "", text or ""
end

local function create_shaping_request(style, language, text)
	--: is(style, Style); is(language, String); is(text, String)
	--: returns(String)
	local font_weight, font_style = style["font-weight"] or "400", style["font-style"] or "normal"
	local numeric_weight = font_weight == "bold" and 700 or font_weight == "bolder" and 700 or font_weight == "lighter" and 300 or tonumber(font_weight) or 400
	return encode_shaping_request(((style["font-family"] or "sans-serif"):gsub("%c", " ")), max(1, min(1000, numeric_weight)), font_style:find("^italic") ~= nil or font_style:find("^oblique") ~= nil, (language:gsub("%c", "")), (text:gsub("%c", " ")))
end

local function get_bounding_box(path)
	--: is(path, Path)
	--: returns(BoundingBox)
	local x0, y0, x1, y1 = paths.calculate_bounding_box(path)
	return { x0 = x0 or 0, y0 = y0 or 0, x1 = x1 or 0, y1 = y1 or 0 }
end

local function append_path(destination, path)
	--: is(destination, Path); is(path, Path)
	--: returns()
	local length = #destination
	for i = 1, #path do destination[length + i] = path[i] or 0 end
end

-- The startOffset of a <textPath>: offset_length + path_fraction * length of the path. Both can be negative.
--: TextPathOffset = { offset_length = Number, path_fraction = Number }
-- x, y, dx, dy, rotate: By the number of the character in the run, for those that have a value.
--: StyledTextRun = { text = String, style = Style, x = Map(Number, Number), y = Map(Number, Number), dx = Map(Number, Number), dy = Map(Number, Number), rotate = Map(Number, Number), text_path = Optional(Path), start_offset = Optional(TextPathOffset), requested_length = Optional(Number), should_stretch_glyphs = Boolean }

-- Lays out a <text> element. Returns an outline for each run with the same style.
function M.layout_text(element, text_style, context)
	--: is(element, Element); is(text_style, Style); is(context, TextLayoutContext)
	--: returns(List(StyledOutline))
	local runs, character_count = {}, 0 --: is(runs, List(StyledTextRun))
	-- The positioning attributes of an element, for its characters from first_character on.
	--: CharacterPositions = { first_character = Number, x = List(Number), y = List(Number), dx = List(Number), dy = List(Number), rotate = List(Number) }
	local open_position_lists, ends_with_space = {}, true --: is(open_position_lists, List(CharacterPositions))
	local function parse_lengths(text, percentage_base, font_size_px)
		--: is(text, Optional(String)); is(percentage_base, Number); is(font_size_px, Number)
		--: returns(List(Number))
		local lengths = {} --: is(lengths, List(Number))
		for length_text in (text or ""):gmatch("[^%s,]+") do lengths[#lengths + 1] = css_cascade.parse_length(length_text, percentage_base, font_size_px) or 0 end
		return lengths
	end
	local add_text_runs
	local depth = 0
	function add_text_runs(current_element, style, text_path, start_offset)
		--: is(current_element, Element); is(style, Style); is(text_path, Optional(Path)); is(start_offset, Optional(TextPathOffset))
		--: returns()
		if style.display == "none" then return end
		depth = depth + 1
		if depth > 60 then error("its elements are too deep in one another", 0) end
		local font_size_px, attributes = context.get_font_size_px(style), current_element.attributes
		local position_lists = { first_character = character_count + 1, x = parse_lengths(attributes.x, context.viewport_size.width, font_size_px), y = parse_lengths(attributes.y, context.viewport_size.height, font_size_px), dx = parse_lengths(attributes.dx, context.viewport_size.width, font_size_px), dy = parse_lengths(attributes.dy, context.viewport_size.height, font_size_px), rotate = {} } --: is(position_lists, CharacterPositions)
		for _, degrees in ipairs(paths.parse_numbers(attributes.rotate or "")) do position_lists.rotate[#position_lists.rotate + 1] = degrees end
		local baseline_shift = style["baseline-shift"]
		if current_element ~= element and baseline_shift and baseline_shift ~= "baseline" then
			local shift_distance = baseline_shift == "super" and font_size_px / 3 or baseline_shift == "sub" and -font_size_px / 5 or css_cascade.parse_length(baseline_shift, font_size_px, font_size_px) or 0
			position_lists.dy[1] = (position_lists.dy[1] or 0) - shift_distance
		end
		open_position_lists[#open_position_lists + 1] = position_lists
		local preserves_spaces = attributes["xml:space"] == "preserve" or (style["white-space"] or ""):find("^pre") ~= nil or (style["white-space"] == nil and element.attributes["xml:space"] == "preserve")
		for _, node in ipairs(current_element.child_nodes) do
			if node.discriminator == "text" then
				local text = node.text:gsub("[\t\r\n]", " ")
				if not preserves_spaces then
					text = text:gsub(" +", " ")
					if ends_with_space then text = text:gsub("^ ", "") end
				end
				if text ~= "" then
					ends_with_space = text:sub(-1) == " "
					local run = { text = text, style = style, x = {}, y = {}, dx = {}, dy = {}, rotate = {}, text_path = text_path, start_offset = start_offset, requested_length = nil, should_stretch_glyphs = attributes.lengthAdjust == "spacingAndGlyphs" } --: is(run, StyledTextRun)
					if attributes.textLength then run.requested_length = css_cascade.parse_length(attributes.textLength, context.viewport_size.width, font_size_px) end
					start_offset = nil
					local run_character_count = 0
					for _ in text:gmatch("[^\128-\191]") do
						run_character_count, character_count = run_character_count + 1, character_count + 1
						-- The value of the innermost element applies.
						for i = #open_position_lists, 1, -1 do
							local ancestor_positions = open_position_lists[i]
							if ancestor_positions then
								local list_index = character_count - ancestor_positions.first_character + 1
								run.x[run_character_count], run.y[run_character_count] = run.x[run_character_count] or ancestor_positions.x[list_index], run.y[run_character_count] or ancestor_positions.y[list_index]
								run.dx[run_character_count], run.dy[run_character_count] = run.dx[run_character_count] or ancestor_positions.dx[list_index], run.dy[run_character_count] or ancestor_positions.dy[list_index]
								run.rotate[run_character_count] = run.rotate[run_character_count] or ancestor_positions.rotate[min(list_index, #ancestor_positions.rotate)]
							end
						end
					end
					runs[#runs + 1] = run
				end
			elseif node.name == "tspan" or node.name == "a" then add_text_runs(node, context.compute_child_style(node, style), text_path, start_offset)
			elseif node.name == "textPath" then
				local referenced_path = context.find_text_path(node.attributes.href)
				if referenced_path then
					local offset_text = node.attributes.startOffset
					local text_path_offset = { offset_length = css_cascade.parse_length(offset_text, 0, font_size_px) or 0, path_fraction = 0 } --: is(text_path_offset, TextPathOffset)
					if offset_text and offset_text:find("%", 1, true) then text_path_offset.path_fraction = css_cascade.parse_number_or_percentage(offset_text, 0) end
					add_text_runs(node, context.compute_child_style(node, style), referenced_path, text_path_offset)
				end
			end
		end
		open_position_lists[#open_position_lists] = nil
		depth = depth - 1
	end
	add_text_runs(element, text_style, nil, nil)
	local last_run = runs[#runs]
	if last_run and element.attributes["xml:space"] ~= "preserve" and not (last_run.style["white-space"] or ""):find("^pre") then last_run.text = last_run.text:gsub(" $", "") end

	local styled_outlines, x, y = {}, 0, 0 --: is(styled_outlines, List(StyledOutline))
	-- text-anchor applies to a chunk: the glyphs from one absolute position to the next.
	--: PlacedSvgGlyph = { glyph_path = Path, styled_outline = StyledOutline, x = Number, y = Number, rotation_degrees = Number, advance = Number, glyph_font_size = Number }
	local anchored_chunk, chunk_x, anchor, text_path, path_start_offset, requested_length, should_stretch_glyphs = {}, 0, "start", nil, nil, nil, false --: is(anchored_chunk, List(PlacedSvgGlyph)); is(text_path, Optional(Path)); is(path_start_offset, Optional(TextPathOffset)); is(requested_length, Optional(Number))
	local function finish_anchored_chunk()
		local glyph_count, chunk_length = #anchored_chunk, x - chunk_x
		if glyph_count == 0 then return end
		local scale, extra_spacing = 1, 0
		if requested_length and chunk_length > 0 then
			if should_stretch_glyphs then scale = requested_length / chunk_length elseif glyph_count > 1 then extra_spacing = (requested_length - chunk_length) / (glyph_count - 1) end
			chunk_length = requested_length
			x = chunk_x + requested_length
		end
		local anchor_shift = anchor == "middle" and -chunk_length / 2 or anchor == "end" and -chunk_length or 0
		local subpaths = text_path and paths.flatten_path(text_path, { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 }, 0.05)
		local path_length, path_start_distance = 0, 0
		if subpaths then
			for _, subpath in ipairs(subpaths) do for i = 3, #subpath.points - 1, 2 do path_length = path_length + sqrt(((subpath.points[i] or 0) - (subpath.points[i - 2] or 0)) ^ 2 + ((subpath.points[i + 1] or 0) - (subpath.points[i - 1] or 0)) ^ 2) end end
			if path_start_offset then path_start_distance = path_start_offset.offset_length + path_start_offset.path_fraction * path_length end
		end
		for i, glyph in ipairs(anchored_chunk) do
			local glyph_x = chunk_x + (glyph.x - chunk_x) * scale + (i - 1) * extra_spacing + anchor_shift
			local rotation_radians, transform = math.rad(glyph.rotation_degrees), nil --: is(transform, Optional(harfbuzz.AffineTransform))
			if subpaths then
				-- The middle of a glyph is on the path. Glyphs beyond its ends aren't rendered.
				local path_distance = glyph_x + path_start_distance + glyph.advance * scale / 2
				if path_distance >= 0 and path_distance <= path_length then
					local previous_length = 0
					for _, subpath in ipairs(subpaths) do
						local points = subpath.points
						for point_index = 3, #points - 1, 2 do
							local ax, ay, bx, by = points[point_index - 2] or 0, points[point_index - 1] or 0, points[point_index] or 0, points[point_index + 1] or 0
							local segment_length = sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
							if not transform and segment_length > 0 and path_distance <= previous_length + segment_length + 1e-9 then
								local fraction, direction_x, direction_y = (path_distance - previous_length) / segment_length, (bx - ax) / segment_length, (by - ay) / segment_length
								local path_transform = { a = direction_x, b = direction_y, c = -direction_y, d = direction_x, e = ax + (bx - ax) * fraction, f = ay + (by - ay) * fraction } --: is(path_transform, harfbuzz.AffineTransform)
								transform = affine.multiply(path_transform, { a = glyph.glyph_font_size * scale, b = 0, c = 0, d = glyph.glyph_font_size, e = -glyph.advance * scale / 2, f = glyph.y })
							end
							previous_length = previous_length + segment_length
						end
					end
				end
			else
				local cosine, sine = cos(rotation_radians) * glyph.glyph_font_size, sin(rotation_radians) * glyph.glyph_font_size
				transform = { a = cosine * scale, b = sine * scale, c = -sine, d = cosine, e = glyph_x, f = glyph.y }
			end
			if transform then append_path(glyph.styled_outline.path, paths.transform_path(glyph.glyph_path, transform)) end
		end
		anchored_chunk = {}
	end

	for _, run in ipairs(runs) do
		local style, font_size_px = run.style, context.get_font_size_px(run.style)
		local shaped_text = context.find_shaped_text(create_shaping_request(style, context.default_language, run.text))
		if run.text_path ~= text_path or run.start_offset then
			finish_anchored_chunk()
			text_path = run.text_path
			if run.start_offset then x, y, path_start_offset = 0, 0, run.start_offset end
			chunk_x = x
		end
		if #anchored_chunk == 0 then anchor, chunk_x, requested_length, should_stretch_glyphs = style["text-anchor"] or "start", x, nil, false end
		if run.requested_length then requested_length, should_stretch_glyphs = run.requested_length, run.should_stretch_glyphs end
		if shaped_text then
			local styled_outline = { path = {}, style = style, bounding_box = { x0 = 0, y0 = 0, x1 = 0, y1 = 0 } } --: is(styled_outline, StyledOutline)
			local letter_spacing, word_spacing = css_cascade.parse_length(style["letter-spacing"], 0, font_size_px) or 0, css_cascade.parse_length(style["word-spacing"], 0, font_size_px) or 0
			local dominant_baseline, baseline_offset = style["dominant-baseline"] or style["alignment-baseline"] or "auto", 0
			if dominant_baseline == "middle" then baseline_offset = shaped_text.x_height / 2 elseif dominant_baseline == "central" then baseline_offset = (shaped_text.ascent - shaped_text.descent) / 2
			elseif dominant_baseline == "hanging" then baseline_offset = shaped_text.ascent * 0.8 elseif dominant_baseline == "text-before-edge" or dominant_baseline == "text-top" or dominant_baseline == "before-edge" then baseline_offset = shaped_text.ascent
			elseif dominant_baseline == "text-after-edge" or dominant_baseline == "text-bottom" or dominant_baseline == "after-edge" or dominant_baseline == "ideographic" then baseline_offset = -shaped_text.descent end
			local character_numbers_by_position, last_character_number = {}, 0 --: is(character_numbers_by_position, Map(Number, Number))
			for position in run.text:gmatch("()[^\128-\191]") do
				last_character_number = last_character_number + 1
				character_numbers_by_position[tonumber(position) or 0] = last_character_number
			end
			local decoration_x, decoration_y, previous_character_number = x, y, 0
			local function add_text_decorations()
				local decoration = (style["text-decoration"] or "") .. " " .. (style["text-decoration-line"] or "")
				if x <= decoration_x or text_path then return end
				local offsets = { underline = 0.12, overline = -shaped_text.ascent * 0.9, ["line-through"] = -shaped_text.x_height * 0.55 } --: is(offsets, Map(String, Number))
				-- In a fixed order, so that a file always yields the same scene.
				for _, name in ipairs({ "underline", "overline", "line-through" }) do
					if decoration:find(name, 1, true) then
						-- Added like a glyph without an advance, so that text-anchor moves it as well.
						local bar = paths.create_rectangle_path(0, (offsets[name] or 0) + baseline_offset, (x - decoration_x) / font_size_px, 0.06, 0, 0)
						local decoration_glyph = { glyph_path = bar, styled_outline = styled_outline, x = decoration_x, y = decoration_y, rotation_degrees = 0, advance = 0, glyph_font_size = font_size_px } --: is(decoration_glyph, PlacedSvgGlyph)
						anchored_chunk[#anchored_chunk + 1] = decoration_glyph
					end
				end
			end
			for _, glyph in ipairs(shaped_text.glyphs) do
				local character_number = character_numbers_by_position[glyph.text_position] or 0
				if character_number ~= previous_character_number then
					local absolute_x, absolute_y = run.x[character_number], run.y[character_number]
					if absolute_x or absolute_y then
						add_text_decorations()
						finish_anchored_chunk()
						x, y = absolute_x or x, absolute_y or y
						chunk_x, anchor, decoration_x, decoration_y = x, style["text-anchor"] or "start", x, y
					end
					x, y = x + (run.dx[character_number] or 0), y + (run.dy[character_number] or 0)
					if x ~= decoration_x and decoration_x == chunk_x and #anchored_chunk == 0 then decoration_x = x end
					decoration_y = y
					previous_character_number = character_number
				end
				local advance = glyph.advance * font_size_px
				local path = glyph.outline
				if baseline_offset ~= 0 or glyph.x_offset ~= 0 or glyph.y_offset ~= 0 then path = paths.transform_path(path, { a = 1, b = 0, c = 0, d = 1, e = glyph.x_offset, f = glyph.y_offset + baseline_offset }) end
				anchored_chunk[#anchored_chunk + 1] = { glyph_path = path, styled_outline = styled_outline, x = x, y = y, rotation_degrees = run.rotate[character_number] or 0, advance = advance, glyph_font_size = font_size_px }
				x = x + advance + letter_spacing
				if word_spacing ~= 0 and run.text:sub(glyph.text_position, glyph.text_position) == " " then x = x + word_spacing end
			end
			add_text_decorations()
			styled_outlines[#styled_outlines + 1] = styled_outline
		end
	end
	finish_anchored_chunk()
	local visible_outlines = {} --: is(visible_outlines, List(StyledOutline))
	for _, styled_outline in ipairs(styled_outlines) do
		if #styled_outline.path > 0 then
			styled_outline.bounding_box = get_bounding_box(styled_outline.path)
			visible_outlines[#visible_outlines + 1] = styled_outline
		end
	end
	return visible_outlines
end

local BLOCK_ELEMENTS = { div = true, p = true, li = true, ul = true, ol = true, table = true, tr = true, h1 = true, h2 = true, h3 = true, h4 = true, h5 = true, h6 = true, body = true, section = true, pre = true, blockquote = true } --: is(BLOCK_ELEMENTS, Set(String))
local BOLD_ELEMENTS = { b = true, strong = true, h1 = true, h2 = true, h3 = true, h4 = true, h5 = true, h6 = true, th = true } --: is(BOLD_ELEMENTS, Set(String))

-- Lays out the text of the HTML in a <foreignObject>, with wrapped lines. Each paragraph has a single style.
function M.layout_html_text(element, element_style, left, top, width, height, context)
	--: is(element, Element); is(element_style, Style); is(left, Number); is(top, Number); is(width, Number); is(height, Number); is(context, TextLayoutContext)
	--: HtmlParagraph = { text = String, style = Style }
	--: returns(List(StyledOutline))
	local paragraphs, current_paragraph, is_vertically_centered, is_centered = {}, nil, false, false --: is(paragraphs, List(HtmlParagraph)); is(current_paragraph, Optional(HtmlParagraph))
	local collect_paragraphs
	function collect_paragraphs(current_element, style, depth)
		--: is(current_element, Element); is(style, Style); is(depth, Number)
		--: returns()
		if depth > 60 or style.display == "none" then return end
		local style_attribute = current_element.attributes.style or ""
		if style_attribute:find("align%-items:[^;]*center") or style_attribute:find("vertical%-align:%s*middle") then is_vertically_centered = true end
		if style_attribute:find("justify%-content:[^;]*center") then is_centered = true end
		if BLOCK_ELEMENTS[current_element.name] or current_element.name == "br" then current_paragraph = nil end
		for _, node in ipairs(current_element.child_nodes) do
			if node.discriminator == "text" then
				local text = node.text:gsub("%s+", " ")
				local paragraph = current_paragraph
				if paragraph then paragraph.text = paragraph.text .. text
				elseif text ~= "" and text ~= " " then
					local new_paragraph = { text = text, style = style } --: is(new_paragraph, HtmlParagraph)
					current_paragraph, paragraphs[#paragraphs + 1] = new_paragraph, new_paragraph
				end
			elseif node.name ~= "style" and node.name ~= "script" then
				local child_style = context.compute_child_style(node, style)
				if BOLD_ELEMENTS[node.name] and not child_style["font-weight"] then child_style["font-weight"] = "700" end
				if (node.name == "i" or node.name == "em") and not child_style["font-style"] then child_style["font-style"] = "italic" end
				collect_paragraphs(node, child_style, depth + 1)
			end
		end
		if BLOCK_ELEMENTS[current_element.name] then current_paragraph = nil end
	end
	collect_paragraphs(element, element_style, 0)
	local styled_outlines, y = {}, 0 --: is(styled_outlines, List(StyledOutline))
	for _, paragraph in ipairs(paragraphs) do
		-- HTML text has its color in `color` instead of `fill`.
		local style = {} --: is(style, Style)
		for name, value in pairs(paragraph.style) do style[name] = value end
		style.fill, style.stroke = style.color or "black", "none"
		local text, font_size_px = paragraph.text:match("^%s*(.-)%s*$") or "", context.get_font_size_px(style)
		local shaped_text = context.find_shaped_text(create_shaping_request(style, context.default_language, text))
		if shaped_text then
			local line_height_text = style["line-height"]
			local line_height_factor = tonumber(line_height_text)
			local line_height = line_height_factor and line_height_factor * font_size_px or css_cascade.parse_length(line_height_text, font_size_px, font_size_px) or 1.2 * font_size_px
			local can_wrap = not (style["white-space"] or ""):find("nowrap", 1, true) and style["white-space"] ~= "pre"
			local text_align = style["text-align"] or is_centered and "center" or "start"
			local path = {} --: is(path, Path)
			local glyphs, first_glyph = shaped_text.glyphs, 1
			while first_glyph <= #glyphs do
				local last_glyph, line_width, last_space, width_before_space = #glyphs, 0, 0, 0
				for i = first_glyph, #glyphs do
					local glyph = glyphs[i]
					if glyph then
						if text:sub(glyph.text_position, glyph.text_position) == " " and i > first_glyph then last_space, width_before_space = i, line_width end
						line_width = line_width + glyph.advance * font_size_px
						-- Some tolerance, because the box was often measured with another font.
						if can_wrap and line_width > width * 1.02 + 0.5 and last_space > 0 then
							last_glyph, line_width = last_space, width_before_space
							break
						end
					end
				end
				local x = left + (text_align == "center" and (width - line_width) / 2 or (text_align == "right" or text_align == "end") and width - line_width or 0)
				local baseline_y = y + (line_height - (shaped_text.ascent + shaped_text.descent) * font_size_px) / 2 + shaped_text.ascent * font_size_px
				for i = first_glyph, last_glyph do
					local glyph = glyphs[i]
					if glyph then
						append_path(path, paths.transform_path(glyph.outline, { a = font_size_px, b = 0, c = 0, d = font_size_px, e = x + glyph.x_offset * font_size_px, f = baseline_y + glyph.y_offset * font_size_px }))
						x = x + glyph.advance * font_size_px
					end
				end
				y, first_glyph = y + line_height, last_glyph + 1
			end
			if #path > 0 then styled_outlines[#styled_outlines + 1] = { path = path, style = style, bounding_box = get_bounding_box(path) } end
		end
	end
	local vertical_offset = top + (is_vertically_centered and (height - y) / 2 or 0)
	for _, styled_outline in ipairs(styled_outlines) do
		styled_outline.path = paths.transform_path(styled_outline.path, { a = 1, b = 0, c = 0, d = 1, e = 0, f = vertical_offset })
		styled_outline.bounding_box = get_bounding_box(styled_outline.path)
	end
	return styled_outlines
end

return M
