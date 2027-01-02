-- Implements ui.formatted_text_view. It creates the same elements as a page and lays them out with pages.document_view, with CSS from the
-- style rules of the window.
local code_colors = require("ui.code_colors")
--: local document_element = require("pages.document_element")
--: local document_view = require("pages.document_view")
local documents = require("documents.document")
local dom_tree = require("pages.dom_tree")
--: local elements = require("ui.elements")
--: local formatted_text_markup = require("ui.formatted_text_markup")
local formatted_text_styles = require("ui.formatted_text_styles")
local formatted_text_view = require("ui.formatted_text_view")
local markup = require("ui.markup")
local page_fonts = require("pages.fonts")
local pixel_images = require("draw.pixel_image")
local style_sheets = require("ui.style_sheets")
local syntax_highlighter = require("writing.syntax_highlighter")
--: local window_styles = require("ui.window_styles")

local M = {}

-- create_formatted_text_converter: returns the function that creates the nodes of a formatted text, with the highlighting that it's handed.
--: FormattedTextViewDependencies = {
--:   formatted_text_placement = formatted_text_view.FormattedTextPlacement, get_highlighted_ranges = formatted_text_markup.GetHighlightedRanges,
--:   create_formatted_text_converter = Function({ formatted_text_markup.GetHighlightedRanges }, { markup.CreateFormattedTextNodes }),
--:   create_viewed_document = Function({ document_view.Options }, { document_view.ViewedDocument }),
--:   create_scrollable_document = Function({ document_view.ViewedDocument, document_element.Options }, { document_element.ScrollableDocument }),
--: }
--: is_data_type(FormattedTextViewDependencies)

-- The ranges of a code block when the elements were created.
--: ShownHighlighting = { shown_code_block = documents.CodeBlock, shown_ranges = Optional(List(syntax_highlighter.HighlightedRange)) }

local function format_css_color(color)
	--: is(color, style_sheets.Color)
	--: returns(String)
	return color == style_sheets.INK and "currentcolor" or color == style_sheets.NONE and "transparent" or style_sheets.format_hex_color(color.value)
end

-- The same as in ui.style_sheet_css.
local function format_text_halo_css(width_em, css_color)
	--: is(width_em, Number); is(css_color, String)
	--: returns(String)
	if width_em <= 0 then return "text-shadow: none" end
	local shadow = ("0 0 %gem %s"):format(width_em * 1.5, css_color)
	return "text-shadow: " .. table.concat({ shadow, shadow, shadow, shadow }, ", ")
end

local function format_text_align_css(text_align, is_right_to_left)
	--: is(text_align, String); is(is_right_to_left, Boolean)
	--: returns(String)
	return "text-align: " .. (text_align == "center" and "center" or (text_align == "end") == is_right_to_left and "left" or "right")
end

-- Returns the declarations of a rule without conditional styles. ui.style_sheet_css writes the same for pages. font_rem_px: the font size for
-- font_size_rem = 1, which differs from rem_px if the user has chosen another size for the font.
local function format_rule_declarations(rule, rem_px, font_rem_px, is_right_to_left)
	--: is(rule, style_sheets.StyleRule); is(rem_px, Number); is(font_rem_px, Number); is(is_right_to_left, Boolean)
	--: returns(String)
	local declarations = {}
	--: is(declarations, List(String))
	local function add_length(property, length_rem)
		--: is(property, String); is(length_rem, Optional(Number))
		--: returns()
		if length_rem then declarations[#declarations + 1] = ("%s: %gpx"):format(property, length_rem * rem_px) end
	end
	add_length("padding-inline-start", rule.padding_inline_start_rem or rule.padding_inline_rem)
	add_length("padding-inline-end", rule.padding_inline_end_rem or rule.padding_inline_rem)
	add_length("padding-top", rule.padding_top_rem or rule.padding_block_rem)
	add_length("padding-bottom", rule.padding_bottom_rem or rule.padding_block_rem)
	add_length("min-width", rule.min_width_rem)
	add_length("max-width", rule.max_width_rem)
	add_length("min-height", rule.min_height_rem)
	add_length("max-height", rule.max_height_rem)
	if rule.font_size_rem then declarations[#declarations + 1] = ("font-size: %gpx"):format(rule.font_size_rem * font_rem_px) end
	add_length("border-radius", rule.corner_radius_rem)
	if rule.font_weight then declarations[#declarations + 1] = ("font-weight: %d"):format(rule.font_weight) end
	if rule.text_color then declarations[#declarations + 1] = "color: " .. format_css_color(rule.text_color) end
	if rule.text_halo then declarations[#declarations + 1] = format_text_halo_css(rule.text_halo.width_em, format_css_color(rule.text_halo.color)) end
	if rule.text_align then declarations[#declarations + 1] = format_text_align_css(rule.text_align, is_right_to_left) end
	if rule.background_color then declarations[#declarations + 1] = "background-color: " .. format_css_color(rule.background_color) end
	if rule.border_color then declarations[#declarations + 1] = "border: 1px solid " .. format_css_color(rule.border_color) end
	local shadows = rule.shadows
	if shadows then
		local css_shadows = {}
		--: is(css_shadows, List(String))
		for i = #shadows, 1, -1 do
			local shadow = shadows[i]
			if shadow then css_shadows[#css_shadows + 1] = ("%s%gpx %gpx %gpx %gpx %s"):format(shadow.is_inset and "inset " or "", shadow.offset_x_rem * rem_px, shadow.offset_y_rem * rem_px, shadow.blur_radius_rem * rem_px, (shadow.spread_rem or 0) * rem_px, format_css_color(shadow.color)) end
		end
		declarations[#declarations + 1] = "box-shadow: " .. (#css_shadows > 0 and table.concat(css_shadows, ", ") or "none")
	end
	return table.concat(declarations, "; ")
end

local SELECTORS_BY_SHARED_KIND = { heading = ":is(h1, h2, h3, h4, h5, h6)", text = "p", picture = "img", link = "a" }
--: is(SELECTORS_BY_SHARED_KIND, Map(String, String))
for i = 1, 6 do SELECTORS_BY_SHARED_KIND[("heading_%d"):format(i)] = ("h%d"):format(i) end

-- The part of ui.style_sheet_css.BASE_CSS that formatted texts need.
local BASE_CSS = [[
body, h1, h2, h3, h4, h5, h6, p, pre { margin: 0; padding: 0; }
h1, h2, h3, h4, h5, h6 { font-size: 1em; }
h1, h2, h3, h4, h5, h6, p, pre { white-space: pre-wrap; overflow-wrap: break-word; }
h1, h2, h3, h4, h5, h6, p, pre { unicode-bidi: plaintext; }
a { color: inherit; }
summary > p { display: inline; }
]]

-- The kinds of a part's rules that can have a text color.
local PART_KINDS_BY_TAG = { ul = { "text_list" }, ol = { "text_list" }, li = { "text_list_item" }, blockquote = { "text_quote" }, pre = { "text_code_block" }, table = { "text_table" }, td = { "text_cell" }, th = { "text_cell", "text_heading_cell" } }
--: is(PART_KINDS_BY_TAG, Map(String, List(String)))
local FOOTNOTE_LIST_KINDS = { "text_notes" }
--: is(FOOTNOTE_LIST_KINDS, List(String))

-- Creates the tree for pages.document_view. link_class_names: by the number of the link. Highlighted code also gets data-on, which says for
-- which background its default color is.
local function create_dom_page_from_html_nodes(html_nodes, link_class_names, text_color_argb, get_part_style_rule)
	--: is(html_nodes, List(markup.HtmlNode)); is(link_class_names, List(String)); is(text_color_argb, Number); is(get_part_style_rule, formatted_text_view.GetPartStyleRule)
	--: returns(dom_tree.Page)
	local root, body, link_count = dom_tree.create_element("html", {}, -1), dom_tree.create_element("body", {}, -1), 0
	dom_tree.append_child(root, dom_tree.create_element("head", {}, -1))
	dom_tree.append_child(root, body)
	local function append_nodes(parent, child_nodes, parent_text_color_argb)
		--: is(parent, dom_tree.Element); is(child_nodes, List(markup.HtmlNode)); is(parent_text_color_argb, Number)
		--: returns()
		for _, child_node in ipairs(child_nodes) do
			if child_node.discriminator == "words" then dom_tree.append_child(parent, dom_tree.create_text(child_node.text)) else
				local attributes = {}
				--: is(attributes, Map(String, String))
				for _, attribute in ipairs(child_node.attributes) do attributes[attribute[1]] = attribute[2] end
				if child_node.tag == "a" then
					link_count = link_count + 1
					attributes["data-link"], attributes.class = ("%d"):format(link_count), link_class_names[link_count]
				end
				if attributes["data-syntax"] then attributes["data-on"] = code_colors.is_light_color(parent_text_color_argb) and "dark" or "light" end
				local element_text_color_argb = parent_text_color_argb
				for _, kind in ipairs(attributes.role == "doc-endnotes" and FOOTNOTE_LIST_KINDS or PART_KINDS_BY_TAG[child_node.tag] or {}) do
					local rule = get_part_style_rule(kind, nil)
					local text_color = rule and rule.text_color
					if text_color and text_color ~= style_sheets.INK and text_color ~= style_sheets.NONE then element_text_color_argb = text_color.value end
				end
				local element = dom_tree.create_element(child_node.tag, attributes, -1)
				dom_tree.append_child(parent, element)
				append_nodes(element, child_node.children, element_text_color_argb)
			end
		end
	end
	append_nodes(body, html_nodes, text_color_argb)
	return { root = root, quirks_mode = "no" }
end

-- The CSS contains the weight in the name of the font family, because user_preferences has a separate font list for each weight.
local function create_window_fonts(user_preferences)
	--: is(user_preferences, elements.UserPreferences)
	--: returns(page_fonts.Fonts)
	local fonts_by_family = page_fonts.from_font_lists(function(families)
		local family_prefix, font_weight = (families[1] or ""):match("^(%a*)(%d+)$")
		local find_text_style_in_font = user_preferences.find_text_style_in_font
		local monospace_style = family_prefix == "fixed" and find_text_style_in_font and find_text_style_in_font(16, "fixed") or nil
		return (monospace_style or user_preferences.get_text_style(16, tonumber(font_weight) or 400)).fonts
	end)
	return { find_font = function(families, font_weight, is_italic)
		-- Only the regular monospace font is known to exist. The font list synthesizes other weights.
		if families[1] == "fixed" then return fonts_by_family.find_font({ "fixed400" }, font_weight, is_italic) end
		if not user_preferences.has_font_weights then return fonts_by_family.find_font({ "400" }, font_weight, is_italic) end
		return fonts_by_family.find_font({ ("%d"):format(font_weight) }, 400, is_italic)
	end }
end

function M.create_formatted_text_view(dependencies)
	--: is(dependencies, FormattedTextViewDependencies)
	--: returns(formatted_text_view.FormattedTextView)
	local placement, get_highlighted_ranges = dependencies.formatted_text_placement, dependencies.get_highlighted_ranges
	local user_preferences, formatted_text_path = placement.window_user_preferences, placement.formatted_text_path
	local images_by_name, shown_highlighting, shown_html_nodes, shown_base_css, shown_link_css, shown_blocks = {}, {}, {}, "", "", nil
	--: is(images_by_name, Map(String, pixel_images.PixelImage)); is(shown_highlighting, List(ShownHighlighting)); is(shown_html_nodes, List(markup.HtmlNode)); is(shown_blocks, Optional(List(documents.DocumentBlock)))
	local viewed_document = dependencies.create_viewed_document({ fonts = create_window_fonts(user_preferences), math_font_families = {}, get_document_style = function() error("a formatted text has the style of its page", 0) end,
		is_dark = function() return user_preferences.prefers_dark_colors or false end, get_syntax_tree = function() return nil end, get_loaded_image = function(picture_name) return images_by_name[picture_name] end, has_transparent_canvas = true, open_link = placement.open_link_url })
	local scrollable_document_options = { get_accessible_name = function() return "" end, ui_state = placement.window_ui_state, scroll_position_key = formatted_text_path, focus_ring_color = 0, get_screen = function() return { width = 0, height = 0, device_pixel_ratio = 1 } end,
		scroll_to_leaf_in_outer_view = function(leaf_key, must_be_at_top) placement.window_ui_state:get_interaction_state():request_scroll_into_view(formatted_text_path .. "/pieces/" .. leaf_key, must_be_at_top) end }
	--: is(scrollable_document_options, document_element.Options)
	local scrollable_document = dependencies.create_scrollable_document(viewed_document, scrollable_document_options)

	-- Returns whether the blocks, or the pictures or the highlighting in them, have changed since the elements were created.
	local function needs_new_elements(content_blocks)
		--: is(content_blocks, List(documents.DocumentBlock))
		--: returns(Boolean)
		if shown_blocks ~= content_blocks then return true end
		-- Each one is asked for, even after a change is found, because that records what the window has to watch for changes.
		local has_change = false
		for picture_name, image in pairs(images_by_name) do has_change = placement.get_picture_by_name(picture_name) ~= image or has_change end
		for _, highlighting in ipairs(shown_highlighting) do has_change = get_highlighted_ranges(highlighting.shown_code_block) ~= highlighting.shown_ranges or has_change end
		return has_change
	end

	local create_formatted_text_nodes = dependencies.create_formatted_text_converter(function(code_block)
		local highlighted_ranges = get_highlighted_ranges(code_block)
		local highlighting = { shown_code_block = code_block, shown_ranges = highlighted_ranges }
		--: is(highlighting, ShownHighlighting)
		shown_highlighting[#shown_highlighting + 1] = highlighting
		return highlighted_ranges
	end)

	local function create_html_nodes(content_blocks)
		--: is(content_blocks, List(documents.DocumentBlock))
		--: returns(List(markup.HtmlNode))
		shown_highlighting = {}
		for picture_name in pairs(images_by_name) do images_by_name[picture_name] = nil end
		return create_formatted_text_nodes(content_blocks, { formatted_text_id = "", create_image_node = function(picture_name, alternative_text, title)
			images_by_name[picture_name] = placement.get_picture_by_name(picture_name)
			return markup.create_element("img", markup.create_attribute_list():add("src", picture_name):add("alt", alternative_text):add("title", title).list, {})
		end })
	end

	local function create_base_css(inherited_text_style, rem_px, block_gap_rem, get_part_style_rule, font_rem_px)
		--: is(inherited_text_style, window_styles.InheritedTextStyle); is(rem_px, Number); is(block_gap_rem, Optional(Number)); is(get_part_style_rule, formatted_text_view.GetPartStyleRule); is(font_rem_px, Number)
		--: returns(String)
		local find_text_style_in_font, is_right_to_left = user_preferences.find_text_style_in_font, user_preferences.is_right_to_left
		local monospace_style, text_color_argb, text_halo = find_text_style_in_font and find_text_style_in_font(16, "fixed") or nil, inherited_text_style.text_color.value, inherited_text_style.text_halo
		local monospace_font_rem_px = monospace_style and monospace_style.size or font_rem_px
		local css_segments = { ("html { font-size: %gpx; }"):format(rem_px), BASE_CSS,
			("body { font: %d %gpx plain; color: %s; %s; direction: %s; %s }"):format(inherited_text_style.font_weight, inherited_text_style.font_size_rem * font_rem_px, style_sheets.format_hex_color(text_color_argb), format_text_align_css(inherited_text_style.text_align, is_right_to_left), is_right_to_left and "rtl" or "ltr",
				text_halo and format_text_halo_css(text_halo.width_em, style_sheets.format_hex_color(text_halo.color)) or ""),
			formatted_text_styles.create_default_part_css("body", style_sheets.format_hex_color(0x59 * 2 ^ 24 + text_color_argb % 2 ^ 24), ("font: 400 %gem fixed; tab-size: 4;"):format(monospace_font_rem_px / font_rem_px)) }
		--: is(css_segments, List(String))
		for _, syntax_style_default in ipairs(code_colors.SYNTAX_STYLE_DEFAULTS) do
			local selector = formatted_text_styles.get_part_selector(syntax_style_default.syntax_style_kind)
			css_segments[#css_segments + 1] = ('body :where(%s[data-on="light"]) { color: %s; }'):format(selector, style_sheets.format_hex_color(syntax_style_default.color_on_light_background))
			css_segments[#css_segments + 1] = ('body :where(%s[data-on="dark"]) { color: %s; }'):format(selector, style_sheets.format_hex_color(syntax_style_default.color_on_dark_background))
		end
		if block_gap_rem then css_segments[#css_segments + 1] = ("body > * + * { margin-top: %gpx; }"):format(block_gap_rem * rem_px) end
		for _, kinds in ipairs({ formatted_text_styles.SHARED_KINDS, formatted_text_styles.PART_KINDS }) do
			for _, kind in ipairs(kinds) do
				local rule = get_part_style_rule(kind, nil)
				if rule then
					local selector, layout = SELECTORS_BY_SHARED_KIND[kind] or ":is(" .. formatted_text_styles.get_part_selector(kind) .. ")", rule.layout
					css_segments[#css_segments + 1] = "body " .. selector .. " { " .. format_rule_declarations(rule, rem_px, (kind == "text_code" or kind == "text_code_block") and monospace_font_rem_px or font_rem_px, is_right_to_left) .. " }"
					local gap_rem = layout and layout.discriminator == "down" and formatted_text_styles.BLOCK_CONTAINER_KINDS[kind] and (layout.gap_rem or 0) or nil
					if gap_rem then css_segments[#css_segments + 1] = ("body %s > * + * { margin-top: %gpx; }"):format(selector, gap_rem * rem_px) end
				end
			end
		end
		return table.concat(css_segments, "\n")
	end

	-- Returns the class names of the links by their number, and the CSS for the classes. A link can have another style while the pointer is over
	-- it. The paths of the links are only known after the layout.
	local function create_link_classes(get_part_style_rule, rem_px, font_rem_px)
		--: is(get_part_style_rule, formatted_text_view.GetPartStyleRule); is(rem_px, Number); is(font_rem_px, Number)
		--: returns(List(String), List(String))
		local link_class_names, class_names_by_declarations, link_css_rules = {}, {}, {}
		--: is(link_class_names, List(String)); is(class_names_by_declarations, Map(String, String)); is(link_css_rules, List(String))
		for _, leaf_key in ipairs(viewed_document:list_leaf_keys()) do
			local leaf_layout = viewed_document:get_leaf_layout(leaf_key)
			for i, activatable in ipairs(leaf_layout and leaf_layout.activatables or {}) do
				local link_number = tonumber(activatable.element.attributes["data-link"] or "")
				local rule = link_number and get_part_style_rule("link", ("%s/pieces/%s/link %d"):format(formatted_text_path, leaf_key, i))
				if link_number and rule then
					local declarations = format_rule_declarations(rule, rem_px, font_rem_px, user_preferences.is_right_to_left)
					local class_name = class_names_by_declarations[declarations]
					if not class_name then
						class_name = ("link-%d"):format(#link_css_rules + 1)
						class_names_by_declarations[declarations], link_css_rules[#link_css_rules + 1] = class_name, "\nbody a." .. class_name .. " { " .. declarations .. " }"
					end
					link_class_names[link_number] = class_name
				end
			end
		end
		return link_class_names, link_css_rules
	end

	local function update_formatted_text(content_blocks, inherited_text_style, rem_px, block_gap_rem, get_part_style_rule)
		--: is(content_blocks, List(documents.DocumentBlock)); is(inherited_text_style, window_styles.InheritedTextStyle); is(rem_px, Number); is(block_gap_rem, Optional(Number)); is(get_part_style_rule, formatted_text_view.GetPartStyleRule)
		--: returns()
		local text_color_argb, font_rem_px = inherited_text_style.text_color.value, user_preferences.get_text_style(16).size
		scrollable_document_options.focus_ring_color = text_color_argb
		local has_new_elements = needs_new_elements(content_blocks)
		if has_new_elements then shown_html_nodes = create_html_nodes(content_blocks) end
		local html_nodes, base_css = shown_html_nodes, create_base_css(inherited_text_style, rem_px, block_gap_rem, get_part_style_rule, font_rem_px)
		local function show_with_link_css(link_class_names, link_css)
			--: is(link_class_names, List(String)); is(link_css, String)
			--: returns()
			shown_base_css, shown_link_css, shown_blocks = base_css, link_css, content_blocks
			viewed_document:set_source({ discriminator = "tree", create_dom_page = function() return create_dom_page_from_html_nodes(html_nodes, link_class_names, text_color_argb, get_part_style_rule) end, dom_page_css = base_css .. link_css }, true)
		end
		if has_new_elements or shown_base_css ~= base_css then show_with_link_css({}, "") end
		if not get_part_style_rule("link", nil) then return end
		local link_class_names, link_css_rules = create_link_classes(get_part_style_rule, rem_px, font_rem_px)
		if #link_css_rules > 1 or shown_link_css ~= "" then
			-- The comment makes the CSS differ when another link has the pointer over it.
			local link_css = table.concat(link_css_rules) .. "/* " .. table.concat(link_class_names, " ") .. " */"
			if link_css ~= shown_link_css then show_with_link_css(link_class_names, link_css) end
		end
	end

	return {
		update_formatted_text = update_formatted_text,
		create_formatted_text_element = function(element_key) return scrollable_document:create_element(element_key, true) end,
		get_searchable_formatted_text = function() return scrollable_document.searchable_content end,
	}
end

return M
